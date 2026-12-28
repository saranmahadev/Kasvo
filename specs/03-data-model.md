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
