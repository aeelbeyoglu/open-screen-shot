// Regression: ISSUE-001 — keyboard copy after a denied clipboard write
// Found by /qa on 2026-12-18
// Report: .gstack/qa-reports/run-20261218T085336Z/qa-report-open-screen-shot-2026-12-18.md
// Run this expression in an isolated homepage preview with the Text demo open.
(async () => {
  const button = Array.from(document.querySelectorAll("button"))
    .find(element => element.textContent.trim() === "Copy text");
  if (!button) throw new Error("Open the Text demo before running this check");

  const original = Object.getOwnPropertyDescriptor(navigator, "clipboard");
  const sample = "Summit trail\n2,486 meters";
  let attempted;
  Object.defineProperty(navigator, "clipboard", {
    configurable: true,
    value: {
      async writeText(value) {
        attempted = value;
        throw new DOMException("Denied for test", "NotAllowedError");
      },
    },
  });
  try {
    button.focus();
    button.click();
    await new Promise(resolve => setTimeout(resolve, 100));
    if (attempted !== sample) throw new Error("Unexpected clipboard payload");
    const field = document.activeElement;
    if (!(field instanceof HTMLTextAreaElement) || !field.readOnly ||
        field.value.slice(field.selectionStart, field.selectionEnd) !== sample) {
      throw new Error("Denied copy must focus and select both lines for manual copy");
    }
    if (button.textContent.includes("Copied")) throw new Error("False success on denial");
    return "Keyboard fallback selected the full sample";
  } finally {
    if (original) Object.defineProperty(navigator, "clipboard", original);
    else delete navigator.clipboard;
  }
})()
