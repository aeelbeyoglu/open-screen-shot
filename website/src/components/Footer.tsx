import { ArrowUp, ArrowUpRight } from "lucide-react";
import { releaseNotes, repository } from "@/data/product";
import { publisher } from "@/data/site";

const links = [
  { label: "About", href: "/about" },
  { label: "Blog", href: "/blog" },
  { label: "Privacy Policy", href: "/privacy" },
  { label: "Terms of Use", href: "/terms" },
  { label: "GitHub", href: repository },
  { label: "Release notes", href: releaseNotes },
];

export function Footer() {
  return (
    <footer className="mx-auto grid min-h-24 max-w-[1088px] grid-cols-[1fr_auto_auto] items-center gap-x-6 px-6 py-5 text-sm text-muted compact:grid-cols-[1fr_auto] phone:gap-x-2 phone:px-5 phone:text-xs">
      <a href={publisher.url} className="flex min-h-11 w-fit items-center hover:text-ink">
        © {publisher.name}
      </a>
      <nav aria-label="Footer" className="flex flex-wrap items-center gap-x-5 compact:col-span-2 compact:row-start-2 phone:gap-x-4 max-[374px]:grid max-[374px]:grid-cols-2">
        {links.map(({ label, href }) => (
          <a key={href} href={href} className="press flex min-h-11 items-center gap-1 rounded-md hover:text-ink">
            {label}
            {href.startsWith("https:") && <ArrowUpRight className="size-[1em]" aria-hidden />}
          </a>
        ))}
      </nav>
      <a
        href="#top"
        aria-label="Back to top"
        className="glass glass-choice press grid size-11 place-items-center compact:col-start-2 compact:row-start-1"
      >
        <ArrowUp size={17} aria-hidden />
      </a>
    </footer>
  );
}
