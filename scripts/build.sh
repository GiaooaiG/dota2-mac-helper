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

needs_xcodegen() {
    local pbxproj="DotaMacHelper.xcodeproj/project.pbxproj"
    if [[ ! -d "DotaMacHelper.xcodeproj" || ! -f "$pbxproj" || "project.yml" -nt "$pbxproj" ]]; then
        return 0
    fi
    local search_dirs=()
    local dir
    for dir in Sources Tests Resources; do
        [[ -d "$dir" ]] && search_dirs+=("$dir")
    done
    if [[ ${#search_dirs[@]} -gt 0 ]]; then
        local newer_entries
        newer_entries="$(find "${search_dirs[@]}" \
            \( -path "Resources/Info.plist" -o -path "Resources/DotaMacHelper.entitlements" \) -prune \
            -o -newer "$pbxproj" -print 2>/dev/null)"
        if [[ -n "$newer_entries" ]]; then
            return 0
        fi
    fi
    return 1
}

if needs_xcodegen; then
    if ! command -v xcodegen >/dev/null 2>&1; then
        echo "Error: xcodegen is required. Install with: brew install xcodegen" >&2
        exit 1
    fi
    echo "Generating DotaMacHelper.xcodeproj via xcodegen..."
    set +e
    XCODEGEN_LOG="$(xcodegen generate 2>&1)"
    XCODEGEN_STATUS=$?
    set -e
    printf '%s\n' "$XCODEGEN_LOG"
    if [[ "$XCODEGEN_STATUS" -ne 0 ]]; then
        exit "$XCODEGEN_STATUS"
    fi
    if printf '%s\n' "$XCODEGEN_LOG" | grep -qiE 'Unknown key|Warning:'; then
        echo "Error: xcodegen emitted warnings" >&2
        exit 1
    fi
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
HOST_ARCH="$(uname -m)"

verify_release_bundle() {
    local app_path="build/DerivedData/Build/Products/Release/DotaMacHelper.app"
    local bin_path="$app_path/Contents/MacOS/DotaMacHelper"
    local icon_path="$app_path/Contents/Resources/AppIcon.icns"
    local car_path="$app_path/Contents/Resources/Assets.car"
    local plist_path="$app_path/Contents/Info.plist"

    test -d "$app_path"
    test -x "$bin_path"
    ls -lh "$app_path/Contents/Resources/"

    if [[ ! -s "$icon_path" ]]; then
        echo "Error: Missing or empty $icon_path" >&2
        exit 1
    fi
    if [[ -s "$car_path" ]]; then
        local car_size
        car_size="$(stat -f%z "$car_path")"
        echo "Found compiled asset catalog: $car_path (${car_size} bytes)"
    else
        echo "Info: Assets.car not emitted in $app_path/Contents/Resources/"
    fi

    local icon_file
    icon_file="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$plist_path" 2>/dev/null || true)"
    echo "CFBundleIconFile=${icon_file}"
    if [[ "$icon_file" != "AppIcon" && "$icon_file" != "AppIcon.icns" ]]; then
        echo "Error: Expected CFBundleIconFile=AppIcon (or AppIcon.icns) in $plist_path, got '${icon_file}'" >&2
        exit 1
    fi

    local lipo_info
    lipo_info="$(lipo -info "$bin_path")"
    echo "$lipo_info"
    echo "$lipo_info" | grep -qw "arm64" || { echo "Error: Missing arm64 in lipo -info" >&2; exit 1; }
    echo "$lipo_info" | grep -qw "x86_64" || { echo "Error: Missing x86_64 in lipo -info" >&2; exit 1; }

    local file_info
    file_info="$(file "$bin_path")"
    echo "$file_info"
    echo "$file_info" | grep -qw "arm64" || { echo "Error: Missing arm64 in file output" >&2; exit 1; }
    echo "$file_info" | grep -qw "x86_64" || { echo "Error: Missing x86_64 in file output" >&2; exit 1; }

    codesign --verify --strict "$app_path"
}

case "$MODE" in
    debug)
        xcodebuild "${BASE_ARGS[@]}" \
            -configuration Debug \
            -destination "platform=macOS,arch=${HOST_ARCH}" \
            -derivedDataPath build/DerivedData \
            build \
            "${SIGN_ARGS[@]}"
        echo "Built: build/DerivedData/Build/Products/Debug/DotaMacHelper.app"
        ;;
    release)
        xcodebuild "${BASE_ARGS[@]}" \
            -configuration Release \
            -destination 'generic/platform=macOS' \
            -derivedDataPath build/DerivedData \
            build \
            "${SIGN_ARGS[@]}"
        verify_release_bundle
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
            -destination "platform=macOS,arch=${HOST_ARCH}" \
            test \
            "${TEST_SIGN_ARGS[@]}"
        ;;
esac
