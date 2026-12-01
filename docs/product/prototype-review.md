# Completed prototype review and product research

Status: preserved completed source audit; recommendations are reconciled by [approved scope](scope.md). This review is evidence, not a competing scope document. The source inventory below refers to the earlier audited snapshot, not a fresh audit of later user edits. Six supplied dark-theme screenshots additionally support static visual observations; they do not establish interactive/device behaviour. No prototype edits were made.

The prototype has a recognizable identity worth retaining. Its main refinement need is a clearer financial model and more understandable, forgiving interactions. This review covers every source-defined screen and action in the audited snapshot. Current approved behaviour is in scope.md.

## Review coverage

The supplied local file is named Hisaab.html, rather than index.html. The [repository contents](https://github.com/maijamalhoon/Hisaab) contain Hisaab.html and a short README. The prototype is treated as an interactive design reference throughout.

The entire HTML, CSS, templates, event map, calculations, and persistence paths were read. Local SHA256: 65AF28423DFF54A4D96FDC872E8DDA8182437A8BA4B56ECC4080D4B17B9D1E3D. Source references below use the [current prototype](https://github.com/maijamalhoon/Hisaab/blob/main/Hisaab.html). No prototype files were changed.

The browser security policy blocked opening the local file. The review therefore establishes source-defined behaviour, rather than observed rendering, animation quality, keyboard appearance, or device behaviour. Those checks remain part of product validation; no rendered walkthrough or real-user study has been completed.

## Screen and interaction inventory

| Surface | Current behaviour from source | Recommended treatment |
| --- | --- | --- |
| Global visual language | Bricolage Grotesque; purple, lagoon, coral, mango, sky and orange; custom SVGs; rounded asymmetric cards; generous shadows. | Retain the recognizable type and colour character. Refine typography for long numbers, lighten repeated shadows, and vary hierarchy through whitespace, lists, and selective cards. Do not require every surface to repeat the same shape. |
| App shell | Narrow mobile layout capped at 480 px, safe-area padding, floating bottom navigation, global add button. | Retain the three main destinations. Add short visible Home, People, Money labels and selected-state semantics. Add profile/settings access. Validate small phones, keyboard, large text and wider layouts later. |
| Header | App name, small yellow/green sync dot, hide-amount button on Home. | Replace the unexplained dot with accessible save status when relevant. Keep privacy controls consistent across money views. The eye button must say Show amounts when hidden. |
| Home hero | Net worth leads; large animated value; balance-scale illustration compares net receivables and payables. | Lead with bank and cash plus what needs attention. Keep net worth accessible. Retain the scale as optional brand illustration only if people understand its meaning; it must not imply net worth, liquidity, or financial health. |
| Summary tiles | To get, To pay, Available; compact currency values. | Show You are owed, You owe, and Bank & cash with tappable details. Separate all outstanding amounts from amounts due in the chosen period. Use full precision in detail views. |
| Asset donut | Positive bank, cash, savings, investments and receivables; liabilities/negative balances omitted. Legend buttons select a segment value. | Redesign with a named positive whole, a visible category label, amount and percentage, and an equivalent list. Exclude expected receipts from spendable money. Show liabilities separately. |
| Donut interaction | Rings look clickable, but no ring action is wired. Legend selection changes only the amount; the stored segment name is unused. | Make ring and legend interaction consistent or make the ring clearly illustrative. Every selection must state what it represents and where the total comes from. |
| Home people list | Four largest absolute net person balances; relative progress bars without a stated goal. | Show due soon/overdue obligations first, with a route to all people. Replace unexplained progress bars with due dates or actual repayment progress on a specific obligation. |
| Home empty state | Money icon and small icon-only add-account button. | One welcoming action with a short label and a choice to add an account or existing debt. No zero-filled charts or invented demo trend in real data. |
| People list | Sorted by absolute net balance; initials avatar, name, relation, coloured amount. Settled people remain. | Retain compact rows and avatars. Add name search and All, Owed to me, I owe, Settled filters. Show both directions when present; do not depend on colour. |
| People empty state | Icon and plus button open the transaction composer. | Add person independently from a transaction. Require only a name, with optional relationship and avatar. |
| Person detail | Bottom sheet with initials, name/relation, net amount, Settle, add, trash, dated history. | Make a readable person overview with separate directions, open obligations, completed history and edit/archive access. Use a full detail surface if the history outgrows a sheet. |
| Add entry composer | Horizontal person chips; New person chip; Name/Relation inputs; Lent/Received/Borrowed/Paid types; amount, note, date and checkmark. | Retain quick contextual entry and large amount. Add a searchable selector, a clearly named action, account selection for money movement, and explicit labels. Distinguish existing obligations from money moving now. |
| Create person within entry | New person is saved only with a valid positive transaction. Colours cycle through six values; initials only. | Preserve inline creation as a convenience, and add standalone creation and editing. Random editable avatars and personal photo settings are new capabilities. Gender is not used by any existing flow. |
| Entry validation | Invalid input shakes the save button. Generic numeric parsing accepts malformed strings; no field error or currency label. | Explain errors next to the affected field, preserve other inputs, and use currency-aware finite amounts. Avoid requiring users to infer what a shake means. |
| Settlement | One tap adds a payment matching the entire net person balance using today, without account, allocation or review. | Replace with Record payment/receipt: amount, account, effective date, obligation allocation and remaining balance. Opening a payment flow must never post it. |
| Transaction history | Reverse chronological person entries with kind, note/date and amount; delete icon on every row. No editing/details/filtering. | Retain a readable timeline. Add clear direction, linked account/obligation and payment detail, date grouping, correction and reversal. Move destructive actions away from ordinary row use. |
| Delete and undo | Transaction deletion offers a four-second Undo backed by one in-memory item. Person/account deletion requires a second trash tap within three seconds, with no explanatory text. Person deletion removes all entries. | Prefer archive for people/accounts, preserve history, and make corrections recoverable beyond a transient toast. Use clear review for irreversible personal-data deletion. |
| Money overview | Total held plus a two-column grid of bank, cash, savings and investment balances. | Retain distinct account types and colour character. Give each account a history and as-of date. Consider list layout when names/numbers need space. |
| Account editor | Opening an account goes straight to editable type/name/balance; a new account defaults to Bank; blank name falls back to type. | Open account detail first. Separate initial balance, normal transactions, investment value update and balance correction. Preserve an explanation of changes. |
| Account validation | Blank/malformed balance may become zero; negative balances accepted for every account type. | Require an intentional balance. Allow legitimate bank overdrafts and negative net worth. Cash/savings cannot silently become negative; review or reclassify inconsistent records. |
| Bottom sheets | Backdrop closes; grab handle is visual; no drag code, explicit close control, Escape/back handling, dialog semantics, focus containment/restoration or draft protection. | Use predictable close/back and keyboard behaviour. Preserve drafts on interruption; confirm discard only when needed. The handle must reflect supported gestures. |
| Feedback | Button press scale, entry animations, 700 ms count-up, chart/bar transitions, shake and toast. Reduced motion CSS exists. | Keep short meaningful feedback. Avoid replaying money count-up on every navigation. Add optional haptics; keep success/failure readable without motion or sound. |
| Privacy mode | Text-formatting helpers mask values. Chart proportions, scale tilt and raw account amount input remain visible. | Define Hide amounts as masking all displayed monetary values outside intentional reveal/edit. Conceal sensitive chart geometry or hide the chart. It is a shoulder-surfing aid, separate from app lock. |
| Appearance | Follows system dark/light mode; manual-theme CSS exists without a settings control. | Retain system default and reduced motion. Add System/Light/Dark preference. Verify contrast in each theme and selected state. |
| Persistence and sync | One local snapshot, silent save errors, optional host-specific sync, whole-state replacement based on client time. | Require explicit saved-on-device, pending, saved-online and failed states. Confirmed entries must survive relaunch. Conflicts cannot silently discard money records. Technical design comes later. |

## Financial correctness findings

**Account movement must accompany new lending and repayment.** Today, person entries never change accounts, yet net worth adds account balances and person receivables. This makes the shown net worth misleading unless the user performs a separate manual correction. See tot at line 89 and saveE/settle at lines 122–125.

| Action | Current prototype result | Proposed correct result |
| --- | --- | --- |
| Start with PKR 10,000 bank | Net worth 10,000 | Net worth 10,000 |
| Lend PKR 2,000 from that bank | Bank 10,000, receivable 2,000, net worth 12,000 | Bank 8,000, receivable 2,000, net worth 10,000 |
| Receive PKR 500 into that bank | Bank still 10,000, receivable 1,500, net worth 11,500 | Bank 8,500, receivable 1,500, net worth 10,000 |

**Net zero does not mean all obligations are closed.** A person who owes the user 10,000 while the user owes them 4,000 currently appears as one 6,000 receivable. Preserve both obligations, show a net summary only as an additional explanation, and defer automatic offsets.

**Opening history differs from current movement.** Adding a debt already outstanding must not withdraw or deposit money today. A new loan changes an account and an obligation together. Future due dates do not mean future money has already moved.

**Savings purpose differs from money location.** An actual savings account is a holding. A future holiday goal inside a bank account is an allocation of the same holding. Counting both would inflate net worth.

**Transfers, repayments and valuations differ from income and spending.** Moving owned money, lending principal, borrowing principal and repaying principal should not inflate earned income or everyday spending. Investment valuation changes affect wealth without claiming cash moved.

## Accessibility and clarity findings

Computed from the declared light-theme colour values, green amounts on white have about 2.32:1 contrast, coral amounts about 2.97:1, muted text on white about 4.16:1, and white on lagoon about 2.32:1. These are source-colour checks, not a complete rendered accessibility audit. They show that preserving the palette requires changing how some colours are used.

[W3C contrast guidance](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) sets 4.5:1 for normal text and 3:1 for qualifying large text. [Visible focus guidance](https://www.w3.org/WAI/WCAG22/Understanding/focus-visible.html) supports a deliberate keyboard indicator. [Android accessibility guidance](https://developer.android.com/guide/topics/ui/accessibility/apps) recommends 48 dp touch areas; the prototype contains controls of 30–42 CSS pixels, which need mobile-size review rather than a direct dp-to-CSS compliance claim.

Further requirements are persistent labels, direction in words, announced save/errors, modal focus management, chart text alternatives, scalable text and stable layout under the keyboard. Existing navigation aria-labels, escaping of user strings and reduced motion support are useful foundations.

## Capabilities to add

Landing and sample preview; onboarding; actual email/Google account access; recovery and sign out; profile/avatar/photo settings; PIN and supported biometrics; reminders and notification settings; person editing/search; distinct obligations and due dates; linked full/partial payments; account history; income/expenses/transfers; balance corrections; investment as-of values; transparent insights; export/recovery; prototype migration; privacy/settings/help and in-app account deletion are absent from the prototype.

## Research and implications

Two research rounds covered the prototype baseline and then debt/payment/product boundaries. Official product documentation establishes existing patterns; the proposed Hisaab choices below are judgments to validate with target users.

| Evidence | Implication for Hisaab |
| --- | --- |
| [Splitwise introduction](https://kb.splitwise.com/getting-started/how-do-i-use-splitwise) distinguishes recorded outside payments from supported payment integrations. | Use Record payment/receipt and state that Hisaab records money moved elsewhere. |
| [Splitwise debt simplification](https://kb.splitwise.com/balances-and-expenses/what-is-simplify-debts) changes payment paths while preserving group totals. | Do not import group simplification into private person histories by default. |
| [Tricount management](https://help.tricount.com/articles/how-can-i-manage-my-tricounts-and-expenses) distinguishes reimbursements as transfers. | Separate debt settlement from ordinary spending and social group features. |
| [Spendee transfers](https://help.spendee.com/article/234-transfers) treats transfers between owned wallets separately from income/expense. | Own-account movement should preserve net worth and avoid inflating cash-flow totals. |
| [Wallet goals](https://support.budgetbakers.com/hc/en-us/articles/7181571852690-Setting-up-Goals) do not move funds. | Defer earmarked goals while keeping actual savings accounts. |
| [YNAB investment tracking](https://support.ynab.com/en_us/tracking-investment-accounts-a-guide-r1Bzjxd05) supports manually updated investment balances. | Offer optional manual current values and dates before holdings/pricing/return analytics. |
| [Copilot dashboard](https://help.copilot.money/en/articles/6045480-dashboard-tab-overview) distinguishes upcoming items, budget progress and monthly income/spend. | Give measures explicit meaning and time periods; do not borrow budget-based Free to Spend wording without the required inputs. |
| [Apple onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding?changes=_7) favours short interactive learning. | Move optional avatar/security customization out of the critical first-value path. |
| [Apple chart guidance](https://developer.apple.com/design/human-interface-guidelines/charting-data) ties chart choice to a meaningful task. | Keep a donut for a clear positive whole; do not manufacture history or add charts merely to fill space. |
| [Accessible authentication](https://www.w3.org/WAI/WCAG22/Understanding/accessible-authentication-minimum.html) supports paste and autofill of verification codes. | Auto-submit once on completion while preserving correction, paste and recovery. |
| [Apple notifications](https://developer.apple.com/design/human-interface-guidelines/notifications) favours timely value and protection of sensitive information. | Ask in context, hide names/amounts by default and avoid repetitive nudges. |
| [CFPB financial well-being](https://www.consumerfinance.gov/consumer-tools/financial-well-being/about/) centres control, obligations, resilience and goals. | Judge success by comprehension and successful money tasks. Daily opening frequency alone does not establish benefit. |

## Unverified product hypotheses

The proposed first audience is people managing informal loans and several everyday money accounts through memory, notes or messages. Neither demand in a particular country nor adoption, retention, language preference or willingness to maintain records has been established.

Task-based validation should compare existing debt versus a new loan, both directions of debt with one person, payment allocation, savings location versus goals, and the four dashboard measures. Visual walkthrough on supported phones remains necessary before approving detailed UI treatment.

## Subsequent scope additions

The completed review preceded the monthly-budget decisions and latest distribution constraints. See [scope](scope.md) for budgets, refunds, bills, optional lock, reviewed excess splits, Android direct installation and the current initial pilot (50 users, zero cost). Historical proposals in this review do not override that scope.

