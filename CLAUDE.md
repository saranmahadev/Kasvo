# CLAUDE.md

Kasvo: offline-first Android personal expense tracker in Flutter. The workflow follows the sibling project Patty (`saranmahadev/Patty`): feature-first `lib/`, Drift on encrypted SQLite, injected clock and ids, seams with fakes, strict test-first. Read `PROCESS.md`, `docs/ARCHITECTURE.md` and the relevant `specs/` file before changing anything.

## Environment (cloud container)
```bash
export PATH=/opt/flutter/bin:$PATH ANDROID_HOME=/opt/android
git config --global --add safe.directory /opt/flutter   # once per container
```
- Flutter 3.50.4 and Android SDK 36 live in `/opt`. If missing, install Flutter from `storage.googleapis.com/flutter_infra_release/releases/` and SDK packages `platform-tools`, `platforms;android-36`, `build-tools;36.0.0` with `/opt/android/cmdline-tools/latest/bin/sdkmanager`.
- Maven Central can answer 429 during Gradle builds. Fix: `mkdir -p ~/.gradle/init.d && cp scripts/maven_mirror.init.gradle ~/.gradle/init.d/`, which reads Central through Google's mirror.

## Commands
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # Drift code (not committed)
dart format --set-exit-if-changed lib test tool
flutter analyze
flutter test
dart run tool/check_manifest.dart
scripts/spec_check.sh
flutter build apk --debug
```

## Rules
- Work on the session's `claude/...` branch only. No PR, merge or force-push unless asked.
- Loop: spec, then `test:` (red), then `feat:` (green); end commits with the attribution lines the session gives.
- Import Material from `package:material_ui/material_ui.dart`.
- Colours only from `KasvoTokens` (`context.tokens`); fixed colours only in `lib/design/tokens.dart` (and `Colors.transparent`).
- Money is an integer count of minor units (`Money`). Never `double`.
- Never add a network permission, analytics, ads or accounts. Do not mix `sqlite3_flutter_libs` with the sqlite3mc hook in `pubspec.yaml`.
- Never hard-code displayed numbers; never destructive migrations (bump `schemaVersion`, add `onUpgrade`).
- No `*.g.dart` in git. No financial advice: show what happened and what is left.
- A screen reads a date window, a page or a count, never every transaction to show a few.
- Dependencies need a reason in `specs/02-architecture.md`.

## State
See `ROADMAP.md` for phase status and `CHANGELOG.md` for releases.
