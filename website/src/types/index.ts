export type CaptureMode = "Area" | "Window" | "Fullscreen" | "Text" | "Record";

export interface Feature {
  id: "area" | "markup" | "text" | "pin" | "record" | "history";
  title: string;
  description: string;
}

export interface Step {
  id: "select" | "annotate" | "share";
  title: string;
  description: string;
}

export interface Shortcut {
  key: 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8;
  action: string;
}
