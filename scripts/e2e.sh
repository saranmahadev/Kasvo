#!/usr/bin/env bash
# End-to-end tests of the whole app on the Linux desktop target, which exists
# only for this. Needs GTK, libsecret, gnome-keyring, dbus and Xvfb.
set -euo pipefail
cd "$(dirname "$0")/.."
export HOME_E2E="$(mktemp -d)"
trap 'rm -rf "$HOME_E2E"' EXIT
XDG_DATA_HOME="$HOME_E2E" xvfb-run -a dbus-run-session -- bash -c '
  echo -n e2e | gnome-keyring-daemon --unlock --components=secrets >/dev/null
  flutter test integration_test -d linux "$@"
' e2e "$@"
