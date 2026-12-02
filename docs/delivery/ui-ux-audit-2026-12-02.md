# Screen and user-flow audit: 0.2.0 source

The owner requested a friendly, interesting app with purposeful motion, circular uploaded photos/selectable illustrated people avatars, and the supplied UI/UX checklist as a review rubric. This pass inspects the actual connected Flutter screens; it is not a redesign mockup or a claim of completed physical-device acceptance.

`app/tool/capture_ux_audit_test.dart` renders the screen inventory at 420×980 and 320×1000, with additional 280×640, 320×568, 600×960 and 844×390 passes at 200% text/reduced motion. It captures the first viewport and the bottom of scrollable content, asserts framework/layout errors, and uses fictional records and synthetic identity/sync adapters. Standalone capture pages omit navigation back buttons where their test navigator cannot pop. Native OTP delivery, photo/file pickers and system biometric prompts are not simulated as successful services.

## Screens and flows inspected

| Screens/dialogs | Review and resulting behavior |
| --- | --- |
| Email, code, welcome | Clear current provider/device state; complete-code submission and resend controls retained. A short brand arrival adds personality. Actual authentication remains a separate hosted gate. |
| Home, People, Money, empty People, settings | Purple identity, readable hierarchy, private amounts and account/debt distinction retained. Selected navigation icons respond gently; navigation is a plain footer, and empty states provide a useful next action. Tabs preserve scroll/search; no-result search offers Clear filters and archived people have a restore route. |
| Person, account, activity, transaction detail | Circular people portraits carry through linked history. Transaction icons communicate money direction/type. Dates remain human-readable with the year. History distinguishes Local/Pending/Synced/Conflict rather than labelling a conflict pending. |
| Action chooser; expense, income, refund, shared expense, transfer, lend, borrow, receive and repay forms | Existing action-specific controls and financial review retained. Shared cost review explains 1,200 paid / 400 own cost / 800 receivable. Transfers retain From/To. Save feedback is short, closable and appears after durable recording. |
| Correct entry, correct category, account/person/category editing | Usable decimal prefills, preserved original history and atomic correction. Archived selections are invalidated safely. Archive explanations now describe the relevant record rather than claiming categories have balances/debts. |
| Bills, bill creation/payment, existing debt, balance correction, investment value | Exact current/remaining/total-value concepts remain explicit. Financial review and cancel precede recording; empty bills have a friendly next step. |
| Budgets, category creation, monthly-limit dialog | Category identity icons and short progress motion add warmth. Only actual budget ratios animate; amount digits remain exact. Single-month/future rules and non-blocking overruns are retained. |
| Manage records, person creation/edit, profile, avatar chooser | Clear add/edit actions and useful empty sections. Eight original bundled portraits, a Surprise me option, colour choices and personal upload/removal share one editor. Photos and illustrations use circular clipping. Draft selection is saved only by the final action. |
| Backup/export, account/data, PIN settings/locked screen, reminders | Privacy, recovery-key responsibility, irreversible deletion and reminder controls remain understandable. Backup/reminder icons communicate their function; destructive actions do not receive celebratory effects. |
| Sync and conflict review | Unresolved conflicts take priority over “Up to date”. Review shows original intent/currency, with an expandable state explanation. Cancelling a revised entry keeps the review; a successfully recorded replacement dismisses it. Failed dismissal explicitly reports that the replacement was saved. Manual sync cancels an already scheduled poll to avoid an orphan timer. |

## Motion and avatar contracts

- Motion is brief and finite: brand arrival, navigation selection, a confirmed-save response, budget progress and the action chooser's existing press response. No repeating decorative animation, artificial financial score, invented insights or animated intermediate money values is introduced.
- New motion honours `MediaQuery.disableAnimations`; saving uses a static status icon in reduced-motion mode. Platform mobile page transitions/back behavior are retained; the small custom route transition applies to desktop platforms.
- Portrait artwork is one original transparent atlas with a stable eight-cell order. The bounded shared image decode avoids decoding a full-size image for every list row. No external avatar-image service receives a person's name or photo. [Artwork provenance and exact prompt](../../app/assets/avatars/README.md).
- People retain their existing `avatarSeed`; profiles add an optional seed with a backward-compatible default of zero. Choices survive shared commands, sync and portable restore. Uploaded images remain private bounded re-encoded PNG data, separate from bundled artwork.

## Supplied checklist: changes and boundaries

| Review area | Applied to Hisaab |
| --- | --- |
| Colours/effects | Retained the deliberate violet identity and meaning-based account/debt colours. No gradient headings/buttons, glow, glass blur, floating blobs or decorative corner/status dots. |
| Layout/hierarchy | Removed the first-use illustration block and unnecessary management/sync hero decoration. Functional screens lead with records/actions. Primary actions and secondary edits stay distinct; cards group actual financial concepts. |
| Typography/components | Bricolage remains the shared typeface. Functional sync status uses a restrained title scale. Shared page/form widths, default padding, control/card radii and touch-target dimensions are explicit layout tokens. |
| Icons/avatars | Consistent Material icons describe functions; circular portraits are the owner's requested person identity feature. There is no emoji icon system, sparkle decoration or unrelated generated hero art. |
| Navigation/mobile | Simplified the floating navigation treatment. Scroll position and People search survive tab changes, and switching tabs releases keyboard focus. Native mobile page/back behavior remains in place. |
| Motion/writing | Removed decorative icon bobbing and repeated screen explanations. Short actual-save feedback is closable; amount digits are never animated through invented values. Motion remains optional/system-aware. |
| States/correctness | Financial review, draft cancellation, typed conflict intent, original-currency checks, exact totals, real-data charts, durable save/error behavior and explicit deletion confirmation remain required. |
| Dark/accessibility/performance | Widget checks cover dark/light examples, text expansion, safe areas, keyboard/orientation and selected semantics/contrast/touch guidelines. Full TalkBack/native gestures, OEM behavior and low-end frame/memory measurements remain physical-device gates. |

The checklist is used to find concrete usability defects. Aesthetic choices are reviewed for purpose and consistency; no automated check establishes a subjective “AI-free” score. Original atlas provenance remains transparent.

## Live editing follow-up

A reproducible two-controller widget test exposed an overwrite when an incoming person update arrived while its editor remained open: the controller attached the newest revision to an older draft. Editors now retain the displayed account/person/category/profile revision and budget-rule version. A stale save leaves the incoming record and unsaved draft intact, without creating an outbox mutation. Review latest details offers Keep draft or an explicit reload; a further update arriving during confirmation is included when loading. Unchanged record/profile forms disable Save and close without a discard prompt.

Balance corrections and investment valuations freeze the account shown in their confirmation dialog. An incoming movement/value change invalidates that confirmation; the amount/note stay in the form and another review shows the new delta. A restart regression also covers removed profile photos remaining absent rather than being loaded as an invalid empty image string. These behavior tests extend the earlier 49-state render inventory; they do not relabel that earlier artifact as a new signed build.

Financial drafts also retain the currency shown when opened. A first canonical pull that changes the currency cannot save the old amount under the new label. Review dialogs retain reference IDs and their display snapshot while the underlying form updates its active selections. Archiving a selected account/category during confirmation produces an actionable error and preserves the amount; it cannot silently select another record or remove the reviewed category. Existing bills keep their original historical category when paid, and new category selections require an active category in the shared engine.

Missing person/account detail routes offer Sync & review rather than throwing on a removed reference. A rejected local account keeps its open adjustment draft with Save disabled; reversing an unpaid bill similarly preserves its open payment draft. A changed payment account can be replaced explicitly without losing the amount. These reference widgets cover narrow/large-text states with fatal missed-tap checks. A device-only Sync & review page explains the disconnected state without dereferencing a missing sync service.

## Approved financial-flow gaps connected

The scope cross-check found noncash forgiveness and changing a bill's future payment category implemented only in the domain. Person debts and open bills now expose Write off, with amount, required reason, date, separate noncash review and explicit recording. Partial/full write-offs preserve cash and spending, change only the selected remaining obligation and explain the direction of the net-worth effect. The review can be cancelled; a changed obligation retains the draft and requires explicit reload. Receivable/payable/bill widgets cover portrait and landscape at 200% text. Confirmation produces neutral feedback; no celebratory animation accompanies a waived debt.

Bills distinguish Closed · includes write-off from Paid. Change future category explains that past payment categories remain unchanged. It applies the displayed obligation revision, so a concurrent payment cannot silently approve an older edit. Sync review displays the intended write-off, reason and current linked debt where available. The renderer adds write-off form/review and the future-category chooser to its existing inventory; earlier 49-state evidence and APK fingerprints remain version-specific.

## Reproduce and remaining proof

The owner's subsequent visual-first instruction removes explanatory paragraphs across welcome/auth, home/empty states, settings, people/profile, financial forms/reviews, budgets, reminders, sync, lock and data/backup screens. A shared icon/value row presents financial and recovery/deletion facts. Shared-expense review shows account/person identity plus separate own-cost/receivable amounts; write-off review shows remaining debt, zero cash change and signed net-worth change. Navigation labels, meaningful data, concise validation and explicit choices remain. Existing behavior tests assert these visual facts and unchanged financial effects rather than removed prose.

[The latest evidence](../feasibility/visual-first-checkpoint.json) records all 52 states across six viewport/text configurations, source fingerprints, the 148-test suite and final shell/responsive checks. [Shared-cost review](../assets/ux/shared-review.png), [write-off review](../assets/ux/write-off-review.png) and [bill category chooser](../assets/ux/bill-future-category.png) show the concise visual treatment. The older signed-APK checkpoint is not relabelled as this source.

From `app/`, run the normal analysis/tests, then:

```shell
flutter test --no-pub tool/capture_ux_audit_test.dart
flutter test --no-pub --dart-define=HISAAB_AUDIT_LARGE=true tool/capture_ux_audit_test.dart
flutter test --no-pub --dart-define=HISAAB_AUDIT_LARGE=true --dart-define=HISAAB_AUDIT_WIDTH=280 --dart-define=HISAAB_AUDIT_HEIGHT=640 tool/capture_ux_audit_test.dart
```

Use `--dart-define=HISAAB_AUDIT_RUN=flow-followup` to keep a new capture run separate from earlier evidence. The 52-state inventory adds write-off form/review and the future bill-category chooser to the original 49. Viewport arguments choose a complete inventory pass rather than a subset of the new screens.

The renderer writes ignored local audit images and an inventory under the workspace's `.review-tools/ux-audit/`. The current checkpoint records the exact successful inventory/count and source/artifact fingerprints; selected captures in `docs/assets/ux/` are actual Flutter renders.

This is the code/widget audit stage. TalkBack focus/announcements, all native input/picker/provider/error states, real keyboard/gesture behavior, hardware biometric prompts, Xiaomi notification delivery, startup/memory and lower-end frame performance still require the owner's requested final device stage. Static screenshots do not prove animation timing or that users find the app exciting; that outcome also needs actual task feedback. The full release gates remain in [issue #2](https://github.com/maijamalhoon/Hisaab/issues/2) and [current progress](alpha-progress.md).
