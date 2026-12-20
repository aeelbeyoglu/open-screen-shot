#!/bin/bash
set -euo pipefail

: "${DEVELOPER_ID_APPLICATION:?Set the Developer ID Application signing identity}"
app="$(realpath "${1:?Pass the path to the notarized Open Screen Shot.app}")"
cd "$(dirname "$0")/.."
info="$app/Contents/Info.plist"
bundle="$(plutil -extract CFBundleIdentifier raw "$info")"
version="$(plutil -extract CFBundleShortVersionString raw "$info")"
arch="$(lipo -archs "$app/Contents/MacOS/Open Screen Shot")"
if [[ "$bundle" != com.elbeyoglu.opencleanshot || "$arch" != arm64 || ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected an Apple silicon release of Open Screen Shot with a three-part version." >&2
    exit 1
fi
name="Open-Screen-Shot-$version-$arch.dmg"
if [[ -e "dist/$name" || -e "dist/$name.sha256" ]]; then
    echo "A release with that name already exists in dist." >&2
    exit 1
fi

codesign --verify --deep --strict "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=2 "$app"

# Set Finder's layout on the volume before signing the compressed disk image.
mkdir -p .build dist
work="$(mktemp -d "$PWD/.build/dmg.XXXXXXXX")"
image="$work/$name"
uv run --locked --script scripts/dmg-layout.py "$app" "$image"

codesign --sign "$DEVELOPER_ID_APPLICATION" --timestamp --identifier "$bundle.dmg" "$image"
scripts/notarize.sh "$image"
scripts/verify-dmg.sh "$image" --check-layout
mv "$image" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
echo "Ready to distribute dist/$name and dist/$name.sha256"
