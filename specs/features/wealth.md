# Goals, deposits, assets and net worth

Boards: `Goals`, `GoalDetail`, `Assets`, `NetWorth`, `MoneyHub`.

Data (schema 8): `goal` (name, target, target date, per payday, held in), `goal_entry`, `asset` (kind, name, value, yearly rate, start, maturity, valued day, counted).

- [x] GOAL-1 A goal shows what is saved, adding and using money
- [x] GOAL-2 It shows what each payday must add to finish on time, and where the current amount reaches
- [x] GOAL-3 Goal money held in spendable accounts is held back from the daily number
- [x] WEA-1 A fixed deposit grows by quarterly compounding up to maturity; closing it records the interest as income
- [x] WEA-2 Other assets keep the value you typed, with its date, and can be left out of net worth
- [x] WEA-3 Net worth is explained line by line and shown over six months
- [x] WEA-4 The Money tab shows net worth and links to goals and loans; deposits are under Manage
