-- First initialization only, after independently verifying an empty destination.
-- A mismatch, existing registry or nonempty records MUST stop provisioning.
-- Never replace this identity to work around a failed check or database rollback.
INSERT INTO control_registry (id, schema_version, recovery_id, registry_id)
VALUES (1, 1, 'dbabgqndqrfsjusljmmo', '656a2090-8e8a-440e-83a9-cf3127cc5a66');
