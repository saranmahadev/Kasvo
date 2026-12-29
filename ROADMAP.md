# Roadmap

Each phase is a release (0.N.0) with an exit gate, built test-first (see [PROCESS.md](PROCESS.md)). A phase is done when every criterion in its specs is `[x]` or `[?]` and the gate passes.

Legend: `[x]` done, `[?]` needs a device, `[ ]` todo.

## Phase 0: Foundation
**Release 0.1.0. Exit gate:** builds; the encrypted database opens only with its key.

- [x] Flutter Android project, no network permission
- [x] Light and dark themes from the design palette, Inter bundled
- [x] Money, split and safe-to-spend calculations
- [x] Drift on encrypted SQLite (SQLite3 Multiple Ciphers), key in the Android Keystore
- [x] Shell: Home, Activity, add button, Shared, Money
- [x] Debug APK builds

## Phase 1: Accounts and transactions
**Release 0.2.0. Exit gate:** add an expense, income and transfer and see every balance stay correct.

- [x] Accounts (bank, cash, card, wallet, savings) with opening balance
- [x] Categories with defaults
- [x] Expense, income, transfer (with fee); card bill payment
- [x] Activity by month with search and filters
- [x] Expense detail, edit, repeat, delete with undo

## Phase 2: Quick entry and Home
**Release 0.3.0. Exit gate:** a usual purchase is logged in three taps or fewer.

- [x] Keypad with `+` and `−`, category tiles, account chips, date and note
- [x] "Usuals" and remembered category per merchant
- [x] Save with undo
- [x] Home: today's spending and recent entries

## Phase 3: Shared money
**Release 0.4.0. Exit gate:** a split dinner counts only your share and the rest is tracked until paid.

- [x] People, split equally, by amount or by share; someone else paid
- [x] Owed to you and you owe; settle and part payment
- [x] Refunds linked to the original expense; work reimbursements
- [x] Reminder message through the share sheet

## Phase 4: Bills and safe to spend
**Release 0.5.0. Exit gate:** Home shows a daily amount that can be explained line by line.

- [x] Recurring bills: upcoming, paid, amount changes
- [x] Payday cycle (monthly, two-weekly, weekly, irregular) and set-aside amounts
- [x] Safe-to-spend breakdown, "Can I afford it?", over-budget state

## Phase 5: Setup and lock
**Release 0.6.0. Exit gate:** a new install is set up step by step and reopens only with the PIN or fingerprint.

- [x] Splash, intro and guided setup with resume
- [x] PIN, biometrics, auto-lock, hide amounts, block screenshots

## Phase 6: Data ownership
**Release 0.7.0. Exit gate:** a backup restores everything on a fresh install; a bank CSV imports without duplicates.

- [x] CSV import: column mapping, date formats, duplicate check, undo
- [x] CSV export
- [x] Passphrase-encrypted backup and restore
- [x] Delete everything

## Phase 7: Daily ease
**Release 0.8.0. Exit gate:** pending jobs are cleared from one list; an expense can be started from the home screen.

- [x] To-review inbox
- [x] Local reminders, off until chosen
- [x] Home screen widget, app shortcuts, quick settings tile
- [x] Month review, category limits, "was it worth it" tag
- [x] Balance check

## Phase 8: Polish and release
**Release 0.9.0. Exit gate:** all design screens reachable in light and dark; release build.

- [x] Accessibility pass (large text, screen reader, contrast)
- [x] App icon and splash, release signing
- [x] Release workflow

## Version 1.1 (proposed)

Phases 20 to 27: theme and category colours, profile card, onboarding, goals
from accounts, reports and trends, streaks, awards, release. Detail and exit
gates: [decision 0004](specs/decisions/0004-v1.1.md).

## 1.0.0

Phases 0 to 19 and the beginner audit ([criteria](specs/features/stability.md))
ship together as 1.0.0. The versions beside each phase were build milestones.

## Checkpoint: device testing
- [ ] Walk every `[?]` item on a real phone before the first public release
- [ ] Added in phases 9 to 17: camera and gallery receipts, PDF drawing (including Tamil), the three new widgets, budget notifications, books on the real database, tablet or foldable layout
- [ ] A native Tamil speaker reviews `lib/l10n/tamil.dart`
- [ ] Sounds and haptics feel right; silent mode and TalkBack keep them quiet

## Phases 9 to 19
Scope and constraints: [`specs/decisions/0003-feature-parity.md`](specs/decisions/0003-feature-parity.md). Boards: `specs/design/`.

| Phase | Release | Work | Exit gate |
|---|---|---|---|
| 9 Budgets and repeating money | 1.1.0 ✅ | Weekly, monthly and custom budgets, carry-over, alerts, planned against actual; recurring income and transfers; strings moved to translation files | A budget warns at 80% and 100%; salary shows as expected until marked received |
| 10 Cards and loans | 1.2.0 ✅ | Card limit, statements, due dates, instalment plans; loans with schedule and extra payments | Statement and schedule totals match hand-worked examples; a purchase counts as spending once |
| 11 Goals and net worth | 1.3.0 ✅ | Savings goals, fixed deposits, other assets, net worth, new Money tab | Net worth is explained line by line; goal money is held back from the daily number |
| 12 Organise and capture | 1.4.0 ✅ | Sub-categories, tags, places, templates, receipt photos | A normal entry takes no more taps than before; receipts are encrypted and in backups |
| 13 Reports | 1.5.0 ✅ | Charts, trends, money flow, custom periods, calendar, PDF | Every report total equals the Activity total for the same filter |
| 14 Currencies and books | 1.6.0 ✅ | Foreign currencies with typed rates; separate encrypted books | Old totals do not move when a rate changes; nothing crosses between books |
| 15 Widgets and delight | 1.7.0 ✅ | Widget set, milestones, seasonal touches, both can be turned off | Widgets hide amounts until the user allows them |
| 16 Languages | 1.8.0 ✅ | Bundled translations | Every screen works in each language at large text |
| 17 Large screens | 1.9.0 ✅ | Tablet and foldable layouts | Every screen is usable at 1024 dp wide |
| 18 Apple platforms (deferred) | 2.0.0 | iPhone, iPad, Mac | Needs a Mac and an Apple developer account |
| 19 Sound and touch | 1.10.0 ✅ | Haptic and sound cues, two switches ([spec](specs/features/feedback.md)) | Every cue matches the table; browsing is silent |

## Not planned
Bank sync, investment trading or price feeds, tax filing, AI features, accounts or cloud, Google Drive backup, extra themes and colours, reordering Home or navigation.

## Open decisions
See [`specs/decisions/0002-open-decisions.md`](specs/decisions/0002-open-decisions.md).
