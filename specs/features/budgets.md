# Budgets

Boards: `Budgets`, `EditBudget`, `BudgetDetail`.

Data (schema 6): `budget` (amount, period week/month/custom, category or everything, custom dates, carry-over, alerts, payday start, created day). Monthly category limits become budgets on upgrade; `category.limit_minor` is no longer read.

- [x] BUD-1 A week runs Monday to Sunday; a month is the calendar month or the payday month; custom dates are used as typed
- [x] BUD-2 Spent counts your share after refunds, for one category or everything
- [x] BUD-3 Carry-over adds what was left of earlier periods, never a negative amount
- [x] BUD-4 A budget shows planned by today, actual, and what is left for each remaining day
- [x] BUD-5 A notification at 80% and at 100%, once per period, with no names or amounts
- [x] BUD-6 Budgets are added, edited and removed; Home shows those at 80% or more
- [x] BUD-7 An upgrade turns category limits into monthly budgets
