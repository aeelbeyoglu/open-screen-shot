import type { Feature, Shortcut, Step } from "@/types";

export const productName = "Open Screen Shot";
export const repository = "https://github.com/aeelbeyoglu/open-screen-shot";
export const version = "0.1.3";
export const releaseNotes = `${repository}/releases/tag/v${version}`;
export const downloadUrl = `${repository}/releases/download/v${version}/Open-Screen-Shot-${version}-arm64.dmg`;

export const features = [
  {
    id: "area",
    title: "Capture an area",
    description: "Drag to select. Hold Space to move the frame, or Option to resize from its center.",
  },
  {
    id: "markup",
    title: "Mark it up",
    description: "Draw arrows, highlight a line or number the steps. Save a project to edit your marks later.",
  },
  {
    id: "text",
    title: "Copy image text",
    description: "Select text on your screen, or open a saved PNG or JPEG and choose Recognize Text in the editor.",
  },
  {
    id: "pin",
    title: "Pin a reference",
    description: "Keep a screenshot in view while you work. Lock it to click through to the window underneath.",
  },
  {
    id: "record",
    title: "Record a video",
    description: "Capture one window, a region or the whole screen. Pause or restart a take from the floating controls.",
  },
  {
    id: "history",
    title: "Revisit a capture",
    description: "Filter recent images and recordings, then reopen a screenshot to edit it, pin it or save a copy.",
  },
] as const satisfies readonly Feature[];

export const steps = [
  {
    id: "select",
    title: "Frame your shot.",
    description: "Choose an area, window, or display. The size follows your pointer as you drag.",
  },
  {
    id: "annotate",
    title: "Mark the details.",
    description: "Add a note or arrow. Cover anything private before exporting a flattened copy.",
  },
  {
    id: "share",
    title: "Drag it into place.",
    description: "Copy, save, or drag the preview straight into another app.",
  },
] as const satisfies readonly Step[];

export const shortcuts = [
  { key: 1, action: "History" },
  { key: 2, action: "Recognize text" },
  { key: 3, action: "Fullscreen" },
  { key: 4, action: "Capture area" },
  { key: 5, action: "Capture window" },
  { key: 6, action: "Record screen" },
  { key: 7, action: "Private capture" },
  { key: 8, action: "Previous area" },
] as const satisfies readonly Shortcut[];
