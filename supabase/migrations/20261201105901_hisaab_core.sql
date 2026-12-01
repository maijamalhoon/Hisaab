-- Experimental relational schema, RLS, and command-boundary scaffold.
-- Unapplied and disconnected from the local alpha. Not production validated.
-- Identity/session, privilege, sync and recovery semantics require review.

CREATE SCHEMA IF NOT EXISTS hisaab;
REVOKE ALL ON SCHEMA hisaab FROM PUBLIC;

-- Historical standalone fixtures used this mapping. Hosted callers never use it.
CREATE TABLE IF NOT EXISTS hisaab.local_identities (
    login_name name PRIMARY KEY,
    owner_id uuid NOT NULL UNIQUE
);

CREATE OR REPLACE FUNCTION hisaab.actor() RETURNS uuid
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, hisaab
AS $$
DECLARE
    v_claim text;
BEGIN
    v_claim := nullif(current_setting('request.jwt.claims', true), '')::jsonb->>'sub';
    IF v_claim IS NOT NULL THEN
        RETURN v_claim::uuid;
    END IF;

    RETURN NULL;
END;
$$;

-- Deletion & revocation register preserved outside vault snapshot restores.
CREATE TABLE IF NOT EXISTS hisaab.deletion_register (
    owner_id uuid PRIMARY KEY,
    revoked_at timestamptz NOT NULL DEFAULT now(),
    purge_due_at timestamptz NOT NULL DEFAULT (now() + interval '30 days'),
    purged_at timestamptz
);

CREATE TABLE IF NOT EXISTS hisaab.vaults (
    owner_id uuid PRIMARY KEY,
    vault_id uuid NOT NULL UNIQUE,
    currency_code text NOT NULL DEFAULT 'PKR',
    minor_digits smallint NOT NULL DEFAULT 2 CHECK (minor_digits BETWEEN 0 AND 4),
    status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'deleting', 'deleted')),
    cursor bigint NOT NULL DEFAULT 0,
    restore_epoch integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS hisaab.people (
    owner_id uuid NOT NULL,
    id text NOT NULL,
    name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 1 AND 60),
    relationship text NOT NULL DEFAULT '' CHECK (char_length(relationship) <= 40),
    avatar_color_hex text NOT NULL,
    avatar_seed integer NOT NULL DEFAULT 0,
    avatar_object_path text,
    archived boolean NOT NULL DEFAULT false,
    revision bigint NOT NULL DEFAULT 1 CHECK (revision >= 1),
    PRIMARY KEY (owner_id, id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS hisaab.accounts (
    owner_id uuid NOT NULL,
    id text NOT NULL,
    name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 1 AND 40),
    kind text NOT NULL CHECK (kind IN ('bank', 'cash', 'savings', 'invest')),
    balance_minor bigint NOT NULL,
    opening_date date NOT NULL,
    last_valuation_date date,
    archived boolean NOT NULL DEFAULT false,
    revision bigint NOT NULL DEFAULT 1 CHECK (revision >= 1),
    PRIMARY KEY (owner_id, id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE,
    CONSTRAINT non_bank_non_negative CHECK (kind = 'bank' OR balance_minor >= 0)
);

CREATE TABLE IF NOT EXISTS hisaab.categories (
    owner_id uuid NOT NULL,
    id text NOT NULL,
    name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 1 AND 40),
    icon_key text NOT NULL,
    color_hex text NOT NULL,
    is_default boolean NOT NULL DEFAULT false,
    archived boolean NOT NULL DEFAULT false,
    revision bigint NOT NULL DEFAULT 1 CHECK (revision >= 1),
    PRIMARY KEY (owner_id, id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS hisaab.obligations (
    owner_id uuid NOT NULL,
    id text NOT NULL,
    person_id text,
    title text NOT NULL DEFAULT '',
    direction text NOT NULL CHECK (direction IN ('receivable', 'payable')),
    origin text NOT NULL CHECK (origin IN ('newLoan', 'openingBalance', 'recoverableExpense', 'excessSplit', 'unpaidBill')),
    original_minor bigint NOT NULL CHECK (original_minor > 0),
    remaining_minor bigint NOT NULL CHECK (remaining_minor >= 0 AND remaining_minor <= original_minor),
    created_date date NOT NULL,
    due_date date,
    default_category_id text,
    archived boolean NOT NULL DEFAULT false,
    revision bigint NOT NULL DEFAULT 1 CHECK (revision >= 1),
    created_seq bigint NOT NULL DEFAULT 0,
    PRIMARY KEY (owner_id, id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE,
    FOREIGN KEY (owner_id, person_id) REFERENCES hisaab.people(owner_id, id),
    FOREIGN KEY (owner_id, default_category_id) REFERENCES hisaab.categories(owner_id, id)
);

CREATE TABLE IF NOT EXISTS hisaab.budget_rules (
    owner_id uuid NOT NULL,
    id text NOT NULL,
    category_id text NOT NULL,
    effective_month text NOT NULL CHECK (effective_month ~ '^\d{4}-\d{2}$'),
    limit_minor bigint NOT NULL CHECK (limit_minor > 0),
    is_single_month_override boolean NOT NULL,
    revision bigint NOT NULL DEFAULT 1,
    PRIMARY KEY (owner_id, id),
    FOREIGN KEY (owner_id, category_id) REFERENCES hisaab.categories(owner_id, id)
);

CREATE TABLE IF NOT EXISTS hisaab.journal_entries (
    owner_id uuid NOT NULL,
    id text NOT NULL,
    op_id uuid NOT NULL,
    kind text NOT NULL,
    effective_date date NOT NULL,
    amount_minor bigint NOT NULL,
    account_id text,
    counter_account_id text,
    person_id text,
    category_id text,
    obligation_id text,
    excess_obligation_id text,
    own_cost_minor bigint,
    recoverable_minor bigint,
    net_worth_delta_minor bigint,
    note text NOT NULL DEFAULT '',
    reversed_entry_id text,
    is_reversed boolean NOT NULL DEFAULT false,
    seq bigint NOT NULL,
    PRIMARY KEY (owner_id, id),
    UNIQUE (owner_id, op_id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE,
    FOREIGN KEY (owner_id, account_id) REFERENCES hisaab.accounts(owner_id, id),
    FOREIGN KEY (owner_id, counter_account_id) REFERENCES hisaab.accounts(owner_id, id),
    FOREIGN KEY (owner_id, person_id) REFERENCES hisaab.people(owner_id, id),
    FOREIGN KEY (owner_id, category_id) REFERENCES hisaab.categories(owner_id, id)
);

CREATE TABLE IF NOT EXISTS hisaab.allocations (
    owner_id uuid NOT NULL,
    op_id uuid NOT NULL,
    obligation_id text NOT NULL,
    amount_minor bigint NOT NULL CHECK (amount_minor > 0),
    PRIMARY KEY (owner_id, op_id, obligation_id),
    FOREIGN KEY (owner_id, obligation_id) REFERENCES hisaab.obligations(owner_id, id)
);

CREATE TABLE IF NOT EXISTS hisaab.operation_receipts (
    owner_id uuid NOT NULL,
    op_id uuid NOT NULL,
    command_kind text NOT NULL,
    payload_hash text NOT NULL,
    result jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (owner_id, op_id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS hisaab.review_candidates (
    owner_id uuid NOT NULL,
    op_id uuid NOT NULL,
    reason text NOT NULL,
    payload jsonb NOT NULL,
    accepted_snapshot jsonb NOT NULL,
    resolved boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (owner_id, op_id),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS hisaab.change_groups (
    owner_id uuid NOT NULL,
    cursor bigint NOT NULL,
    op_id uuid NOT NULL,
    command_kind text NOT NULL,
    changes jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (owner_id, cursor),
    FOREIGN KEY (owner_id) REFERENCES hisaab.vaults(owner_id) ON DELETE CASCADE
);

-- Enable and force RLS on every tenant table.
DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'vaults',
        'people',
        'accounts',
        'categories',
        'obligations',
        'budget_rules',
        'journal_entries',
        'allocations',
        'operation_receipts',
        'review_candidates',
        'change_groups'
    ]
    LOOP
        EXECUTE format('ALTER TABLE hisaab.%I ENABLE ROW LEVEL SECURITY', t);
        EXECUTE format('ALTER TABLE hisaab.%I FORCE ROW LEVEL SECURITY', t);
        EXECUTE format('DROP POLICY IF EXISTS owner_isolation ON hisaab.%I', t);
        EXECUTE format(
            'CREATE POLICY owner_isolation ON hisaab.%I USING (owner_id = hisaab.actor()) WITH CHECK (owner_id = hisaab.actor())',
            t
        );
    END LOOP;
END $$;

-- Authoritative helper: initialize vault for authenticated user if not present.
CREATE OR REPLACE FUNCTION hisaab.bootstrap_vault(p_currency_code text DEFAULT 'PKR')
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, hisaab
AS $$
DECLARE
    v_who uuid := hisaab.actor();
    v_vault hisaab.vaults%ROWTYPE;
BEGIN
    IF v_who IS NULL THEN
        RAISE EXCEPTION 'unauthenticated';
    END IF;
    IF EXISTS (SELECT 1 FROM hisaab.deletion_register WHERE owner_id = v_who) THEN
        RAISE EXCEPTION 'account_deleted';
    END IF;

    IF upper(trim(p_currency_code)) NOT IN ('PKR', 'USD', 'EUR', 'GBP', 'AED', 'SAR', 'INR')
       OR p_currency_code IS NULL THEN RAISE EXCEPTION 'unsupported_currency'; END IF;
    INSERT INTO hisaab.vaults (owner_id, vault_id, currency_code)
    VALUES (v_who, gen_random_uuid(), upper(trim(p_currency_code)))
    ON CONFLICT (owner_id) DO NOTHING;

    SELECT * INTO v_vault FROM hisaab.vaults WHERE owner_id = v_who;
    IF v_vault.status <> 'active' THEN
        RAISE EXCEPTION 'vault_not_active';
    END IF;

    INSERT INTO hisaab.categories (owner_id, id, name, icon_key, color_hex, is_default)
    VALUES
        (v_who, 'cat_food', 'Food', 'food', '#FF8A3D', true),
        (v_who, 'cat_shopping', 'Shopping', 'shopping', '#7C4DFF', true)
    ON CONFLICT (owner_id, id) DO NOTHING;

    RETURN jsonb_build_object(
        'vault_id', v_vault.vault_id,
        'currency_code', v_vault.currency_code,
        'cursor', v_vault.cursor::text,
        'restore_epoch', v_vault.restore_epoch,
        'status', v_vault.status
    );
END;
$$;

-- Authoritative transactional command dispatcher.
CREATE OR REPLACE FUNCTION hisaab.submit_command(
    p_op_id uuid,
    p_command_kind text,
    p_payload jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, hisaab
AS $$
DECLARE
    v_who uuid := hisaab.actor();
    v_vault hisaab.vaults%ROWTYPE;
    v_hash text;
    v_prev hisaab.operation_receipts%ROWTYPE;
    v_res jsonb;
    v_amount bigint;
    v_acc hisaab.accounts%ROWTYPE;
    v_acc2 hisaab.accounts%ROWTYPE;
    v_ob hisaab.obligations%ROWTYPE;
    v_expected_rev bigint;
    v_why text;
    v_excess bigint;
    v_next_seq bigint;
    v_eff_date date;
    v_alloc jsonb;
    v_alloc_amt bigint;
    v_alloc_total bigint := 0;
    v_excess_id text;
BEGIN
    IF v_who IS NULL THEN
        RAISE EXCEPTION 'unauthenticated';
    END IF;
    IF p_payload IS NULL OR jsonb_typeof(p_payload) <> 'object' THEN
        RAISE EXCEPTION 'invalid_payload';
    END IF;
    IF p_payload ? 'owner_id' THEN
        RAISE EXCEPTION 'owner_id_not_accepted';
    END IF;
    IF EXISTS (SELECT 1 FROM hisaab.deletion_register WHERE owner_id = v_who) THEN
        RAISE EXCEPTION 'account_deleted';
    END IF;

    -- Per-vault serialization lock.
    SELECT * INTO v_vault FROM hisaab.vaults WHERE owner_id = v_who FOR UPDATE;
    IF NOT FOUND OR v_vault.status <> 'active' THEN
        RAISE EXCEPTION 'vault_unavailable';
    END IF;

    -- Idempotency + payload mismatch protection.
    v_hash := encode(sha256(convert_to(p_command_kind || ':' || p_payload::text, 'UTF8')), 'hex');
    SELECT * INTO v_prev
    FROM hisaab.operation_receipts
    WHERE owner_id = v_who AND op_id = p_op_id;
    IF FOUND THEN
        IF v_prev.payload_hash <> v_hash THEN
            RAISE EXCEPTION 'operation_payload_mismatch';
        END IF;
        RETURN v_prev.result;
    END IF;

    -- Accept the existing mobile create-account wire shape without changing
    -- the idempotency hash of the original request.
    IF p_command_kind = 'create_account' AND p_payload ? 'amountMinor' THEN
        IF p_payload ? 'opening_balance_minor' OR p_payload ? 'opening_date'
           OR p_payload ? 'account_id' THEN
            RAISE EXCEPTION 'ambiguous_account_payload';
        END IF;
        p_payload := p_payload || jsonb_build_object(
            'account_id', p_payload->'id',
            'opening_balance_minor', p_payload->'amountMinor',
            'opening_date', p_payload->'date'
        );
    END IF;

    SELECT coalesce(max(seq), 0) + 1 INTO v_next_seq
    FROM hisaab.journal_entries
    WHERE owner_id = v_who;

    IF p_command_kind = 'upsert_person' THEN
        INSERT INTO hisaab.people (owner_id, id, name, relationship, avatar_color_hex, avatar_seed, archived)
        VALUES (
            v_who,
            p_payload->>'id',
            p_payload->>'name',
            coalesce(p_payload->>'relationship', ''),
            coalesce(p_payload->>'avatar_color_hex', '#A78BFA'),
            coalesce((p_payload->>'avatar_seed')::integer, 0),
            coalesce((p_payload->>'archived')::boolean, false)
        )
        ON CONFLICT (owner_id, id) DO UPDATE SET
            name = EXCLUDED.name,
            relationship = EXCLUDED.relationship,
            avatar_color_hex = EXCLUDED.avatar_color_hex,
            archived = EXCLUDED.archived,
            revision = hisaab.people.revision + 1;
        v_res := jsonb_build_object('status', 'accepted', 'person_id', p_payload->>'id');

    ELSIF p_command_kind = 'create_account' THEN
        IF jsonb_typeof(p_payload->'opening_balance_minor') IS DISTINCT FROM 'string'
           OR (p_payload->>'opening_balance_minor') !~ '^-?[0-9]+$' THEN
            RAISE EXCEPTION 'amount_must_be_integer_string';
        END IF;
        v_amount := (p_payload->>'opening_balance_minor')::bigint;
        v_eff_date := (p_payload->>'opening_date')::date;

        INSERT INTO hisaab.accounts (owner_id, id, name, kind, balance_minor, opening_date, last_valuation_date)
        VALUES (
            v_who,
            p_payload->>'account_id',
            p_payload->>'name',
            p_payload->>'kind',
            v_amount,
            v_eff_date,
            CASE WHEN p_payload->>'kind' = 'invest' THEN v_eff_date ELSE NULL END
        );
        INSERT INTO hisaab.journal_entries (owner_id, id, op_id, kind, effective_date, amount_minor, account_id, net_worth_delta_minor, note, seq)
        VALUES (v_who, 'entry_' || p_op_id::text, p_op_id, 'openingAccount', v_eff_date, v_amount, p_payload->>'account_id', v_amount, coalesce(p_payload->>'note', ''), v_next_seq);
        v_res := jsonb_build_object('status', 'accepted', 'account_id', p_payload->>'account_id');

    ELSIF p_command_kind IN ('income', 'expense') THEN
        IF jsonb_typeof(p_payload->'amount_minor') IS DISTINCT FROM 'string'
           OR (p_payload->>'amount_minor') !~ '^[0-9]+$' THEN
            RAISE EXCEPTION 'amount_must_be_integer_string';
        END IF;
        v_amount := (p_payload->>'amount_minor')::bigint;
        IF v_amount <= 0 THEN RAISE EXCEPTION 'amount_must_be_positive'; END IF;
        v_eff_date := (p_payload->>'effective_date')::date;

        SELECT * INTO v_acc FROM hisaab.accounts
        WHERE owner_id = v_who AND id = p_payload->>'account_id' FOR UPDATE;
        IF NOT FOUND OR v_acc.archived THEN RAISE EXCEPTION 'account_unavailable'; END IF;
        IF v_eff_date < v_acc.opening_date THEN RAISE EXCEPTION 'date_before_account_opening'; END IF;

        IF p_command_kind = 'income' THEN
            UPDATE hisaab.accounts SET balance_minor = balance_minor + v_amount, revision = revision + 1
            WHERE owner_id = v_who AND id = v_acc.id RETURNING * INTO v_acc;
        ELSE
            UPDATE hisaab.accounts SET balance_minor = balance_minor - v_amount, revision = revision + 1
            WHERE owner_id = v_who AND id = v_acc.id RETURNING * INTO v_acc;
        END IF;

        INSERT INTO hisaab.journal_entries (owner_id, id, op_id, kind, effective_date, amount_minor, account_id, category_id, own_cost_minor, net_worth_delta_minor, note, seq)
        VALUES (
            v_who,
            'entry_' || p_op_id::text,
            p_op_id,
            p_command_kind,
            v_eff_date,
            v_amount,
            v_acc.id,
            p_payload->>'category_id',
            CASE WHEN p_command_kind = 'expense' THEN v_amount ELSE NULL END,
            CASE WHEN p_command_kind = 'income' THEN v_amount ELSE -v_amount END,
            coalesce(p_payload->>'note', ''),
            v_next_seq
        );
        v_res := jsonb_build_object('status', 'accepted', 'balance_minor', v_acc.balance_minor::text);

    ELSIF p_command_kind IN ('lend', 'borrow') THEN
        IF jsonb_typeof(p_payload->'amount_minor') IS DISTINCT FROM 'string'
           OR (p_payload->>'amount_minor') !~ '^[0-9]+$' THEN
            RAISE EXCEPTION 'amount_must_be_integer_string';
        END IF;
        v_amount := (p_payload->>'amount_minor')::bigint;
        IF v_amount <= 0 THEN RAISE EXCEPTION 'amount_must_be_positive'; END IF;
        v_eff_date := (p_payload->>'effective_date')::date;

        SELECT * INTO v_acc FROM hisaab.accounts
        WHERE owner_id = v_who AND id = p_payload->>'account_id' FOR UPDATE;
        IF NOT FOUND OR v_acc.archived THEN RAISE EXCEPTION 'account_unavailable'; END IF;
        IF v_eff_date < v_acc.opening_date THEN RAISE EXCEPTION 'date_before_account_opening'; END IF;

        IF NOT EXISTS (SELECT 1 FROM hisaab.people
            WHERE owner_id = v_who AND id = p_payload->>'person_id' AND NOT archived) THEN
            RAISE EXCEPTION 'person_unavailable';
        END IF;
        UPDATE hisaab.accounts
        SET balance_minor = balance_minor + (CASE WHEN p_command_kind = 'lend' THEN -v_amount ELSE v_amount END),
            revision = revision + 1
        WHERE owner_id = v_who AND id = v_acc.id
        RETURNING * INTO v_acc;

        INSERT INTO hisaab.obligations (owner_id, id, person_id, title, direction, origin, original_minor, remaining_minor, created_date, due_date, created_seq)
        VALUES (
            v_who,
            p_payload->>'obligation_id',
            p_payload->>'person_id',
            coalesce(p_payload->>'note', ''),
            CASE WHEN p_command_kind = 'lend' THEN 'receivable' ELSE 'payable' END,
            'newLoan',
            v_amount,
            v_amount,
            v_eff_date,
            NULLIF(p_payload->>'due_date', '')::date,
            v_next_seq
        );
        INSERT INTO hisaab.journal_entries (owner_id, id, op_id, kind, effective_date, amount_minor, account_id, person_id, obligation_id, net_worth_delta_minor, note, seq)
        VALUES (v_who, 'entry_' || p_op_id::text, p_op_id, p_command_kind, v_eff_date, v_amount, v_acc.id, p_payload->>'person_id', p_payload->>'obligation_id', 0, coalesce(p_payload->>'note', ''), v_next_seq);
        v_res := jsonb_build_object('status', 'accepted', 'balance_minor', v_acc.balance_minor::text, 'obligation_id', p_payload->>'obligation_id');

    ELSIF p_command_kind = 'settlement' THEN
        IF jsonb_typeof(p_payload->'amount_minor') IS DISTINCT FROM 'string'
           OR (p_payload->>'amount_minor') !~ '^[0-9]+$' THEN
            RAISE EXCEPTION 'amount_must_be_integer_string';
        END IF;
        v_amount := (p_payload->>'amount_minor')::bigint;
        IF v_amount <= 0 THEN RAISE EXCEPTION 'amount_must_be_positive'; END IF;
        v_eff_date := (p_payload->>'effective_date')::date;

        SELECT * INTO v_acc FROM hisaab.accounts
        WHERE owner_id = v_who AND id = p_payload->>'account_id' FOR UPDATE;
        IF NOT FOUND OR v_acc.archived THEN RAISE EXCEPTION 'account_unavailable'; END IF;
        IF v_eff_date < v_acc.opening_date THEN RAISE EXCEPTION 'date_before_account_opening'; END IF;

        IF p_payload->>'direction' NOT IN ('receivable', 'payable')
           OR p_payload->>'direction' IS NULL THEN
            RAISE EXCEPTION 'invalid_direction';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM hisaab.people
            WHERE owner_id = v_who AND id = p_payload->>'person_id' AND NOT archived) THEN
            RAISE EXCEPTION 'person_unavailable';
        END IF;
        IF jsonb_typeof(p_payload->'allocations') IS DISTINCT FROM 'array' THEN
            RAISE EXCEPTION 'allocations_required';
        END IF;
        IF jsonb_array_length(p_payload->'allocations') = 0 THEN
            RAISE EXCEPTION 'allocations_required';
        END IF;
        IF (SELECT count(*) FROM jsonb_array_elements(p_payload->'allocations')) <>
           (SELECT count(DISTINCT a->>'obligation_id') FROM jsonb_array_elements(p_payload->'allocations') a) THEN
            RAISE EXCEPTION 'duplicate_allocation';
        END IF;

        -- Validate all allocations and optimistic revisions before mutating.
        FOR v_alloc IN SELECT * FROM jsonb_array_elements(p_payload->'allocations') LOOP
            IF jsonb_typeof(v_alloc->'amount_minor') IS DISTINCT FROM 'string'
               OR (v_alloc->>'amount_minor') !~ '^[0-9]+$' THEN
                RAISE EXCEPTION 'allocation_must_be_integer_string';
            END IF;
            v_alloc_amt := (v_alloc->>'amount_minor')::bigint;
            IF v_alloc_amt <= 0 THEN RAISE EXCEPTION 'allocation_must_be_positive'; END IF;
            IF jsonb_typeof(v_alloc->'expected_revision') IS DISTINCT FROM 'string'
               OR (v_alloc->>'expected_revision') !~ '^[1-9][0-9]*$' THEN
                RAISE EXCEPTION 'expected_revision_required';
            END IF;
            v_expected_rev := (v_alloc->>'expected_revision')::bigint;
            SELECT * INTO v_ob FROM hisaab.obligations
            WHERE owner_id = v_who AND id = v_alloc->>'obligation_id' FOR UPDATE;
            IF NOT FOUND THEN RAISE EXCEPTION 'obligation_unavailable'; END IF;
            IF v_ob.person_id IS DISTINCT FROM p_payload->>'person_id'
               OR v_ob.direction IS DISTINCT FROM p_payload->>'direction'
               OR v_ob.archived OR v_ob.origin = 'unpaidBill' THEN
                RAISE EXCEPTION 'allocation_target_mismatch';
            END IF;
            IF v_eff_date < v_ob.created_date THEN RAISE EXCEPTION 'date_before_obligation'; END IF;
            IF v_ob.revision <> v_expected_rev THEN
                v_why := 'stale_obligation_revision';
                EXIT;
            END IF;
            IF v_alloc_amt > v_ob.remaining_minor THEN
                v_why := 'allocation_exceeds_remaining';
                EXIT;
            END IF;
            v_alloc_total := v_alloc_total + v_alloc_amt;
            IF v_alloc_total > v_amount THEN RAISE EXCEPTION 'allocation_exceeds_payment'; END IF;
        END LOOP;

        IF v_why IS NULL AND v_amount > v_alloc_total AND coalesce((p_payload->>'confirm_excess_split')::boolean, false) IS NOT TRUE THEN
            v_why := 'excess_requires_review';
        END IF;

        IF v_why IS NOT NULL THEN
            INSERT INTO hisaab.review_candidates (owner_id, op_id, reason, payload, accepted_snapshot)
            VALUES (
                v_who,
                p_op_id,
                v_why,
                p_payload,
                jsonb_build_object('obligation_id', v_ob.id, 'remaining_minor', v_ob.remaining_minor::text, 'revision', v_ob.revision::text)
            );
            v_res := jsonb_build_object(
                'status', 'review',
                'reason', v_why,
                'current_remaining_minor', v_ob.remaining_minor::text,
                'current_revision', v_ob.revision::text
            );
        ELSE
            FOR v_alloc IN SELECT * FROM jsonb_array_elements(p_payload->'allocations') LOOP
                v_alloc_amt := (v_alloc->>'amount_minor')::bigint;
                INSERT INTO hisaab.allocations (owner_id, op_id, obligation_id, amount_minor)
                VALUES (v_who, p_op_id, v_alloc->>'obligation_id', v_alloc_amt);
                UPDATE hisaab.obligations
                SET remaining_minor = remaining_minor - v_alloc_amt,
                    revision = revision + 1
                WHERE owner_id = v_who AND id = v_alloc->>'obligation_id';
            END LOOP;

            v_excess := v_amount - v_alloc_total;
            IF v_excess > 0 THEN
                v_excess_id := coalesce(NULLIF(p_payload->>'excess_obligation_id', ''), 'excess_' || p_op_id::text);
                INSERT INTO hisaab.obligations (owner_id, id, person_id, title, direction, origin, original_minor, remaining_minor, created_date, created_seq)
                VALUES (
                    v_who,
                    v_excess_id,
                    p_payload->>'person_id',
                    coalesce(p_payload->>'note', 'Excess payment balance'),
                    CASE WHEN (p_payload->>'direction') = 'receivable' THEN 'payable' ELSE 'receivable' END,
                    'excessSplit',
                    v_excess,
                    v_excess,
                    v_eff_date,
                    v_next_seq
                );
            END IF;

            UPDATE hisaab.accounts
            SET balance_minor = balance_minor + (CASE WHEN (p_payload->>'direction') = 'receivable' THEN v_amount ELSE -v_amount END),
                revision = revision + 1
            WHERE owner_id = v_who AND id = v_acc.id
            RETURNING * INTO v_acc;

            INSERT INTO hisaab.journal_entries (owner_id, id, op_id, kind, effective_date, amount_minor, account_id, person_id, excess_obligation_id, net_worth_delta_minor, note, seq)
            VALUES (v_who, 'entry_' || p_op_id::text, p_op_id, 'settlement', v_eff_date, v_amount, v_acc.id, p_payload->>'person_id', v_excess_id, 0, coalesce(p_payload->>'note', ''), v_next_seq);

            v_res := jsonb_build_object(
                'status', 'accepted',
                'balance_minor', v_acc.balance_minor::text,
                'excess_minor', v_excess::text,
                'excess_obligation_id', v_excess_id
            );
        END IF;

    ELSIF p_command_kind = 'transfer' THEN
        IF jsonb_typeof(p_payload->'amount_minor') IS DISTINCT FROM 'string'
           OR (p_payload->>'amount_minor') !~ '^[0-9]+$' THEN
            RAISE EXCEPTION 'amount_must_be_integer_string';
        END IF;
        v_amount := (p_payload->>'amount_minor')::bigint;
        IF v_amount <= 0 THEN RAISE EXCEPTION 'amount_must_be_positive'; END IF;
        v_eff_date := (p_payload->>'effective_date')::date;
        IF p_payload->>'from_account_id' = p_payload->>'to_account_id' THEN
            RAISE EXCEPTION 'same_account_transfer';
        END IF;
        SELECT * INTO v_acc FROM hisaab.accounts WHERE owner_id = v_who AND id = p_payload->>'from_account_id' FOR UPDATE;
        SELECT * INTO v_acc2 FROM hisaab.accounts WHERE owner_id = v_who AND id = p_payload->>'to_account_id' FOR UPDATE;
        IF v_acc.id IS NULL OR v_acc2.id IS NULL THEN RAISE EXCEPTION 'account_unavailable'; END IF;
        IF v_acc.archived OR v_acc2.archived THEN RAISE EXCEPTION 'account_unavailable'; END IF;
        IF v_eff_date < v_acc.opening_date OR v_eff_date < v_acc2.opening_date THEN
            RAISE EXCEPTION 'date_before_account_opening';
        END IF;

        UPDATE hisaab.accounts SET balance_minor = balance_minor - v_amount, revision = revision + 1 WHERE owner_id = v_who AND id = v_acc.id;
        UPDATE hisaab.accounts SET balance_minor = balance_minor + v_amount, revision = revision + 1 WHERE owner_id = v_who AND id = v_acc2.id;
        INSERT INTO hisaab.journal_entries (owner_id, id, op_id, kind, effective_date, amount_minor, account_id, counter_account_id, net_worth_delta_minor, note, seq)
        VALUES (v_who, 'entry_' || p_op_id::text, p_op_id, 'transfer', v_eff_date, v_amount, v_acc.id, v_acc2.id, 0, coalesce(p_payload->>'note', ''), v_next_seq);
        v_res := jsonb_build_object('status', 'accepted');

    ELSE
        RAISE EXCEPTION 'unsupported_command_kind';
    END IF;

    IF p_payload->>'inject_fault' = 'true' THEN
        RAISE EXCEPTION 'injected_posting_fault';
    END IF;

    UPDATE hisaab.vaults SET cursor = cursor + 1 WHERE owner_id = v_who RETURNING * INTO v_vault;
    v_res := v_res || jsonb_build_object('cursor', v_vault.cursor::text, 'restore_epoch', v_vault.restore_epoch);

    INSERT INTO hisaab.operation_receipts (owner_id, op_id, command_kind, payload_hash, result)
    VALUES (v_who, p_op_id, p_command_kind, v_hash, v_res);

    INSERT INTO hisaab.change_groups (owner_id, cursor, op_id, command_kind, changes)
    VALUES (v_who, v_vault.cursor, p_op_id, p_command_kind, v_res);

    RETURN v_res;
END;
$$;

CREATE OR REPLACE FUNCTION hisaab.pull_changes(
    p_after_cursor bigint DEFAULT 0,
    p_limit integer DEFAULT 100
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, hisaab
AS $$
DECLARE
    v_who uuid := hisaab.actor();
    v_vault hisaab.vaults%ROWTYPE;
    v_groups jsonb;
    v_delivered_cursor bigint;
BEGIN
    IF v_who IS NULL THEN RAISE EXCEPTION 'unauthenticated'; END IF;
    IF EXISTS (SELECT 1 FROM hisaab.deletion_register WHERE owner_id = v_who) THEN
        RETURN jsonb_build_object('status', 'deleted');
    END IF;

    SELECT * INTO v_vault FROM hisaab.vaults WHERE owner_id = v_who;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('status', 'uninitialized');
    END IF;

    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'cursor', g.cursor::text,
        'op_id', g.op_id,
        'command_kind', g.command_kind,
        'changes', g.changes
    ) ORDER BY g.cursor ASC), '[]'::jsonb), coalesce(max(g.cursor), p_after_cursor)
    INTO v_groups, v_delivered_cursor
    FROM (
        SELECT cursor, op_id, command_kind, changes
        FROM hisaab.change_groups
        WHERE owner_id = v_who AND cursor > p_after_cursor
        ORDER BY cursor ASC
        LIMIT greatest(1, least(p_limit, 500))
    ) g;

    RETURN jsonb_build_object(
        'status', v_vault.status,
        'restore_epoch', v_vault.restore_epoch,
        'latest_cursor', v_delivered_cursor::text,
        'server_high_watermark', v_vault.cursor::text,
        'has_more', v_delivered_cursor < v_vault.cursor,
        'groups', v_groups
    );
END;
$$;

CREATE OR REPLACE FUNCTION hisaab.request_account_deletion()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, hisaab
AS $$
DECLARE
    v_who uuid := hisaab.actor();
BEGIN
    IF v_who IS NULL THEN RAISE EXCEPTION 'unauthenticated'; END IF;
    INSERT INTO hisaab.deletion_register (owner_id)
    VALUES (v_who)
    ON CONFLICT (owner_id) DO NOTHING;

    UPDATE hisaab.vaults SET status = 'deleting' WHERE owner_id = v_who;
    RETURN jsonb_build_object('status', 'deleting', 'purge_max_days', 30);
END;
$$;
