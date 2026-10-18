// Copied from art/launch/source/lib/render.mjs for Ranked v2 (adds htmlToPng).
// SVG -> PNG through the pre-installed Chromium (Playwright). Transparent backgrounds are kept.

import { createRequire } from "node:module";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";

const require = createRequire(import.meta.url);
function loadPlaywright() {
	for (const p of ["playwright", "/opt/node-tools/node_modules/playwright"]) {
		try {
			return require(p);
		} catch {}
	}
	throw new Error("playwright not found");
}
const { chromium } = loadPlaywright();

let browser;
let page;

export async function open() {
	browser = await chromium.launch(
		process.env.PLAYWRIGHT_BROWSERS_PATH ? {} : { executablePath: "/opt/pw-browsers/chromium" },
	);
	page = await browser.newPage();
}

export async function close() {
	await browser?.close();
}

// Render an SVG document string (with its own width/height/viewBox) to `w` x `h` pixels.
export async function svgToPng(svg, w, h, out) {
	const sized = svg.replace(/<svg([^>]*?)\swidth="[^"]*"\s+height="[^"]*"/, `<svg$1 width="${w}" height="${h}"`);
	await page.setViewportSize({ width: w, height: h });
	await page.setContent(
		`<!doctype html><html><head><style>html,body{margin:0;padding:0;background:transparent}svg{display:block}</style></head><body>${sized}</body></html>`,
	);
	await page.evaluate(() => document.fonts.ready);
	const png = await page.screenshot({ omitBackground: true, clip: { x: 0, y: 0, width: w, height: h } });
	if (out) {
		mkdirSync(dirname(out), { recursive: true });
		writeFileSync(out, png);
	}
	return png;
}

export function writeText(path, text) {
	mkdirSync(dirname(path), { recursive: true });
	writeFileSync(path, text);
}

// Ranked v2 addition: render a raw HTML document (used for nearest-neighbour blow-ups).
export async function htmlToPng(html, w, h, out) {
	await page.setViewportSize({ width: w, height: h });
	await page.setContent(html);
	await page.evaluate(() => document.fonts.ready);
	const png = await page.screenshot({ omitBackground: true, clip: { x: 0, y: 0, width: w, height: h } });
	if (out) {
		mkdirSync(dirname(out), { recursive: true });
		writeFileSync(out, png);
	}
	return png;
}
