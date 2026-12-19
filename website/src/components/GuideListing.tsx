"use client";

import { useLayoutEffect, useRef, useState } from "react";
import type { Post } from "@/lib/blog";
import { FeaturedGuide, GuideCard } from "./GuideCard";

export function GuideListing({ posts }: { posts: Post[] }) {
  const [filter, setFilter] = useState<string | null>(null);
  const controls = useRef<HTMLDivElement>(null);
  const changed = useRef(false);
  const categories = [...new Set(posts.map(post => post.category))].sort();
  const visible = filter ? posts.filter(post => post.category === filter) : posts.slice(1);
  const count = filter ? visible.length : posts.length;

  // WebKit doesn't always focus a clicked button. Check the bar itself after
  // collapsing the feature so the fixed header never covers the active filter.
  useLayoutEffect(() => {
    const bar = controls.current;
    if (!changed.current || !bar) return;
    bar.scrollIntoView({ block: "nearest", behavior: "instant" });
  }, [filter]);

  if (posts.length === 0) return <p className="mt-10 text-muted">No guides yet.</p>;
  return (
    <>
      {!filter && <FeaturedGuide post={posts[0]} />}
      <div
        ref={controls}
        role="group"
        aria-label="Filter guides by topic"
        className={`glass mb-8 flex w-fit scroll-mt-28 flex-wrap gap-1 rounded-full p-1.5 phone:mb-6 phone:justify-center phone:rounded-[26px] ${filter ? "mt-10" : ""}`}
      >
        {[null, ...categories].map(category => (
          <button
            key={category ?? "all"} type="button" aria-pressed={filter === category}
            className="glass-choice press min-h-11 px-4 text-sm font-medium focus-visible:-outline-offset-2 phone:px-3 phone:text-[13px]"
            onClick={() => {
              changed.current = true;
              setFilter(category);
            }}
          >
            {category ?? "All guides"}
          </button>
        ))}
      </div>
      <p role="status" className="sr-only">
        {filter || "All guides"} · {count} {count === 1 ? "result" : "results"}
      </p>
      <div className="grid grid-cols-3 gap-x-6 gap-y-10 nav-compact:grid-cols-2 single:grid-cols-1">
        {visible.map(post => <GuideCard key={post.slug} post={post} />)}
      </div>
    </>
  );
}
