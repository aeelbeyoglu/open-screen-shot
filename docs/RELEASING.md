# Release Open Screen Shot

Use an Apple silicon Mac with Xcode and [uv](https://docs.astral.sh/uv/). The DMG builder uses uv to run the locked Python dependencies for Finder layout. It needs no Finder automation permissions.

Set `DEVELOPER_ID_APPLICATION` to the Developer ID Application identity in your keychain. Set `NOTARY_PROFILE` to a stored `notarytool` profile, or set `APPLE_API_KEY` to the path of your App Store Connect team key along with `APPLE_API_KEY_ID` and `APPLE_API_ISSUER`. Keep credentials outside the checkout.

Update the version and build number in [Info.plist](../Resources/Info.plist) before each release. Match the version in [the website data](../website/src/data/product.ts) and the download links in the [README](../README.md). Run these commands from the repository root. The last two steps upload the signed app and disk image to Apple's notary service.

```sh
set -e
swift test
stage="$(mktemp -d "$PWD/.build/distribution.XXXXXXXX")"
./build.sh --distribution "$stage"
./scripts/notarize.sh "$stage/Open Screen Shot.app"
./scripts/make-dmg.sh "$stage/Open Screen Shot.app"
```

The packaging script validates both notarization tickets, checks the Finder layout and asks Gatekeeper to assess the mounted app before placing the DMG and its SHA-256 checksum in `dist/`. To repeat the checks, run `./scripts/verify-dmg.sh path/to/release.dmg --check-layout`. Omit `--check-layout` for older releases without artwork.

## Preview the installer

After building the app locally, use the same layout builder to create an unsigned preview without uploading anything to Apple. Choose an unused output filename.

```sh
uv run --locked --script scripts/dmg-layout.py "dist/Open Screen Shot.app" dist/installer-preview.dmg
open dist/installer-preview.dmg
```

Check the [installer design](../DESIGN.md#finder-installer) in Finder and eject the preview before packaging a release. Edit `Resources/Installer.svg` to change the scene. The builder renders the standard and Retina artwork together and stores the icon positions on the volume.

## Check and publish

1. Run `npm ci`, `npm test`, `npm run typecheck` and `npm run build` from `website/`. The tests check that the installer link and release notes match the native version.
2. Tag the tested commit as `v<version>`. Attach `Open-Screen-Shot-<version>-arm64.dmg` and its matching `.sha256` file to the GitHub release. Keep credentials, notarization receipts and local captures out of the release.
3. Verify the published checksum and download before deploying the [website](../website/README.md).

Keep the distribution bundle identifier stable across upgrades. The local build has a separate identifier for development permissions.
