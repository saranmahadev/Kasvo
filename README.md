# Kasvo

**Know what you really spent.**

Kasvo is an offline-first personal expense tracker for Android. It counts your share rather than the whole bill, and tells you what is safe to spend until payday. No account, no cloud, no network permission.

## Features

- Accounts, expenses, income, transfers, cards, loans and instalments
- Keypad quick entry, usuals, tags, places, sub-categories, receipt photos
- Shared expenses: your share, who owes whom, refunds
- Budgets, repeating money, a daily safe-to-spend amount
- Goals held inside your accounts, and net worth
- Profile card, streaks and 36 awards
- Reports, trends, calendar and PDF
- Widgets and reminders
- CSV in and out, encrypted backups, PIN and fingerprint lock
- English and Tamil; phone, foldable and tablet layouts
- Gentle sounds and haptics that answer your actions, each with its own switch

## Stack

Flutter (Android first), Drift on encrypted SQLite (SQLite3 Multiple Ciphers), pure-Dart calculations. See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`ROADMAP.md`](ROADMAP.md) and [`PROCESS.md`](PROCESS.md).

## Design

Boards for the 1.2 screens are in [`specs/design`](specs/design); tokens and rules in [`specs/01-design-system.md`](specs/01-design-system.md).

## Build

```bash
scripts/check.sh
flutter build apk --debug
```

End-to-end tests of the whole app: `scripts/e2e.sh` (Linux, needs GTK, libsecret,
gnome-keyring, dbus and Xvfb).

## Store and site

[`docs/store`](docs/store/README.md) has the Google Play listing and images, and how `site/` goes online at kasvo.saranmahadev.in.

## Release signing

Create a key once and keep it safe: an app signed with a different key cannot update the installed one.

```bash
keytool -genkeypair -v -keystore android/release.jks -alias kasvo -keyalg RSA -keysize 4096 -validity 10000
```

Put `storeFile=release.jks`, `storePassword`, `keyAlias` and `keyPassword` in `android/key.properties` (ignored by git). For the manual "Release build" workflow, set the secrets `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS` and `KEY_PASSWORD`. Without a key, release builds are debug-signed and are only for trying out.

## Licence

MIT. See [`LICENSE`](LICENSE).
