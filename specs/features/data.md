# Your data

Boards: `Import`, `MapColumns`, `ImportDone`, `Export`, `Restore`.

- **CSV export** lists transactions and payments between you and people. Text cells that a spreadsheet would run as a formula get a leading quote.
- **CSV import** is for bank statements: one chosen account, columns mapped by hand with a guess from the headers; money out is an expense, money in is income; transfer rows are skipped. It is not a restore.
- **Backup** holds every table, encrypted with AES-256-GCM under a key derived from your passphrase (PBKDF2-SHA256, 600,000 rounds). The app lock PIN is not included.
- Files are chosen with Android's own picker, so no storage permission is needed.

- [x] DAT-1 CSV text reads and writes quotes, commas, semicolons and line breaks
- [x] DAT-2 Export holds every transaction and payment, and is safe to open in a spreadsheet
- [x] DAT-3 Import maps columns and reads the common date formats and debit/credit columns
- [x] DAT-4 Rows already recorded are skipped as duplicates, and an import can be undone
- [x] DAT-5 A backup restores everything on a new install
- [x] DAT-6 A wrong passphrase or damaged file changes nothing
- [x] DAT-7 Everything can be deleted after confirming
- [?] DAT-8 The file picker saves and opens files on a real phone
