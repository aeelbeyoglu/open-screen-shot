import type { Metadata } from "next";
import { getAuthor } from "@/data/authors";
import { productName } from "@/data/product";
import type { Post } from "./blog";

export const aboutPage = {
  path: "/about",
  title: "About Open Screen Shot",
  description: "Meet the publisher of Open Screen Shot, learn how the Mac capture app works, and find the source code, privacy policy and contact details.",
};

export const blogPage = {
  path: "/blog",
  title: "Mac screenshot and recording guides",
  description: "Learn how to capture part of your Mac screen, copy text from images, trim screen recordings, and hide private details with Open Screen Shot.",
};

export function articlePage(post: Post) {
  return { path: `/blog/${post.slug}`, title: post.title, description: post.description, post };
}

export type EditorialPage = { path: string; title: string; description: string; post?: Post };

export function editorialMetadata({ path, title, description, post }: EditorialPage): Metadata {
  const author = post && getAuthor(post.author);
  const fullTitle = path === "/about" ? title : `${title} — ${productName}`;
  const images = [{ url: post ? path + "/cover.png" : "/images/day.webp", alt: post ? title : "Sunrise over a mountain lake" }];
  return {
    title: { absolute: fullTitle },
    description,
    alternates: { canonical: path },
    authors: author ? [{ name: author.name, url: author.url }] : undefined,
    openGraph: {
      url: path, title: fullTitle, description, siteName: productName, images,
      ...(post && author ? {
        type: "article",
        authors: [author.url],
        publishedTime: post.publishedAt,
        modifiedTime: post.updatedAt ?? post.publishedAt,
        section: post.category,
      } : { type: "website" }),
    },
    twitter: { card: "summary_large_image", title: fullTitle, description, images },
  };
}
