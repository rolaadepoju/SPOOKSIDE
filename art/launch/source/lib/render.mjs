// SVG -> PNG through the pre-installed Chromium (Playwright). Transparent backgrounds are kept.
//
// Fallback (no Playwright module, e.g. a Windows dev machine): the installed Chrome/Edge in
// headless mode (`CHROME_PATH` overrides the lookup). Same transparent-PNG contract.

import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";

const require = createRequire(import.meta.url);
function loadPlaywright() {
	for (const p of ["playwright", "/opt/node-tools/node_modules/playwright"]) {
		try {
			return require(p);
		} catch {}
	}
	return null;
}
const playwright = loadPlaywright();

const BROWSERS = [
	process.env.CHROME_PATH,
	"C:/Program Files/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
	"C:/Program Files/Microsoft/Edge/Application/msedge.exe",
	"/usr/bin/google-chrome",
	"/usr/bin/chromium",
];

let browser;
let page;
let cliPath;
let cliDir;

export async function open() {
	if (playwright) {
		browser = await playwright.chromium.launch(
			process.env.PLAYWRIGHT_BROWSERS_PATH ? {} : { executablePath: "/opt/pw-browsers/chromium" },
		);
		page = await browser.newPage();
		return;
	}
	cliPath = BROWSERS.find((p) => p && existsSync(p));
	if (!cliPath) throw new Error("no Playwright and no Chrome/Edge found (set CHROME_PATH)");
	cliDir = mkdtempSync(join(tmpdir(), "spk-render-"));
}

export async function close() {
	await browser?.close();
	if (cliDir) rmSync(cliDir, { recursive: true, force: true });
}

// Render an SVG document string (with its own width/height/viewBox) to `w` x `h` pixels.
export async function svgToPng(svg, w, h, out) {
	const sized = svg.replace(/<svg([^>]*?)\swidth="[^"]*"\s+height="[^"]*"/, `<svg$1 width="${w}" height="${h}"`);
	const html = `<!doctype html><html><head><style>html,body{margin:0;padding:0;background:transparent}svg{display:block}</style></head><body>${sized}</body></html>`;
	let png;
	if (page) {
		await page.setViewportSize({ width: w, height: h });
		await page.setContent(html);
		await page.evaluate(() => document.fonts.ready);
		png = await page.screenshot({ omitBackground: true, clip: { x: 0, y: 0, width: w, height: h } });
	} else {
		const src = join(cliDir, "in.html");
		const shot = join(cliDir, "out.png");
		writeFileSync(src, html);
		execFileSync(
			cliPath,
			[
				"--headless=new",
				"--disable-gpu",
				"--hide-scrollbars",
				"--force-device-scale-factor=1",
				"--default-background-color=00000000",
				`--window-size=${w},${h}`,
				`--screenshot=${shot}`,
				`file:///${src.replace(/\\/g, "/")}`,
			],
			{ stdio: "ignore", timeout: 60000 },
		);
		png = readFileSync(shot);
		rmSync(shot, { force: true });
	}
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
