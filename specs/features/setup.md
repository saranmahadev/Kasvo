# Setup

Boards: `Main` (loading), `Onboard1`–`3`, `SetupStart`, `SetupCurrency`, `SetupAccounts`, `SetupBills`, `SetupSave`, `Ready`.

Flow: three intro pages → start (set up, restore a backup, or explore with sample data; a bank CSV is imported from Settings after setup, because it cannot give starting balances) → currency and payday → accounts → bills → set aside → PIN → ready. The board's goals step is left out: everything it would choose is already on Home.

- [x] SET-1 A new install shows the intro, which can be skipped
- [x] SET-2 Setup saves currency, payday, accounts, bills and set-aside, and each step after accounts can be skipped
- [x] SET-3 Closing the app part-way resumes at the same step
- [x] SET-4 Sample data can be explored and erased
- [x] SET-5 A loading screen shows while the data is opened, and says if it cannot be
