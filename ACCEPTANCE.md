# Open Screen Shot acceptance tests

[Build instructions](README.md) · [Product requirements](PRD.md)

**0.1.2 beta** — All 24 Swift tests passed on Apple silicon with macOS 27.0.1. The release checks cover the display name and bundle identifier, new project files and both older extensions. Apple accepted the app and DMG separately. The mounted image passed the name, signature, notarization and Gatekeeper checks in [verify-dmg.sh](scripts/verify-dmg.sh).

**0.1.1 beta** — Tested on Apple silicon with macOS 27.0.1 and one built-in 2× display. All 23 automated tests passed, including image editing, flattened clipboard output, project round trips, OCR and QR, pins, history retention, promised files, video export and synthetic audio across a pause.

Live checks used a synthetic window for direct selection, cancellation, repeat at 1×, private capture, picker confirmation, window and display capture, OCR, and silent MP4 recording through pause, resume, stop, trim and history reload. The full matrix below remains open, including live audio inputs, permission recovery, multiple displays, macOS 15 and performance budgets.

Use synthetic data for each run. Record pass, fail or blocked, build hash, OS, hardware, settings and the resulting artifact for each case.

## Test setup

- Run P0 on an Apple silicon Mac with 16 GB of memory on macOS 15 and the latest supported OS. Include a built-in 2× display and a 1× monitor positioned left of and above the primary screen in separate runs. Repeat with only the built-in display.
- Prepare a numbered grid with a color chart and a one-pixel border, a popup menu, a hover state, two overlapping windows, a full-screen Space, a plain-text editor, an image-aware paste destination and a writable export folder.
- Use a synthetic account string such as `DEMO-48271` on a contrasting pattern and a QR payload pointing to a non-routable test domain. Never use personal screenshots. Seed the clipboard with a known value before cancellation tests.
- For recordings prepare a frame counter, a visible flash synchronized with a tone every ten seconds, two windows from the same application playing distinct tones and a removable microphone. Use a disposable volume for disk-pressure tests.
- Begin with a clean profile. Run once offline and once with network observation limited to the test app. Use a disposable development build for interruption and recovery tests.

## P0 release cases

| Case | Covers | Exercise | Pass condition |
|---|---|---|---|
| QA01 | C01, C02 | Cold launch, deny screen access, edit a local image, then approve capture. Try a conflicting shortcut, change it and relaunch. | No prompt for unrelated devices. Local editing works throughout. Retry or guided relaunch enables capture. The shortcut survives launch and the OS binding is unchanged. |
| QA02 | C02, C03, C05 | Start a direct selection and a picker selection. Switch modes, enter 400 × 300, lock the ratio, nudge, move and press Return. Repeat with Escape and a zero-size drag. | Direct release and confirmed picker each produce one item. Cancel produces none. Clipboard, files and selection history are unchanged on cancellation. |
| QA03 | C04, C06 | Capture an overlapped window, a menu and each display with pins and preview cards visible. Repeat without shadow. Close the selected window before confirmation. | Correct window, intended menu, transparency and shadow choice. No app chrome or other display leaks. A lost target produces a recoverable error. |
| QA04 | C03, C05, C06 | Run the grid on each display, cross an edge, retake, change scale and disconnect a display. Test Space in the source app after closing the picker. Freeze a hover state. Use a delay to open a menu. | Native and 1× pixel counts match C06. No off-by-one edge, wrong screen or silent remap. Freeze preserves the earlier frame, delay captures the later one. Space works in the source app. |
| QA05 | D01, D02, D05 | Capture ten numbered items while typing in another app. Hover, drag, dismiss, restore and inspect a card during the burst. | Focus stays in the source app until Edit. Each card delivers its own number. A cancelled drag leaves the preview open. Overflow remains available in History and private previews stay reachable from the menu. |
| QA06 | D02, D03, D04 | Enable copy and save together, block folder writes and retry to a new destination. Fire two saves in one second. Drag to Finder and paste into an image editor. | Exactly one clipboard change, no duplicate on retry, unique names, valid file after drop, correct PNG alpha or chosen JPEG background. |
| QA07 | D05, D06 | Filter, restore, pin twice, adjust opacity and size, lock both, disconnect the display and unlock from the menu. Expire entries using a test clock. | Locked pins pass clicks through. Both remain reachable. Open assets are protected. Cache eviction never removes the independent export. |
| QA08 | E01, E02, E04 | Load PNG, JPEG and pasted input. Create every P0 tool, rearrange, crop, resize by percent, cancel an edit, undo and redo. Save and reopen a project. Try an unsupported version. | The test grid and marks stay aligned. Layers remain editable. Empty input and unknown versions report errors and preserve the source. |
| QA09 | E03, E04, E06, D03 | Cover the synthetic string, rotate or rescale where available, crop and commit. Inspect each clipboard representation, drag file, saved image, pin and cached thumbnail. Then inspect a separately saved project. | No exposed source pixels under the mask, recoverable layers, original thumbnails or hidden text in flattened outputs. Old app-managed history is replaced. Only explicitly retained sources can reveal the original. |
| QA10 | E05, E06 | Offline, recognize two supported languages, code with multiple lines, a QR and a blank image. Run again over the covered revision. | Clean fixtures reproduce expected text and line-break choices. Empty or cancelled results preserve the clipboard. QR requires action. Covered text is never recovered. |
| QA11 | C01, V01, V02 | Capture area, window and display. Cycle no audio, computer only, mic only and both. Deny and then unplug the mic. Compare tones from two windows of one app. | No unselected device is activated. The actual audio scope is disclosed. The user sees source loss and can stop or deliberately continue. The MP4 opens in QuickTime. |
| QA12 | V01, V02, V03, V04 | Cancel a countdown. Record 60 seconds with a 10-second pause. Trim five seconds at each end. Cancel one export, retry and compare flash-to-tone timing. | Cancellation leaves no recording. The 60-second wall-clock session yields about 50 seconds active and 40 seconds trimmed, within one frame with injected timing. A cancelled export leaves the original intact. |
| QA13 | V03, V04, V05 | Stop twice, restart, quit mid-session, lock the Mac, revoke screen permission, close the selected window and exhaust a test volume in separate runs. Inject a crash after writing segments. | At most one finalized output per stop. No target broadening. Ordinary recovery exposes the last valid segments after relaunch. Discard clears them. No corrupt file is reported as ready. |
| QA14 | D01, D05, E06, V05 | Use private mode with automatic outputs normally enabled. Wait beyond dismissal, quit and inspect app-owned storage after relaunch. Repeat during an interrupted private recording. | No automatic write to exports, history, clipboard or network. Unsaved work requires a decision. Temporary private media follows the disclosed cleanup rule and never appears in Recents. |
| QA15 | C01, C02, C03, D01, E02, V03 | Complete the still and recording journeys with keyboard, VoiceOver, increased contrast and Reduce Motion. Repeat offline. | No pointer-only blocker, unlabeled primary action, hidden focus, color-only state or account wall. Stop and Cancel remain reachable. |

## P1 extended cases

Run these cases when the corresponding features are implemented.

| Case | Covers | Exercise | Pass condition |
|---|---|---|---|
| QA16 | S01, S02 | Capture 2,000 unique rows with a sticky header and 200 horizontal columns. Repeat manually and with assisted scrolling. Reverse, skip, freeze and change focus. | Each index appears once and in order. Fixed chrome occurs at most once. Ambiguity visibly pauses the stitch. Focus loss stops assisted input. |
| QA17 | S01, S02 | Exceed the working limit, force a write error, split the document into parts and cancel a retry. | No unbounded allocation. Last verified portion survives. Exported parts preserve the full sequence in order. No scratch tiles remain after discard. |
| QA18 | S03, S04, E03 | Drop three images, align, flip, rotate and annotate. Save a style and apply it to two aspect ratios. Compare blur and solid cover. | Inputs remain editable, edges align, canvas fits the selected ratio and the covered output still passes QA09. Visual effects make no promise of irreversible removal. |
| QA19 | S05, S06, D04 | Start with desktop icons hidden, abort a recording and repeat after a manual state change. Try UTC midnight, a forbidden filename separator and identical names. | Restore only state changed by the app. Settings preview matches actual filenames. Defaults omit window titles. No file is overwritten. |
| QA20 | V06, V07, V08 | Move and mirror the camera, highlight clicks, use a permitted shortcut, type dummy text and use a secure field. Export a silent GIF and cancel one large export. | Composition matches preview. No free-form or protected text is retained. GIF loops with no sound. The source remains usable. Unsupported choices are disabled with a reason. |
| QA21 | M01, M02 | Share an image from Finder to each action. Open Quick Look for an edited document. Use Shortcuts to pass a PNG and text. Try invalid bounds, a missing display and a cancelled external request. | Correct target and safe preview. Typed results round-trip. Invalid or cancelled requests cause no capture, clipboard read, file write or upload. |

## P2 independent release cases

These cases cover proposed features outside the local release.

| Case | Covers | Exercise | Pass condition |
|---|---|---|---|
| QA22 | T01, T02, M01 | Record a ten-minute editable project, reopen it, remove the middle ten seconds, move the camera and mute one source. Repeat with a flat MP4. | Edits stay in sync through cuts. Preview reflects the latest revision. A flat movie does not offer unavailable camera or event controls. |
| QA23 | T03, T04 | Add and delete suggested zooms, smooth the pointer, adjust click rendering, change aspect ratio, cancel an export and force software encoding. | Every click still lands on the intended target. Cuts leave no ghost cues. Both exports match framing, preserve sync and leave original tracks intact. |
| QA24 | H01, H02, E03 | Publish a covered image on a throttled connection. Retry twice. Edit the local image and change the clipboard during upload. Test restricted, password, expired and revoked access. | One share for the selected render, no stale clipboard replacement and no source leakage. New unauthorized requests for the viewer, thumbnail and media all fail. |
| QA25 | H02, H03 | Comment on a location and a timecode, opt into indexing, search for a rendered phrase, delete local history, then delete the hosted asset. | Comments stay anchored. Local cleanup preserves the share. Hosted deletion blocks retrieval and removes the derived search result. |
| QA26 | H04 | Exercise each workspace role, remove a member and revoke their session. Verify branded and ordinary URLs. | A viewer cannot change access. A removed member cannot retrieve restricted assets through either hostname. Existing local work remains available. |

## P0 performance budgets

Use a release build on the minimum test machine, mains power, a stable 60 Hz display and a warm launch unless specified. Report p50, p95, sample count and worst case. Time with monotonic instrumentation from the stated event to the stated observable result. Treat these figures as initial engineering targets.

| Operation | Dataset and measurement | Gate |
|---|---|---|
| Open selector | 100 warm invocations from shortcut to first interactive frame | p95 ≤ 150 ms |
| Show preview | 100 native 2560 × 1440 captures, selection commit to draggable card | p95 ≤ 350 ms |
| Copy marked image | 100 images at the same size with ten objects, click to readable clipboard image | p95 ≤ 500 ms |
| Local OCR | 50 offline 1200 × 800 fixtures with ten lines, selection to editable text | p95 ≤ 1.5 s |
| Idle resource use | Five quiet minutes after closing editors, no active captures or pins | Mean CPU < 1% of one core, resident memory ≤ 150 MiB, no active capture stream |
| Recording | Three 30-minute 1080p30 dual-audio sessions with a moving counter and periodic tones | ≤ 1% dropped frames, absolute A/V offset ≤ 80 ms at start and end, no accumulated paused interval |
| Recovery | Ten forced interruptions of ordinary recordings at controlled boundaries | Playable recovery for every completed segment, at most five seconds of active time lost |
| Privacy | All local cases with network logging limited to the test build | Zero media, OCR, title, keyboard or clipboard payloads sent by local workflows |

Report results for the tested build and fixtures only. Run QA09 again on every new output surface. For hosted surfaces, inspect both viewer previews and downloadable files. Review all failures with the responsible owner before expanding scope.
