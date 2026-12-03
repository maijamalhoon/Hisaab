# ADR 0008: Independent recovery freshness and full verification

Status: Accepted implementation; activation and hosted acceptance pending.

The 15-minute capture function cannot monitor its own absence. The independent
Cloudflare control Worker provides a small primary-D1 health check, intended for
a separate five-minute Cron Trigger. It performs no financial archive work.
Workers Free has a 10 ms CPU limit for scheduled invocations; actual CPU/quota
and trigger delivery must be measured before activation is accepted.

After authenticated B2 readback, retention sweep and conditional head
publication, the Node capture publishes an AES-GCM health envelope bound to the
current D1 head ETag, recovery ID and independent registry UUID. HKDF derives a
purpose-specific health key from the existing archive key. Only that derived key
reaches the control Worker; it cannot decrypt financial archives. Existing owner
escrow material remains sufficient, and must still pass independent readback.

Publication compares the head atomically. A late/concurrent publisher cannot
make another head green. The independent reader uses primary D1 without a
Sessions API, caches or Supabase dependency. Missing settings/records, corruption,
quota failure and a different head never produce a ready status. A fresh health
envelope is not proof that the monitor ran: readiness also requires a matching
tick within ten minutes, the explicit enable flag, and acknowledged alert delivery
for the configured destination/token. Rotating either requires a new delivery.

Checkpoint and retention age warn at 45 minutes and become overdue at 60. Times
come from the captured data and the real current clock; incident configuration
cannot make live health green. A missing/older-than-seven-day full verification
also blocks readiness. Node hydrates/authenticates every active owner/receipt at
bootstrap and before seven days (one-hour scheduling margin). HEAD-only reuse
does not advance that date. Restore/download retains its separate complete
verification before restoration.

Alerts contain only a fixed event, status and observation time. A protected HTTPS
webhook receives authenticated POSTs with redirects disabled and an eight-second
bound. A primary-D1 lease deduplicates concurrent ticks; failed acknowledgements
remain unready and retry next tick. Warnings repeat at most every 30 minutes,
status changes notify immediately and recovery sends a separate event. No owner,
ledger, ciphertext, provider diagnostic or key enters the notification or logs.
Receiver acknowledgement alone does not establish that the owner saw the alert.

The additive health schema never changes revocation/registry tables. Archive and
operator may publish health; monitor remains read-only; Edge has no health API
access. All endpoints require existing scoped authentication and identity
headers. The checked-in Cron list is empty and monitoring defaults disabled.
Staging a derived key does not activate monitoring or capture.

Required hosted evidence: owner recovery-note readback; real archive publication;
full verification and corruption drill; trigger delivery/CPU/read/write quotas;
stopped capture warning/overdue plus stopped monitor detection; owner-observed
alert/recovery; fresh independent revocation/restore and all-copy retention.
No billing upgrade or release is implied by the source implementation.

Sources checked 2026-12-03: [Cron Triggers](https://developers.cloudflare.com/workers/configuration/cron-triggers/),
[Workers limits](https://developers.cloudflare.com/workers/platform/limits/).
