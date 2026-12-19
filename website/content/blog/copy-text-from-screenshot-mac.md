---
title: "How to copy text from a screenshot on Mac"
description: "Extract a booking code or an error message with Open Screen Shot, correct recognition mistakes, and copy the text without retyping it."
publishedAt: "2026-12-18"
updatedAt: "2026-12-19"
author: "Fatih İnci"
category: "Text recognition"
cover: "ticket"
---

In Open Screen Shot, press `Control` + `Shift` + `2` to select text on your screen. For a saved PNG or JPEG, choose **Open…** and then **Recognize Text**.

## Select the text

Say you have a photo of a train ticket and need the booking code. A scan of the whole ticket might also pick up the route, date, and a QR code. Selecting just the booking code gives you less to sort through.

1. Bring the ticket into view. If the code is tiny, zoom in until you can read it.
2. Choose **Capture Text (OCR)** from the Open Screen Shot menu or use the default shortcut above.
3. Drag a box around the code. Release the mouse to read the selection.

Open Screen Shot uses Apple’s Vision framework on your Mac. A QR code inside the selection appears as text in the result.

## Open a saved screenshot

Choose **Open…** in the menu and select the PNG or JPEG. Click **Recognize Text** at the bottom of the editor. This works without granting screen access. For a screenshot you just took, hover over its preview and choose **Recognize Text**.

## Check the result

Compare each character in the Recognized text window with the original. In a booking code, one zero mistaken for the letter O can make the whole code unusable. Check hyphens and spaces too. Click inside the result to correct it, then choose **Copy**.

> Clear **Keep line breaks** to join a paragraph into one line with spaces. Leave it checked when pasting a mailing address or a list.

## Retry in another language

If the scan misses words, change Automatic to the language of the text and choose **Retry**. Retry reads the image again, so save your manual corrections for the last scan.

Try editing the [sample booking code](/#recognition) in your browser. That example uses prefilled text. To try recognition on your own image, use the Mac app.
