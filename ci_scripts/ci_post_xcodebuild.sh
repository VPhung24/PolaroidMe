#!/bin/sh
# Xcode Cloud runs this after each xcodebuild action.
# For archived builds that go to App Store Connect, it writes the TestFlight
# "What to Test" notes from the commits since the last tag (or the last 10).
set -e

if [ "$CI_XCODEBUILD_ACTION" != "archive" ] || [ -z "$CI_APP_STORE_SIGNED_APP_PATH" ]; then
  exit 0
fi

cd "$CI_PRIMARY_REPOSITORY_PATH"
mkdir -p TestFlight

last_tag=$(git describe --tags --abbrev=0 2>/dev/null || true)
if [ -n "$last_tag" ]; then
  range="$last_tag..HEAD"
else
  range="-10"
fi

{
  echo "Build $CI_BUILD_NUMBER from ${CI_BRANCH:-$CI_COMMIT}"
  echo
  git log $range --no-merges --pretty=format:'- %s'
} | head -c 3900 > TestFlight/WhatToTest.en-US.txt

echo "Wrote TestFlight/WhatToTest.en-US.txt"
