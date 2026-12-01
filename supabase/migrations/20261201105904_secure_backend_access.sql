-- Hosted authorization boundary. Financial command RPCs stay inaccessible to
-- clients until complete protocol/projection tests permit an explicit grant.
CREATE OR REPLACE FUNCTION hisaab.actor() RETURNS uuid
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
    v_user uuid := auth.uid();
    v_session uuid;
BEGIN
    IF v_user IS NULL THEN RETURN NULL; END IF;
    v_session := nullif(current_setting('request.jwt.claims', true), '')::jsonb->>'session_id';
    IF v_session IS NULL OR NOT EXISTS (
        SELECT 1 FROM auth.sessions WHERE id = v_session AND user_id = v_user
        AND (not_after IS NULL OR not_after > now())
    ) THEN RETURN NULL; END IF;
    IF EXISTS (SELECT 1 FROM hisaab.deletion_register WHERE owner_id = v_user) THEN RETURN NULL; END IF;
    RETURN v_user;
END;
$$;

CREATE TABLE hisaab.profiles (
    owner_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    display_name text NOT NULL DEFAULT '' CHECK (char_length(display_name) <= 60),
    avatar_seed integer NOT NULL DEFAULT floor(random() * 1000000)::integer,
    avatar_color_hex text NOT NULL DEFAULT '#A798FF' CHECK (avatar_color_hex ~ '^#[0-9A-Fa-f]{6}$'),
    avatar_object_path text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE hisaab.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE hisaab.profiles FORCE ROW LEVEL SECURITY;
CREATE POLICY own_profile_read ON hisaab.profiles FOR SELECT TO authenticated
USING (owner_id = (SELECT hisaab.actor()) AND NOT EXISTS (
    SELECT 1 FROM hisaab.deletion_register d WHERE d.owner_id = profiles.owner_id
));
CREATE POLICY own_profile_update ON hisaab.profiles FOR UPDATE TO authenticated
USING (owner_id = (SELECT hisaab.actor()))
WITH CHECK (owner_id = (SELECT hisaab.actor()));

-- Internal registries are not exposed even when the schema is added to the API.
ALTER TABLE hisaab.deletion_register ENABLE ROW LEVEL SECURITY;
ALTER TABLE hisaab.deletion_register FORCE ROW LEVEL SECURITY;
CREATE POLICY own_revocation_read ON hisaab.deletion_register FOR SELECT TO authenticated
USING (owner_id = (SELECT hisaab.actor()));
ALTER TABLE hisaab.local_identities ENABLE ROW LEVEL SECURITY;
ALTER TABLE hisaab.local_identities FORCE ROW LEVEL SECURITY;

REVOKE ALL ON SCHEMA hisaab FROM PUBLIC, anon, authenticated;
REVOKE ALL ON ALL TABLES IN SCHEMA hisaab FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA hisaab FROM PUBLIC, anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA hisaab REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA hisaab REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated;

GRANT USAGE ON SCHEMA hisaab TO authenticated;
GRANT EXECUTE ON FUNCTION hisaab.actor() TO authenticated;
GRANT SELECT ON hisaab.profiles, hisaab.deletion_register TO authenticated;
GRANT UPDATE (display_name, avatar_seed, avatar_color_hex, avatar_object_path, updated_at)
ON hisaab.profiles TO authenticated;
