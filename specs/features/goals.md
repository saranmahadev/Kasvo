# Goals

A goal is not a separate pot. Its money stays in a bank, cash, wallet or savings
account, and the goal holds part of that account's balance.

Each account's goals take money in priority order. A goal holds the smaller of
what you meant it to hold and what is left after the goals above it. The holding
is worked out every time and never stored, so it shrinks when the balance falls
and refills when money returns.

Data: `goal` (name, target, date, per payday, account, priority, closed day,
purchase), `goal_entry` (what you meant to add or use). A target of zero means
none.

- [x] GOAL-1 A goal shows what it holds, and money can be added or used
- [x] GOAL-2 It shows what each payday must add to finish on time, and where the current amount reaches
- [x] GOAL-3 Only what goals hold in spendable accounts leaves the daily number
- [x] GOAL-4 Goals in one account take money in priority order and never more than it has
- [x] GOAL-5 The order can be changed, and a short goal says by how much
- [x] GOAL-6 A new goal names an account and cannot take more than is free
- [x] GOAL-7 "I bought it" records the expense and closes the goal; deleting the expense reopens it
- [x] GOAL-8 A goal without an account asks for one, and counts against spendable until then
- [x] GOAL-9 Upgrading keeps goals, their order and the daily number
- [x] GOAL-10 An account shows what its goals hold and what is free
