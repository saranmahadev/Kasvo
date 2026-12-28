# Shared money

Boards: `Split`, `Owed`, `Person`, `PartPay`, `Refund`, `Remind`.

Data (schema 3): `person`; `share` (what each other person owes on an expense you paid); `settlement` (money between you and a person: positive when they pay you); `txn` gains `my_share`, `paid_by` and `refund_of`.

- A person's balance = their shares − your shares of expenses they paid − settlements. Positive means they owe you.
- Spending counts your share, less refunds of that expense (not below zero), on the expense's day.
- Settlements and refunds move account balances but are neither income nor spending.
- A work reimbursement is a split where your share is zero.

- [x] SH-1 A split, equal or by weights, adds up to the total
- [x] SH-2 Only your share counts as spending while the whole amount leaves your account
- [x] SH-3 If someone else paid, your share is spending and you owe them, with no account change
- [x] SH-4 A part or full settlement moves money and lowers what is owed
- [x] SH-5 A refund lowers the original expense's spending and returns money, never above what was paid
- [x] SH-6 The Shared tab shows who owes whom and settles from a person's screen
- [x] SH-7 A reminder message with the amount goes to the share sheet
- [x] SH-8 A schema 2 database upgrades with its expenses intact
