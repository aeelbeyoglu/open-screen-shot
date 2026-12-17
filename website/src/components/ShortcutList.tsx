import {
  AppWindowMac, History, LockKeyhole, Monitor, Repeat2, ScanText, SquareDashedMousePointer, Video,
} from "lucide-react";
import type { Shortcut } from "@/types";

interface ShortcutListProps {
  shortcuts: readonly Shortcut[];
}

const icons = {
  1: History, 2: ScanText, 3: Monitor, 4: SquareDashedMousePointer,
  5: AppWindowMac, 6: Video, 7: LockKeyhole, 8: Repeat2,
};

export function ShortcutList({ shortcuts }: ShortcutListProps) {
  return (
    <section id="shortcuts" className="section-wrap" aria-labelledby="shortcuts-title">
      <p className="eyebrow">Keyboard shortcuts</p>
      <h2 id="shortcuts-title" className="section-heading mt-4 mb-10 phone:mb-6">
        Keep your hands
        <span className="block text-tone">on the keyboard.</span>
      </h2>
      <dl className="grid grid-cols-2 gap-x-10 rounded-[24px] border border-edge bg-surface px-6 single:grid-cols-1 phone:rounded-[18px] phone:px-3.5">
        {shortcuts.map(({ key, action }) => {
          const Icon = icons[key];
          return (
            <div
              key={key}
              className="flex items-center justify-between gap-2 border-b border-edge py-4 last:border-b-0 min-[740px]:nth-last-2:border-b-0 phone:py-3.5 phone:text-sm"
            >
              <dt className="flex items-center gap-3 phone:gap-2">
                <Icon aria-hidden className="size-[18px] text-muted phone:size-4" />
                {action}
              </dt>
              <dd>
                <span className="sr-only">Control Shift {key}</span>
                <span className="flex gap-[5px]" aria-hidden>
                  {["⌃", "⇧", key].map((glyph) => (
                    <kbd
                      key={glyph}
                      className="grid h-8 min-w-8 place-items-center rounded-lg border border-edge bg-linear-to-b from-surface to-sub font-sans text-[15px] leading-none font-medium shadow-[inset_0_1px_#ffffff14,0_2px_var(--edge)] phone:h-7 phone:min-w-[26px] phone:text-sm"
                    >
                      {glyph}
                    </kbd>
                  ))}
                </span>
              </dd>
            </div>
          );
        })}
      </dl>
    </section>
  );
}
