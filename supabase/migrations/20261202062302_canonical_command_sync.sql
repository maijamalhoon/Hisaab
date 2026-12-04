-- Canonical snapshots are produced only by the shared Dart command engine in
-- finance-sync. Clients can read their own state, never submit a projection.
CREATE TABLE hisaab.sync_spaces (
  owner_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  state jsonb,
  cursor bigint NOT NULL DEFAULT 0 CHECK (cursor >= 0),
  restore_epoch integer NOT NULL DEFAULT 1 CHECK (restore_epoch > 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (state IS NULL OR (state->>'version' = '1' AND pg_column_size(state) <= 10485760))
);
CREATE TABLE hisaab.sync_receipts (
  owner_id uuid NOT NULL REFERENCES hisaab.sync_spaces(owner_id) ON DELETE CASCADE,
  op_id text NOT NULL CHECK (op_id ~ '^[a-zA-Z0-9_-]{1,100}$'),
  payload_hash text NOT NULL CHECK (payload_hash ~ '^[a-f0-9]{64}$'),
  result jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(owner_id, op_id)
);
ALTER TABLE hisaab.sync_spaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE hisaab.sync_spaces FORCE ROW LEVEL SECURITY;
ALTER TABLE hisaab.sync_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE hisaab.sync_receipts FORCE ROW LEVEL SECURITY;
REVOKE ALL ON hisaab.sync_spaces, hisaab.sync_receipts FROM PUBLIC, anon, authenticated;

CREATE FUNCTION hisaab.read_sync_space(p_after bigint DEFAULT NULL, p_epoch integer DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE who uuid := hisaab.actor(); result jsonb;
BEGIN
  IF who IS NULL THEN RAISE EXCEPTION 'Live account session required' USING ERRCODE='42501'; END IF;
  INSERT INTO hisaab.sync_spaces(owner_id) VALUES(who) ON CONFLICT DO NOTHING;
  SELECT jsonb_build_object('status','active','state',CASE WHEN cursor=p_after AND restore_epoch=p_epoch THEN NULL ELSE state END,'unchanged',coalesce(cursor=p_after AND restore_epoch=p_epoch,false),'cursor',cursor::text,'epoch',restore_epoch)
    INTO result FROM hisaab.sync_spaces WHERE owner_id=who;
  RETURN result;
END $$;
CREATE FUNCTION public.hisaab_sync_read(p_after bigint DEFAULT NULL, p_epoch integer DEFAULT NULL) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path = pg_catalog AS $$ SELECT hisaab.read_sync_space(p_after,p_epoch) $$;
REVOKE ALL ON FUNCTION public.hisaab_sync_read(bigint,integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION hisaab.read_sync_space(bigint,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hisaab_sync_read(bigint,integer), hisaab.read_sync_space(bigint,integer) TO authenticated;

CREATE FUNCTION hisaab.commit_sync_command(p_owner uuid, p_session uuid, p_op text, p_hash text,
  p_expected bigint, p_state jsonb, p_result jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE space hisaab.sync_spaces%ROWTYPE; receipt hisaab.sync_receipts%ROWTYPE;
BEGIN
  -- Holding the session row prevents a commit racing past session revocation.
  PERFORM 1 FROM auth.sessions WHERE id=p_session AND user_id=p_owner
    AND (not_after IS NULL OR not_after>now()) FOR SHARE;
  IF NOT FOUND OR EXISTS(SELECT 1 FROM hisaab.deletion_register WHERE owner_id=p_owner)
    THEN RAISE EXCEPTION 'Session revoked' USING ERRCODE='42501'; END IF;
  SELECT * INTO STRICT space FROM hisaab.sync_spaces WHERE owner_id=p_owner FOR UPDATE;
  SELECT * INTO receipt FROM hisaab.sync_receipts WHERE owner_id=p_owner AND op_id=p_op;
  IF FOUND THEN
    IF receipt.payload_hash <> p_hash THEN RAISE EXCEPTION 'Operation identity reused' USING ERRCODE='22023'; END IF;
    RETURN receipt.result;
  END IF;
  IF space.cursor <> p_expected THEN RETURN jsonb_build_object('status','retry'); END IF;
  IF p_result->>'status' NOT IN ('accepted','review') OR p_result->>'status' IS NULL
    THEN RAISE EXCEPTION 'Invalid result'; END IF;
  IF p_result->>'status'='accepted' THEN
    IF p_state IS NULL OR p_state->>'version' <> '1' THEN RAISE EXCEPTION 'Invalid state'; END IF;
    UPDATE hisaab.sync_spaces SET state=p_state, cursor=cursor+1, updated_at=now() WHERE owner_id=p_owner;
  END IF;
  INSERT INTO hisaab.sync_receipts(owner_id,op_id,payload_hash,result) VALUES(p_owner,p_op,p_hash,p_result);
  RETURN p_result;
END $$;
CREATE FUNCTION public.hisaab_sync_commit(p_owner uuid, p_session uuid, p_op text, p_hash text,
  p_expected bigint, p_state jsonb, p_result jsonb) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path = pg_catalog AS $$
 SELECT hisaab.commit_sync_command(p_owner,p_session,p_op,p_hash,p_expected,p_state,p_result) $$;
REVOKE ALL ON FUNCTION public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb),
  hisaab.commit_sync_command(uuid,uuid,text,text,bigint,jsonb,jsonb) FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA hisaab TO service_role;
GRANT EXECUTE ON FUNCTION public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb),
  hisaab.commit_sync_command(uuid,uuid,text,text,bigint,jsonb,jsonb) TO service_role;

CREATE FUNCTION hisaab.delete_sync_account() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE who uuid := hisaab.actor(); due timestamptz;
BEGIN
  IF who IS NULL THEN RAISE EXCEPTION 'Live account session required' USING ERRCODE='42501'; END IF;
  -- Serialize with commits. All account sessions are revoked in this transaction.
  PERFORM 1 FROM auth.sessions WHERE user_id=who FOR UPDATE;
  PERFORM 1 FROM hisaab.sync_spaces WHERE owner_id=who FOR UPDATE;
  INSERT INTO hisaab.deletion_register(owner_id) VALUES(who) ON CONFLICT DO NOTHING;
  -- New backups no longer contain deleted financial/profile rows. Older
  -- encrypted off-site versions must expire within 30 days of this request.
  DELETE FROM hisaab.sync_spaces WHERE owner_id=who;
  DELETE FROM hisaab.vaults WHERE owner_id=who;
  DELETE FROM hisaab.profiles WHERE owner_id=who;
  DELETE FROM auth.sessions WHERE user_id=who;
  SELECT purge_due_at INTO due FROM hisaab.deletion_register WHERE owner_id=who;
  RETURN jsonb_build_object('status','deleting','purgeDue',due);
END $$;
CREATE FUNCTION public.hisaab_delete_account() RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path = pg_catalog AS $$ SELECT hisaab.delete_sync_account() $$;
REVOKE ALL ON FUNCTION public.hisaab_delete_account(), hisaab.delete_sync_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hisaab_delete_account(), hisaab.delete_sync_account() TO authenticated;

CREATE FUNCTION hisaab.purge_deleted_accounts() RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE who uuid; total integer := 0;
BEGIN
  FOR who IN SELECT owner_id FROM hisaab.deletion_register WHERE purge_due_at<=now() AND purged_at IS NULL FOR UPDATE LOOP
    DELETE FROM hisaab.sync_spaces WHERE owner_id=who;
    DELETE FROM hisaab.vaults WHERE owner_id=who;
    DELETE FROM hisaab.profiles WHERE owner_id=who;
    DELETE FROM auth.users WHERE id=who;
    UPDATE hisaab.deletion_register SET purged_at=now() WHERE owner_id=who;
    total := total + 1;
  END LOOP;
  RETURN total;
END $$;
REVOKE ALL ON FUNCTION hisaab.purge_deleted_accounts() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hisaab.purge_deleted_accounts() TO service_role;
-- Scheduled purge and independent encrypted-backup retention are deployed and
-- drilled separately. A tombstone survives snapshot recovery to prevent revival.
