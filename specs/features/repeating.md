# Repeating money

Boards: `Recurring`, `AddBill`.

Data (schema 6): `bill` gains `kind` (expense, income, transfer) and `to_account_id`.

- [ ] REP-1 Bills, income and transfers repeat; marking one records the matching entry and undo reverses both
- [ ] REP-2 Income counts only once marked received
- [ ] REP-3 A transfer out of spendable money due before payday is held back; a card payment is not counted twice
- [ ] REP-4 Home and the list say Paid, Received or Moved for each
