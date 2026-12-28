# Currencies

Boards: `Currencies`, `ForeignExpense`.

Data (schema 10): `account.currency` (null is the book's own), `rate` (currency, home per unit in millionths, typed day); `txn.home_minor`, `to_amount`, `orig_currency`, `orig_minor`.

- [ ] CUR-1 Rates are typed, shown with their date, and marked after 30 days
- [ ] CUR-2 An account can be in another currency; its balance is shown in that currency and counted in net worth at today's rate
- [ ] CUR-3 Each entry keeps the value of its day: changing a rate never changes past spending
- [ ] CUR-4 Money in another currency is not part of the daily number; it cannot be split
- [ ] CUR-5 A price in another currency paid from a home account records the charge and the price
- [ ] CUR-6 A transfer between currencies records what arrived
