#!/bin/sh
# Retakes every screenshot in docs/screenshots on a booted iOS simulator.
# Run from the project root:
#
#   sh tool/take_screenshots.sh <simulator-udid>
#
# `xcrun simctl list devices booted` shows the UDID.
set -e
device="$1"
[ -n "$device" ] || { echo "usage: sh tool/take_screenshots.sh <simulator-udid>"; exit 1; }

mkdir -p docs/screenshots
xcrun simctl status_bar "$device" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3

python3 tool/screenshot_server.py "$device" &
server=$!
trap 'kill $server 2>/dev/null; xcrun simctl status_bar "$device" clear' EXIT
sleep 1

shift
# Anything after the UDID goes to flutter test, e.g. --plain-name "dark mode".
flutter test integration_test/screenshots_test.dart -d "$device" "$@"
