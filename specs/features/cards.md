# Credit cards

Boards: `CardDetail`, `Instalments`.

Data (schema 7): `account` gains limit, statement day and due day; `instalment` (card, purchase, name, total, months, yearly rate, first statement).

- [ ] CARD-1 The statement due is what was owed on the statement date, less payments since, by the due date
- [ ] CARD-2 The screen shows the limit used, what is available and what was spent since the statement
- [ ] CARD-3 An instalment plan bills one part on each statement; the unbilled part is not due
- [ ] CARD-4 A plan's purchase counts as spending once; interest and fees are expenses on the day they are billed
- [ ] CARD-5 Paying the statement is a transfer, not spending
