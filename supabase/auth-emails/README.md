# Authentication emails

Subject for both templates: **Your Hisaab sign-in code**.

Apply these HTML fragments to Supabase Auth's **Confirm sign up** and
**Magic link or OTP** templates. Both are needed because `signInWithOtp` creates
new accounts as well as signing in returning users. Use custom SMTP. Set the
provider OTP length to **8** and expiration to **600 seconds** to match app and
email copy. If changing those settings, update the app, templates and acceptance
evidence together.

Use the Source editor's select-all and plain-text paste, then inspect Preview
before saving. A rich editor's accessibility set-value may insert at its cursor
instead of replacing the entire document. Confirm no old link, duplicate content
or stray character remains. Reload to verify saved contents.

Never commit SMTP credentials, live OTPs or sessions. Template previews and
accepted send requests do not prove inbox placement or successful verification.
See [hosted evidence](../../docs/delivery/hosted-auth-2026-12-03.md).
