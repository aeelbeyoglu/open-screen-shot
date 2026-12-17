import { initialFrame, previewPlacement } from "./selection";

const duration = 10600;
const move = "cubic-bezier(0.65, 0, 0.35, 1)";
const out = "cubic-bezier(0.23, 1, 0.32, 1)";
const at = (ms: number, style: Keyframe, easing = out): Keyframe => ({
  offset: ms / duration, easing, ...style,
});
const fade = (ms: number, opacity: number) => at(ms, { opacity });
const translate = (x: number, y: number) => `translate(${x}px, ${y}px)`;
const point = (ms: number, x: number, y: number) => at(ms, { transform: translate(x, y) }, move);
const pop = (ms: number, scale: number, opacity: number) =>
  at(ms, { transform: `scale(${scale})`, opacity });

// Every track shares a clock. The browser can pause, resume and composite
// the entire demonstration without a React render on each frame.
export function animateCapture(stage: HTMLElement, hero: HTMLElement) {
  const tracks: Animation[] = [];
  const part = (name: string) => stage.querySelector<HTMLElement | SVGElement>(`[data-${name}]`)!;
  const animate = (name: string, ...frames: Keyframe[]) => {
    // Hold each endpoint instead of interpolating back to the element's CSS.
    tracks.push(part(name).animate([
      { ...frames[0], offset: 0 }, ...frames, { ...frames.at(-1), offset: 1 },
    ], { duration, iterations: Infinity, fill: "both" }));
  };

  const selection = initialFrame({
    width: stage.clientWidth, height: stage.clientHeight,
  });
  const { left, top, width: w, height: h } = selection;
  const area = stage.getBoundingClientRect();
  const scene = hero.getBoundingClientRect();
  const frame = part("frame");
  Object.assign(frame.style, {
    left: `${left}px`, top: `${top}px`, width: `${w}px`, height: `${h}px`,
  });
  // The preview is a crop of the visible mountains, including the sky tint.
  Object.assign(part("wallpaper").style, {
    left: `${scene.left - area.left - left}px`, top: `${scene.top - area.top - top}px`,
    width: `${scene.width}px`, height: `${scene.height}px`,
  });

  // Press Control Shift 4, then drag diagonally with the crosshair.
  const start = 1150, release = 2340;
  animate("shortcut", pop(120, 0.96, 0), pop(360, 1, 1), pop(1150, 1, 1), pop(1350, 0.98, 0));
  animate("keys", point(500, 0, 0), point(610, 0, 2), point(760, 0, 2), point(900, 0, 0));
  animate("selection", fade(start, 0), fade(start + 80, 1), fade(2840, 1), fade(2990, 0));
  animate("reveal", at(start, { clipPath: "inset(0 100% 100% 0)" }, move),
    at(release, { clipPath: "inset(0 0% 0% 0)" }));
  animate("edge", point(start, -w, -h), point(release, 0, 0));
  animate("ne", point(start, -w, 0), point(release, 0, 0));
  animate("sw", point(start, 0, -h), point(release, 0, 0));
  part("size").textContent = `${w} × ${h}`;
  animate("size", fade(2220, 0), fade(2370, 1));

  // Lift the exact selection into a preview, then open its editor.
  const { x: px, y: py, scale } = previewPlacement(selection);
  const preview = `${translate(px - w / 2, py - h / 2)} scale(${scale})`;
  const full = `${translate(0, 0)} scale(1)`;
  const zoom = 1.075;
  const editor = `${translate(0, 0)} scale(${zoom})`;
  const resultScale = 0.72;
  const result = `${translate(0, -10)} scale(${resultScale})`;
  animate("shot",
    at(2820, { transform: full, opacity: 0 }),
    at(2910, { transform: full, opacity: 1 }),
    at(3050, { transform: full, opacity: 1 }, move),
    at(3640, { transform: preview, opacity: 1 }),
    at(4460, { transform: preview, opacity: 1 }, move),
    at(5010, { transform: editor, opacity: 1 }),
    at(8250, { transform: editor, opacity: 1 }, move),
    at(8760, { transform: result, opacity: 1 }),
    at(10100, { transform: result, opacity: 1 }),
    at(10330, { transform: `${translate(0, -6)} scale(0.7)`, opacity: 0 }));
  animate("flash", fade(2830, 0), fade(2910, 0.5), fade(3140, 0));
  Object.assign(part("annotate").style, { left: `${px}px`, top: `${py}px` });
  animate("annotate", pop(3670, 0.95, 0), pop(3880, 1, 1),
    pop(4270, 1, 1), pop(4370, 0.96, 1), pop(4480, 1, 0));
  animate("editor", at(4690, { opacity: 0, transform: translate(0, -8) }),
    at(4970, { opacity: 1, transform: translate(0, 0) }),
    fade(8250, 1), fade(8460, 0));

  // Draw the arrow from its tail to its tip. Keep the arrowhead and
  // pointer on the same trajectory even on a short or narrow screen.
  const draw = 5540, finish = 6590;
  const x1 = w * 0.25, y1 = 40 + (h - 40) * 0.28;
  const x2 = w * 0.6, y2 = 40 + (h - 40) * 0.71;
  const dx = x2 - x1, dy = y2 - y1;
  const length = Math.hypot(dx, dy);
  const weight = Math.min(6, w * 0.015);
  const vx = dx / length * weight, vy = dy / length * weight;
  const line = part("line"), head = part("head");
  line.setAttribute("d", `M${x1} ${y1}L${x2} ${y2}`);
  line.setAttribute("stroke-width", String(weight));
  line.setAttribute("stroke-dasharray", String(length));
  head.setAttribute("d", `M${-4 * vx + 2.5 * vy} ${-4 * vy - 2.5 * vx}L0 0L${-4 * vx - 2.5 * vy} ${-4 * vy + 2.5 * vx}`);
  head.setAttribute("stroke-width", String(weight));
  animate("ink", fade(draw, 0), fade(draw + 115, 1));
  animate("line", at(draw, { strokeDashoffset: length }, move), at(finish, { strokeDashoffset: 0 }));
  animate("head", point(draw, x1, y1), point(finish, x2, y2));

  // The cursor and copy feedback are illustrative. No clipboard API is used.
  // The pointer lives outside the scaled editor so it stays the same size.
  const editorPoint = (ms: number, x: number, y: number) =>
    point(ms, w / 2 + (x - w / 2) * zoom, h / 2 + (y - h / 2) * zoom);
  animate("pointer",
    point(630, w * 0.14, h * 0.26), point(1050, 0, 0),
    point(start, 0, 0), point(release, w, h),
    point(3220, w, h), point(4150, px + 10, py + 3),
    point(4600, px + 10, py + 3), editorPoint(5400, x1, y1),
    editorPoint(draw, x1, y1), editorPoint(finish, x2, y2),
    editorPoint(7030, x2, y2), editorPoint(7840, w - 34, 22));
  animate("crosshair", fade(590, 0), fade(750, 1), fade(2850, 1), fade(2980, 0));
  animate("mouse", fade(2950, 0), fade(3100, 1), fade(8260, 1), fade(8430, 0));
  animate("click", ...[4270, draw, 8000].flatMap(t => [
    pop(t, 0.95, 0), pop(t + 65, 1, 0.85), pop(t + 300, 1.36, 0),
  ]));
  animate("copy", pop(8000, 1, 1), pop(8100, 0.95, 1), pop(8230, 1, 1));
  part("copied").style.top = `${h / 2 + h * resultScale / 2 - 20}px`;
  animate("copied", pop(8620, 0.96, 0), pop(8890, 1, 1), pop(10100, 1, 1), pop(10330, 0.97, 0));
  frame.style.visibility = "visible";
  return tracks;
}
