#!/bin/sh
# Runs unit and UI tests on the iPhone simulator. Usage: scripts/test.sh [simulator name or id]
set -e
DEST="${1:-iPhone 18 Pro}"
case "$DEST" in *-*-*-*-*) D="id=$DEST" ;; *) D="platform=iOS Simulator,name=$DEST" ;; esac
xcodebuild test -project Peek.xcodeproj -scheme Peek -destination "$D"
