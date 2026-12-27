#!/bin/sh
# Xcode Cloud runs this before each xcodebuild command: CI_XCODEBUILD_ACTION says which.
. "$(dirname "$0")/kit.sh"

if [ "${CI_XCODEBUILD_ACTION:-}" = build-for-testing ]; then
    test_packages
fi
run_hook before_xcodebuild
