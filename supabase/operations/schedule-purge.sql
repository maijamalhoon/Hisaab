-- Apply during hosted setup after cron and retention policies are verified.
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
SELECT cron.schedule('hisaab-deletion-purge', '*/15 * * * *',
  'SELECT hisaab.purge_deleted_accounts()');
