import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ImageResponse } from "next/og";
import { productName } from "@/data/product";
import { getPosts, getPostSource } from "@/lib/blog";

export const dynamic = "force-static";

export function generateStaticParams() {
  return getPosts().map(({ slug }) => ({ slug }));
}

const colors = { capture: "#a7ccfd", ticket: "#ffbb98", movie: "#adaafc", private: "#c7b8ff" };

export async function GET(_request: Request, { params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const post = getPostSource(slug)?.post;
  if (!post) return new Response(null, { status: 404 });
  const icon = readFileSync(join(process.cwd(), "public/images/icon.png")).toString("base64");
  return new ImageResponse(
    <div style={{
      display: "flex", width: "100%", height: "100%", flexDirection: "column",
      padding: 72, color: "#17191d", backgroundImage: `linear-gradient(140deg, #fff, ${colors[post.cover]})`,
    }}>
      <div style={{ display: "flex", alignItems: "center", fontSize: 38, letterSpacing: "-1px" }}>
        <img width={72} height={72} src={`data:image/png;base64,${icon}`} alt="" />
        <span style={{ marginLeft: 20 }}>{productName}</span>
      </div>
      <div style={{ display: "flex", flexDirection: "column", marginTop: "auto" }}>
        <span style={{ fontSize: 31, color: "#374459" }}>{post.category}</span>
        <span style={{ fontSize: 84, lineHeight: 1.08, marginTop: 18, letterSpacing: "-3px" }}>{post.title}</span>
      </div>
    </div>,
    { width: 1200, height: 630 },
  );
}
