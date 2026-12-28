# Credit cards

Boards: `CardDetail`, `Instalments`.

Data (schema 7): `account` gains limit, statement day and due day; `instalment` (card, purchase, name, total, months, yearly rate, first statement).

- [x] CARD-1 The statement due is what was owed on the statement date, less payments since, by the due date
- [x] CARD-2 The screen shows the limit used, what is available and what was spent since the statement
- [x] CARD-3 An instalment plan bills one part on each statement; the unbilled part is not due
- [x] CARD-4 A plan's purchase counts as spending once; interest and fees are expenses on the day they are billed
- [x] CARD-5 Paying the statement is a transfer, not spending
