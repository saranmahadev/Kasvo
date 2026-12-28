# 0003: Features to add after comparing with Paisa

Status: planned, not built. Source of the comparison: Paisa's App Store listing, read in December 2026.

## In
Budgets, savings goals, credit cards, loans, fixed deposits and other assets, multiple currencies, separate books, charts, PDF reports, calendar, tags, places, sub-categories, templates, receipt photos, more widgets, languages, tablet and Apple platforms, milestones and seasonal touches, recurring income.

## Out, by the user's choice
Google Drive backup (including automatic backup); extra themes and colours; reordering Home or navigation.

## Constraints
- **No network.** Exchange rates and asset values are typed by the user, shown with their date.
- **A transaction keeps its rate.** Changing a rate never changes past totals.
- **Spending is counted once.** Instalments and card payments change what is due, not what was spent. Loan interest is spending; principal is not.
- **Milestones reward habits,** never an amount spent; no streak warnings; can be turned off.
- **Widgets sit outside the lock,** so amounts are hidden until the user allows them.
- **Receipts** come from the system camera or photo picker (no camera permission), are stored encrypted and included in backups.
- **Books** are separate encrypted databases under one PIN.
- **PDF** is drawn on the device with Android's PDF API (no new package, correct shaping of Indian scripts). It is not encrypted and the screen says so.
- **Translations** need review by a native speaker before release.
- **Apple platforms** cannot be built in the cloud container. The device channel and widgets need a Swift version.

## Open
- Which languages first. Proposal: English, Hindi, Tamil.
- Whether phase 18 happens, given the need for a Mac and a developer account.

Each phase gets its own `specs/features/` file with numbered criteria before any code.
