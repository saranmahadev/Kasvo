# Calculations

## Money
Integer minor units. Formatting uses the currency symbol and digit grouping (Indian grouping for INR: `₹1,23,456.50`); zero paise are omitted.

## Equal split
`total / n` rounded down; the leftover minor units go one each to the first people, so shares always add up to the total.

## Safe to spend
- `free = spendable balances − bills due before payday − card dues − set aside`
- `days` = days from today (included) to payday (excluded), at least 1.
- `daily = (free + spent today) / days`, rounded down to a whole unit of the currency, not below 0.
- `left today = daily − spent today` (may be negative: over today's amount).

`spent today` is added back because the balances already reflect it. Money owed to you and savings are never counted. The sample figures on the design boards are illustrative and do not follow this add-back.
