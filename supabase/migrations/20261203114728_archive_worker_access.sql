-- Dedicated scheduled-backup principal. Login/90-day credential provisioning is
-- a separate protected operator action; this migration contains no password.
CREATE ROLE hisaab_archive_worker NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE
  NOINHERIT NOREPLICATION NOBYPASSRLS CONNECTION LIMIT 2;

GRANT USAGE ON SCHEMA hisaab, public TO hisaab_archive_worker;
GRANT SELECT ON hisaab.sync_spaces, hisaab.sync_receipts,
  hisaab.deletion_register TO hisaab_archive_worker;

-- The role can read only the three explicit recovery tables. Keep FORCE RLS and
-- all client denials; never grant BYPASSRLS or membership to API client roles.
CREATE POLICY archive_capture_read ON hisaab.sync_spaces
  FOR SELECT TO hisaab_archive_worker USING (true);
CREATE POLICY archive_capture_read ON hisaab.sync_receipts
  FOR SELECT TO hisaab_archive_worker USING (true);
CREATE POLICY archive_capture_read ON hisaab.deletion_register
  FOR SELECT TO hisaab_archive_worker USING (true);

-- Only finish revocations authenticated by the independent journal. No direct
-- financial writes, command commits, raw Auth reads or session access.
GRANT EXECUTE ON FUNCTION
  public.hisaab_finalize_account_deletion(uuid,timestamptz),
  hisaab.finalize_account_deletion(uuid,timestamptz) TO hisaab_archive_worker;

ALTER ROLE hisaab_archive_worker SET search_path = pg_catalog,hisaab;
ALTER ROLE hisaab_archive_worker SET statement_timeout = '45s';
ALTER ROLE hisaab_archive_worker SET lock_timeout = '5s';
ALTER ROLE hisaab_archive_worker SET idle_in_transaction_session_timeout = '15s';
