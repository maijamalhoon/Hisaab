-- Additive operator migration; existing registry/control records are unchanged.
CREATE TABLE recovery_health (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  head_etag TEXT NOT NULL CHECK (length(head_etag) = 36),
  value TEXT NOT NULL CHECK (length(value) BETWEEN 40 AND 4096)
) STRICT;

CREATE TABLE recovery_monitor (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  checked_at INTEGER NOT NULL,
  head_etag TEXT,
  status TEXT NOT NULL,
  alert_at INTEGER,
  alert_status TEXT,
  alert_ok INTEGER NOT NULL DEFAULT 0 CHECK (alert_ok IN (0,1)),
  alert_config TEXT,
  alert_lease_until INTEGER NOT NULL DEFAULT 0
) STRICT;
