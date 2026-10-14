// Builds the Midnight Paper & Ink V1 review board and renders each frame to an image.
//
//   node tools/ui-prototypes/build.mjs [filter] [--out DIR] [--png]
//
// Writes tools/ui-prototypes/build/board.html (self-contained: CSS, icons and images inlined, so
// it can be imported into Figma with one html_to_figma call using cssSelector ".frame") and renders
// every frame whose id contains `filter` to DIR (default tools/ui-prototypes/build/out).
// Needs Playwright (global install) and network access to Google Fonts for the type.
import { readFileSync, writeFileSync, mkdirSync, readdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { execSync } from "node:child_process";
import { createRequire } from "node:module";

const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const outIdx = args.indexOf("--out");
const outDir = outIdx >= 0 ? args[outIdx + 1] : join(here, "build", "out");
const png = args.includes("--png");
const finalOnly = args.includes("--final");
const filter = args.find((a, i) => !a.startsWith("--") && args[i - 1] !== "--out") || "";

const css = readFileSync(join(here, "src", "mpi.css"), "utf8");
const icons = readFileSync(join(here, "src", "icons.svg"), "utf8");
const assets = readdirSync(join(here, "assets")).filter((f) => f.endsWith(".webp"));
const portraitCss = assets
  .map((f) => {
    const b64 = readFileSync(join(here, "assets", f)).toString("base64");
    return `.pt-${f.replace(".webp", "")}{background:url(data:image/webp;base64,${b64}) center bottom/contain no-repeat}`;
  })
  .join("\n");

const defs = `<svg width="0" height="0" style="position:absolute"><defs>
  <filter id="rough" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="2" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="2.4" xChannelSelector="R" yChannelSelector="G"/></filter>
  <clipPath id="arch" clipPathUnits="objectBoundingBox"><path d="M0,1 L0,0.31 C0,0.15 0.2,0.035 0.47,0 C0.76,0.03 1,0.14 1,0.33 L1,1 Z"/></clipPath>
  <clipPath id="bookmark" clipPathUnits="objectBoundingBox"><path d="M0,0 L1,0 L1,1 L0.5,0.8 L0,1 Z"/></clipPath>
</defs></svg>`;

const screenDir = join(here, "src", "screens");
const files = readdirSync(screenDir).filter((f) => f.endsWith(".mjs")).sort();
const frames = [];
for (const f of files) {
  const mod = await import(pathToFileURL(join(screenDir, f)).href);
  for (const fr of mod.frames) frames.push(fr);
}

const html = `<!doctype html><html><head><meta charset="utf-8"><title>SPOOKSIDE UI V1 board (WIP, not approved)</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Merriweather:wght@700;900&family=Figtree:wght@500;600;700;800&family=Patrick+Hand&display=swap" rel="stylesheet">
<style>${css}\n${portraitCss}</style></head><body>${defs}${icons}<main class="board">${frames.map((f) => f.html).join("\n")}</main></body></html>`;
mkdirSync(join(here, "build"), { recursive: true });
writeFileSync(join(here, "build", "board.html"), html);
console.log(`board.html: ${frames.length} frames, ${(html.length / 1024).toFixed(0)} KB`);

const require = createRequire(join(execSync("npm root -g").toString().trim(), "noop.js"));
const { chromium } = require("playwright");
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 2100, height: 1200 }, deviceScaleFactor: 1 });
await page.goto(pathToFileURL(join(here, "build", "board.html")).href, { waitUntil: "networkidle" });
await page.evaluate(() => document.fonts.ready);
const page2 = await browser.newPage({ viewport: { width: 2100, height: 1200 }, deviceScaleFactor: 2 });
await page2.goto(pathToFileURL(join(here, "build", "board.html")).href, { waitUntil: "networkidle" });
await page2.evaluate(() => document.fonts.ready);
mkdirSync(outDir, { recursive: true });
for (const f of frames) {
  if (filter && !f.id.includes(filter)) continue;
  if (finalOnly && !f.final) continue;
  const el = await (f.phone ? page2 : page).$(`#fr-${f.id}`);
  const path = join(outDir, `${f.id}.${png ? "png" : "jpg"}`);
  await el.screenshot(png ? { path } : { path, type: "jpeg", quality: 86 });
  console.log("rendered", path);
}
await browser.close();
