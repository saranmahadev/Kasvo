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
| Domain | `lib/domain/` | `Money`, split, safe-to-spend, streak and award rules. No Flutter, no I/O. |
| Data | `lib/data/` | `AppDatabase` (tables, additive migrations), `KeyStore`, `Ledger` (core in `ledger.dart`, accounts, categories, entries, people and suggestions under `ledger/`), one extension file per feature, CSV and backup. |
| Platform | `lib/platform/`, `android/` | `Device`: one method channel to Kotlin; widget, tile and notifications. |
| Design | `lib/design/` | `KasvoTokens` (ThemeExtension), `kasvoTheme`, shared widgets. |
| App | `lib/app/`, `lib/shell/` | Start-up wiring, the shell. |
| Features | `lib/home/`, `lib/activity/`, ... | One folder per feature; screens take their dependencies in the constructor. |

## Keeping it in shape
- A screen reads with `Watch`; give it `of:` when what it asks for can change.
- New queries get a look in `test/perf/`, which loads five years of entries.
- `scripts/check.sh` is the gate, `scripts/e2e.sh` runs the whole app.
- Removed features leave their tables and columns (see `specs/03-data-model.md`).

## Tests

| Where | What |
|---|---|
| `test/domain` | Pure calculation tests |
| `test/data` | A real database file: unreadable without the key |
| `test/design`, `test/shell` | Theme and widget tests |
| `test/tool` | Manifest guard, release setup |
| `test/perf` | Read times with five years of entries; no reload on redraw |
| `test/<feature>` | Each feature's criteria, mostly through the screens |
