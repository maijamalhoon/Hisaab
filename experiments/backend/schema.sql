-- Isolated protocol experiment. Not a Hisaab application schema.
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE ROLE spike_executor NOLOGIN NOBYPASSRLS;
CREATE ROLE spike_a LOGIN PASSWORD 'localhost-spike-a-only';
CREATE ROLE spike_b LOGIN PASSWORD 'localhost-spike-b-only';
CREATE SCHEMA spike;
REVOKE ALL ON SCHEMA spike FROM PUBLIC;
GRANT USAGE ON SCHEMA spike TO spike_executor, spike_a, spike_b;
CREATE TABLE spike.identities(login name PRIMARY KEY, owner_id uuid NOT NULL UNIQUE);
INSERT INTO spike.identities VALUES
 ('spike_a','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
 ('spike_b','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
GRANT SELECT ON spike.identities TO spike_executor;
CREATE FUNCTION spike.actor() RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER
 SET search_path = pg_catalog, spike AS $$
 SELECT owner_id FROM spike.identities WHERE login = session_user
$$;
ALTER FUNCTION spike.actor() OWNER TO spike_executor;
REVOKE ALL ON FUNCTION spike.actor() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION spike.actor() TO spike_a, spike_b;
CREATE TABLE spike.vault(owner_id uuid PRIMARY KEY, cash bigint NOT NULL, cursor bigint NOT NULL DEFAULT 0);
CREATE TABLE spike.obligation(owner_id uuid NOT NULL, id text NOT NULL, direction text NOT NULL,
 remaining bigint NOT NULL CHECK(remaining >= 0), version bigint NOT NULL DEFAULT 1, PRIMARY KEY(owner_id,id));
CREATE TABLE spike.receipt(owner_id uuid NOT NULL, op_id uuid NOT NULL, payload_hash text NOT NULL,
 payload jsonb NOT NULL, result jsonb NOT NULL, PRIMARY KEY(owner_id,op_id));
CREATE TABLE spike.allocation(owner_id uuid NOT NULL, op_id uuid NOT NULL, obligation_id text NOT NULL, amount bigint NOT NULL CHECK(amount > 0), PRIMARY KEY(owner_id,op_id,obligation_id));
CREATE TABLE spike.candidate(owner_id uuid NOT NULL, op_id uuid NOT NULL, payload jsonb NOT NULL, reason text NOT NULL, PRIMARY KEY(owner_id,op_id));
CREATE TABLE spike.change(owner_id uuid NOT NULL, cursor bigint NOT NULL, op_id uuid NOT NULL, result jsonb NOT NULL, PRIMARY KEY(owner_id,cursor));
INSERT INTO spike.vault VALUES ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',100000,0), ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',200000,0);
INSERT INTO spike.obligation VALUES ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','loan','payable',1000,1),('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','private-loan','payable',3000,1);
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['vault','obligation','receipt','allocation','candidate','change'] LOOP
  EXECUTE format('ALTER TABLE spike.%I ENABLE ROW LEVEL SECURITY',t);
  EXECUTE format('ALTER TABLE spike.%I FORCE ROW LEVEL SECURITY',t);
  EXECUTE format('CREATE POLICY owner_only ON spike.%I TO spike_executor,spike_a,spike_b USING (owner_id=spike.actor()) WITH CHECK (owner_id=spike.actor())',t);
  EXECUTE format('GRANT SELECT ON spike.%I TO spike_a,spike_b',t);
  EXECUTE format('GRANT SELECT,INSERT,UPDATE ON spike.%I TO spike_executor',t);
 END LOOP;
END $$;
CREATE FUNCTION spike.submit(op uuid, p jsonb) RETURNS jsonb
 LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,spike AS $$
DECLARE who uuid := spike.actor(); h text; prev spike.receipt%ROWTYPE; v spike.vault%ROWTYPE;
 o spike.obligation%ROWTYPE; n bigint; excess bigint := 0; res jsonb; why text;
BEGIN
 IF who IS NULL THEN RAISE EXCEPTION 'unauthenticated'; END IF;
 -- Identity is server-derived. Never authorize using the payload owner.
 IF p ? 'owner_id' THEN RAISE EXCEPTION 'owner_id_not_accepted'; END IF;
 SELECT * INTO v FROM spike.vault WHERE owner_id=who FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'vault_unavailable'; END IF;
 h := encode(public.digest(p::text,'sha256'),'hex');
 SELECT * INTO prev FROM spike.receipt WHERE owner_id=who AND op_id=op;
 IF FOUND THEN
  IF prev.payload_hash <> h THEN RAISE EXCEPTION 'operation_payload_mismatch'; END IF;
  RETURN prev.result;
 END IF;
 IF jsonb_typeof(p->'amount') IS DISTINCT FROM 'string' OR (p->>'amount') !~ '^[0-9]+$' THEN
  RAISE EXCEPTION 'amount_must_be_integer_string';
 END IF;
 n := (p->>'amount')::bigint;
 IF n <= 0 THEN RAISE EXCEPTION 'amount_must_be_positive'; END IF;
 IF p->>'kind' = 'income' THEN
  UPDATE spike.vault SET cash=cash+n WHERE owner_id=who;
 ELSIF p->>'kind' IN ('repay','edit') THEN
  IF jsonb_typeof(p->'expected_version') IS DISTINCT FROM 'string' OR (p->>'expected_version') !~ '^[1-9][0-9]*$' THEN
   RAISE EXCEPTION 'expected_version_must_be_positive_integer_string';
  END IF;
  SELECT * INTO o FROM spike.obligation WHERE owner_id=who AND id=p->>'obligation' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'obligation_unavailable'; END IF;
  IF (p->>'expected_version')::bigint <> o.version THEN why := 'stale_version';
  ELSIF p->>'kind'='repay' AND n>o.remaining AND p->>'confirm_excess' IS DISTINCT FROM 'true' THEN why := 'excess_requires_review'; END IF;
  IF why IS NOT NULL THEN
   INSERT INTO spike.candidate VALUES(who,op,p,why);
   res:=jsonb_build_object('status','review','reason',why,'current_remaining',o.remaining::text,'current_version',o.version::text);
  ELSIF p->>'kind'='edit' THEN
   UPDATE spike.obligation SET remaining=n,version=version+1 WHERE owner_id=who AND id=o.id;
  ELSE
   IF o.direction <> 'payable' THEN RAISE EXCEPTION 'wrong_direction'; END IF;
   excess:=greatest(n-o.remaining,0);
   UPDATE spike.vault SET cash=cash-n WHERE owner_id=who;
   INSERT INTO spike.allocation VALUES(who,op,o.id,least(n,o.remaining));
   UPDATE spike.obligation SET remaining=greatest(remaining-n,0),version=version+1 WHERE owner_id=who AND id=o.id;
   IF excess>0 THEN INSERT INTO spike.obligation VALUES(who,'owed-back-'||op::text,'receivable',excess,1); END IF;
  END IF;
 ELSE RAISE EXCEPTION 'unknown_kind'; END IF;
 -- Deliberate fault injection: proves ALL prior changes roll back.
 IF p->>'inject_fault'='true' THEN RAISE EXCEPTION 'injected_posting_fault'; END IF;
 UPDATE spike.vault SET cursor=cursor+1 WHERE owner_id=who RETURNING * INTO v;
 res:=coalesce(res,jsonb_build_object('status','accepted','cash',v.cash::text,'excess',excess::text));
 res:=res||jsonb_build_object('cursor',v.cursor::text);
 INSERT INTO spike.receipt VALUES(who,op,h,p,res);
 INSERT INTO spike.change VALUES(who,v.cursor,op,res);
 RETURN res;
END $$;
ALTER FUNCTION spike.submit(uuid,jsonb) OWNER TO spike_executor;
REVOKE ALL ON FUNCTION spike.submit(uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION spike.submit(uuid,jsonb) TO spike_a,spike_b;
