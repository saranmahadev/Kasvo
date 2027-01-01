#!/usr/bin/env bash
# Every check a commit must pass; CI runs the same file.
#   scripts/check.sh          format, analysis, tests, specs, manifest
#   scripts/check.sh --apk    and a release build with its permissions
set -euo pipefail
cd "$(dirname "$0")/.."

flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format --output=none --set-exit-if-changed lib test tool integration_test
flutter analyze
flutter test
dart run tool/check_manifest.dart
scripts/spec_check.sh

if [ "${1:-}" = --apk ]; then
  flutter build apk --release
  scripts/check_apk_permissions.sh build/app/outputs/flutter-apk/app-release.apk
fi
