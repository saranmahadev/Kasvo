# Goals, deposits, assets and net worth

Boards: `Goals`, `GoalDetail`, `Assets`, `NetWorth`, `MoneyHub`.

Data (schema 8): `goal` (name, target, target date, per payday, held in), `goal_entry`, `asset` (kind, name, value, yearly rate, start, maturity, valued day, counted).

- [ ] GOAL-1 A goal shows what is saved, adding and using money
- [ ] GOAL-2 It shows what each payday must add to finish on time, and where the current amount reaches
- [ ] GOAL-3 Goal money held in spendable accounts is held back from the daily number
- [ ] WEA-1 A fixed deposit grows by quarterly compounding up to maturity; closing it records the interest as income
- [ ] WEA-2 Other assets keep the value you typed, with its date, and can be left out of net worth
- [ ] WEA-3 Net worth is explained line by line and shown over six months
- [ ] WEA-4 The Money tab shows net worth and links to goals, loans and deposits
