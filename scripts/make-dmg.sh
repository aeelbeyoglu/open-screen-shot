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

# Keep upload archives, receipts and the running development build off the volume.
mkdir -p .build dist
work="$(mktemp -d "$PWD/.build/dmg.XXXXXXXX")"
payload="$work/volume"
image="$work/$name"
mkdir "$payload"
ditto "$app" "$payload/Open Screen Shot.app"
ln -s /Applications "$payload/Applications"
cp "$app/Contents/Resources/OpenScreenShot.icns" "$payload/.VolumeIcon.icns"
xcrun SetFile -a C "$payload"
if diskutil image create from --help >/dev/null 2>&1; then
    diskutil image create from --format UDZO --volumeName "Open Screen Shot" "$payload" "$image"
else
    hdiutil create -format UDZO -fs HFS+ -volname "Open Screen Shot" -srcfolder "$payload" "$image"
fi

codesign --sign "$DEVELOPER_ID_APPLICATION" --timestamp --identifier "$bundle.dmg" "$image"
scripts/notarize.sh "$image"
scripts/verify-dmg.sh "$image"
mv "$image" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
echo "Ready to distribute dist/$name and dist/$name.sha256"
