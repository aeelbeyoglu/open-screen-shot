# Open Screen Shot product requirements

[Build and usage](README.md) · [Acceptance tests](ACCEPTANCE.md)

[Release scope](#release-scope) · [Local release](#p0-requirements) · [Extended capture](#p1-requirements) · [Video and hosting](#p2-requirements) · [Success measures](#success-measures-and-release-gates)

> The current build is a local AppKit utility for macOS. P0 describes the release goals. P1 and P2 are proposals, including the optional sharing service. See the [README](README.md) for features in the current build.

## Product goal

Open Screen Shot should let someone capture a detail, explain it and paste it back into the conversation they were having. A quick screenshot should take one shortcut, one selection and one action to deliver. A narrated bug report should follow the same pattern.

The first release focuses on local screenshots, annotated exports and short recordings. It should work offline without an account. A user should be able to cancel any selection without changing the clipboard or creating a file.

## Problem and users

A support reply often requires cropping a detail, pointing to it and covering a customer's email. A bug that only appears during interaction may require a short recording instead. Switching between a screenshot folder, an editor and a recorder costs time, and pasting the wrong version can expose private data. These are use cases to validate with users. No customer study or baseline is assumed.

| Priority | User story | Observable outcome |
|---|---|---|
| First | As a support specialist, I want to cover an account name and mark the next click so I can send one safe reply. | The pasted image contains the annotation and opaque cover. It has no hidden source data. |
| First | As a developer, I want to reproduce a bug with narration so a teammate can replay it. | A playable MP4 has the chosen region and audio sources, with pauses removed. |
| First | As a designer, I want a pinned screenshot and a repeatable crop so I can compare two builds. | The pin stays visible while I work, yet disappears from the next capture. |
| Next | As a documentation writer, I want a long page, numbered steps and consistent framing so I can publish a guide. | A page stitches without duplicate lines and a saved style reproduces the composition. |
| Later | As a product marketer, I want to correct a demo after recording so I can publish multiple aspect ratios from one take. | I can cut a mistake, adjust a zoom and export two variants without recording again. |

## Release scope

| Milestone | Deliverable | Exit decision |
|---|---|---|
| **P0 · Local release** | Accurate stills, floating previews, annotation and safe export, history, pins, local text extraction and a short MP4 recorder. | Ship when every P0 case in the [test plan](ACCEPTANCE.md) passes and the beta meets its safety and task-completion gates. |
| **P1 · Extended capture** | Long captures, advanced image composition, reusable styles, recording options, GIF, macOS integrations and automation. | Ship each group independently once its own fixtures and P0 regressions pass. |
| **P2 · Editable video** | Multitrack projects, timeline, attention cues and reusable render settings. | Export a corrected demo from a reopened project with matching audio and framing. |
| **P2 · Hosted sharing** | Explicit uploads, link controls, viewer feedback and optional team administration. | Release separately after access, deletion, retry, privacy and cost reviews. |

The first release targets macOS. Browser extensions, mobile apps, team accounts and hosted services are outside its scope.

## Primary workflows

### Send a marked-up screenshot

1. In a support thread, invoke the area shortcut. A crosshair and optional magnifier appear on the display under the pointer. Drag over the relevant controls and release.
2. A small preview appears near the chosen corner without moving keyboard focus. Drag it straight into the thread, or choose Edit.
3. In Edit, cover the email address, add an arrow and select Copy. Render the visible composition into a new image, close the editor and restore the previous app.
4. Paste. Every part of the clipboard representation matches the approved image. History shows the edited thumbnail. Earlier copies already handed to other apps cannot be recalled.

### Demonstrate a bug

1. Choose Record, select a window and enable the microphone. Meter the selected input. Leave computer audio and camera off until chosen.
2. Start the countdown, reproduce the bug, pause for setup, resume and stop from the menu bar. The recording indicator remains visible while paused.
3. Review the clip, trim the ends and drag the finalized MP4 into the issue. Closing the preview keeps a recoverable local copy if history is enabled.

### Recover or reuse work

1. Open Capture History from the menu or shortcut. Filter for stills, select a capture and pin it above another app.
2. Lock the pin so pointer input reaches the app beneath. Choose Capture Previous Area. If the display changed, confirm a new selection before taking any pixels.
3. Compare, dismiss the pin and remove the history item. A separately saved file stays in place.

## P0 requirements

The [acceptance plan](ACCEPTANCE.md) uses the IDs in these tables to connect requirements to manual tests.

### Starting and selecting a capture

| ID | Requirement | Acceptance criteria |
|---|---|---|
| C01 | First run and permissions | Show a menu bar item with a guided first capture and settings. Explain screen access at first capture. If denied, show the permission state, a route to System Settings and Retry. Acknowledge any required relaunch. Opening an existing image remains usable. Request mic and camera independently only when selected. |
| C02 | Launch and shortcuts | Provide menu access to all shipped modes, Capture History, settings and Quit. Offer a configurable launcher and direct shortcuts. Detect conflicting assignments, preserve the existing binding and suggest a free one. Never change macOS shortcuts silently. Login launch is opt-in. |
| C03 | Area and unified picker | The direct area shortcut commits on release. The unified picker lets users switch modes, type width and height, lock a ratio and reposition before Return. Show dimensions and a crosshair, with an optional magnifier. Arrow keys nudge one point, Shift-arrow ten. Escape cancels without a history item, saved file or clipboard change. Reject zero size. |
| C04 | Window and full display | Highlight the window under the pointer and capture it without other windows covering it. Offer transparency and a shadow toggle for PNG. Full display targets the screen under the pointer, with an explicit alternate display choice. Exclude our controls, previews and pins. Never substitute the full display if the selected window closes. |
| C05 | Repeat, freeze and delay | Repeat the last confirmed rectangle on its original display. Reconfirm if topology or scale changed. Freeze uses the image from invocation so hover states survive selection. The timer offers 3, 5 or 10 seconds, captures at expiry and supports Escape. Timer and freeze are mutually exclusive. |
| C06 | Coordinate and output fidelity | Use logical points for selection and show resulting pixel size. Default to native backing pixels. Offer a 1× export. A 400 × 300 point selection on a 2× display yields 800 × 600 native or 400 × 300 at 1×. Handle negative screen origins. Clamp a P0 selection to one display and explain the boundary. |

### Preview, delivery and recovery

| ID | Requirement | Acceptance criteria |
|---|---|---|
| D01 | Floating preview | Open a nonactivating card on the capture display with a thumbnail, file details and Copy, Save, Edit, Pin and Dismiss. Support drag to Finder and other apps. Stack bursts newest first, show an overflow count and let users reopen the last dismissed card. Keep the card during hover, keyboard focus or drag. |
| D02 | After-capture rules | Default to preview only, with explicit auto-copy and auto-save options. An explicit one-shot action overrides the preset for that capture. Use one immutable revision for simultaneous outputs. Show success per action and retry only failed actions. A failed write must never dismiss the only usable copy. |
| D03 | Files and clipboard | Write PNG by default. Support JPEG with quality control and a visible background choice for transparency. Copy an image representation compatible with standard Mac apps. Drag produces a usable file that survives the drop. Save As supports another folder. Never overwrite silently. |
| D04 | Naming and location | Offer a destination folder, name preview, date, time, counter and optional prompt. Sanitize reserved separators and resolve collisions atomically. Handle a missing drive, read-only folder or full disk by offering another location. No window title in a default filename. |
| D05 | Recoverable history | Present newest-first previews with time, type, filters and restore, copy, save, edit, pin, remove and clear actions where applicable. Include finished recordings. Distinguish dismiss, remove from history and trash an exported file. Explain an empty list. Never delete an independent export during cleanup. |
| D06 | Pinned images | Support multiple always-on-top images, resize, opacity, arrow-key movement, copy, save and click-through lock. A menu command can unlock or close all, even if every pin ignores clicks. Move unreachable pins onto a remaining display when one disconnects. |

### Edit and extract

| ID | Requirement | Acceptance criteria |
|---|---|---|
| E01 | Image inputs and canvas | Open captures, local PNG/JPEG images and explicitly pasted images. Unsupported or empty inputs produce a recoverable message. Fit, pan and zoom the canvas. Let users select, move, resize, reorder, duplicate and delete objects, with undo and redo for each edit. |
| E02 | Explain and crop | Include arrow, line, box, ellipse, freehand stroke, text, highlight and numbered steps. Support color, stroke width and relevant text controls. Crop with free or locked ratio and resize in pixels or percent with aspect lock. Keep marks aligned through transforms. Cancel leaves the previous revision intact. |
| E03 | Hide sensitive content | Offer an opaque cover as the default privacy tool. Show the final crop before output. Render the cover into pixels, then create fresh flattened outputs without hidden layers, uncropped pixels, source thumbnails, OCR strings or original metadata. Apply the same rule to paste, drag, save, pin, history previews and later uploads. Cover pixels before resampling so edge interpolation cannot reveal the source. |
| E04 | Editable documents | Save an explicitly chosen local project with originals, objects, transforms and a format version. Warn that editable projects can expose covered content. Reopen and change an arrow without re-rendering earlier marks into the source. Default external actions deliver the flattened revision. Reject newer unsupported schemas without modifying the file. |
| E05 | Text and QR | Select a region or use the current visible image. Recognize text on-device, with keep or join line breaks, selectable languages and a correction preview. Copy the result as plain text. Offer QR payloads for inspection and copying. Never launch a decoded link automatically. An empty result or cancellation preserves the clipboard. |
| E06 | Redaction lifecycle | After a covered revision is committed, replace app-managed history pixels, thumbnails and indexes with the flattened version, discard prior temporary copies and end that edit session. Keep any user-saved original or editable project separate and disclose this before export. Offer private capture from both the picker and a direct shortcut. It disables history and automatic delivery before acquisition. |

### Quick recording

| ID | Requirement | Acceptance criteria |
|---|---|---|
| V01 | Setup | Choose area, window or display. Show the actual frame, resolution, frame rate, visible cursor setting and selected audio sources. Default to 30 fps, a 1080p ceiling without upscaling and H.264 MP4. Preserve aspect and pad odd dimensions when needed. Countdown can be skipped or cancelled. |
| V02 | Sound | Independently enable microphone and computer audio with live source indicators. Test none, either and both. Label the scope of computer audio because other windows of the same app may be audible. If a requested source fails, offer retry or explicit continuation without it. Never silently enable a different device. |
| V03 | Session controls | Show elapsed active time and pause, resume, stop, discard and restart controls outside the recorded output. Require confirmation for discard and restart. Stop and finalize if the target disappears or the Mac locks. Warn immediately on source loss. Stop acquisition on permission revocation and preserve only already authorized segments. Leave an accessible stop command in the menu bar. |
| V04 | Review and delivery | After stop, show progress, then a playable review with scrub, trim handles, reset, save and drag. Export the selected interval once, with audio in sync and no paused media. Cancelled exports leave the source available. Never hand out an unfinished file. |
| V05 | Interruption and recovery | Preflight free space. Finalize early on low space, preserve completed segments on interruption and offer recover or discard on relaunch. Disclose temporary recovery storage even if history is disabled. Erase it after successful handoff or explicit discard. |

## P1 requirements

### Extended capture and editing

| ID | Requirement | Acceptance criteria |
|---|---|---|
| S01 | Scrolling capture | Choose a viewport, choose one axis and start. Support manual scrolling in any visible app and optional assisted scrolling where supported. Show the growing result, pause, resume, finish and cancel. Detect static headers, repeated frames and lost overlap. Never silently append a questionable seam. Offer a retry from the last matched frame or keep the verified portion. |
| S02 | Large documents | Tile the working image to disk. Before a planned memory, disk or codec limit, show the usable length and offer a scaled export or numbered parts. Preserve every matched row or column exactly once. Cancelling removes scratch tiles. Support paginated PDF output for long results. |
| S03 | Image composition | Drop additional images onto the canvas. Support alignment guides, rotation, flip, curved arrows, spotlight, a palette, blur and pixelation. Label the latter two as visual effects. Offer opaque cover for sensitive information. Disallow accidental export of hidden underlying layers. |
| S04 | Presentation presets | Combine user imagery, original backgrounds or a color with padding, shadow, corner radius, alignment and canvas ratio. Offer centering based on detected margins, manual override and saved presets. Reapply a preset to a differently sized shot without stretching or cropping the subject unexpectedly. |
| S05 | Capture environment | Offer a clean background, desktop clutter suppression, and optional notification quieting through supported user-authorized controls. Restore any changed state on stop, error or relaunch without reversing a subsequent user change. Explain unavailable controls and allow capture without them. |
| S06 | Advanced workflow settings | Support per-mode actions, preview corner, size, gestures, save-all, temporary hide, counter start, local or UTC time, app or window name tokens, random suffix and reset. Show the potential exposure of page titles before enabling them. Support HEIC and WebP import when decodable. |

**Scrolling interaction.** Use the first stable viewport as the starting image. Accept a later frame only when its direction and overlap agree with the chosen axis. Ignore stationary frames. On ambiguous repetition, a jump, scale change or moving content, stop growing the image and show the last matched strip. Let the user scroll back to it or finish early. An automated pass must stop when focus changes, when progress stops or when the user intervenes. Start with a proposed 100-megapixel working limit and tune against the memory tests. This is our proposed algorithm and limit. The reference's exact stitcher is unknown.

### Recording options and macOS integration

| ID | Requirement | Acceptance criteria |
|---|---|---|
| V06 | Recorder options | Offer native size, 720p, 1080p and 4K where supported, 30 or 60 fps, visible estimated file size and quality presets. Add a resizable, mirrorable camera inset with shape and position controls. Camera approval is separate. Preview matches the exported framing. |
| V07 | Pointer and keys | Offer optional click rings with size, style and color. Display only explicitly enabled command shortcuts, suppress secure inputs and never persist typed text. Disable this feature if safe suppression is unavailable. Explain any additional macOS access before asking. |
| V08 | GIF | Choose a trimmed interval, pixel dimensions, looping and frame rate. Preview size and motion. Show that audio is omitted. For a large job suggest a lower frame rate, smaller dimensions or MP4. Cancellation keeps the recording. |
| M01 | Finder and Share | Accept a shared image into Edit or Pin. Support native Quick Look previews for our image projects and later video projects, plus image thumbnails. Use the latest safe render and show a placeholder when unavailable. Never display an uncovered original in a preview. |
| M02 | Automation | Provide typed Shortcuts actions and an original URL namespace. Expose picker, area, repeat, display, window, delay, scroll, record setup, OCR, open file or clipboard, pin, preview, restore, history, desktop visibility and settings. Apply the same permission and privacy rules as interactive actions. |

**Automation contract.** Give Shortcuts an image, file or text result, or a distinguishable cancelled, denied, invalid input or unavailable target result. Use a display identifier and top-left display-local points for rectangles. Reject partial or out-of-bounds geometry. External URLs can open a visible setup screen. They cannot silently start capture, read the clipboard, write an arbitrary path, upload content or suppress consent. Evaluate App Intents for local automation.

## P2 requirements

### Editable video

The proposed video editor would let a user correct a short demonstration after recording. Keep source media and edits together in a local project and export a separate playable file.

| ID | Requirement | Acceptance criteria |
|---|---|---|
| T01 | Source project | Choose Quick or Editable before recording. Explain storage cost. In Editable, retain synchronized screen, optional camera, permitted audio, pointer positions, clicks and approved shortcut events on one time base. Keep source frames free of removable effects. Reopen after a restart and toggle each recorded layer independently. |
| T02 | Timeline | Scrub, split, trim, remove a middle interval and undo. Keep camera, pointer, audio and cue timing linked through cuts. Offer per-source mute and gain. A flattened imported movie supports cuts and framing but never claims editable source events. |
| T03 | Attention and framing | Suggest zooms around clicks or pointer activity. Let users adjust start, duration, focus, scale and easing, remove a suggestion and add one manually. Offer cursor smoothing, size, click style, camera layout, shortcut placement, background and optional motion blur. Keep click endpoints aligned when smoothing is enabled. |
| T04 | Render | Preview landscape, square and portrait canvases with explicit fit or crop. Render with hardware acceleration when supported, provide a fallback and retain the project when export is cancelled. Reopen the same project and export two ratios without modifying source media. |

### Optional hosted sharing

If a hosted service is developed, ship publishing and access controls together. Keep all local workflows available offline.

| ID | Requirement | Acceptance criteria |
|---|---|---|
| H01 | Publish a revision | From a preview or editor choose Share Link, review the exact flattened revision and audience, then sign in if needed. Show progress, cancel and retry. Retries produce one share record. Copy the link only after the hosted revision is ready. A changed clipboard or a newer edit must never be overwritten by a late completion. |
| H02 | Access and deletion | Default to restricted access. Offer a deliberate anyone-with-link option, password, expiry and revoke. Enforce access on previews, media and downloads. A revoked or expired link stops new reads, including through cached viewer URLs. Clearly distinguish removing a local item from deleting a hosted copy. |
| H03 | Viewer and library | Support browser playback, time-linked video comments, point-linked image comments, tags and search. Transcription, captions and text indexing require a visible choice. Index only published pixels and audio. Removing the asset also removes its search hits and derived content. |
| H04 | Teams | Define owner, member and viewer roles. Add workspace branding, verified domains, usage limits, team membership, SSO and SCIM only after team demand is established. Removing a member invalidates workspace access. A viewer cannot change sharing policy. |

**Privacy requirements.** Every upload requires an explicit action. Shortcut indicators must exclude free-form typing. Externally triggered captures need user authorization before acquisition starts.

## Behavior shared across features

### State and ownership

| Object | States or retained data | Invariant |
|---|---|---|
| Capture session | Idle → selecting or countdown → capturing → processing → preview. Cancellation returns to idle. | One active acquisition at a time. A second trigger during recording reveals controls. Existing cards remain usable. |
| Capture | Stable ID, kind, creation time, dimensions, color profile, scale, revision, current render and optional local source. | Output actions bind to one revision. A cancelled acquisition has no durable capture. |
| Recording | Preparing → countdown → recording ⇄ paused → finalizing → review. Interrupted recordings enter recovery. | Pin the selected source and exclude paused time from every media track. Never broaden the captured area on failure. |
| Project | Versioned manifest, source references, transformations and annotations or timeline edits. | Explicit user-owned save. Preserve the last valid revision across failed writes. Treat project contents as sensitive. |
| Delivery job | Pending → running → succeeded, failed or cancelled. Holds capture ID, revision and destination. | Only mark success after the recipient or destination accepts the result. Retrying one job does not duplicate another. |
| Share | Published revision ID, owner, access policy, expiry and revocation time. | Editing locally never changes a published link silently. Offer explicit replace or new link. |

### Settings and defaults

| Surface | Proposed initial behavior |
|---|---|
| General | Menu bar resident. Login launch off. Offer an unclaimed shortcut at setup. Present per-action shortcut conflicts inline. |
| Capture | Native scale, PNG, pointer hidden in stills, visible in video. No automatic capture on launch. Respect the display color profile, convert to tagged sRGB for ordinary web exports and test wide-gamut fixtures. |
| Delivery | Preview on the source display at bottom right for 8 seconds. No implicit file, clipboard or network output. Ask for a folder on first Save. Use date, time and a collision suffix. |
| History | Disclose the local cache at setup. Default 24 hours with a 2 GB soft cap, configurable to off, 1 day, 7 days or 30 days. Evict oldest inactive entries first. Warn before a large item would be left unsaved. |
| Private capture | Bypass history, auto-copy, auto-save, titles and any hosted action. Keep a visible card until delivery or explicit discard. Warn if the requested recording needs temporary disk storage. |
| Recording | Screen only initially. Show source status before every start. Pause excludes both sound and frames. No capture of ordinary typed characters. |
| Accessibility | Every action has an accessible name and keyboard path. Provide a numeric alternate to pointer selection, visible focus, a status cue independent of color and reduced-motion transitions. |

**Keyboard contract.** Let the user bind individual global actions. Within an active picker use Return to accept, Escape to leave and Space to toggle area and window. Within a focused card or editor use Command-C for the rendered copy, Command-S for save, Shift-Command-S for Save As and Command-Z for undo when editing. Preserve standard text shortcuts inside text fields. Return control of every key when the surface closes.

**Unsaved and interrupted work.** Hold active editor, drag, recording and export references until they finish. When history is off, never auto-dismiss the last unsaved copy. Provide Save, Discard and Cancel on quit. Clear unreferenced temporary renders on next launch. Offer recovery of unfinished ordinary recordings before cleanup. For private recordings, explain the recovery trade-off up front and remove abandoned temporary media on next launch without indexing it.

**Protection boundary.** A solid cover protects newly rendered outputs. It cannot retract a past clipboard copy, export or shared link. Show this explicitly when editing a previously delivered asset. A user-chosen project may still contain the original. Keep that decision separate from Copy and Share.

## Engineering decisions to validate

The first target is macOS 15 or newer on Apple silicon. Validate screen and microphone recording together on the minimum supported version before expanding platform support.

| Component | Proposed approach | What to verify |
|---|---|---|
| Native interface | Swift and AppKit for the menu, floating panels and settings. Route menu commands and shortcuts through the same handler. | Keyboard focus, full-screen Spaces, multiple displays and permission recovery. |
| Capture | ScreenCaptureKit with display and window filters, still-image capture and streams. Centralize point-to-pixel conversion and exclusion of our own surfaces. | Frozen menus, mixed scale, display removal and clean capture of occluded windows. |
| Rendering | One image renderer using Core Graphics or Core Image. Compute crop and cover in source coordinates. Render every destination through the same revision pipeline. | Interpolation at cover edges, stale thumbnails and clipboard representations. |
| Recognition | Vision for local text and barcode processing. Query supported languages at runtime. | Accuracy on dense code, mixed languages, Retina samples and QR alongside text. |
| Media | ScreenCaptureKit plus AVFoundation. Prototype synchronized segments for pause and recovery. Retain a common media clock for later editable projects. | Long-run drift, disk pressure, interruption, missing devices and export speed. |
| Storage | Keep capture files, recording segments and settings on disk. Rebuild the recent items list from local files. Keep user exports independent. | Crash consistency, deletion of derived files and handling corrupt projects. |
| Distribution | Start with a signed, notarized direct-download beta. Test on a clean Mac with the final app identity. Treat App Store and subscription distribution as later decisions. | Permissions, extension registration and updates that preserve settings and documents. |

## Success measures and release gates

These are proposed beta targets. Recruit at least 20 Mac users who regularly send visual feedback. Ask for consent before observing tasks. Record only the outcomes and timings that testers volunteer. Keep screen contents, OCR results, clipboard data, typed input, filenames, window titles and URLs out of analytics.

| Measure | Definition and evaluation window | Target | Stretch |
|---|---|---|---|
| First-use success | New testers who independently capture and paste a marked-up screenshot within three minutes of opening the app, including permission flow. First beta session. | 17 of 20 | 19 of 20 |
| Everyday speed | Median time from area shortcut to paste into a prepared message. Three trials per participant after setup, week one. | ≤ 6 s | ≤ 4 s |
| Recording success | Participants delivering a playable narrated 60-second bug report on their first attempt after setup, week one. | 18 of 20 | 20 of 20 |
| Repeat use | Activated testers delivering at least one capture on three distinct days in days 8–14. Report numerator and denominator. | ≥ 50% | ≥ 70% |
| Reliability | Completed local deliveries per confirmed attempt in 1,000 scripted trials on supported hardware. Exclude explicit cancellations and deliberate fault injections. | ≥ 99.5% | ≥ 99.9% |

**P0 launch gates.** Meet the first-use, everyday speed, recording and reliability targets. Pass all P0 cases and performance budgets in [Acceptance](ACCEPTANCE.md). Block release for any wrong-window capture, unintended upload, recoverable covered content in an external render, unrequested input collection, silent data loss or stale privacy control. Use repeat use to decide whether to expand into P1.

## Delivery order and open decisions

1. **Prove the hard parts.** On a clean machine validate mixed-scale selection, UI exclusion, three simultaneous preview cards, one safely rendered paste and a recoverable dual-audio recording. If these fail, revise the platform or implementation plan before scheduling the rest.
2. **Build the still-image path.** Finish C01–C06, D01–D06 and E01–E06. Test the support and designer journeys with keyboard and pointer users.
3. **Complete the local release.** Add V01–V05 and pass the full local regression suite. Run the two-week beta. No fixed launch date is assumed.
4. **Evaluate follow-up work.** Prioritize long capture and composition for documentation users. Use recording frequency to size the editable video effort. Validate willingness to pay and hosting cost before committing to a service.

| Decision owner | Question and decision point | Working assumption |
|---|---|---|
| Product | Which users will pilot the app and how many need Intel or older macOS versions? Decide before finalizing the support matrix. | Recruit support, engineering and design users on Apple silicon first. |
| Engineering | Can capture exclusions, audio scope and recovery meet the gates on the minimum and current OS? Resolve before P0 implementation estimates. | Keep the OS floor at 15 and validate both versions before broadening support. |
| Design and privacy | Do testers understand the difference between history, a saved project and a safe export? Resolve before beta. | Default to a short, disclosed history and flattened output. Make private capture one action away. |
| Product and operations | Which paid model, storage region, abuse handling, deletion period and upload quota are sustainable? Resolve before hosted beta. | No hosted entitlement or pricing promise at local launch. |
| Media engineering | What quality and duration limits can the minimum hardware sustain in Editable mode? Resolve before T01. | Prototype one ten-minute source project with independent tracks before committing to 4K edit limits. |
