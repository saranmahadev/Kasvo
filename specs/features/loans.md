# Loans

Boards: `Loans`, `LoanDetail`.

Data (schema 7): an account of type loan holds what is left; `loan` (amount borrowed, yearly rate, months, instalment, next due, paid from).

- [ ] LOAN-1 The monthly instalment and schedule are worked out exactly, to the rupee
- [ ] LOAN-2 Adding a loan already running counts earlier instalments as paid
- [ ] LOAN-3 Paying an instalment lowers what is left by the principal; only the interest is spending
- [ ] LOAN-4 An extra payment lowers what is left and shortens the loan
- [ ] LOAN-5 Instalments due before payday are held back from the daily number
- [ ] LOAN-6 Loans are listed with schedules; a loan is never offered as a place to pay from
