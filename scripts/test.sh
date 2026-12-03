#!/bin/sh
# Runs the unit tests on the iPhone 17 simulator.
# Full output goes to build/test.log; only a summary is printed.
cd "$(dirname "$0")/.." || exit 1
mkdir -p build
# A destination given by name is looked for on the newest iOS installed. Xcode 26 and
# Xcode 27 both come with an iPhone 17 simulator.
xcodebuild test \
  -project Metronome.xcodeproj \
  -scheme Metronome \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath build/DerivedData \
  "$@" > build/test.log 2>&1
status=$?
grep -E 'error:|warning:|✘|recorded an issue|Test run with|\*\* TEST|\*\* BUILD' build/test.log \
  | grep -v 'not stripping binary' | tail -40
exit $status
