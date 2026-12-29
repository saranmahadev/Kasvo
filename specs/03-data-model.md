# Data model

Money is stored as `INTEGER` minor units. Times are UTC milliseconds plus the offset they were made in; `local_day` is derived from both, so travel never moves an entry. Ids are text UUIDs. Records are soft-deleted (`deleted_at_ms`).

## Schema 1 (Phase 0)
`setting(key TEXT PRIMARY KEY, value TEXT)`

## Tables, by the schema that added them
| Schema | Tables and columns |
|---|---|
| 2 | `account` (name, type, opening, spendable), `category` (name, icon, sort), `txn` (kind, amount, account, to account, fee, category, title, note, time) |
| 3 | `person`, `share`, `settlement`; `txn.my_share`, `paid_by`, `refund_of` |
| 4 | `bill`; `txn.bill_id` |
| 5 | `txn.worth` (worth it, not, or unsaid) |
| 6 | `budget`; `bill.kind`, `to_account_id` |
| 7 | `account.credit_limit`, `statement_day`, `due_day` and type `loan`; `instalment`, `loan` |
| 8 | `goal`, `goal_entry` |
| 9 | `category.parent_id`, `txn.place`, `tag`, `txn_tag`, `receipt` |
| 11 | index `txn_refund` |

## Kept but no longer used
Removed features leave their data: migrations never destroy, and backups carry
it. `set_aside` (turned into goals on start-up and restore), `asset`,
`template`, `rate`, `category.limit_minor` (now a budget), `account.currency`
(such accounts are not listed) and `txn.to_amount/orig_currency/orig_minor`.
`txn.home_minor` is still read: it is the value of an entry that was once made
in another currency.

## Settings keys
`currency`, `language`, `theme`, `payday.cycle`, `payday.anchor`, `setup.step`, `setup.done`, `sample`, `secure.screen`, `hide.amounts`, `widget.amounts`, `seasonal`, `cue.sound`, `cue.haptic`, `remind.checkin`, `remind.bills`, `remind.backup`, `backup.last`, `checked.<account id>`, and `lock.*` (never backed up).
