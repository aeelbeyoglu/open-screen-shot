export interface Bounds {
  width: number;
  height: number;
}

export interface Frame extends Bounds {
  left: number;
  top: number;
}

export type Handle = "nw" | "ne" | "sw" | "se" | "move";

const clamp = (value: number, min: number, max: number) =>
  Math.round(Math.min(Math.max(value, min), max));

export function initialFrame({ width, height }: Bounds): Frame {
  const phone = width <= 584;
  const w = Math.round(Math.min(504, width * (phone ? 0.74 : 0.72)));
  const h = Math.min(phone ? 189 : 252, height - 28);
  return { left: Math.round((width - w) / 2), top: Math.round((height - h) / 2), width: w, height: h };
}

// Position the thumbnail relative to the selection, leaving room for the
// Annotate button and a gutter along the left edge of the landscape.
export function previewPlacement({ width, height, left }: Frame) {
  const scale = Math.max(0.42, 140 / width, 62 / height);
  const x = Math.max(width * 0.02, 12 - left + width * scale / 2);
  const y = height * 0.68;
  return { x, y, scale };
}

// Clamp the moving edges independently so the opposite corner stays fixed.
export function adjustFrame(frame: Frame, handle: Handle, dx: number, dy: number, bounds: Bounds): Frame {
  const { left, top, width, height } = frame;
  const maxX = bounds.width - 20;
  const maxY = bounds.height - 5;
  if (handle === "move") {
    return {
      ...frame,
      left: clamp(left + dx, 20, maxX - width),
      top: clamp(top + dy, 4, maxY - height),
    };
  }

  const x = handle.endsWith("w") ? clamp(left + dx, 20, left + width - 104) : left;
  const y = handle.startsWith("n") ? clamp(top + dy, 4, top + height - 64) : top;
  const right = handle.endsWith("e") ? clamp(left + width + dx, left + 104, maxX) : left + width;
  const bottom = handle.startsWith("s") ? clamp(top + height + dy, top + 64, maxY) : top + height;
  return { left: x, top: y, width: right - x, height: bottom - y };
}
