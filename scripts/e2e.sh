#!/usr/bin/env bash
# End-to-end tests of the whole app on the Linux desktop target, which exists
# only for this. Needs GTK, libsecret, gnome-keyring, dbus and Xvfb.
#
# The test build is run directly and its report read: `flutter test -d linux`
# loses its connection to the app on a headless machine.
set -euo pipefail
cd "$(dirname "$0")/.."
home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT

flutter build linux --debug -t integration_test/journey_test.dart >/dev/null
app="$(echo build/linux/*/debug/bundle/kasvo)"

# Mesa's default JIT renderer can emit instructions a virtual CPU lacks, which
# crashes the app with SIGILL. softpipe is slower and does not.
GALLIUM_DRIVER=softpipe XDG_DATA_HOME="$home" LOG="$home/log" APP="$app" xvfb-run -a dbus-run-session -- bash -c '
  echo -n e2e | gnome-keyring-daemon --unlock --components=secrets >/dev/null
  "$APP" >"$LOG" 2>&1 &
  pid=$!
  # The app stays open after its tests, so wait for the last line.
  for _ in $(seq 900); do
    grep -qE "All tests passed|Some tests failed" "$LOG" && break
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
  done
  kill "$pid" 2>/dev/null || true
'

grep -E "^[0-9]{2}:[0-9]{2} |Exception|^Expected|^ *Actual" "$home/log" || cat "$home/log"
grep -q "All tests passed" "$home/log"
