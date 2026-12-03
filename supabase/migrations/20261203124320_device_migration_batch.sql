-- Device-only migration replays original commands in the shared engine. Only
-- the verified Edge service may submit that resulting projection and receipts.
-- The batch receipt lives with ordinary receipts, so recovery preserves dedup.
CREATE FUNCTION hisaab.migrate_device(p_owner uuid,p_session uuid,p_batch text,
  p_hash text,p_epoch integer,p_state jsonb DEFAULT NULL,p_receipts jsonb DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE space hisaab.sync_spaces%ROWTYPE; prior hisaab.sync_receipts%ROWTYPE;
  total integer; answer jsonb;
BEGIN
  PERFORM 1 FROM auth.sessions WHERE id=p_session AND user_id=p_owner
    AND (not_after IS NULL OR not_after>now()) FOR SHARE;
  IF NOT FOUND OR EXISTS(SELECT 1 FROM hisaab.deletion_register WHERE owner_id=p_owner)
    THEN RAISE EXCEPTION 'Live account session required' USING ERRCODE='42501'; END IF;
  IF p_batch IS NULL OR p_batch !~ '^device-migration-[a-f0-9]{64}$' OR
    p_hash IS NULL OR p_hash !~ '^[a-f0-9]{64}$' THEN
    RAISE EXCEPTION 'Invalid migration identity' USING ERRCODE='22023'; END IF;
  INSERT INTO hisaab.sync_spaces(owner_id) VALUES(p_owner) ON CONFLICT DO NOTHING;
  SELECT * INTO STRICT space FROM hisaab.sync_spaces WHERE owner_id=p_owner FOR UPDATE;
  IF p_epoch IS DISTINCT FROM space.restore_epoch THEN
    RETURN jsonb_build_object('status','restore_review','epoch',space.restore_epoch); END IF;
  SELECT * INTO prior FROM hisaab.sync_receipts WHERE owner_id=p_owner AND op_id=p_batch;
  IF FOUND THEN
    IF prior.payload_hash<>p_hash THEN RAISE EXCEPTION 'Migration identity reused' USING ERRCODE='22023'; END IF;
    RETURN prior.result || jsonb_build_object('epoch',space.restore_epoch);
  END IF;
  IF space.cursor<>0 OR space.state IS NOT NULL OR
    EXISTS(SELECT 1 FROM hisaab.sync_receipts WHERE owner_id=p_owner) THEN
    RETURN jsonb_build_object('status','target_not_empty'); END IF;
  IF p_state IS NULL AND p_receipts IS NULL THEN
    RETURN jsonb_build_object('status','ready','epoch',space.restore_epoch); END IF;
  IF p_state IS NULL OR p_state->>'version' IS DISTINCT FROM '1' OR
    jsonb_typeof(p_receipts) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'Invalid migration projection' USING ERRCODE='22023'; END IF;
  total:=jsonb_array_length(p_receipts);
  IF total<1 OR total>2048 OR EXISTS(
    SELECT 1 FROM jsonb_array_elements(p_receipts) r WHERE
      r->>'op' IS NULL OR r->>'op' !~ '^[a-zA-Z0-9_-]{1,100}$' OR r->>'op'=p_batch OR
      r->>'hash' IS NULL OR r->>'hash' !~ '^[a-f0-9]{64}$'
  ) OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_receipts) r GROUP BY r->>'op' HAVING count(*)>1) THEN
    RAISE EXCEPTION 'Invalid migration receipts' USING ERRCODE='22023'; END IF;
  UPDATE hisaab.sync_spaces SET state=p_state,cursor=total,updated_at=now() WHERE owner_id=p_owner;
  INSERT INTO hisaab.sync_receipts(owner_id,op_id,payload_hash,result)
    SELECT p_owner,r->>'op',r->>'hash','{"status":"accepted"}'::jsonb FROM jsonb_array_elements(p_receipts) r;
  answer:=jsonb_build_object('status','accepted','batch',p_batch,'operationCount',total,
    'cursor',total::text,'epoch',space.restore_epoch);
  INSERT INTO hisaab.sync_receipts(owner_id,op_id,payload_hash,result) VALUES(p_owner,p_batch,p_hash,answer);
  RETURN answer;
END $$;
CREATE FUNCTION public.hisaab_migrate_device(p_owner uuid,p_session uuid,p_batch text,
  p_hash text,p_epoch integer,p_state jsonb DEFAULT NULL,p_receipts jsonb DEFAULT NULL)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
  SELECT hisaab.migrate_device(p_owner,p_session,p_batch,p_hash,p_epoch,p_state,p_receipts) $$;
REVOKE ALL ON FUNCTION hisaab.migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb),
  public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION hisaab.migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb),
  public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb) TO service_role;
