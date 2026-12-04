# Android UI preview — 2026-12-04

Version 0.2.1+6 is an owner review candidate, not a public release. The owner
rejected the previous visual design and explicitly prioritized frontend and
user-flow improvements. Financial commands, encrypted database format and
identity/vault selection are unchanged by this redesign.

## Structure and presentation

- Home prioritizes actual bank/cash, receivables/payables, entry shortcuts and
  recent activity. Empty Home leads to account creation. Spending appears only
  when real qualifying entries exist; no invented trends or scores.
- People keeps the eight original circular avatars and private photo support.
  Receive/Pay shortcuts open the existing reviewed entry flow for that person.
- Money groups accounts, holdings, Bills, Budgets and History. History remains
  reachable even without entries.
- Your space is a full page with profile/security, records and preferences.
  Child settings return to this page. Existing confirmations remain in place.
- Bricolage typography, purple money surfaces, mint/pink debt direction,
  rounded wallet cards and a floating destination bar establish the visual
  language. Exact monetary values remain readable rather than abbreviated.
- Finite arrival, press, selection and route transitions respect system reduced
  motion. Monetary values never count through fabricated intermediate balances.
- Native vector wallet artwork is used for empty/auth/onboarding states.
  No AI branding, AI labels or sparkle motifs were added.

## Validation and limits

The full pre-navigation-adjustment Flutter suite passed 209 tests. After the
large-text navigation adjustment, focused flow and responsive checks are rerun.
The inventory renderer covers actual widgets with synthetic records on six
configurations: 420×980 at 100%, 320×1000, 280×640, 320×568, 600×960 and
844×390 at 200%. It checks reachable controls, scrolled states and framework
exceptions. Selected light/dark screenshots are inspected separately. These
renders are not TalkBack, device animation, gallery or physical performance
acceptance.

## Known release blockers

During the prior native owner test, email OTP, the loan/partial receipt/transfer
flow, offline restart, PIN and fingerprint checks received owner attestations.
Google callback then opened Home without those local test records. Read-only
provider evidence showed the same Auth UUID with email and Google identities.
Original local-vault continuity and remote sign-out acknowledgement remain
unverified. No account merge, key reset or vault deletion was attempted.

Google entry is disabled in this preview because the native continuity check
failed; Gmail email OTP remains enabled. Financial sync remains disabled.
The controlled Vercel capture
schedule and Cloudflare health cron were disabled when work shifted to UI;
the independent journal and existing encrypted recovery copies were retained.
The cancelled warning/overdue drill is not accepted. Nonzero hosted recovery,
retention, second-device checks and the pilot gates remain open.

[Native owner evidence](../feasibility/native-owner-start-2026-12-04.json).
