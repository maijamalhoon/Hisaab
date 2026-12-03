# Public PostgreSQL trust anchor

The owner-signed-in Hisaab project's Database → Settings → SSL configuration
links this public Supabase Root 2021 CA certificate:
https://supabase-downloads.s3-ap-southeast-1.amazonaws.com/prod/ssl/prod-ca-2021.crt

Retrieved 2026-12-03 over HTTPS without redirects. It is a public certificate,
not a private key or credential. Its SHA-256 certificate fingerprint is
80:70:25:AD:50:D4:ED:21:9D:2C:9C:7D:29:9C:00:4F:82:4E:B0:0C:F7:F6:5A:FE:F6:07:D0:7B:72:E6:CA:FA.
The issuer/subject is Supabase Root 2021 CA, Supabase Inc; validity is
2021-04-28 through 2031-04-26. The loader verifies fingerprint, CA flag,
self-signature and current validity before creating client-only TLS options.
Normal certificate-chain and hostname checks remain enabled; OS/browser trust
stores are not changed. Certificate rotation requires independently re-verifying
the official source and updating this pin, not accepting a presented peer root.

The scheduled-job build copies the certificate beside its bundled module;
its runtime test loads the actual packaged asset. Connection URL query parameters
cannot replace the CA, weaken TLS or redirect authentication to another host.

[Supabase connection guidance](https://supabase.com/docs/guides/database/connecting-to-postgres#ssl)
and [verify-full guidance](https://supabase.com/docs/guides/database/psql).
