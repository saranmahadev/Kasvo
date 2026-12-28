# Data model

Money is stored as `INTEGER` minor units. Times are UTC milliseconds plus the offset they were made in; `local_day` is derived from both, so travel never moves an entry. Ids are text UUIDs. Records are soft-deleted (`deleted_at_ms`).

## Schema 1 (Phase 0)
`setting(key TEXT PRIMARY KEY, value TEXT)`

## Planned (added by additive migrations in their phase)
| Table | Phase | Holds |
|---|---|---|
| account | 1 | name, type, opening balance, spendable flag |
| category | 1 | name, icon, limit |
| txn | 1 | kind (expense, income, transfer, adjustment), amount, account, to_account, fee, category, time, note |
| person, share, settlement | 3 | splits and repayments; `txn` gained `my_share`, `paid_by`, `refund_of` |
| bill, set_aside | 4 | upcoming costs and savings; `txn` gained `bill_id` |
| txn.worth | 5 | worth it, not worth it, or unsaid |

## Settings keys
`currency`, `theme`, `payday.cycle`, `payday.anchor`, `setup.step`, `setup.done`, `sample`, `secure.screen`, `hide.amounts`, `remind.checkin`, `remind.bills`, `remind.backup`, `backup.last`, `checked.<account id>`, and `lock.*` (never backed up).

## Schema 6
- `budget`: amount, period, category (null is everything), custom dates, carry, alerts, payday start, created day.
- `bill` gains `kind` and `to_account_id`.

## Schema 7
- `account` gains `credit_limit`, `statement_day`, `due_day`; type `loan`.
- `instalment`: card, purchase, name, total, months, yearly rate, first statement.
- `loan` (shares its account id): borrowed, rate, months, instalment, next due, day of month, paid from.

## Schema 8
- `goal`, `goal_entry`: savings goals and what was added or used.
- `asset`: fixed deposits and other things owned.

## Schema 9
- `category.parent_id`, `txn.place`, `tag`, `txn_tag`, `template`, `receipt`.

## Schema 10
- `account.currency`, `txn.home_minor/to_amount/orig_currency/orig_minor`, `rate`.
- Each extra book is its own encrypted file `kasvo_<id>.db` with the same schema and key; the list of books is in the Personal book.
