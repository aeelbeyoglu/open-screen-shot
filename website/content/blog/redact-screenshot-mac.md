---
title: "How to redact a screenshot on Mac"
description: "Use an opaque cover in Open Screen Shot, export a flattened PNG or JPEG and check the file before sharing it. Learn what editable projects retain."
publishedAt: "2026-12-18"
updatedAt: "2026-12-19"
author: "Fatih İnci"
category: "Privacy"
cover: "private"
---

In Open Screen Shot, draw a **Cover** over each private detail. Choose **Save As…** to export a flattened PNG or JPEG. Reopen that file and inspect it before you send it.

## Limit what you capture

Suppose you’re sending a screenshot of a billing error. The support team needs the error message, but the account number sits just above it. Start by [framing only the error](/blog/capture-part-of-screen-mac). If the number is part of the message, you can cover it in the editor.

To keep the original out of Capture History and skip automatic copying and saving, use **Private Capture** with `Control` + `Shift` + `7`. You can still copy or save the result yourself.

## Cover a private detail

1. Click the screenshot preview to open the editor. For an existing PNG or JPEG, choose **Open…** from the menu bar.
2. Select **Cover** and drag an opaque rectangle over the full account number. Give it extra room on both sides.
3. Zoom in to check the edges. Look for a second copy of the number in the title bar, sidebar, or an open notification.

The highlight tool leaves the text underneath visible. Use it to draw attention to the error message once the account number is covered.

## Save a flattened image

Choose **Save As…** and click **Apply** when the app asks about opaque covers. Give the export a distinct name, such as `billing-error-covered.png`, so you can pick it out in the attachment dialog.

> **Keep editable projects private.** **Save Project…** creates a `.openscreenshot` file that retains the original image under every cover. Someone who opens the project can move a cover and see the original pixels.

## Check the file you’ll send

Open the exported PNG or JPEG from its destination folder. Read through the visible text one more time and attach that exact file.

Earlier exports, project files and clipboard copies can still contain the original details. Removing an item from local history leaves those copies intact. See [how Open Screen Shot handles local data](/privacy) for more about private captures and saved files.
