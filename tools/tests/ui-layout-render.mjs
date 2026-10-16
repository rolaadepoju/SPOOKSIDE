// Renders the runtime UI's major rects (src/shared/UX/UiLayout, the same module the client screens
// place their frames from) as SVG wireframes for every validation device: Hub, Keep HUD,
// monster select and the Curiosity Shop, with the safe area, the Roblox thumbstick zone and Jump button. Headless layout
// evidence only: these are NOT Studio screenshots and say nothing about art, colour or legibility.
//
// Usage: node tools/tests/ui-layout-render.mjs [outDir]   (default docs/ui/runtime-validation/layout)

import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { buildBundle, root } from "./luau-bundle.mjs";

const outDir = process.argv[2] ?? join(root, "docs", "ui", "runtime-validation", "layout");
mkdirSync(outDir, { recursive: true });

const epilogue = `
local UiLayout = require(byPath["ReplicatedStorage/Shared/UX/UiLayout"])
local ShopSceneView = require(byPath["ReplicatedStorage/Shared/UX/ShopSceneView"])
local shopView = ShopSceneView.build({ store = { preview = true, coins = true }, profile = { coins = 120 } })
local LaunchCatalog = require(byPath["ReplicatedStorage/Shared/Catalog/LaunchCatalog"])
local LaunchStore = require(byPath["ReplicatedStorage/Shared/Meta/LaunchStore"])
local ProfileSchema = require(byPath["ReplicatedStorage/Shared/Profile/ProfileSchema"])
local wardrobeProfile = ProfileSchema.default()
for _, id in { "werewolf", "witch", "ghost", "skeleton", "vampire" } do wardrobeProfile.Inventory.Monsters[id] = true end
wardrobeProfile.Wallet.Coins = 500
local wardrobeView = ShopSceneView.build({ store = { preview = true, coins = true }, profile = { coins = 500 } }, { vampire = true, catalog = LaunchStore.view(wardrobeProfile, LaunchCatalog.DEFAULT) })
local Crate = require(byPath["ReplicatedStorage/Shared/Meta/Crate"])
local crateCatalog = LaunchStore.view(wardrobeProfile, LaunchCatalog.DEFAULT)
local crateFacts = Crate.factsFrom(wardrobeProfile)
crateCatalog.crate = { priceCoins = Crate.PRICE_COINS, restricted = false, canOpen = Crate.canOpen(crateFacts, LaunchCatalog.DEFAULT), odds = Crate.odds(crateFacts, LaunchCatalog.DEFAULT) }
local cratesView = ShopSceneView.build({ store = { preview = true, coins = true }, profile = { coins = 500 } }, { vampire = true, catalog = crateCatalog })
local function rect(r) return { x = r.x, y = r.y, w = r.w, h = r.h } end
local out = {}
for _, device in UiLayout.DEVICES do
	for _, scale in { 1, 1.4 } do
		local c = UiLayout.canvasFor(device, scale)
		local hub = UiLayout.hub(c)
		local hud = UiLayout.hud(c)
		local select = UiLayout.monsterSelect(c, 4)
		local reserved = {}
		for name, r in UiLayout.reserved(c) do reserved[name] = rect(r) end
		local entry = { device = device.name, scale = scale, canvas = { w = c.w, h = c.h, s = c.s }, reserved = reserved, screens = {} }
		local function items(list)
			local mapped = {}
			for _, item in list do table.insert(mapped, { name = item.name, rect = rect(item.rect), touch = item.touch == true }) end
			return mapped
		end
		entry.screens.hub = { items = items(UiLayout.hubItems(hub, c)), problems = UiLayout.problems(c, UiLayout.hubItems(hub, c)) }
		entry.screens.hud = { items = items(UiLayout.hudItems(hud)), problems = UiLayout.problems(c, UiLayout.hudItems(hud)) }
		entry.screens.select = { items = items(UiLayout.selectItems(select)), problems = UiLayout.problems(c, UiLayout.selectItems(select), true), menu = true }
		local shop = ShopSceneView.layout(c, shopView)
		entry.screens.shop = { items = items(ShopSceneView.layoutItems(shop)), problems = ShopSceneView.layoutProblems(c, shop), menu = true }
		local wardrobe = ShopSceneView.layout(c, wardrobeView)
		entry.screens.shopwardrobe = { items = items(ShopSceneView.layoutItems(wardrobe, "wardrobe")), problems = ShopSceneView.layoutProblems(c, wardrobe, "wardrobe"), menu = true }
		local crates = ShopSceneView.layout(c, cratesView)
		entry.screens.shopcrates = { items = items(ShopSceneView.layoutItems(crates, "crates")), problems = ShopSceneView.layoutProblems(c, crates, "crates"), menu = true }
		entry.screens.shopcrateconfirm = { items = items(ShopSceneView.layoutItems(crates, "crateConfirm")), problems = ShopSceneView.layoutProblems(c, crates, "crateConfirm"), menu = true }
		table.insert(out, entry)
	end
end
local function encode(v)
	local t = type(v)
	if t == "table" then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for _, x in ipairs(v) do table.insert(parts, encode(x)) end
			if next(v) == nil then return "[]" end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, x in pairs(v) do table.insert(parts, string.format("%q:%s", tostring(k), encode(x))) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "boolean" then
		return tostring(v)
	end
	return string.format("%.3f", v)
end
print("JSON" .. encode(out))
`;

const bundle = join(tmpdir(), `spookside-ui-layout-${process.pid}.luau`);
writeFileSync(bundle, buildBundle({ epilogue }).source);
const stdout = execFileSync(process.env.LUAU ?? "luau", [bundle], { cwd: root, encoding: "utf8" });
const line = stdout.split("\n").find((l) => l.startsWith("JSON"));
const data = JSON.parse(line.slice(4));

const COLORS = { hub: "#F6C55E", hud: "#8FB4F0", select: "#7DCB7A", shop: "#E0A06A", shopwardrobe: "#C99AE0", shopcrates: "#9AD0E0", shopcrateconfirm: "#E09AB8" };
const MENUS = new Set(["select", "shop", "shopwardrobe", "shopcrates", "shopcrateconfirm"]);
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/(^-|-$)/g, "");
const index = [];

for (const entry of data) {
	for (const [screen, { items, problems }] of Object.entries(entry.screens)) {
		const { w, h } = entry.canvas;
		const pad = 24;
		let svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${-pad} ${-pad - 40} ${w + pad * 2} ${h + pad * 2 + 40}" width="960">`;
		svg += `<rect x="${-pad}" y="${-pad - 40}" width="${w + pad * 2}" height="${h + pad * 2 + 40}" fill="#0E1018"/>`;
		svg += `<text x="0" y="-30" fill="#B9C0D8" font-family="sans-serif" font-size="22">${esc(`${screen.toUpperCase()} · ${entry.device} · UI size ${entry.scale} · canvas ${Math.round(w)}×${Math.round(h)} (s=${entry.canvas.s.toFixed(2)}) · LAYOUT RECTS, NOT A STUDIO SCREENSHOT`)}</text>`;
		svg += `<rect x="0" y="0" width="${w}" height="${h}" fill="#151827" stroke="#3A4260" stroke-width="2"/>`;
		for (const [name, r] of Object.entries(MENUS.has(screen) ? {} : entry.reserved)) {
			svg += `<rect x="${r.x}" y="${r.y}" width="${r.w}" height="${r.h}" fill="none" stroke="#5BB8B0" stroke-dasharray="8 6" stroke-width="2"/>`;
			svg += `<text x="${r.x + 6}" y="${r.y + 20}" fill="#5BB8B0" font-family="sans-serif" font-size="16">${esc(name === "jump" ? "Roblox Jump" : "thumbstick zone")}</text>`;
		}
		for (const item of items) {
			const r = item.rect;
			svg += `<rect x="${r.x}" y="${r.y}" width="${r.w}" height="${r.h}" fill="${COLORS[screen]}" fill-opacity="${item.touch ? 0.35 : 0.18}" stroke="${COLORS[screen]}" stroke-width="2"/>`;
			svg += `<text x="${r.x + 4}" y="${r.y + 16}" fill="#F3E9D6" font-family="sans-serif" font-size="14">${esc(item.name)}</text>`;
		}
		svg += `<text x="0" y="${h + 22}" fill="${problems.length ? "#F26B82" : "#7DCB7A"}" font-family="sans-serif" font-size="16">${esc(problems.length ? `PROBLEMS: ${problems.join("; ")}` : MENUS.has(screen) ? "no overlaps · inside the safe area · touch minimums met · (menu: Roblox touch controls hidden)" : "no overlaps · inside the safe area · touch minimums met · clear of thumbstick and Jump")}</text>`;
		svg += `</svg>\n`;
		const file = `${screen}-${slug(entry.device)}-${String(entry.scale).replace(".", "_")}.svg`;
		writeFileSync(join(outDir, file), svg);
		index.push({ file, screen, device: entry.device, scale: entry.scale, problems });
	}
}

let md = "# Runtime UI layout rects (headless)\n\n";
md += "Generated by `node tools/tests/ui-layout-render.mjs` from `src/shared/UX/UiLayout.luau`, the module the client screens place their frames from. **Layout rects only, not Studio screenshots**: they prove placement, safe areas, touch sizes and the Roblox thumbstick/Jump clearance, nothing about art, colour or legibility.\n\n";
md += "| Screen | Device | UI size | Result | File |\n|---|---|---|---|---|\n";
for (const row of index) {
	md += `| ${row.screen} | ${row.device} | ${row.scale} | ${row.problems.length ? "PROBLEMS" : "clean"} | [${row.file}](${row.file}) |\n`;
}
writeFileSync(join(outDir, "README.md"), md);
const bad = index.filter((row) => row.problems.length > 0);
console.log(`ui-layout-render: ${index.length} SVGs → ${outDir}${bad.length ? ` (${bad.length} with problems)` : " (all clean)"}`);
if (bad.length) process.exit(1);
