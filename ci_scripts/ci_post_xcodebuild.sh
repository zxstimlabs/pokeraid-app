#!/bin/sh
# Xcode Cloud runs this after each xcodebuild command, with its exit code in CI_XCODEBUILD_EXIT_CODE.
. "$(dirname "$0")/kit.sh"

# An archive signed for TestFlight: the notes for testers. Missing notes don't fail the build.
if [ "${CI_XCODEBUILD_EXIT_CODE:-1}" = 0 ] && [ -d "${CI_APP_STORE_SIGNED_APP_PATH:-}" ]; then
    write_what_to_test || log "Couldn't write What to Test."
fi
run_hook after_xcodebuild
