import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import test from "node:test";
import { getAuthor } from "../src/data/authors.ts";
import { getArticle, getPosts } from "../src/lib/blog.ts";

const posts = getPosts();

test("the blog lists unique summaries newest first, with stable ordering on the same day", () => {
  assert.ok(posts.length);
  assert.equal(new Set(posts.map(post => post.slug)).size, posts.length);
  assert.equal(new Set(posts.map(post => post.title)).size, posts.length);
  for (const [i, post] of posts.entries()) {
    assert.match(post.slug, /^[a-z0-9]+(?:-[a-z0-9]+)*$/);
    assert.ok(!("body" in post || "content" in post));
    if (post.updatedAt) assert.ok(post.updatedAt >= post.publishedAt);
    if (i === 0) continue;
    const previous = posts[i - 1];
    assert.ok(previous.publishedAt >= post.publishedAt);
    if (previous.publishedAt === post.publishedAt) assert.ok(previous.slug.localeCompare(post.slug) < 0);
  }
});

test("bylines resolve to the publisher's profile and a local portrait", () => {
  for (const post of posts) {
    const author = getAuthor(post.author);
    assert.ok(existsSync("public" + author.image), author.image);
    assert.ok(author.jobTitle);
  }
  const author = getAuthor(getArticle("capture-part-of-screen-mac").post.author);
  assert.equal(author.name, "Fatih İnci");
  assert.equal(author.url, "https://nextyazilimteknoloji.com.tr/en/team/fatih-inci");
  assert.equal(author.id, "https://nextyazilimteknoloji.com.tr/#person-fatih-inci");
  assert.throws(() => getAuthor("unknown"), /Missing profile/);
});

test("each guide has a separate lead, matching section links and valid guide references", () => {
  const paths = new Set(posts.map(post => "/blog/" + post.slug));
  for (const summary of posts) {
    const { post, intro, body, sections, minutes } = getArticle(summary.slug);
    assert.deepEqual(post, summary);
    assert.ok(intro && !body.includes(intro), post.slug);
    assert.doesNotMatch(body, /<h1\b/);
    assert.ok(minutes >= 1 && sections.length > 0);
    const ids = sections.map(section => section.id);
    assert.deepEqual([...body.matchAll(/<h2 id="([^"]+)">/g)].map(match => match[1]), ids);
    assert.equal(new Set(["top", "related", ...ids]).size, ids.length + 2);
    for (const [, path] of (intro + body).matchAll(/href="(\/blog\/[^"#?]+)/g)) {
      assert.ok(paths.has(path), `Broken guide link in ${post.slug}: ${path}`);
    }
  }
});

test("key combinations stay together and file names remain inline code", () => {
  const { intro, body } = getArticle("capture-part-of-screen-mac");
  assert.ok(intro.includes('<span class="whitespace-nowrap"><kbd>Control</kbd> + <kbd>Shift</kbd> + <kbd>4</kbd></span>'));
  assert.ok(body.includes("<code>before.png</code>"));
});

test("unknown pages and paths outside the blog do not resolve", () => {
  for (const slug of ["", "missing-guide", "../README", "capture-part-of-screen-mac.md"]) {
    assert.equal(getArticle(slug), null);
  }
});
