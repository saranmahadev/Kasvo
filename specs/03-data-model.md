# Data model

Money is stored as `INTEGER` minor units. Times are UTC milliseconds plus the offset they were made in; `local_day` is derived from both, so travel never moves an entry. Ids are text UUIDs. Records are soft-deleted (`deleted_at_ms`).

## Tables (schema 5)
| Table | Holds |
|---|---|
| `setting` | key and value |
| `account` | name, type, opening balance, spendable; card limit, statement and due day |
| `category` | name, icon, colour, sort, parent, whether it counts against the daily number |
| `txn` | kind, amount, account, to account, fee, category, title, note, place, time, `my_share`, `paid_by`, `refund_of`, `bill_id`, `worth` |
| `person`, `share`, `settlement` | splits and repayments |
| `bill` | anything that repeats: expense, income or transfer |
| `budget` | amount, period, category, dates, carry, alerts |
| `instalment`, `loan` | card instalments; loan terms (a loan shares its account id) |
| `goal`, `goal_entry` | goals held inside accounts (priority, purchase) and what was meant to be added or used |
| `habit_day` | days marked "No spend today" |
| `award` | awards earned, the day, and whether opened |
| `tag`, `txn_tag`, `receipt` | tags and receipt images |

Indexes: `txn_day`, `txn_refund`.

The schema started again at 1 in 1.0.5; test builds before it are not read
([data](features/data.md)). From here on migrations only add.

## Settings keys
`currency`, `language`, `theme`, `payday.cycle`, `payday.anchor`, `setup.step`, `setup.done`, `sample`, `secure.screen`, `hide.amounts`, `widget.amounts`, `seasonal`, `cue.sound`, `cue.haptic`, `remind.checkin`, `remind.bills`, `remind.backup`, `backup.last`, `checked.<account id>`, and `lock.*` (never backed up).
