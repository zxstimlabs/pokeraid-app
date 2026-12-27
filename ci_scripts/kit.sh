# Shared by the ci_*.sh scripts. It comes from zxstimlabs/xcode-cloud, copied by its install.sh:
# change it there and install it again, not here. The app's own settings are in ci.env.
KIT_VERSION=v1.0.0

set -eu

# Xcode Cloud runs the scripts from ci_scripts, which sits next to the Xcode project (or
# project.yml). Only ci_scripts is sure to be there: in a test run, the rest of the source may not.
CI_SCRIPTS_DIR=$(cd "$(dirname "$0")" && pwd)
PROJECT_DIR=$(dirname "$CI_SCRIPTS_DIR")

# Defaults, which ci.env may change.
XCODEGEN_VERSION=2.46.0
XCODEGEN_SHA256=4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806
SWIFT_TEST_PACKAGES=
WHAT_TO_TEST_COMMITS=10

if [ -f "$CI_SCRIPTS_DIR/ci.env" ]; then
    . "$CI_SCRIPTS_DIR/ci.env"
fi

log() {
    echo "[xcode-cloud $KIT_VERSION] $*"
}

# Runs a function ci.env defines for this step, if it does.
run_hook() {
    if command -v "$1" >/dev/null 2>&1; then
        log "Running $1 from ci.env"
        "$1"
    fi
}

# Makes the Xcode project from project.yml with XcodeGen, at the pinned version, checked against
# its checksum. Without a project.yml, the project is committed and there's nothing to do.
generate_project() {
    if [ ! -f "$PROJECT_DIR/project.yml" ]; then
        log "No project.yml here: using the committed project."
        return 0
    fi
    tools=${TMPDIR:-/tmp}/xcodegen-$XCODEGEN_VERSION
    if [ ! -x "$tools/xcodegen/bin/xcodegen" ]; then
        log "Installing XcodeGen $XCODEGEN_VERSION"
        rm -rf "$tools"
        mkdir -p "$tools"
        curl --fail --silent --show-error --location --retry 3 \
            --output "$tools/xcodegen.zip" \
            "https://github.com/yonaskolb/XcodeGen/releases/download/$XCODEGEN_VERSION/xcodegen.zip"
        if ! echo "$XCODEGEN_SHA256  $tools/xcodegen.zip" | shasum -a 256 --check --status; then
            log "XcodeGen's download doesn't match XCODEGEN_SHA256: stopping."
            exit 1
        fi
        unzip -q "$tools/xcodegen.zip" -d "$tools"
    fi
    log "Generating the project from project.yml"
    (cd "$PROJECT_DIR" && "$tools/xcodegen/bin/xcodegen" generate)
}

# Runs the tests of the Swift packages in SWIFT_TEST_PACKAGES on the Mac, where the source is.
# Xcode Cloud runs the app's tests where it may not be, so tests that read the repository's files
# (an app's string catalogs, for example) only work here.
test_packages() {
    for package in $SWIFT_TEST_PACKAGES; do
        log "Testing $package"
        (cd "$PROJECT_DIR/$package" && swift test)
    done
}

# TestFlight's "What to Test" for testers: the branch, the commit and the latest commits' subjects.
# Xcode Cloud clones only the latest commits, so it fetches more first, as Apple's example does.
write_what_to_test() {
    notes=$PROJECT_DIR/TestFlight
    mkdir -p "$notes"
    if [ "$(git -C "$PROJECT_DIR" rev-parse --is-shallow-repository)" = true ]; then
        git -C "$PROJECT_DIR" fetch --quiet --deepen "$WHAT_TO_TEST_COMMITS" || log "Couldn't fetch more commits."
    fi
    ref=${CI_BRANCH:-${CI_TAG:-${CI_PULL_REQUEST_SOURCE_BRANCH:-$(git -C "$PROJECT_DIR" rev-parse --abbrev-ref HEAD)}}}
    {
        echo "$ref · $(git -C "$PROJECT_DIR" rev-parse --short HEAD)"
        echo
        git -C "$PROJECT_DIR" log --no-merges -n "$WHAT_TO_TEST_COMMITS" --format='- %s'
    } > "$notes/WhatToTest.en-US.txt"
    log "What to Test:"
    cat "$notes/WhatToTest.en-US.txt"
}
