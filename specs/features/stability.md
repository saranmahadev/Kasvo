# Stability for 1.0.0

Purpose: what a first-time user can trip over must not lose money, data or
trust. Found by a beginner-user audit; each item has a scenario test.

## Acceptance criteria

Money and data
- [x] STAB-1 Checking a balance keeps its sign: saving it unchanged changes nothing, and it can be below zero
- [x] STAB-2 Hiding an account asks first, can be undone and restored, and nothing is paid from a hidden account
- [x] STAB-3 Tapping twice pays, repeats or creates once
- [x] STAB-4 A split leaves you out when you say you are not part of it, whoever paid
- [x] STAB-5 An expense cannot be edited below what was refunded
- [x] STAB-6 Deleting and restoring an expense leaves a refund deleted earlier deleted
- [x] STAB-7 Editing keeps the original foreign price, tags and place
- [x] STAB-8 Editing a bill without changing its date keeps its day of the month
- [x] STAB-9 Removing a category asks first and moves bills and templates too
- [x] STAB-10 Erasing everything from the lock screen asks first
- [x] STAB-11 Changing the currency warns that amounts are not converted
- [x] STAB-12 Erasing keeps the language, theme and sound choices
- [x] STAB-13 A person can be renamed, and removed when settled

First run and daily use
- [x] STAB-14 Setup steps can be gone back to without creating things twice
- [x] STAB-15 Setup never drops what was typed: it reads ₹, Rs and /-, or says which box it cannot read
- [x] STAB-16 Money kept aside is named where it shows, and releasing it asks first
- [x] STAB-17 With nothing to spend yet, Home asks for money or salary and does not call it overspending
- [x] STAB-18 On a small phone the amount, account and Save are usable, also with the keyboard up
- [x] STAB-19 Labels are not cut off on small phones, with large text or in Tamil
- [x] STAB-20 Counts read correctly for one, and a bill without a day asks for it
- [x] STAB-21 The month review starts on the last month in its first days and compares only with a month that has data

Bringing data in, and coming back
- [ ] STAB-22 A bank CSV with lines above the header, a Dr/Cr column or Rs. amounts is read correctly
- [ ] STAB-23 Importing rows from before the account was added leaves its balance as entered, and can be undone
- [x] STAB-24 Check-in reminders continue for two months without opening the app
