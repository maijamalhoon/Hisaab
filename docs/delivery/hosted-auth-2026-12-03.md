# Hosted authentication checkpoint — 2026-12-03

Project: `dbabgqndqrfsjusljmmo` (Hisaab), organization
`pmqbzirpgvwabgnycsto`. Observed through the signed-in Supabase dashboard.
The organization displays the Free plan. No billing or card setup was changed.

## Dashboard work

- Email authentication and magic link / email OTP are enabled. OTP length is
  eight digits, matching `EmailCodeDraft`. Changed expiration from 3,600 to
  600 seconds. Reopened the provider dialog after saving: expiration read back
  as 600 seconds, length as eight digits, and Save was disabled.
- Changed Site URL from `http://localhost:3000` to
  `app.hisaab.mobile://auth/callback`. Save completed with the new value visible
  and the Save button disabled. The redirect allow list already contains exactly
  that one callback, without wildcards.
- Email confirmation and secure email change are enabled. Anonymous sign-in and
  manual identity linking are disabled. Google is disabled.
- Observed token verification and sign-up/sign-in limits of 30 requests per five
  minutes per IP; token refresh limit is 150 per five minutes per IP. These were
  not changed. Minimum email interval displays 60 seconds but is disabled until
  custom SMTP is configured.
- Custom SMTP is absent. The dashboard states that emails use default templates
  and custom SMTP is required to edit subject/body. Numeric OTP template and
  delivery are therefore **not ready**.

## Next owner step

Brevo opens at its login page. The owner must sign in or create the intended
free account, completing any credentials, verification and service terms
themselves. Do not request raw SMTP passwords, OAuth secrets or codes in chat.
Keep card/payment setup disabled. After owner setup, configure the intended
temporary sender and SMTP in the dashboard, then numeric templates for both
new-user confirmation and returning-user OTP.

Google needs an owner-controlled Cloud project and OAuth consent/client setup.
Only identity scopes are intended. Financial vault ownership continues to use
the verified Auth UUID; a matching email is not migration authorization.

## Outstanding verification

Real delivery to owner-controlled Gmail/Outlook/Yahoo, expiry/resend/replay, OAuth cancellation,
callback and account-linking tests are pending. Keep `HISAAB_EMAIL_OTP_READY`,
`HISAAB_GOOGLE_READY` and `HISAAB_SYNC_READY` false until their separate gates
pass. No app source, hosted migrations or Edge Functions were deployed in this
checkpoint. Existing device recovery, migration, off-site recovery and native
acceptance remain open.

Documentation checked: [Supabase changelog](https://supabase.com/changelog.md),
[passwordless email](https://supabase.com/docs/guides/auth/auth-email-passwordless),
[custom SMTP](https://supabase.com/docs/guides/auth/auth-smtp), and
[Google sign-in](https://supabase.com/docs/guides/auth/social-sign-in/auth-google).
The default SMTP is restricted to project-team addresses and is not a pilot
delivery solution.
