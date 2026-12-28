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

- [ ] Recurring bills: upcoming, paid, amount changes
- [ ] Payday cycle (monthly, two-weekly, weekly, irregular) and set-aside amounts
- [ ] Safe-to-spend breakdown, "Can I afford it?", over-budget state

## Phase 5: Setup and lock
**Release 0.6.0. Exit gate:** a new install is set up step by step and reopens only with the PIN or fingerprint.

- [ ] Splash, intro and guided setup with resume
- [ ] PIN, biometrics, auto-lock, hide amounts, block screenshots

## Phase 6: Data ownership
**Release 0.7.0. Exit gate:** a backup restores everything on a fresh install; a bank CSV imports without duplicates.

- [ ] CSV import: column mapping, date formats, duplicate check, undo
- [ ] CSV export
- [ ] Passphrase-encrypted backup and restore
- [ ] Delete everything

## Phase 7: Daily ease
**Release 0.8.0. Exit gate:** pending jobs are cleared from one list; an expense can be started from the home screen.

- [ ] To-review inbox
- [ ] Local reminders, off until chosen
- [ ] Home screen widget, app shortcuts, quick settings tile
- [ ] Month review, category limits, "was it worth it" tag
- [ ] Balance check

## Phase 8: Polish and release
**Release 0.9.0. Exit gate:** all design screens reachable in light and dark; release build.

- [ ] Accessibility pass (large text, screen reader, contrast)
- [ ] App icon and splash, release signing
- [ ] Release workflow

## Checkpoint: device testing
- [ ] Walk every `[?]` item on a real phone, then `v1.0.0`

## Not planned
Bank sync, investments, tax filing, AI features, accounts or cloud.

## Open decisions
See [`specs/decisions/0002-open-decisions.md`](specs/decisions/0002-open-decisions.md).
