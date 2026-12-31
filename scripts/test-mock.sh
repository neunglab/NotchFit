#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project NotchFit.xcodeproj -scheme NotchFit -configuration Debug \
  -derivedDataPath build/DerivedData -destination "platform=macOS,arch=$(uname -m)" build-for-testing
xcrun xctest build/DerivedData/Build/Products/Debug/NotchFitTests.xctest
