# Kasvo

**Know what you really spent.**

Kasvo is an offline-first personal expense tracker for Android. It counts your share rather than the whole bill, and tells you what is safe to spend until payday. No account, no cloud, no network permission.

## Stack

Flutter (Android first), Drift on encrypted SQLite (SQLite3 Multiple Ciphers), pure-Dart calculations. See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`ROADMAP.md`](ROADMAP.md) and [`PROCESS.md`](PROCESS.md).

## Design

Light and dark screen boards are in [`specs/design`](specs/design); tokens and rules in [`specs/01-design-system.md`](specs/01-design-system.md).

## Build

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze && flutter test
flutter build apk --debug
```
