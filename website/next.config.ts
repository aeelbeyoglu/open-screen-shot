import type { NextConfig } from "next";
import { resolve } from "node:path";

const config: NextConfig = {
  // The walkthrough uses the same editor screenshots as the project README.
  turbopack: { root: resolve(process.cwd(), "..") },
  output: "export",
  devIndicators: false,
  images: { unoptimized: true },
};

export default config;
