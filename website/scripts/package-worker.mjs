import { access, cp, mkdir, rm, writeFile } from "node:fs/promises";
import { domain, workerName } from "../src/data/site.ts";

// Publish only the static export using the Cloudflare CLI's Build Output format.
const isPreview = process.argv.includes("--preview");
const root = ".cloudflare/output/v0";
const worker = `${root}/workers/default`;
const config = {
  name: workerName,
  ...(!isPreview && { domains: [domain, `www.${domain}`] }),
  compatibilityDate: "2026-12-01",
  workersDev: true,
  assets: { notFoundHandling: "404-page" },
};

await access("out/index.html");
await rm(root, { recursive: true, force: true });
await mkdir(worker, { recursive: true });
await writeFile(`${root}/config.json`, JSON.stringify({ buildContext: { isPreview } }));
await writeFile(`${worker}/worker.config.json`, JSON.stringify(config));
await cp("out", `${worker}/assets`, { recursive: true });
