#!/bin/sh
# Xcode Cloud runs this after it clones the repository, before it resolves packages and builds.
. "$(dirname "$0")/kit.sh"

generate_project
run_hook after_clone
