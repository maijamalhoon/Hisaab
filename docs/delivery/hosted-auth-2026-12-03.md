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
  not changed. Before SMTP setup, minimum email interval displayed 60 seconds
  and was disabled until custom SMTP was configured; post-SMTP readback remains
  to be recorded.
- Owner completed Brevo setup and entered the SMTP credential directly into
  Supabase. Dashboard showed **Successfully updated settings**, custom SMTP on,
  sender name Hisaab, host `smtp-relay.brevo.com`, port 587, and a hidden stored
  password. No credential was requested in chat or committed.
- Replaced both Confirm sign up and Magic link or OTP emails with a numeric
  `{{ .Token }}` template, subject **Your Hisaab sign-in code**, eight-digit
  instructions and ten-minute expiry copy. Preview contains the intended code
  and no sign-in link. Returning template was reloaded after save and its source,
  subject and preview persisted. Reusable [template sources](../../supabase/auth-emails/README.md)
  are versioned separately from credentials.

## First real delivery — 2026-12-03, 11:10 Asia/Karachi

One request to the project's `/auth/v1/otp` endpoint using its existing active
publishable key, the verified owner's Gmail and `create_user: true` returned
HTTP 200 with `{}`. Brevo's transactional verification page recorded both
**Sent** and **Delivered** for **Your Hisaab sign-in code**, at 11:10. The From
address was rewritten onto `brevosend.com`, as expected for the approved
temporary free-email sender. The owner separately confirmed **Inbox mein mili**.
Completed Brevo's **It works!** onboarding step after observing those logs.

This proves that one email reached that Gmail inbox. It does not prove successful
code verification, stable delivery, other mailbox providers, native autofill,
expiry, replay protection or pilot capacity. No OTP, response session or SMTP
secret was read or logged. Do not treat a send response alone as delivery proof.

## Next provider work

Created a separate Google Cloud project **Hisaab**, ID `hisaab-516606`, under
the signed-in owner's account, with no organization. Did not attach billing,
activate the trial or modify the existing unrelated projects. The completed
Create Project notification and the Hisaab project header confirmed creation.
The owner completed the User Data Policy step; the dashboard confirmed **OAuth
configuration created!**. Saved only `openid`, `userinfo.email` and
`userinfo.profile` scopes; **Data access changes saved!** confirmed the update.
Audience remains External / Testing, with exactly one test user (the owner),
verified in the saved list. No sensitive or restricted scopes were selected.

Prepared an unsaved **Web application** client named **Hisaab Supabase**, with
no JavaScript origins and exactly one authorized redirect:
`https://dbabgqndqrfsjusljmmo.supabase.co/auth/v1/callback`. This matches the
callback displayed by the project's Google provider dialog. Stopped before
the client **Create** action for owner credential creation/entry. Supabase's
Google switch is on only in an unsaved draft, with empty Client IDs/Secret;
the provider has not been saved or enabled. **Skip nonce checks** and
**Allow users without an email** are both off. Owner must create the client,
copy its ID/secret directly into Supabase, and save there. Never put the secret
in chat or Git. No OAuth client exists yet.

Google still needs OAuth consent/client setup.
Only identity scopes are intended. Financial vault ownership continues to use
the verified Auth UUID; a matching email is not migration authorization.

## Outstanding verification

Owner-controlled Outlook/Yahoo delivery, code verification, expiry/resend/replay, OAuth cancellation,
callback and account-linking tests are pending. Keep `HISAAB_EMAIL_OTP_READY`,
`HISAAB_GOOGLE_READY` and `HISAAB_SYNC_READY` false until their separate gates
pass. No app build, hosted migrations or Edge Functions were deployed in this
checkpoint. App source additionally guards concurrent Google launch/email
attempts and accepts separate provider readiness inputs from CloudStartup.
Existing device recovery, migration, off-site recovery and native
acceptance remain open.

## App verification

Eight tests in `test/account_access_test.dart` passed on Windows with Flutter
3.50.1 / Dart 3.14.0, and `flutter analyze --no-pub` reported no issues. New
widget cases cover separate provider readiness, duplicate Google launches,
competing/stale email callbacks, retained email draft after returning from an
external launch, failed-launch retry, and late failure after unmount. These are
test doubles; real Google cancellation and native callbacks remain unverified.
Existing tests cover OTP completion/paste and identity-switch isolation.

The task-local SDK launcher initially selected an uncached engine content hash
and started a download. Stopped that attempt and used its documented
`FLUTTER_PREBUILT_ENGINE_VERSION` override with the engine version recorded in
`bin/internal/engine.version` and the pre-existing cached SDK:
`4d35714800b9266b6693a58e1225ecd7e9e45ed7`. No dependency or SDK source upgrade.

Documentation checked: [Supabase changelog](https://supabase.com/changelog.md),
[passwordless email](https://supabase.com/docs/guides/auth/auth-email-passwordless),
[custom SMTP](https://supabase.com/docs/guides/auth/auth-smtp), and
[Google sign-in](https://supabase.com/docs/guides/auth/social-sign-in/auth-google).
The default SMTP is restricted to project-team addresses and is not a pilot
delivery solution.
