#!/bin/bash
set -euo pipefail

# Submit a signed app or disk image. Only the app needs an upload archive.
target="${1:?Pass a signed .app or .dmg}"
codesign --verify --strict --deep "$target"
if ! codesign -dv --verbose=2 "$target" 2>&1 | grep '^Authority=Developer ID Application:'; then
    echo "A Developer ID Application signature is required." >&2
    exit 1
fi
if [[ -n ${NOTARY_PROFILE:-} ]]; then
    auth=(--keychain-profile "$NOTARY_PROFILE")
else
    auth=(--key "${APPLE_API_KEY:?Set the path to the .p8 key}"
          --key-id "${APPLE_API_KEY_ID:?Set the App Store Connect key ID}"
          --issuer "${APPLE_API_ISSUER:?Set the team issuer ID}")
fi

case "$target" in
    *.app)
        archive="$target.zip"
        ditto -c -k --keepParent "$target" "$archive"
        ;;
    *.dmg) archive="$target" ;;
    *) echo "Expected a signed .app or .dmg" >&2; exit 2 ;;
esac

echo "Submitting $(basename "$archive") to Apple"
receipt="$target.notary.plist"
xcrun notarytool submit "$archive" "${auth[@]}" --wait --no-progress --output-format plist > "$receipt"
result="$(plutil -extract status raw "$receipt")"
echo "Notarization $(plutil -extract id raw "$receipt") — $result"
if [[ "$result" != Accepted ]]; then
    echo "See the submission log with xcrun notarytool log before retrying." >&2
    exit 1
fi
xcrun stapler staple "$target"
xcrun stapler validate "$target"
