import { createHash } from "node:crypto";
import { readFile, writeFile } from "node:fs/promises";

const docs = new URL("../docs/", import.meta.url);
const page = new URL("index.html", docs);
const original = await readFile(page, "utf8");
let html = original;
for (const name of ["style.css", "app.js"]) {
  const data = await readFile(new URL(name, docs));
  const version = createHash("sha256").update(data).digest("hex").slice(0, 12);
  const reference = new RegExp(`(href|src)="${name.replace(".", "\\.")}(?:\\?v=[a-f0-9]+)?"`);
  if (!reference.test(html)) throw new Error(`Missing reference to ${name}`);
  html = html.replace(reference, `$1="${name}?v=${version}"`);
}
if (html !== original) {
  if (process.argv.includes("--check")) {
    throw new Error("Run bun scripts/site-assets.mjs before publishing.");
  }
  await writeFile(page, html);
}
console.log("Site asset versions match CSS and JavaScript.");
