# Bills and safe to spend

Boards: `Bills`, `AddBill`, `SafeToSpend`, `Home`, `HomeOver`, `Recovery`.

Data (schema 4): `bill` (name, amount, frequency, next due, day of month, account, category) (`set_aside` is no longer used); `txn` gains `bill_id`. Payday cycle and date are settings (default monthly on the 1st).

- [x] BL-1 Payday and bill dates follow `04-calculations.md`, including short months
- [x] BL-2 Paying a bill records an expense and moves its due date; undo reverses both
- [x] BL-3 Paying a different amount can update the bill
- [x] BL-4 The daily amount holds back bills, card dues, what you owe and goal money
- [x] BL-5 Paying a bill does not change today's amount
- [x] BL-6 Home shows what is left today, and bills due within a week with a Paid button
- [x] BL-7 A breakdown explains the amount line by line
- [x] BL-8 "Can I afford it?" shows the daily amount after a purchase
- [x] BL-9 Over today's amount, Home says so and shows the amount for the remaining days
