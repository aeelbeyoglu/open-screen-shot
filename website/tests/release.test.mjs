import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { downloadUrl, productName, releaseNotes, repository, version } from "../src/data/product.ts";

test("website links and the install guide match the macOS release", () => {
  const plist = readFileSync(new URL("../../Resources/Info.plist", import.meta.url), "utf8");
  const readString = key => plist.match(new RegExp(`<key>${key}</key>\\s*<string>([^<]+)</string>`))?.[1];
  assert.equal(readString("CFBundleDisplayName"), productName);
  assert.equal(readString("CFBundleShortVersionString"), version);
  const asset = `${productName.replaceAll(" ", "-")}-${version}-arm64.dmg`;
  assert.equal(downloadUrl, `${repository}/releases/download/v${version}/${asset}`);
  assert.equal(releaseNotes, `${repository}/releases/tag/v${version}`);
  const readme = readFileSync(new URL("../../README.md", import.meta.url), "utf8");
  for (const url of [downloadUrl, releaseNotes]) {
    assert.ok(readme.includes(`](${url})`), `Missing release link in README.md: ${url}`);
  }
});
