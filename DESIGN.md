---
name: open-screen-shot-design
description: Design and review the Open Screen Shot Mac app, installer, website, guides and product screenshots. Use this when changing controls, interactions, layout, copy or brand assets.
metadata:
  version: "1.6.0"
---

# Design for Open Screen Shot

Someone is halfway through a conversation. They need to show a colleague where to click, cover an email address and paste the result. They should be able to do all three without losing their place.

**Keep the image steady. Make the next action obvious. Say what happens to the original.**

## Start with the task

1. Name the last thing the person was doing and where they want to return. A preview should leave their typing focus alone. An editor should put focus on the canvas.
2. Choose one primary action. Use Capture in the picker, Done in the editor and Download on the website. Keep alternatives visible with less emphasis.
3. Identify what can change. A tool can change the cursor, guidance and available settings. It must keep the image under the pointer at the same position and scale.
4. Check the result outside the interface. Paste the image, reopen the project or follow the published instructions. A successful click alone proves very little.

## Identity

Write **Open Screen Shot** as three words. Use **Next Yazılım Teknoloji Anonim Şirketi** where publisher attribution belongs.

| Use | Source | Treatment |
| --- | --- | --- |
| App icon | `Resources/OpenScreenShot.icon` and `Resources/OpenScreenShot.png` | Preserve the layered, colorful glass artwork and its silhouette. |
| Menu bar | `Sources/OpenScreenShot/CaptureMark.swift` | Draw the two opposing corners at 16 pt. Keep the high-contrast variant legible over a changing desktop. |
| Site and guides | `website/public/images/` | Use the exported icon and matching day and night landscapes. Keep the subject clear of labels and arrows. |
| Product demonstrations | `docs/images/annotate-light.webp` and `annotate-dark.webp` | Capture the running AppKit view with disposable content. Match the same crop and marks across appearances. |

The color in the icon and the user's image carries the personality. Leave working surfaces neutral. A familiar arrow, corner handle or numbered step earns its place by explaining something.

## Finder installer

Show the installation gesture in one glance. The app rests on the left ice shelf and a single dark arrow points to Applications on the right. Keep the alpine sunrise softer than the app icon. Finder supplies both interactive items, their labels, the shortcut badge and the window controls.

Keep `Resources/Installer.svg` and `scripts/dmg-layout.py` aligned. The artwork is 560 × 350 pt below the title bar. Center the 128 pt icons at (152, 175) and (408, 175) from the top left. Leave quiet water beneath the shelves for 15 pt labels. Reserve the bottom 28 pt for users who show the path bar.

Follow `docs/RELEASING.md` to preview the mounted DMG at actual size. Check both icons land on their shelves, the arrow stays clear and only the app and Applications appear in the opening view.

## Mac foundations

Use AppKit. Start with `Controls.swift` for common actions, labels, stacks and panels. The editor's buttons, swatches and resize form live in `EditorControls.swift`. Find tool-specific menus in `EditorStyles.swift`. Reuse the component when the behavior matches.

| Role | Value | How to apply it |
| --- | --- | --- |
| Text | System font, 13 pt regular or medium | Use semibold for the primary action. Keep hints and measurements at 12 pt. Use monospaced digits for changing values. |
| Icons | SF Symbols and drawn tool glyphs | Center 12–16 pt glyphs in the editor. Use 13 pt beside action labels. Center the icon and label together with a 6 pt gap. |
| Spacing | 4, 8, 12, 16, 24 pt | Space related controls tightly. Give groups more space. Align bars to a 16 pt inset. |
| Hit areas | 36 × 24 pt editor segments and 36 × 26 pt utility buttons | Keep the hit area larger than the glyph. Leave dimensions unchanged on hover and press. |
| Corners | 12 pt radius on editor groups, 18 pt on the floating capture bar | Use a rounded selection inside the capsule. Preserve the system window shape and all four corners of the image. |
| Text and boundaries | `.labelColor`, `.secondaryLabelColor`, `.separatorColor` | Resolve against the active appearance. Use a hairline between functional regions. |
| Primary action | `.captureAction`, black on light surfaces and white on dark surfaces | Use for Capture. The image editor uses blue for Done and the active tool. |
| Active tool | White glyph on `.annotationBlue` | Keep selection visible on hover. Expose the selected state and spell out the tool name. |
| Decorative accent | `.captureAccentInk` | Use sparingly for illustrations such as the empty history icon. |
| Workspace | `.editorWorkspace` | Keep this neutral surround outside the capture. Give the image at least 16 pt of breathing room when fitted. |

Use dynamic colors for the interface and fixed sRGB values for marks. Switching appearances must leave exported pixels unchanged. Show the current color in a single swatch. Open the palette for presets. The custom color well opens the system picker.

## Liquid Glass on Mac

Follow Apple's [Liquid Glass guidance](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass). Glass belongs to the controls. Keep the image, annotation ink, selection outlines, text fields and reading surfaces independent of the material.

- Use `ControlSurface.group` for controls that work together. Each group shares one [NSGlassEffectView](https://developer.apple.com/documentation/appkit/nsglasseffectview) with the regular style. Place related groups in `ControlSurface.toolbar` so AppKit can render them together. Keep space between groups.
- Use plain buttons and separators inside a group. Use `ActionButton.glass()` for standalone actions outside the editor. Use `.primary()` for the default action when Return should activate it. Keep other keyboard commands available.
- Let the system resolve highlights, contrast and transparency. Avoid simulated shine, manually stacked blur and glass behind every icon. Check a bright desktop, a dark desktop and Reduce Transparency.
- Build with the macOS 26 SDK and Swift 6.2 or later for the native material. On macOS 15, use rounded buttons, plain tool groups and an opaque or vibrancy-backed floating bar. Keep the same labels, shortcuts, hit areas and order in both paths.

## Compose the editor

The editor opens at up to 990 × 818 pt, including its title bar. Check it at 805 × 410 pt and on a wide display. Keep both bars fixed while the image and background inspector scroll independently.

| Region | Contents | Behavior |
| --- | --- | --- |
| Title bar, 52 pt | Window controls, Crop & Resize, Add screenshot and Add background. A 12-tool strip, contextual controls, Save as and Done follow. | Keep drawing tools in place when style controls change. Use blue for selection and Done. Crop mode replaces the strip with crop controls, Cancel and Crop. |
| Canvas | The complete image at Fit, centered on a neutral background | Keep small captures at actual size. Follow window resizing in Fit. Preserve the viewed detail during manual zoom. Draw transparency checks inside image bounds only. |
| Background inspector, 250 pt | Presets, gradients, wallpapers, solid colors and framing | Keep added images and backgrounds editable. Derive a blurred backdrop from the flattened crop so covers also apply to the background. |
| Footer, 51 pt | Zoom menu on the left, Drag Me in the center, then Recognize Text, Share, Pin, Copy and Save Project on the right. | Show undo and redo after an edit. Place selection actions beside them. In crop mode, show snapping controls. |

Start with Arrow, blue ink and a 5 px stroke. Use the style controls for color, weight and arrowhead. Text shows font size and Step shows diameter. The redaction menu offers Pixelate, Blur and Cover. Reserve opaque black Cover for sensitive content. Use the percentage menu for zoom, output dimensions and Resize.

When a mark is selected, read its style from the mark itself. Changing one property preserves the others, including values from older projects. Draw selection edges against both light and dark content. Show a handle only where dragging works. Keep handles and focus outlines out of the export.

## Interactions

- **Pointer.** Show hover feedback immediately. A press can scale the face to 0.97 without moving its hit area. A drag tracks the pointer directly. Escape restores the state before the drag.
- **Keyboard.** Apply changes immediately. Show the shortcut alongside each tool name on hover. Keep single-letter shortcuts local to the canvas. Text fields retain their usual editing keys.
- **Focus.** Use native buttons, menus, color wells and fields. Provide a meaningful accessible name, a visible focus ring and a second cue for every color-coded state. Keep every command reachable without discovering a hover effect.
- **Motion.** Reserve transitions for changes that need explanation. On the web use `--ease-out` for entry and `--ease-move` for repositioning. A press takes 140 ms. The menu opens from its trigger in 180 ms and closes in 100 ms. Animate transform and opacity only. Remove movement for reduced motion and skip transitions for keyboard use.

## Words and consequences

Use a verb and the object it affects. An ellipsis means the user has another choice to make. Keep the hint short enough to read while looking at the image. Prefer “Drag to draw” or “Click to number a step.”

| Label | Promise |
| --- | --- |
| Copy | Put the flattened image on the clipboard. |
| Recognize Text | Review detected text and QR contents before copying anything. |
| Save as... | Choose a location for a flattened PNG or JPEG. |
| Save Project… | Retain editable marks **and the original pixels under covers**. Warn before writing. |
| Done | Keep the flattened revision and return to the preview. |
| Private Capture | Skip history and automatic delivery. Explain that explicit saves and copies can persist. |

For destructive choices, name what will be lost and offer Cancel. Explain the limits of an opaque cover before committing. An earlier export or clipboard copy can still contain sensitive content. Use fictional data in examples.

## Liquid Glass on the website

The Mac app uses AppKit. The site expresses the same hierarchy in CSS. The photograph stays sharp, the controls float above it and one filled action tells the reader what to do next. Keep article text, legal pages, card bodies, form fields and the image inside a selection on their own surfaces.

| Purpose | Mac | Web | Example |
| --- | --- | --- | --- |
| One control group | `ControlSurface.group` | `.glass` on the parent | Header, capture dock, carousel arrows, guide filters |
| Controls on a busy image | Floating capture bar | `.glass-hud` with white text | Dimensions, recording time, Annotate |
| Secondary action | Borderless button in a group | `.glass-choice` and `.press` | Theme, next feature, topic filter |
| Selected item | Neutral fill and circular edge | `aria-current` or `aria-pressed` on a choice | Active link, selected tool or topic |
| Primary action | Filled `.primary()` | `.glass-action` and `.press` | Download for Mac, Copy text |

Use `AnnotationTools.tsx` for illustrated editor toolbars. Preserve the red ink swatch, outlined Arrow selection and a separate Copy action. Base the number of visible symbols on the illustration's width. For a real capture, use the paired AppKit screenshots.

### Material and color

Reuse `website/src/app/globals.css`. Its light and dark tokens are the source of truth. Follow the system theme until the reader chooses an override.

| Role | Light | Dark |
| --- | --- | --- |
| Page `--paper` | `#fafaf9` | `#101114` |
| Raised surface `--surface` | `#ffffff` | `#1b1d22` |
| Inset section `--sub` | `#f1f2f3` | `#17191e` |
| Main text `--ink` | `#17191d` | `#fafafa` |
| Secondary text `--muted` | `#575d66` | `#acb1ba` |
| Primary fill, focus and selected icons `--action` | `#000000` | `#ffffff` |
| Primary label and icon `--on-action` | `#ffffff` | `#000000` |
| Links and decorative details `--accent` | `#ae1161` | `#ffa0d0` |
| Selected fill `--selection` | 16% black over `--surface` | 16% white over `--surface` |
| Group tint `--glass` | White at 72% | `#1d2028` at 76% |
| Annotation ink `--color-annotation` | `#ff3d36` | `#ff3d36` |

- Use white text on black for the primary button. Reverse the pair on dark surfaces, including floating controls over a photo. On hover, mix 8% of the label color into the fill. Give selections a lighter touch with a neutral fill and visible edge.
- Keep pink for links and small decorative details. Preserve the multicolor app icon, red annotation ink and red recording indicators.
- Use one backdrop per group. Reuse `--glass-rim`, `--glass-light` and `--glass-shadow` for the edge and depth. Inside the group, use flat hover and selection fills. Standalone buttons can combine `.glass` with `.glass-choice`.
- The default is an opaque surface. Where supported, apply 18 px backdrop blur and 165% saturation. The fixed navigation and open menu use the surface color at 94% so headings remain legible as they pass behind the controls. A dark overlay uses `#0e121a` at 72%.
- With reduced transparency, increased contrast or forced colors, remove backdrop filters and provide solid surfaces and visible outlines. Keep active controls identifiable by shape, label and state. Check keyboard focus independently of selection.

### Sizing and interaction

Keep interactive targets at least 44 px in the floating controls. The capture dock has a 6 px inset and 54 px tools, reduced to 50 px on phones. Single rows use a capsule. A wrapped group uses a rounded rectangle with enough space for the labels to fit.

Use one `.glass-selected` marker behind the dock's real buttons. It moves for 200 ms with `--ease-move`. Update the pressed state and focus immediately. With keyboard input or reduced motion, place the marker directly. The selected tool and the hover treatment must remain distinct.

### Website and guide layout

Use Geist for reading and Lucide icons at 1.7 stroke width. Reuse `section-wrap` and `section-heading` for product sections, `editorial-wrap` and `editorial-title` for articles. The shared container is 1088 px wide with 24 px gutters, dropping to 20 px on phones.

Lead a guide with the outcome and the shortest reproducible steps. Show the exact menu label or shortcut. Use the existing split featured guide and cover components. Keep headings in reading order when columns stack. Allow long code and tables to scroll locally. Preserve visible focus below the fixed header.

## Check before shipping

- Run `swift test`. Inspect both appearances with dark text, a bright photo and a small image. Switch tools, select a mark, undo, redo, resize and reopen a project. Check that the image never jumps when controls change.
- Try keyboard navigation, VoiceOver, Increase Contrast, Reduce Transparency and Reduce Motion. Test a cancelled action and an empty result. Check the pasted image for accidental handles, hidden data or altered colors.
- If the editor changes visually, refresh the paired AppKit screenshots used by the README and walkthrough. Use the same fixture for both.
- For site work, run `npm test`, `npm run build` and `npm run typecheck` in `website/`. Check narrow and wide layouts, both themes, an open menu over a headline and keyboard focus. In the Text demo, run `tests/browser/CaptureDemo.regression-1.test.mjs` with clipboard access denied.
- The site exports this file at `/design.md`. Edit the root guide once. Verify the exported file with `cmp ../DESIGN.md out/design.md` in `website/`.
