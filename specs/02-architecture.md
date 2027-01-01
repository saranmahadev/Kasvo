# Architecture and dependencies

Flutter, Android first. Feature-first `lib/`; pure domain; repositories over Drift; injected clock and ids; device APIs behind interfaces with fakes.

## Dependencies and why
| Package | Why |
|---|---|
| material_ui | Material widgets, as in the sibling projects |
| drift | typed SQL, migrations |
| sqlite3 (hook `source: sqlite3mc`) | encryption at rest |
| path, path_provider | database file location |
| flutter_secure_storage | database key in the Android Keystore |
| drift_dev, build_runner (dev) | Drift code generation |
| flutter_lints (dev) | lints |
| cryptography | PBKDF2 for the PIN, AES-GCM for backups; pure Dart |

Device features (share sheet, later files and reminders) go through `lib/platform/device.dart` to `MainActivity.kt`, so no package or permission is added for them.

## End-to-end tests

`integration_test/` drives the whole app on the Linux desktop target with the
real encrypted database and key storage; `scripts/e2e.sh` runs it (the built
app is run directly, with Mesa's `softpipe` renderer, for headless machines). Device
features are faked. `linux/` exists only for these tests and is not released.
`integration_test` (Flutter SDK) is a development dependency for them.

`assets/backgrounds.json` holds the 36 card backgrounds as a small subset of
SVG, drawn by `lib/profile/background.dart`; no SVG package is needed.
