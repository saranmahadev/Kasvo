# Transactions

Boards: `Activity`, `Detail`, `Income`, `Transfer`, `ActivityDeleted`.

Data: `txn` (kind expense/income/transfer/adjustment, amount, account, to_account, fee, category, title, note, time, offset, local day, deleted).

- [ ] TXN-1 An expense, income or transfer is saved with a positive amount; a transfer needs two different accounts
- [ ] TXN-2 A transfer is not spending; its fee is
- [ ] TXN-3 Activity shows one month, grouped by day with each day's spending
- [ ] TXN-4 Activity searches title, note, category and amount, and filters by kind
- [ ] TXN-5 A transaction can be edited and repeated
- [ ] TXN-6 Delete is immediate and can be undone
- [ ] TXN-7 The add button opens a form that saves and updates the screens
- [ ] TXN-8 A local day does not change when the time zone does
- [ ] TXN-9 A schema 1 database upgrades and keeps its settings
