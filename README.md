# Open Screen Shot · Mac screenshot tool and screen recorder

Open Screen Shot lives in the macOS menu bar. Capture an area or window, annotate the screenshot and paste it into a message. You can also copy text from images with OCR, pin a reference above other windows, or record and trim an MP4 video.

The native Swift and AppKit app works offline. Captures, editing and text recognition stay on your Mac. No account or cloud upload is required.

[**Download for Mac**](https://github.com/aeelbeyoglu/open-screen-shot/releases/download/v0.1.4/Open-Screen-Shot-0.1.4-arm64.dmg) · [Try the demo](https://open-screen-shot.com/) · [Release notes and checksum](https://github.com/aeelbeyoglu/open-screen-shot/releases/tag/v0.1.4)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/cover-dark.webp">
  <img src="docs/images/cover-light.webp" width="100%" alt="Open Screen Shot selecting a region of the Mac screen with a crosshair">
</picture>

## Install on macOS

The **0.1.4 beta** requires **Apple silicon and macOS 15 or later**. The app and disk image are signed with Developer ID and separately notarized by Apple.

1. Quit any earlier copy. Open the DMG, drag **Open Screen Shot** into **Applications** and eject the disk image.
2. Open **Open Screen Shot** from Applications. Look for the two colorful corners in the menu bar.
3. Press **Control + Shift + 4** and grant screen access when prompted. Drag to select an area, then click the preview to annotate it.

You can also choose **Open…** to edit a PNG or JPEG without granting screen access. Users upgrading from an earlier beta can keep their preferences, history and editable projects.

<details>
<summary>Verify the download</summary>

Download the DMG and its matching `.sha256` file from the same release. Run the following command in the directory containing both files.

```sh
shasum -a 256 -c Open-Screen-Shot-0.1.4-arm64.dmg.sha256
```

</details>

## Screenshot annotation, text recognition and screen recording

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/annotate-dark.webp">
  <img src="docs/images/annotate-light.webp" width="100%" alt="Open Screen Shot annotation editor with a numbered arrow pointing to a ridgeline and a second arrow pointing to the lake">
</picture>

| Task | How to do it |
|---|---|
| Take a screenshot | Choose **Capture Area** to freeze the screen. Drag the crosshair and release to capture. The size next to the cursor is in points. Use **Capture Previous Area** to take a fresh shot of the same region. |
| Capture a window or display | Choose **Capture Window** and click a window, or use **Capture Fullscreen** for the display under the pointer. |
| Adjust a selection | Choose **All-In-One**. Drag inside the selection to move it or drag a corner to resize it. Choose Image, Text or Video and press Return. |
| Annotate a screenshot | Click a preview. Draw arrows, highlights, text and numbered steps. Use an opaque cover for sensitive details, then copy or export the flattened image. |
| Copy text from an image | Choose **Capture Text (OCR)** from the menu or **Recognize Text** in the editor. Review or correct the result before copying. QR codes appear as plain text. |
| Pin an image | Choose **Pin to the Screen…** or pin a preview. Locked pins pass clicks through to windows beneath them. Choose **Unlock All Pins** to interact with them again. |
| Reuse a capture | Open **Capture History** to filter, edit, save, pin or remove recent items. Removing a history entry leaves independent exports intact. |
| Record your screen | Choose **Record Screen**, select an area, window or display, and choose whether to include microphone or computer audio. Pause or stop from the controls or menu. Set in and out points in the player to export a trimmed MP4. Dragging the original exports the full recording. |

Hover over the lower-left preview for quick actions. **Save** writes a PNG to your configured export folder or the Desktop. **Option-click Save** to choose the destination and format. Copying, saving or dragging an ordinary screenshot to another app closes the preview. Hold **Option** when dropping to keep it open. Choose **Restore Last Preview** in the menu to bring it back.

Hold **Option** in the menu to open or pin an image from the clipboard. **Capture Options** includes private capture and display selection. **Self-Timer** delays a fullscreen shot by 3, 5 or 10 seconds.

## Mac capture shortcuts

Hold **Control + Shift** and press a number. Settings offers two alternate shortcut groups and an Off option. If any key in a new group is already in use, Open Screen Shot cancels the change and keeps the menu available.

| Key | Action | Key | Action |
|---|---|---|---|
| 1 | Capture history | 5 | Window |
| 2 | Text or QR | 6 | Record screen |
| 3 | Display under the pointer | 7 | Private area |
| 4 | Area | 8 | Previous area |

- Before dragging, press **Space** to switch between area and window, **N** for dimensions and aspect lock, or **Escape** to cancel.
- While dragging in **Capture Area**, hold **Space** to move the selection, **Shift** to lock one axis, or **Option** to resize from the center. Release the mouse to capture. To fine-tune a selection with arrow keys before pressing **Return**, use **All-In-One**.

### Image editor in the source build

Click the canvas to focus it. Hover over a tool for its shortcut. The controls beside the drawing tools change with the tool or selected mark.

| Task | Keys and controls |
|---|---|
| Draw shapes | **R** Rectangle, **F** Filled Rectangle, **E** Ellipse, **L** Line, **A** Arrow. Hold **Shift** for squares, circles and 45° angles. |
| Draw and label | **D** Pen, **M** Highlighter, **G** rectangular highlight, **C** Step, **T** Text. Use **Shift + Return** for a new line. |
| Pan a zoomed image | Hold **Space** and drag. The lock next to Pen and Highlighter blocks accidental scrolling while drawing. Click it to allow scrolling. |
| Direct attention | **H** Spotlight. Choose a rectangle or ellipse, then adjust the surrounding shade. |
| Hide details | **X** Cover paints opaque black. **P** Pixelate and **U** Blur are visual effects. Use Cover for sensitive details. |
| Add an image | Choose **Add screenshot** to capture another area, press **I** to pick a file, drag an image onto the canvas or use **⌘V**. |
| Add a background | Press **B** for gradients, a wallpaper, a blurred background, a solid color or transparency. Adjust padding, inset, shadow, corners, aspect ratio and alignment. |
| Adjust a mark | **V** Select. Drag a handle to resize a shape or bend a curved arrow. Double-click text to edit it. Arrow keys move a mark by 1 pixel, or 10 with **Shift**. |
| Crop or rotate | **K** opens Crop & Resize. Drag a handle, enter dimensions or choose a ratio. Press **B** to adjust the background while cropping. **Return** applies the changes together and **Escape** cancels them. |
| Edit | **⌘D** Duplicate, **Delete** Remove, **⌘Z** Undo, **⇧⌘Z** Redo. Right-click a mark to change the stacking order. |
| Zoom and resize | **⌘−** Zoom out, **⌘+** Zoom in, **⌘0** Fit, **⌘1** Actual size. **⌘R** changes the export dimensions. |
| Finish | **⌘C** or **Return** copies the image. **⌘S** saves a flattened file. **⇧⌘S** saves an editable project. **Done** returns to the preview. |

Drag **Drag Me** into Finder or another app to export the current image. Dragging and using the macOS Share menu leave the editor open. Both deliver flattened pixels. The original can still be in History until you apply the edits with **Done**.

## Permissions and local data

Screen capture uses ScreenCaptureKit. Allow screen access when prompted, or enable Open Screen Shot in **System Settings → Privacy & Security → Screen & System Audio Recording**. Reopen the app if macOS requests it. Microphone access is requested only when you select narration. Computer audio for a window can include sound from other windows of the same app.

A build launched from this repository’s `dist/` directory stores data in the ignored `.framepin/` folder. If the checkout is on the Desktop, macOS may request folder access separately. A copy moved outside the checkout uses `~/Library/Application Support/Framepin/`. Each location keeps its own preferences and history.

| Location | Contents |
|---|---|
| `Recents/` | Screenshots and completed MP4s. Default retention is 24 hours with a 2 GB soft cap. Choose Off, 24 hours, 7 days or 30 days in Settings. |
| `Recovery/` | Recording segments awaiting finalization. A later launch can recover playable segments. A sudden interruption can lose an unfinished segment. |
| `Temporary/` | Private recordings and temporary exports. Cleared on orderly quit and the next launch. |
| `Preferences.json` | Shortcut group, capture settings, retention and export folder. |

**Private captures** skip history, automatic copying and automatic saving. Private screenshots stay in memory until you deliver them. Explicit saves and clipboard copies can persist outside the app.

**Editable projects retain the original and added images**, including pixels behind opaque covers. The updated editor reads version 1 projects and saves version 2. Use the updated app to reopen these files. Use **Save Project** for continued editing and **Save As** for a flattened PNG or JPEG. Review the exported image before sharing. Earlier exports and clipboard copies are unaffected. New projects use `.openscreenshot`. You can still open projects saved with earlier versions of the app.

## Build from source

Use Xcode with Swift 6 and the macOS 15 SDK or later. Build with Xcode 26 or later for native Liquid Glass controls on macOS 26 and newer. The app also runs on macOS 15 with standard AppKit controls. Run these commands from the repository root on an Apple silicon Mac.

```sh
./build.sh
open "dist/Open Screen Shot.app"
```

The development build uses an ad hoc signature and a separate bundle identifier. macOS may ask for permissions again after a rebuild.

Open [Package.swift](Package.swift) in Xcode. The [Swift sources](Sources/OpenScreenShot/) use AppKit, ScreenCaptureKit, Vision and AVFoundation. The [automated tests](Tests/OpenScreenShotTests/OpenScreenShotTests.swift) generate synthetic images and media, including test audio. They write UI snapshots to `.build/tests/`.

Use the [design guide](DESIGN.md) for Mac controls, keyboard behavior, product artwork and website styles. The website build also exports it at `/design.md`.

Edit the [layered app icon](Resources/OpenScreenShot.icon/) in Icon Composer. When changing the artwork, also export the default appearance to [OpenScreenShot.png](Resources/OpenScreenShot.png) for older Xcode versions and this README.

```sh
swift test
codesign --verify --deep --strict "dist/Open Screen Shot.app"
```

For [bug reports](https://github.com/aeelbeyoglu/open-screen-shot/issues), include your macOS version, display scaling and steps to reproduce with sample content. Keep personal captures and private project files out of reports.

For release builds, see [Signing and notarization](docs/RELEASING.md). The [Next.js website](website/README.md) builds separately.

[Privacy Policy](https://open-screen-shot.com/privacy) · [Terms of Use](https://open-screen-shot.com/terms) · [Report a security issue](SECURITY.md)
