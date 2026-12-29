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

## Released
1.0.0 is phases 0 to 8 above, plus phases 9 to 19 and the beginner audit
([criteria](specs/features/stability.md)). The 1.1.0 to 1.10.0 numbers in the
table below were build milestones, not releases. 1.0.1 to 1.0.4 followed:
a calmer Money tab, a new icon, no set-asides, and a cleanup that removed
features that went unused (see [CHANGELOG.md](CHANGELOG.md)).

## Next: 1.2 (proposed, waiting for approval)
Phases 20 to 27: theme and category colours, profile card, onboarding, goals
from accounts, reports and trends, streaks, awards, release. Detail and exit
gates: [decision 0004](specs/decisions/0004-v1.2.md).

## Phases 9 to 19
Scope at the time: [decision 0003](specs/decisions/0003-feature-parity.md).

| Phase | Work | Now |
|---|---|---|
| 9 Budgets and repeating money | Budgets with alerts; recurring income and transfers | kept |
| 10 Cards and loans | Statements, due dates, instalments, loan schedules | kept |
| 11 Goals and net worth | Savings goals, deposits, assets, net worth | deposits and assets removed |
| 12 Organise and capture | Sub-categories, tags, places, templates, receipts | templates removed |
| 13 Reports | Charts, trends, money flow, calendar, PDF | kept |
| 14 Currencies and books | Foreign currencies, separate books | removed |
| 15 Widgets and delight | Widgets, milestones, festival greetings | milestones removed |
| 16 Languages | English and Tamil | kept |
| 17 Large screens | Tablet and foldable layouts | kept |
| 18 Apple platforms | iPhone, iPad, Mac | deferred; needs a Mac and a developer account |
| 19 Sound and touch | [Haptic and sound cues](specs/features/feedback.md) | kept |

## Checkpoint: device testing
- [ ] Walk every `[?]` item on a real phone before the first public release
- [ ] Camera and gallery receipts, PDF drawing (including Tamil), the widgets, budget notifications, tablet or foldable layout
- [ ] A native Tamil speaker reviews `lib/l10n/tamil.dart`
- [ ] Sounds and haptics feel right; silent mode and TalkBack keep them quiet

## Not planned
Bank sync, investment trading or price feeds, tax filing, AI features, accounts or cloud, Google Drive backup, extra themes and colours, reordering Home or navigation, separate books, foreign currencies.

## Open decisions
See [`specs/decisions/0002-open-decisions.md`](specs/decisions/0002-open-decisions.md).
