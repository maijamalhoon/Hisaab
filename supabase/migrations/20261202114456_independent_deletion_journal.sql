-- All canonical reads/deletion requests pass the Edge journal gate first.
-- Legacy client-callable RPCs must not bypass an independently retained revoke.
REVOKE ALL ON FUNCTION public.hisaab_sync_read(bigint,integer),
  hisaab.read_sync_space(bigint,integer), public.hisaab_delete_account(),
  hisaab.delete_sync_account() FROM PUBLIC, anon, authenticated;
-- Current profiles/photos travel inside canonical state. Historical direct
-- profile grants would otherwise bypass the journal after a database rollback.
REVOKE ALL ON hisaab.profiles, hisaab.deletion_register FROM PUBLIC,anon,authenticated;
REVOKE UPDATE(display_name,avatar_seed,avatar_color_hex,avatar_object_path,updated_at)
  ON hisaab.profiles FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION hisaab.actor() FROM PUBLIC,anon,authenticated;

CREATE FUNCTION hisaab.service_sync_read(p_owner uuid, p_session uuid,
  p_after bigint DEFAULT NULL, p_epoch integer DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE result jsonb;
BEGIN
  IF p_owner IS NULL OR p_session IS NULL OR NOT EXISTS (
    SELECT 1 FROM auth.sessions WHERE id=p_session AND user_id=p_owner
      AND (not_after IS NULL OR not_after>now())
  ) OR EXISTS(SELECT 1 FROM hisaab.deletion_register WHERE owner_id=p_owner) THEN
    RAISE EXCEPTION 'Live account session required' USING ERRCODE='42501';
  END IF;
  INSERT INTO hisaab.sync_spaces(owner_id) VALUES(p_owner) ON CONFLICT DO NOTHING;
  SELECT jsonb_build_object('status','active','state',
    CASE WHEN cursor=p_after AND restore_epoch=p_epoch THEN NULL ELSE state END,
    'unchanged',coalesce(cursor=p_after AND restore_epoch=p_epoch,false),
    'cursor',cursor::text,'epoch',restore_epoch)
    INTO result FROM hisaab.sync_spaces WHERE owner_id=p_owner;
  RETURN result;
END $$;
CREATE FUNCTION public.hisaab_service_sync_read(p_owner uuid,p_session uuid,
  p_after bigint DEFAULT NULL,p_epoch integer DEFAULT NULL) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
  SELECT hisaab.service_sync_read(p_owner,p_session,p_after,p_epoch) $$;
REVOKE ALL ON FUNCTION public.hisaab_service_sync_read(uuid,uuid,bigint,integer),
  hisaab.service_sync_read(uuid,uuid,bigint,integer) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.hisaab_service_sync_read(uuid,uuid,bigint,integer),
  hisaab.service_sync_read(uuid,uuid,bigint,integer) TO service_role;

-- Only the server may finalize a previously authenticated, durably journaled
-- request. It remains idempotent after lost responses and revoked sessions.
CREATE FUNCTION hisaab.finalize_account_deletion(p_owner uuid,p_revoked_at timestamptz) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE due timestamptz;
BEGIN
  IF p_owner IS NULL OR p_revoked_at IS NULL OR NOT isfinite(p_revoked_at)
    OR p_revoked_at>now()+interval '1 minute' THEN
    RAISE EXCEPTION 'Invalid revocation' USING ERRCODE='22023';
  END IF;
  PERFORM 1 FROM auth.sessions WHERE user_id=p_owner FOR UPDATE;
  PERFORM 1 FROM hisaab.sync_spaces WHERE owner_id=p_owner FOR UPDATE;
  INSERT INTO hisaab.deletion_register(owner_id,revoked_at,purge_due_at)
    VALUES(p_owner,p_revoked_at,p_revoked_at+interval '720 hours')
    ON CONFLICT(owner_id) DO UPDATE SET
      revoked_at=least(deletion_register.revoked_at,excluded.revoked_at),
      purge_due_at=least(deletion_register.purge_due_at,excluded.purge_due_at);
  DELETE FROM hisaab.sync_spaces WHERE owner_id=p_owner;
  DELETE FROM hisaab.vaults WHERE owner_id=p_owner;
  DELETE FROM hisaab.profiles WHERE owner_id=p_owner;
  DELETE FROM auth.sessions WHERE user_id=p_owner;
  SELECT purge_due_at INTO due FROM hisaab.deletion_register WHERE owner_id=p_owner;
  RETURN jsonb_build_object('status','deleting','purgeDue',due);
END $$;
CREATE FUNCTION public.hisaab_finalize_account_deletion(p_owner uuid,p_revoked_at timestamptz) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
  SELECT hisaab.finalize_account_deletion(p_owner,p_revoked_at) $$;
REVOKE ALL ON FUNCTION public.hisaab_finalize_account_deletion(uuid,timestamptz),
  hisaab.finalize_account_deletion(uuid,timestamptz) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.hisaab_finalize_account_deletion(uuid,timestamptz),
  hisaab.finalize_account_deletion(uuid,timestamptz) TO service_role;
