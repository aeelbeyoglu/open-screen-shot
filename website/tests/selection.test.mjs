import assert from "node:assert/strict";
import test from "node:test";
import { initialFrame, adjustFrame, previewPlacement } from "../src/lib/selection.ts";

const desktop = { width: 1424, height: 290 };
const standard = initialFrame(desktop);

test("the default selection fits each demo at its initial dimensions", () => {
  assert.deepEqual(standard, { left: 460, top: 19, width: 504, height: 252 });
  const phone = initialFrame({ width: 374, height: 248 });
  assert.equal(phone.width, 277);
  assert.equal(phone.height, 189);
  assert.equal(phone.top, 30);
});

test("moving keeps the selection size and limits it to the demo", () => {
  const move = (delta) => adjustFrame(standard, "move", delta, delta, desktop);
  assert.deepEqual(move(-5000), { ...standard, left: 20, top: 4 });
  assert.deepEqual(move(5000), { ...standard, left: 900, top: 33 });
});

test("the animated preview fits the landscape and has room for Annotate", () => {
  for (const width of [304, 363, 584, 585, 820, 1424]) {
    for (const height of [136, 160, 208, 265, 320, 430]) {
      const frame = initialFrame({ width, height });
      const { x, y, scale } = previewPlacement(frame);
      const w = frame.width * scale, h = frame.height * scale;
      assert.ok(w >= 140 && h >= 62);
      assert.ok(frame.left + x - w / 2 >= 12);
      assert.ok(frame.left + x + w / 2 <= width - 12);
      assert.ok(frame.top + y - h / 2 >= 0);
      assert.ok(frame.top + y + h / 2 <= height);
    }
  }
});

for (const corner of ["nw", "ne", "sw", "se"]) {
  test(`dragging the ${corner} handle preserves the opposite corner`, () => {
    for (const bounds of [desktop, { width: 304, height: 202 }]) {
      const start = initialFrame(bounds);
      const opposite = (rect) => [
        rect.left + (corner.endsWith("w") ? rect.width : 0),
        rect.top + (corner.startsWith("n") ? rect.height : 0),
      ];
      for (const x of [-1500, -10, 0, 10, 1500]) {
        for (const y of [-1500, -10, 0, 10, 1500]) {
          const frame = adjustFrame(start, corner, x, y, bounds);
          assert.deepEqual(opposite(frame), opposite(start));
          assert.ok(frame.width >= 104 && frame.height >= 64);
          assert.ok(frame.left >= 20 && frame.top >= 4);
          assert.ok(frame.left + frame.width <= bounds.width - 20);
          assert.ok(frame.top + frame.height <= bounds.height - 5);
        }
      }
    }
  });
}

test("the frame stays centered and leaves room for every handle across sizes", () => {
  for (const width of [304, 374, 584, 585, 658, 752, 1424]) {
    for (const height of [136, 160, 208, 265, 320, 430]) {
      const frame = initialFrame({ width, height });
      assert.ok(Math.abs(frame.left * 2 + frame.width - width) <= 1);
      assert.ok(Math.abs(frame.top * 2 + frame.height - height) <= 1);
      assert.ok(frame.left >= 20 && frame.top >= 14);
      assert.ok(frame.width <= 504 && frame.height <= 252);
    }
  }
});
