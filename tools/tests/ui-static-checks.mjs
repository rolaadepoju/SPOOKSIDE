// Static checks on the client runtime UI (src/client/UI) for rules only the source can show; the
// behaviour itself is covered by the headless specs over src/shared/UX and verified in Studio.
//
//   1. The Hub has no sidebar: its destinations are the Gate Ticket's index tabs (HubViews.tabs),
//      not a column of buttons.
//   2. Static UI never runs per frame: no RenderStepped anywhere under src/client/UI.
//   3. Same-server Casual screens never print travel copy (finding, teleporting, connecting…).
//      Cross-server travel lines live only in Screens/TravelCard (Router, Ranked, Custom).
//   4. One owner per screen layer: each ScreenGui name is created in exactly one module.
//   5. TEMP art is centralized: only UI/Ink builds silhouettes from UIStroke edges, apart from the
//      listed TEMP details that carry a TempArt attribute.
//   6. No stale "Early Access" / "Public Beta" player-facing copy in the client.
//
// Usage: node tools/tests/ui-static-checks.mjs

import { readdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const ui = join(root, "src", "client", "UI");

function walk(dir) {
	const out = [];
	for (const entry of readdirSync(dir).sort()) {
		const full = join(dir, entry);
		if (statSync(full).isDirectory()) out.push(...walk(full));
		else if (entry.endsWith(".luau")) out.push(full);
	}
	return out;
}

const files = walk(ui).map((file) => ({ file, rel: relative(root, file).replaceAll("\\", "/"), source: readFileSync(file, "utf8") }));
const problems = [];
const fail = (rel, message) => problems.push(`${rel}: ${message}`);

// Quoted string literals, without comments.
function strings(source) {
	const code = source.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	return [...code.matchAll(/"((?:[^"\\\n]|\\.)*)"/g)].map((m) => m[1]);
}

// 1. No sidebar.
for (const { rel, source } of files.filter((f) => /Screens\/(HubScreen|Hub\/)/.test(f.rel))) {
	if (/Kit\.button\(/.test(source)) fail(rel, "the Hub builds Kit.button controls (the old sidebar); use the ticket's tabs");
	if (/menu\.Position|Name = "Menu"|label = "Settings", open/.test(source)) fail(rel, "old sidebar menu column");
}
const hub = files.find((f) => f.rel.endsWith("Screens/HubScreen.luau"));
if (!hub || !/HubViews\.tabs\(/.test(hub.source) || !/Controls\.tab\(/.test(hub.source)) {
	problems.push("src/client/UI/Screens/HubScreen.luau: the Hub's destinations must come from HubViews.tabs as Controls.tab");
}

// 2. No per-frame loops in the UI.
for (const { rel, source } of files) {
	if (/RenderStepped|BindToRenderStep/.test(source)) fail(rel, "per-frame UI work (RenderStepped)");
}

// 3. No travel copy on same-server Casual screens.
const CASUAL = /Screens\/(HubScreen|Hub\/|MatchScreens|Match\/|GateTransition)/;
const BANNED = /\b(finding|searching|connecting|teleport\w*|travel\w*|server|heading)\b/i;
for (const { rel, source } of files.filter((f) => CASUAL.test(f.rel))) {
	for (const text of strings(source)) {
		// Identifiers, event names and codes ("TeleportService", "TELEPORT_FAILED") are not copy.
		if (/^[A-Za-z_][A-Za-z0-9_.]*$/.test(text)) continue;
		if (BANNED.test(text)) fail(rel, `travel copy on a same-server screen: "${text}"`);
	}
}

// 4. One owner per ScreenGui name.
const owners = new Map();
for (const { rel, source } of files) {
	for (const m of source.matchAll(/Kit\.screen\(\s*"([^"]+)"/g)) {
		owners.set(m[1], [...(owners.get(m[1]) ?? []), rel]);
	}
}
for (const [name, list] of owners) {
	if (list.length > 1) problems.push(`ScreenGui ${name} is created by ${list.join(", ")}`);
}

// 5. TEMP silhouettes only from UI/Ink; any other edge must sit on a TempArt-marked detail.
for (const { rel, source } of files.filter((f) => !f.rel.includes("/UI/Ink/"))) {
	const strokes = (source.match(/Instance\.new\("UIStroke"\)/g) ?? []).length;
	const marked = (source.match(/SetAttribute\("TempArt"/g) ?? []).length;
	if (strokes > 0 && marked === 0) fail(rel, `${strokes} UIStroke edge(s) outside UI/Ink without a TempArt marker`);
}

// 6. No stale launch-stage copy.
for (const { rel, source } of files) {
	for (const text of strings(source)) {
		if (/early access|public beta|\bEA\b/i.test(text)) fail(rel, `stale launch-stage copy: "${text}"`);
	}
}

if (problems.length > 0) {
	console.log(problems.join("\n"));
	process.exit(1);
}
console.log(`ui-static-checks: clean (${files.length} UI modules)`);
