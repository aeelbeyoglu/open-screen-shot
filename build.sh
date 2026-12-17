#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
config="${CONFIGURATION:-release}"
if [[ $# == 0 ]]; then
    app="$PWD/dist/Open Screen Shot.app"
elif [[ $# == 2 && $1 == --distribution && -n $2 ]]; then
    : "${DEVELOPER_ID_APPLICATION:?Set the Developer ID Application signing identity}"
    config=release
    app="$2/Open Screen Shot.app"
    if [[ -e "$app" || -L "$app" ]]; then
        echo "Distribution builds need an empty staging directory." >&2
        exit 1
    fi
else
    echo "Usage: $0 [--distribution staging-directory]" >&2
    exit 2
fi
swift build -c "$config"
bin="$(swift build -c "$config" --show-bin-path)"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Resources/Info.plist "$app/Contents/Info.plist"
cp "$bin/OpenScreenShot" "$app/Contents/MacOS/Open Screen Shot"
if xcrun --find ictool >/dev/null 2>&1; then
    xcrun actool Resources/OpenScreenShot.icon --compile "$app/Contents/Resources" \
        --platform macosx --target-device mac --minimum-deployment-target 15.0 \
        --app-icon OpenScreenShot --output-partial-info-plist .build/IconInfo.plist \
        --output-format human-readable-text --warnings --errors
    plutil -insert CFBundleIconName -string OpenScreenShot "$app/Contents/Info.plist"
else
    # Swift 6 toolchains predating Icon Composer can use the default artwork.
    mkdir -p .build/OpenScreenShot.iconset
    swiftc -parse-as-library Resources/Icon.swift -o .build/make-icon
    .build/make-icon Resources/OpenScreenShot.png .build/OpenScreenShot.iconset
    iconutil -c icns .build/OpenScreenShot.iconset -o "$app/Contents/Resources/OpenScreenShot.icns"
fi
if [[ $# == 0 ]]; then
    # Preserve the development app's preferences and separate its permissions from releases.
    plutil -replace CFBundleIdentifier -string local.herdr.Framepin "$app/Contents/Info.plist"
    plutil -replace NSDesktopFolderUsageDescription -string "This development build stores capture history, recordings and settings beside the project on your Desktop." "$app/Contents/Info.plist"
    codesign --force --sign - --timestamp=none "$app"
else
    codesign --force --sign "$DEVELOPER_ID_APPLICATION" --options runtime --timestamp \
        --entitlements Resources/OpenScreenShot.entitlements "$app"
    codesign -dv --verbose=2 "$app" 2>&1 | grep '^Authority=Developer ID Application:'
fi
codesign --verify --deep --strict "$app"
echo "Built $app"
