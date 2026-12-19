import { ChevronRight } from "lucide-react";

export function Breadcrumbs({ title }: { title?: string }) {
  return (
    <nav aria-label="Breadcrumb" className="mb-5 flex items-center gap-2.5 text-sm text-muted phone:gap-1.5 phone:text-[13px]">
      <a className="hover:text-accent" href="/">Home</a>
      <ChevronRight size={13} aria-hidden />
      {title && (
        <>
          <a className="hover:text-accent" href="/blog">Blog</a>
          <ChevronRight size={13} aria-hidden />
        </>
      )}
      <span className="truncate text-ink" aria-current="page">{title ?? "Blog"}</span>
    </nav>
  );
}
