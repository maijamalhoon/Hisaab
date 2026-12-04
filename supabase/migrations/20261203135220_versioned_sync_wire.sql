-- Derived transport data never replaces the complete canonical financial state.
-- Backups/legacy clients keep inline photos; v2 pulls use private content IDs.
CREATE FUNCTION hisaab.photo_version(p_photo text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT SET search_path=pg_catalog AS $$
 SELECT 'hisaab-photo-v1:' || encode(sha256(convert_to(p_photo,'UTF8')),'hex') $$;

CREATE FUNCTION hisaab.wire_projection(p_state jsonb,p_mask boolean DEFAULT false) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog AS $$
DECLARE result jsonb:=p_state; profile jsonb; people jsonb;
BEGIN
 IF p_state IS NULL OR p_state='null'::jsonb THEN RETURN NULL; END IF;
 profile:=coalesce(p_state->'profile','{}'::jsonb);
 IF coalesce(profile->>'photo','')<>'' THEN
  profile:=jsonb_set(profile,'{photo}',CASE WHEN p_mask THEN 'null'::jsonb ELSE to_jsonb(hisaab.photo_version(profile->>'photo')) END);
 END IF;
 SELECT coalesce(jsonb_agg(CASE WHEN coalesce(p->>'photo','')='' THEN p ELSE
  jsonb_set(p,'{photo}',CASE WHEN p_mask THEN 'null'::jsonb ELSE to_jsonb(hisaab.photo_version(p->>'photo')) END) END ORDER BY ord),'[]'::jsonb)
 INTO people FROM jsonb_array_elements(coalesce(p_state->'people','[]'::jsonb)) WITH ORDINALITY a(p,ord);
 RETURN result || jsonb_build_object('profile',profile,'people',people);
END $$;

ALTER TABLE hisaab.sync_spaces ADD COLUMN wire_state jsonb, ADD COLUMN wire_tag text;
UPDATE hisaab.sync_spaces SET wire_state=hisaab.wire_projection(state),
 wire_tag=CASE WHEN state IS NULL THEN NULL ELSE encode(sha256(convert_to(hisaab.wire_projection(state)::text,'UTF8')),'hex') END;

CREATE FUNCTION hisaab.stamp_wire_projection() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 NEW.wire_state:=hisaab.wire_projection(NEW.state);
 NEW.wire_tag:=CASE WHEN NEW.wire_state IS NULL THEN NULL ELSE encode(sha256(convert_to(NEW.wire_state::text,'UTF8')),'hex') END;
 RETURN NEW;
END $$;
CREATE TRIGGER stamp_wire_projection BEFORE INSERT OR UPDATE OF state ON hisaab.sync_spaces
 FOR EACH ROW EXECUTE FUNCTION hisaab.stamp_wire_projection();

CREATE TABLE hisaab.sync_wire_deltas (
 owner_id uuid NOT NULL REFERENCES hisaab.sync_spaces(owner_id) ON DELETE CASCADE,
 epoch integer NOT NULL CHECK(epoch>0),after_cursor bigint NOT NULL CHECK(after_cursor>=0),
 to_cursor bigint NOT NULL CHECK(to_cursor>after_cursor),patch jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(owner_id,epoch,after_cursor)
);
ALTER TABLE hisaab.sync_wire_deltas ENABLE ROW LEVEL SECURITY;
ALTER TABLE hisaab.sync_wire_deltas FORCE ROW LEVEL SECURITY;
REVOKE ALL ON hisaab.sync_wire_deltas FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION hisaab.wire_patch(p_before jsonb,p_after jsonb) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog AS $$
DECLARE kinds text[]:=ARRAY['accounts','people','categories','obligations','budgets','entries'];
 k text; changed jsonb; dropped jsonb; actual jsonb; predicted jsonb; before_map jsonb; after_map jsonb;
 sets jsonb:='{}'; drops jsonb:='{}'; orders jsonb:='{}';
BEGIN
 FOREACH k IN ARRAY kinds LOOP
  SELECT coalesce(jsonb_object_agg(o->>'id',o),'{}') INTO before_map FROM jsonb_array_elements(coalesce(p_before->k,'[]')) o;
  SELECT coalesce(jsonb_object_agg(n->>'id',n),'{}') INTO after_map FROM jsonb_array_elements(coalesce(p_after->k,'[]')) n;
  SELECT coalesce(jsonb_agg(n ORDER BY ord),'[]'::jsonb) INTO changed
   FROM jsonb_array_elements(coalesce(p_after->k,'[]')) WITH ORDINALITY a(n,ord)
   WHERE (before_map->(n->>'id')) IS DISTINCT FROM n;
  SELECT coalesce(jsonb_agg(o->>'id' ORDER BY ord),'[]'::jsonb) INTO dropped
   FROM jsonb_array_elements(coalesce(p_before->k,'[]')) WITH ORDINALITY a(o,ord)
   WHERE NOT(after_map?(o->>'id'));
  IF changed<>'[]'::jsonb THEN sets:=sets||jsonb_build_object(k,changed); END IF;
  IF dropped<>'[]'::jsonb THEN drops:=drops||jsonb_build_object(k,dropped); END IF;
  SELECT coalesce(jsonb_agg(n->>'id' ORDER BY ord),'[]'::jsonb) INTO actual
   FROM jsonb_array_elements(coalesce(p_after->k,'[]')) WITH ORDINALITY a(n,ord);
  SELECT coalesce(jsonb_agg(o->>'id' ORDER BY ord),'[]'::jsonb) INTO predicted
   FROM jsonb_array_elements(coalesce(p_before->k,'[]')) WITH ORDINALITY a(o,ord)
   WHERE after_map?(o->>'id');
  SELECT predicted||coalesce(jsonb_agg(n->>'id' ORDER BY ord),'[]'::jsonb) INTO predicted
   FROM jsonb_array_elements(coalesce(p_after->k,'[]')) WITH ORDINALITY a(n,ord)
   WHERE NOT(before_map?(n->>'id'));
  IF predicted<>actual THEN orders:=orders||jsonb_build_object(k,actual); END IF;
 END LOOP;
 RETURN jsonb_build_object('meta',p_after-kinds,'sets',sets,'drops',drops,'orders',orders);
END $$;

CREATE FUNCTION hisaab.record_wire_delta() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE delta jsonb;
BEGIN
 IF NEW.restore_epoch<>OLD.restore_epoch OR NEW.cursor<=OLD.cursor OR OLD.wire_state IS NULL THEN
  DELETE FROM hisaab.sync_wire_deltas WHERE owner_id=NEW.owner_id;
  RETURN NEW;
 END IF;
 delta:=hisaab.wire_patch(OLD.wire_state,NEW.wire_state)||jsonb_build_object(
  'from',OLD.cursor::text,'to',NEW.cursor::text,'fromTag',OLD.wire_tag,'tag',NEW.wire_tag);
 IF octet_length(delta::text)<=1048576 THEN
  INSERT INTO hisaab.sync_wire_deltas(owner_id,epoch,after_cursor,to_cursor,patch)
   VALUES(NEW.owner_id,NEW.restore_epoch,OLD.cursor,NEW.cursor,delta);
 ELSE
  -- A large change falls back to a full reconciliation; it never blocks money.
  DELETE FROM hisaab.sync_wire_deltas WHERE owner_id=NEW.owner_id;
 END IF;
 DELETE FROM hisaab.sync_wire_deltas WHERE owner_id=NEW.owner_id AND
  (epoch<>NEW.restore_epoch OR created_at<now()-interval '24 hours');
 DELETE FROM hisaab.sync_wire_deltas d USING (
  SELECT owner_id,epoch,after_cursor,row_number() OVER(ORDER BY after_cursor DESC) AS n,
   sum(pg_column_size(patch)) OVER(ORDER BY after_cursor DESC) AS bytes
  FROM hisaab.sync_wire_deltas WHERE owner_id=NEW.owner_id
 ) bounded WHERE d.owner_id=bounded.owner_id AND d.epoch=bounded.epoch AND d.after_cursor=bounded.after_cursor
  AND (bounded.n>128 OR bounded.bytes>2097152);
 RETURN NEW;
END $$;
CREATE TRIGGER record_wire_delta AFTER UPDATE OF state,cursor,restore_epoch ON hisaab.sync_spaces
 FOR EACH ROW WHEN(OLD.cursor IS DISTINCT FROM NEW.cursor OR OLD.restore_epoch IS DISTINCT FROM NEW.restore_epoch)
 EXECUTE FUNCTION hisaab.record_wire_delta();

CREATE FUNCTION hisaab.require_wire_session(p_owner uuid,p_session uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 PERFORM 1 FROM auth.sessions WHERE id=p_session AND user_id=p_owner
  AND(not_after IS NULL OR not_after>now()) FOR SHARE;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM hisaab.deletion_register WHERE owner_id=p_owner) THEN
  RAISE EXCEPTION 'Live account session required' USING ERRCODE='42501'; END IF;
END $$;

CREATE FUNCTION hisaab.service_wire_read(p_owner uuid,p_session uuid,p_after bigint DEFAULT NULL,
 p_epoch integer DEFAULT NULL,p_tag text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE space hisaab.sync_spaces%ROWTYPE; d record; patches jsonb:='[]'; current_cursor bigint:=p_after; current_tag text:=p_tag;
BEGIN
 PERFORM hisaab.require_wire_session(p_owner,p_session);
 INSERT INTO hisaab.sync_spaces(owner_id) VALUES(p_owner) ON CONFLICT DO NOTHING;
 SELECT * INTO STRICT space FROM hisaab.sync_spaces WHERE owner_id=p_owner FOR SHARE;
 IF p_epoch=space.restore_epoch AND (p_after>space.cursor OR (p_after=space.cursor AND p_tag IS NOT NULL AND p_tag IS DISTINCT FROM space.wire_tag)) THEN
  RETURN jsonb_build_object('status','history_review','cursor',space.cursor::text,'epoch',space.restore_epoch); END IF;
 IF p_epoch=space.restore_epoch AND p_after=space.cursor AND p_tag=space.wire_tag THEN
  RETURN jsonb_build_object('status','active','wireVersion',2,'unchanged',true,'cursor',space.cursor::text,'epoch',space.restore_epoch,'tag',space.wire_tag); END IF;
 IF p_epoch=space.restore_epoch AND p_after>=0 AND p_after<space.cursor AND p_tag ~ '^[a-f0-9]{64}$' THEN
  FOR d IN SELECT * FROM hisaab.sync_wire_deltas WHERE owner_id=p_owner AND epoch=p_epoch
   AND after_cursor>=p_after AND to_cursor<=space.cursor AND created_at>=now()-interval '24 hours' ORDER BY after_cursor LOOP
   EXIT WHEN d.after_cursor<>current_cursor OR d.patch->>'fromTag'<>current_tag;
   patches:=patches||jsonb_build_array(d.patch);current_cursor:=d.to_cursor;current_tag:=d.patch->>'tag';
   EXIT WHEN octet_length(patches::text)>1048576;
  END LOOP;
  IF current_cursor=space.cursor AND current_tag=space.wire_tag AND octet_length(patches::text)<=1048576
   AND octet_length(patches::text)<octet_length(space.wire_state::text) THEN
   RETURN jsonb_build_object('status','active','wireVersion',2,'mode','delta','patches',patches,
    'base',p_after::text,'baseTag',p_tag,'cursor',space.cursor::text,'epoch',space.restore_epoch,'tag',space.wire_tag); END IF;
 END IF;
 RETURN jsonb_build_object('status','active','wireVersion',2,'mode','full','state',space.wire_state,
  'cursor',space.cursor::text,'epoch',space.restore_epoch,'tag',space.wire_tag);
END $$;
CREATE FUNCTION public.hisaab_service_wire_read(p_owner uuid,p_session uuid,p_after bigint DEFAULT NULL,
 p_epoch integer DEFAULT NULL,p_tag text DEFAULT NULL) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
 SELECT hisaab.service_wire_read(p_owner,p_session,p_after,p_epoch,p_tag) $$;

CREATE FUNCTION hisaab.service_compute_read(p_owner uuid,p_session uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE result jsonb;
BEGIN
 result:=hisaab.service_sync_read(p_owner,p_session);
 RETURN jsonb_set(result,'{state}',coalesce(hisaab.wire_projection(result->'state',true),'null'::jsonb));
END $$;
CREATE FUNCTION public.hisaab_service_compute_read(p_owner uuid,p_session uuid) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$ SELECT hisaab.service_compute_read(p_owner,p_session) $$;

CREATE FUNCTION hisaab.commit_wire_command(p_owner uuid,p_session uuid,p_op text,p_hash text,p_expected bigint,
 p_state jsonb,p_result jsonb,p_kind text,p_payload jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE original jsonb; profile jsonb; people jsonb; old_people jsonb;
BEGIN
 PERFORM hisaab.require_wire_session(p_owner,p_session);
 SELECT state INTO STRICT original FROM hisaab.sync_spaces WHERE owner_id=p_owner FOR UPDATE;
 IF p_state IS NOT NULL THEN
  IF p_kind IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object' THEN
   RAISE EXCEPTION 'Invalid command metadata' USING ERRCODE='22023'; END IF;
  profile:=coalesce(p_state->'profile','{}');
  IF p_kind<>'upsert_profile' AND coalesce(original->'profile','{}')?'photo' THEN
   profile:=jsonb_set(profile,'{photo}',original->'profile'->'photo'); END IF;
  SELECT coalesce(jsonb_object_agg(o->>'id',o),'{}') INTO old_people FROM jsonb_array_elements(coalesce(original->'people','[]')) o;
  SELECT coalesce(jsonb_agg(CASE WHEN (p_kind='upsert_person' AND p_payload?'photo' AND p_payload->>'id'=n->>'id')
   OR NOT(old_people?(n->>'id')) OR NOT((old_people->(n->>'id'))?'photo') THEN n
   ELSE jsonb_set(n,'{photo}',old_people->(n->>'id')->'photo') END ORDER BY ord),'[]')
  INTO people FROM jsonb_array_elements(coalesce(p_state->'people','[]')) WITH ORDINALITY a(n,ord);
  p_state:=p_state||jsonb_build_object('profile',profile,'people',people);
 END IF;
 RETURN hisaab.commit_sync_command(p_owner,p_session,p_op,p_hash,p_expected,p_state,p_result);
END $$;
CREATE FUNCTION public.hisaab_wire_commit(p_owner uuid,p_session uuid,p_op text,p_hash text,p_expected bigint,
 p_state jsonb,p_result jsonb,p_kind text,p_payload jsonb) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
 SELECT hisaab.commit_wire_command(p_owner,p_session,p_op,p_hash,p_expected,p_state,p_result,p_kind,p_payload) $$;

CREATE FUNCTION hisaab.service_photo_read(p_owner uuid,p_session uuid,p_versions jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE space hisaab.sync_spaces%ROWTYPE; version text; photo text; assets jsonb:='{}';
BEGIN
 PERFORM hisaab.require_wire_session(p_owner,p_session);
 IF jsonb_typeof(p_versions) IS DISTINCT FROM 'array' OR jsonb_array_length(p_versions)>8 OR jsonb_array_length(p_versions)<1 THEN
  RAISE EXCEPTION 'Invalid asset batch' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT space FROM hisaab.sync_spaces WHERE owner_id=p_owner FOR SHARE;
 FOR version IN SELECT jsonb_array_elements_text(p_versions) LOOP
  IF version !~ '^hisaab-photo-v1:[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Invalid asset version' USING ERRCODE='22023'; END IF;
  SELECT value INTO photo FROM (
   SELECT space.state->'profile'->>'photo' AS value UNION ALL
   SELECT p->>'photo' FROM jsonb_array_elements(coalesce(space.state->'people','[]')) p
  ) available WHERE hisaab.photo_version(value)=version LIMIT 1;
  IF photo IS NULL THEN RETURN jsonb_build_object('status','asset_missing'); END IF;
  assets:=assets||jsonb_build_object(version,photo);
 END LOOP;
 RETURN jsonb_build_object('status','assets','assets',assets);
END $$;
CREATE FUNCTION public.hisaab_service_photo_read(p_owner uuid,p_session uuid,p_versions jsonb) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$ SELECT hisaab.service_photo_read(p_owner,p_session,p_versions) $$;

REVOKE ALL ON FUNCTION hisaab.photo_version(text),hisaab.wire_projection(jsonb,boolean),hisaab.stamp_wire_projection(),
 hisaab.wire_patch(jsonb,jsonb),hisaab.record_wire_delta(),hisaab.require_wire_session(uuid,uuid),
 hisaab.service_wire_read(uuid,uuid,bigint,integer,text),public.hisaab_service_wire_read(uuid,uuid,bigint,integer,text),
 hisaab.service_compute_read(uuid,uuid),public.hisaab_service_compute_read(uuid,uuid),
 hisaab.commit_wire_command(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb),public.hisaab_wire_commit(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb),
 hisaab.service_photo_read(uuid,uuid,jsonb),public.hisaab_service_photo_read(uuid,uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION hisaab.service_wire_read(uuid,uuid,bigint,integer,text),public.hisaab_service_wire_read(uuid,uuid,bigint,integer,text),
 hisaab.service_compute_read(uuid,uuid),public.hisaab_service_compute_read(uuid,uuid),
 hisaab.commit_wire_command(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb),public.hisaab_wire_commit(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb),
 hisaab.service_photo_read(uuid,uuid,jsonb),public.hisaab_service_photo_read(uuid,uuid,jsonb) TO service_role;
