#!/bin/bash
set -euo pipefail

image="$(realpath "${1:?Pass the release DMG}")"
codesign --verify --strict "$image"
xcrun stapler validate "$image"
spctl --assess --type open --context context:primary-signature --verbose=2 "$image"

cd "$(dirname "$0")/.."
mkdir -p .build
mount="$(mktemp -d "$PWD/.build/verify.XXXXXXXX")"
if diskutil image attach --help >/dev/null 2>&1; then
    diskutil image attach --readOnly --nobrowse --mountPoint "$mount" "$image"
    trap 'diskutil eject "$mount" >/dev/null && rmdir "$mount"' EXIT
else
    hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$image"
    trap 'hdiutil detach "$mount" >/dev/null && rmdir "$mount"' EXIT
fi

app="$mount/Open Screen Shot.app"
info="$app/Contents/Info.plist"
test "$(diskutil info -plist "$mount" | plutil -extract VolumeName raw -)" = "Open Screen Shot"
test "$(readlink "$mount/Applications")" = /Applications
test "$(plutil -extract CFBundleIdentifier raw "$info")" = com.elbeyoglu.opencleanshot
for key in CFBundleDisplayName CFBundleName CFBundleExecutable; do
    test "$(plutil -extract "$key" raw "$info")" = "Open Screen Shot"
done
test -x "$app/Contents/MacOS/Open Screen Shot"
echo "Verified Open Screen Shot volume, app name and executable"
if [[ "${2:-}" == --check-layout ]]; then
    uv run --locked --script scripts/dmg-layout.py --verify "$mount"
fi
codesign --verify --deep --strict "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=2 "$app"
syspolicy_check distribution "$app"
