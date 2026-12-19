import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import matter from "gray-matter";
import { Lexer, Parser, Renderer } from "marked";

const directory = join(process.cwd(), "content", "blog");
const covers = ["capture", "ticket", "movie", "private"] as const;
export type Cover = typeof covers[number];
export type Section = { id: string; title: string };

export type Post = {
  slug: string;
  title: string;
  description: string;
  publishedAt: string;
  updatedAt?: string;
  author: string;
  category: string;
  cover: Cover;
};

// Only repository Markdown is rendered. Never pass request input to the parser.
function readPost(slug: string) {
  const file = join(directory, slug + ".md");
  const { data, content } = matter(readFileSync(file, "utf8"));
  const field = (key: string): string => {
    const value = data[key];
    if (typeof value !== "string" || !value.trim()) throw new Error(`Missing ${key} in ${file}`);
    return value.trim();
  };
  const date = (key: string) => {
    const value = field(key);
    const parsed = new Date(value);
    if (Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== value) {
      throw new Error(`Invalid ${key} in ${file}`);
    }
    return value;
  };
  const cover = covers.find(value => value === data.cover);
  if (!cover) throw new Error(`Unknown cover in ${file}`);
  const post: Post = {
    slug, cover,
    title: field("title"),
    description: field("description"),
    publishedAt: date("publishedAt"),
    updatedAt: data.updatedAt ? date("updatedAt") : undefined,
    author: field("author"),
    category: field("category"),
  };
  return { post, content };
}

export function getPosts(): Post[] {
  return readdirSync(directory)
    .filter(name => name.endsWith(".md"))
    .map(name => readPost(name.slice(0, -3)).post)
    .sort((a, b) => b.publishedAt.localeCompare(a.publishedAt) || a.slug.localeCompare(b.slug));
}

export function getPostSource(slug: string) {
  if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(slug) || !existsSync(join(directory, slug + ".md"))) return null;
  return readPost(slug);
}

export function getArticle(slug: string) {
  const source = getPostSource(slug);
  if (!source) return null;
  const { post, content } = source;
  const tokens = Lexer.lex(content.trim());
  const first = tokens.shift();
  if (first?.type !== "paragraph" || !first.tokens) throw new Error(`Start ${slug} with an introductory paragraph`);

  const sections: Section[] = [];
  const usedIds = new Set(["top", "related", "site-links"]);
  const renderer = new Renderer();
  renderer.heading = function (token) {
    if (token.depth === 1) throw new Error(`The article template already renders the title of ${slug}`);
    if (token.depth !== 2) return Renderer.prototype.heading.call(this, token);
    const base = token.text.toLowerCase().replace(/[^\p{Letter}\p{Number}]+/gu, "-").replace(/^-|-$/g, "") || "section";
    let id = base;
    for (let i = 2; usedIds.has(id); i++) id = `${base}-${i}`;
    usedIds.add(id);
    sections.push({ id, title: token.text });
    return `<h2 id="${id}">${this.parser.parseInline(token.tokens)}</h2>\n`;
  };
  renderer.codespan = function (token) {
    return /^(Control|Shift|Option|Command|Return|Space|Esc|[0-9])$/.test(token.text)
      ? `<kbd>${token.text}</kbd>`
      : Renderer.prototype.codespan.call(this, token);
  };
  const parser = new Parser({ renderer });
  const groupShortcuts = (html: string) => html.replace(
    /<kbd>[^<]+<\/kbd>(?: \+ <kbd>[^<]+<\/kbd>)+/g,
    '<span class="whitespace-nowrap">$&</span>',
  );
  const intro = groupShortcuts(parser.parseInline(first.tokens));
  const body = groupShortcuts(parser.parse(tokens));
  const minutes = Math.ceil(content.trim().split(/\s+/).length / 200);
  return { post, intro, body, sections, minutes };
}
