# Calculations

## Money
Integer minor units. Formatting uses the currency symbol and digit grouping (Indian grouping for INR: `₹1,23,456.50`); zero paise are omitted.

## Equal split
`total / n` rounded down; the leftover minor units go one each to the first people, so shares always add up to the total.

## Safe to spend
- `free = spendable balances − bills due before payday − card dues − what you owe people − set aside`
- `days` = days from today (included) to payday (excluded), at least 1.
- `daily = (free + spent today) / days`, rounded down to a whole unit of the currency, not below 0.
- `left today = daily − spent today` (may be negative: over today's amount).

`spent today` is your share of today's expenses, less refunds, leaving out bill payments (already held back) and categories set not to count. It is added back because the balances already reflect it. Money owed to you and savings are never counted. The sample figures on the design boards are illustrative and do not follow this add-back.

## Payday
The next payday is strictly after today. Monthly keeps the day of the month (the last day when a month is shorter); weekly and two-weekly step from the date given; irregular income plans 30 days ahead.

## Recurring bills
Weekly, monthly or yearly from the due date; monthly and yearly keep the day, clamped to the month's end. Every unpaid occurrence before payday is held back, overdue ones included.

## Cards and loans
- Instalment: `P·r·(1+r)^n / ((1+r)^n − 1)` in whole numbers, to the nearest rupee; `r` is a twelfth of the yearly rate.
- Month interest: outstanding × rate ÷ 12, to the paisa.
- Statement due: owed on the statement date − unbilled instalments − paid since.

## Goals and net worth
- Deposit: compounded each full quarter, simple for days left over, stops at maturity.
- Goal money in spendable accounts is added to set-asides.
- Net worth: bank and cash + deposits + assets + owed to you − you owe − cards − loans.

## Reports
- Spending is the same figure Activity counts: your share less refunds, plus fees and interest.
- Still free: came in − spent − loan principal − saved to goals.

## Currencies
- An entry on a foreign account stores its home value when saved; spending uses that, scaled by your share.
- Balances of foreign accounts are shown in their currency and converted at the latest typed rate for net worth.
