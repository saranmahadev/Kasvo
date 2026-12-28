# Accounts

Purpose: where the money is, and that every balance stays correct. Boards: `Accounts`, `AccountDetail`, `AddAccount`.

Data: `account` (name, type bank/cash/card/wallet/savings, opening balance, spendable, deleted). A card's balance is negative: the amount owed.

- [ ] ACC-1 An account has a name, a type, an opening balance and whether it counts as spendable
- [ ] ACC-2 A balance is the opening balance plus income and transfers in, less expenses, transfers out and fees
- [ ] ACC-3 A card's opening amount is what is owed and counts against the net balance
- [ ] ACC-4 The Money tab lists accounts with balances and the net balance
- [ ] ACC-5 An account can be added and edited, and removed only by hiding it
