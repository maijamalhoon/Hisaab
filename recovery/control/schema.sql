-- Explicit operator provisioning only. No request creates tables or registry.
CREATE TABLE control_registry (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  schema_version INTEGER NOT NULL CHECK (schema_version = 1),
  recovery_id TEXT NOT NULL,
  registry_id TEXT NOT NULL CHECK (length(registry_id) = 36)
) STRICT;

CREATE TABLE control_records (
  key TEXT PRIMARY KEY CHECK (length(key) BETWEEN 1 AND 200),
  kind TEXT NOT NULL CHECK (kind IN ('head', 'generation', 'journal', 'revocation', 'reference')),
  etag TEXT NOT NULL CHECK (length(etag) = 36),
  value TEXT NOT NULL CHECK (length(value) BETWEEN 4 AND 21848)
) STRICT, WITHOUT ROWID;

CREATE TRIGGER immutable_revocations BEFORE UPDATE ON control_records
WHEN OLD.kind IN ('journal', 'revocation') OR NEW.kind <> OLD.kind OR NEW.key <> OLD.key
BEGIN SELECT RAISE(ABORT, 'Immutable control record'); END;

CREATE TRIGGER retained_control BEFORE DELETE ON control_records
WHEN OLD.kind <> 'reference'
BEGIN SELECT RAISE(ABORT, 'Retained control record'); END;

CREATE TRIGGER stable_registry_update BEFORE UPDATE ON control_registry
BEGIN SELECT RAISE(ABORT, 'Stable registry'); END;

CREATE TRIGGER stable_registry_delete BEFORE DELETE ON control_registry
BEGIN SELECT RAISE(ABORT, 'Stable registry'); END;
