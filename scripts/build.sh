#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

usage() {
    echo "Usage: $0 [debug|release|test]" >&2
    exit 1
}

MODE="${1:-debug}"
if [[ $# -gt 1 ]]; then
    usage
fi

case "$MODE" in
    debug|release|test)
        ;;
    -h|--help)
        echo "Usage: $0 [debug|release|test]"
        exit 0
        ;;
    *)
        usage
        ;;
esac

if [[ ! -d "DotaMacHelper.xcodeproj" || "project.yml" -nt "DotaMacHelper.xcodeproj" ]]; then
    if ! command -v xcodegen >/dev/null 2>&1; then
        echo "Error: xcodegen is required. Install with: brew install xcodegen" >&2
        exit 1
    fi
    echo "Generating DotaMacHelper.xcodeproj via xcodegen..."
    xcodegen generate
fi

SIGN_ARGS=()
if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
    SIGN_ARGS+=(
        "DEVELOPMENT_TEAM=${DEVELOPMENT_TEAM}"
        "CODE_SIGN_STYLE=Automatic"
    )
    if [[ -n "${CODE_SIGN_IDENTITY:-}" ]]; then
        SIGN_ARGS+=("CODE_SIGN_IDENTITY=${CODE_SIGN_IDENTITY}")
    fi
else
    SIGN_ARGS+=("CODE_SIGN_IDENTITY=${CODE_SIGN_IDENTITY:--}")
fi

BASE_ARGS=(
    -project DotaMacHelper.xcodeproj
    -scheme DotaMacHelper
)

case "$MODE" in
    debug)
        xcodebuild "${BASE_ARGS[@]}" \
            -configuration Debug \
            -derivedDataPath build/DerivedData \
            build \
            "${SIGN_ARGS[@]}"
        echo "Built: build/DerivedData/Build/Products/Debug/DotaMacHelper.app"
        ;;
    release)
        xcodebuild "${BASE_ARGS[@]}" \
            -configuration Release \
            -derivedDataPath build/DerivedData \
            build \
            "${SIGN_ARGS[@]}"
        echo "Built: build/DerivedData/Build/Products/Release/DotaMacHelper.app"
        ;;
    test)
        swift test
        TEST_SIGN_ARGS=("${SIGN_ARGS[@]}")
        if [[ -z "${DEVELOPMENT_TEAM:-}" && "${CODE_SIGN_IDENTITY:--}" == "-" ]]; then
            TEST_SIGN_ARGS+=(
                "CODE_SIGNING_REQUIRED=NO"
                "ENABLE_HARDENED_RUNTIME=NO"
            )
        fi
        xcodebuild "${BASE_ARGS[@]}" \
            -configuration Debug \
            test \
            "${TEST_SIGN_ARGS[@]}"
        ;;
esac
