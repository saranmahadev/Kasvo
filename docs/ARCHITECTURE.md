# How Kasvo is built

A map of the code. The *why* is in `specs/`; the process is in `PROCESS.md`.

```
 main.dart ─ key store, encrypted database
     │
 KasvoApp ── light and dark themes
     │
 AppShell ── Home · Activity · (+) · Shared · Money
     │
 screens ──► repositories ──► Drift (AppDatabase, SQLite3 Multiple Ciphers)
         ──► seams (lock, reminders, files): interface + fake in test/
```

| Layer | Where | Owns |
|---|---|---|
| Domain | `lib/domain/` | `Money`, split and safe-to-spend calculations. No Flutter, no I/O. |
| Data | `lib/data/` | `AppDatabase` (tables, additive migrations), `KeyStore`, `Ledger` and its planning and insight extensions, CSV and backup. |
| Platform | `lib/platform/`, `android/` | `Device`: one method channel to Kotlin; widget, tile and notifications. |
| Design | `lib/design/` | `KasvoTokens` (ThemeExtension), `kasvoTheme`, shared widgets. |
| App | `lib/app/`, `lib/shell/` | Start-up wiring, the shell. |
| Features | `lib/home/`, `lib/activity/`, ... | One folder per feature; screens take their dependencies in the constructor. |

## Tests

| Where | What |
|---|---|
| `test/domain` | Pure calculation tests |
| `test/data` | A real database file: unreadable without the key |
| `test/design`, `test/shell` | Theme and widget tests |
| `test/tool` | Manifest guard, release setup |
| `test/<feature>` | Each feature's criteria, mostly through the screens |
