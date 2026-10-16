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
//   7. One typeface definition: no font family path or Enum.Font anywhere in src/client; every face
//      comes from src/shared/UX/Typography (the display face is TEMP_FONT, replaced in one place).
//   8. Dense text never uses the expressive display face: body, HUD, settings, buttons and labels
//      take the companion face (Theme.type roles).
//   9. Keep the Pumpkin is timer-based: no score cap anywhere at runtime.
//  10. One hero pumpkin: Presentation/Objective/PumpkinPresenter is the only client code that
//      builds the objective's look or its Lit Fuse light, for Keep and The First Knock alike (the
//      tutorial reveals it through PumpkinPresenter.reveal); the server attaches no visual to the
//      gameplay body, which keeps its standardized size.
//  11. No Mastery on the live Keep HUD.
//  12. Authored UI art lives in one registry (Ink/Art) that matches assets/ui/ui_art.json.
//  13. One button feel: hand-built clickables go through Ink/Feel; no AutoButtonColor.
//  14. One sound path: only Presentation/Audio/AudioPlayer makes Sounds; cue ids live in the registry.
//  15. No purchase prompt anywhere in src (no live product; the store prototype is read-only).
//  16. "Beginner" is internal terminology only: no user-visible string says Beginner/Rookie/Newbie.
//
// Usage: node tools/tests/ui-static-checks.mjs

import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { checkAudioIds } from "../audio/audio-ids.mjs";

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

// 7. One typeface definition.
const client = walk(join(root, "src", "client")).map((file) => ({
	rel: relative(root, file).replaceAll("\\", "/"),
	source: readFileSync(file, "utf8"),
}));
for (const { rel, source } of client) {
	const code = source.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	if (/rbxasset:\/\/fonts\/families\//.test(code)) fail(rel, "names a font family; use Shared/UX/Typography");
	if (/Enum\.Font\./.test(code)) fail(rel, "uses Enum.Font; use Shared/UX/Typography");
}
const typography = readFileSync(join(root, "src", "shared", "UX", "Typography.luau"), "utf8");
if (!/DISPLAY = table\.freeze\(\{[\s\S]*?status = "TEMP_FONT"/.test(typography)) {
	problems.push("src/shared/UX/Typography.luau: the display face must stay marked TEMP_FONT until SPOOKSIDE Display exists");
}

// 8. Dense roles never use the display face.
const theme = files.find((f) => f.rel.endsWith("UI/Theme.luau"));
const DENSE = ["screen", "section", "body", "compact", "caption", "button", "buttonSmall", "hudNumber", "hudLabel", "score", "timer", "currency", "kicker", "tab"];
for (const name of DENSE) {
	const m = theme && theme.source.match(new RegExp("\\b" + name + " = role\\(Theme\\.font\\.(\\w+)"));
	if (!m) problems.push(`src/client/UI/Theme.luau: type role "${name}" not found`);
	else if (m[1] === "display") problems.push(`src/client/UI/Theme.luau: dense role "${name}" uses the display face`);
}

// 9. Keep the Pumpkin is timer-based (decision 2026-10-14): no score cap anywhere at runtime.
{
	const read = (rel) => readFileSync(join(root, ...rel.split("/")), "utf8");
	const code = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	if (/SCORE_TARGET/.test(code(read("src/shared/Modes/KeepThePumpkin.luau")))) {
		problems.push("src/shared/Modes/KeepThePumpkin.luau: Keep has no score cap (timer-based)");
	}
	if (/SCORE_TARGET|winner\s*=/.test(code(read("src/shared/Gameplay/KeepThePumpkinRules.luau")))) {
		problems.push("src/shared/Gameplay/KeepThePumpkinRules.luau: no score-threshold winner");
	}
	const service = code(read("src/server/Match/MatchService.luau"));
	if (!/scoreTargetReached = false/.test(service) || /"ScoreTarget"/.test(service)) {
		problems.push("src/server/Match/MatchService.luau: Keep must report no score target and publish none");
	}
	for (const { rel, source } of client) {
		const text = code(source);
		if (/"ScoreTarget"/.test(text)) fail(rel, "reads a score target (Keep is timer-based)");
		for (const m of text.matchAll(/"((?:[^"\\\n]|\\.)*)"/g)) {
			if (/first to\b|\bfirst-to\b/i.test(m[1])) fail(rel, `first-to copy: "${m[1]}"`);
		}
	}
}

// 10. One hero pumpkin presenter; no server-side pumpkin visual.
{
	const code = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const OWNER = "src/client/Presentation/Objective/PumpkinPresenter.luau";
	const VISUAL = /"(FuseGlow|RevealGlow|CarvedGlow|HeroPumpkin|ObjectiveArt)"|PumpkinVisual\.(LIGHT_NAME|ART_NAME|ART_FOLDER)/;
	if (!client.some((f) => f.rel === OWNER)) problems.push(`${OWNER}: missing (the hero pumpkin presenter)`);
	for (const { rel, source } of client) {
		if (rel !== OWNER && VISUAL.test(code(source))) fail(rel, "builds pumpkin visuals or Fuse lights; only PumpkinPresenter may");
	}
	const firstKnock = client.find((f) => f.rel.endsWith("Cinematic/FirstKnockPresentation.luau"));
	if (!firstKnock || !/PumpkinPresenter\.reveal\(\)/.test(code(firstKnock.source))) {
		problems.push("src/client/Presentation/Cinematic/FirstKnockPresentation.luau: the tutorial must reveal the shared hero pumpkin (PumpkinPresenter.reveal)");
	}
	for (const file of walk(join(root, "src", "server"))) {
		const rel = relative(root, file).replaceAll("\\", "/");
		const text = code(readFileSync(file, "utf8"));
		if (/"(HeroPumpkin|ObjectiveArt|CarvedGlow)"|WeldConstraint[\s\S]{0,200}OBJECTIVE_TAG/.test(text)) {
			fail(rel, "attaches a pumpkin visual on the server; the body stays the gameplay body only");
		}
	}
	const spawner = code(readFileSync(join(root, "src", "server", "Objective", "PumpkinSpawner.luau"), "utf8"));
	if (!/BODY_SIZE = 2\.5\b/.test(spawner) || !/SetAttribute\("TempArt", true\)/.test(spawner)) {
		problems.push("src/server/Objective/PumpkinSpawner.luau: the body stays the standardized 2.5-stud ball, its look marked TempArt");
	}
}

// 11. Mastery is never on the live Keep HUD: the candles live in the Locker, Monster Select's pips
//     and the postmatch progress band only (docs/architecture/ECONOMY.md §6).
{
	const code = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const hud = files.find((f) => f.rel.endsWith("Screens/Match/KeepHud.luau"));
	if (!hud) problems.push("src/client/UI/Screens/Match/KeepHud.luau: missing");
	else if (/Mastery/i.test(code(hud.source))) fail(hud.rel, "shows Mastery on the live Keep HUD");
}

// 12. Authored UI art is centralized: assets/ui/ui_art.json (tools/ui-art/generate.mjs) and
//     src/client/UI/Ink/Art.luau list the same textures with the same ids and 9-slice margins, and
//     no other UI module names an rbxassetid (every caller asks Ink/Art, and keeps its TEMP look
//     while an id is 0).
{
	const artRel = "src/client/UI/Ink/Art.luau";
	const art = files.find((f) => f.rel === artRel);
	const manifestPath = join(root, "assets", "ui", "ui_art.json");
	let manifest = null;
	try {
		manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
	} catch {
		problems.push("assets/ui/ui_art.json: missing or unreadable (run node tools/ui-art/generate.mjs)");
	}
	if (!art) problems.push(`${artRel}: missing (the one UI art registry)`);
	if (art && manifest) {
		const entries = new Map();
		for (const m of art.source.matchAll(/^\t(\w+) = entry\((\d+)(?:, (\d+), (\d+), (\d+), (\d+), ([\d.]+))?\),$/gm)) {
			entries.set(m[1], { id: Number(m[2]), slice: m[3] ? [m[3], m[4], m[5], m[6]].map(Number) : null, scale: m[7] ? Number(m[7]) : 1 });
		}
		const listed = new Set();
		for (const asset of manifest.assets ?? []) {
			listed.add(asset.name);
			const entry = entries.get(asset.name);
			if (!entry) {
				problems.push(`${artRel}: no entry for ${asset.name} (assets/ui/ui_art.json)`);
				continue;
			}
			if (entry.id !== asset.id) problems.push(`${artRel}: ${asset.name} id ${entry.id} ≠ manifest ${asset.id}`);
			if ((asset.id === 0) !== (asset.status === "pending-upload")) problems.push(`assets/ui/ui_art.json: ${asset.name} status must be pending-upload exactly while its id is 0`);
			const slice = asset.sliceCenter ? [asset.sliceCenter.left, asset.sliceCenter.top, asset.sliceCenter.right, asset.sliceCenter.bottom] : null;
			if (JSON.stringify(slice) !== JSON.stringify(entry.slice) || (slice && entry.scale !== asset.sliceScale)) {
				problems.push(`${artRel}: ${asset.name} 9-slice differs from the manifest`);
			}
		}
		for (const name of entries.keys()) if (!listed.has(name)) problems.push(`${artRel}: ${name} is not in assets/ui/ui_art.json`);
	}
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	for (const { rel, source } of files) {
		if (rel !== artRel && /rbxassetid:\/\//.test(strip(source))) fail(rel, "names an rbxassetid; UI art ids live only in Ink/Art");
	}
}

// 13. One button feel: every clickable a screen builds by hand is wired through Ink/Feel (hover,
//     press, focus and disabled feedback) or is a non-selectable thumb target; nothing keeps
//     Roblox's AutoButtonColor.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	for (const { rel, source } of files.filter((f) => !f.rel.includes("/UI/Ink/"))) {
		const code = strip(source);
		const buttons = (code.match(/Instance\.new\("(TextButton|ImageButton)"\)/g) ?? []).length;
		if (buttons === 0) continue;
		const wired = (code.match(/Feel\.wire\(/g) ?? []).length + (code.match(/\.Selectable = false/g) ?? []).length;
		if (wired < buttons) fail(rel, `${buttons} hand-built button(s) but ${wired} wired through Ink/Feel (or marked Selectable = false)`);
	}
	for (const { rel, source } of files) {
		if (/AutoButtonColor = true/.test(strip(source))) fail(rel, "AutoButtonColor = true (use Ink/Feel)");
	}
}

// 14. One sound path: only Presentation/Audio/AudioPlayer creates Sounds or SoundGroups, sets a
//     SoundId or plays a local sound, so every sound sits in its SoundGroup (Master and the
//     group's Settings slider always apply). Asset ids live only in Shared/Audio/SoundRegistry's
//     ASSETS, only on owner-approved sounds, equal to the manifest's robloxId and the verified
//     upload map (tools/audio/audio-ids.mjs, also `node tools/audio/apply-uploads.mjs --check`),
//     and every cue the client names literally exists in the registry.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const playerRel = "src/client/Presentation/Audio/AudioPlayer.luau";
	const registryRel = "src/shared/Audio/SoundRegistry.luau";
	const all = [...walk(join(root, "src", "client")), ...walk(join(root, "src", "shared")), ...walk(join(root, "src", "server"))];
	for (const file of all) {
		const rel = relative(root, file).replaceAll("\\", "/");
		if (rel === playerRel) continue;
		const code = strip(readFileSync(file, "utf8"));
		if (/Instance\.new\("Sound(Group)?"\)/.test(code)) fail(rel, "creates a Sound or SoundGroup; play cues through Presentation/Audio/AudioPlayer");
		if (/\.SoundId\s*=|PlayLocalSound\(/.test(code)) fail(rel, "sets a SoundId or plays a local sound; use Presentation/Audio/AudioPlayer");
	}
	// Ids: only owner-approved sounds hold one, registry = manifest = verified upload map.
	for (const problem of checkAudioIds(root)) fail(registryRel, problem);
	// Every literal cue a client plays exists in the registry (a typo would be silently silent).
	const registry = strip(readFileSync(join(root, registryRel), "utf8"));
	const tutorial = readFileSync(join(root, "src", "shared", "Tutorial", "FirstKnockAudio.luau"), "utf8");
	const known = new Set([
		...[...registry.matchAll(/^\t(\w+) = cue\(/gm)].map((m) => m[1]),
		...[...tutorial.matchAll(/^\t(Tutorial_\w+) = "/gm)].map((m) => m[1]),
	]);
	for (const file of walk(join(root, "src", "client"))) {
		const rel = relative(root, file).replaceAll("\\", "/");
		const code = strip(readFileSync(file, "utf8"));
		for (const m of code.matchAll(/AudioPlayer\.(?:play|setLoop)\(\s*"(\w+)"/g)) {
			if (!known.has(m[1])) fail(rel, `plays unknown cue "${m[1]}" (not in ${registryRel})`);
		}
	}
}

// 15. Purchase prompts (docs/architecture/LAUNCH_STORE.md): the ONLY place that may open a Roblox
//     purchase prompt is the Coins tab (Screens/Hub/CoinShopPanel), and only for a Coin pack's
//     Developer Product. Its id must come from Economy/CoinPacks through UX/CoinShopView: no
//     product id literal anywhere outside CoinPacks, no Game Pass / bundle / subscription prompt,
//     and the panel must never grant or show Coins from the prompt result. The Curiosity Shop's
//     Looks tab stays read-only with its action disabled.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const PANEL = "src/client/UI/Screens/Hub/CoinShopPanel.luau";
	const packsFile = "src/shared/Economy/CoinPacks.luau";
	const productIds = [
		...strip(readFileSync(join(root, packsFile), "utf8")).matchAll(/productId\s*=\s*(\d{6,})/g),
	].map((m) => m[1]);
	if (productIds.length === 0) fail(packsFile, "no Developer Product ids found (the single source of truth)");
	for (const dir of ["client", "shared", "server"]) {
		for (const file of walk(join(root, "src", dir))) {
			const rel = relative(root, file).replaceAll("\\", "/");
			const code = strip(readFileSync(file, "utf8"));
			if (/PromptBundle|PromptSubscription|PromptGamePassPurchase|PromptPremiumPurchase/.test(code)) {
				fail(rel, "opens a Roblox purchase prompt other than a Coin pack's Developer Product");
			}
			if (/Prompt\w*Purchase/.test(code) && rel !== PANEL) {
				fail(rel, "opens a Roblox purchase prompt outside the Coins tab (" + PANEL + ")");
			}
			if (rel !== packsFile) {
				for (const id of productIds) {
					if (new RegExp("\\b" + id + "\\b").test(code)) {
						fail(rel, "hard-codes Developer Product id " + id + "; read it from Economy/CoinPacks");
					}
				}
			}
		}
	}
	const panelFile = join(root, PANEL);
	if (existsSync(panelFile)) {
		const code = strip(readFileSync(panelFile, "utf8"));
		if (!/PromptProductPurchase\(\s*localPlayer\s*,\s*tile\.productId\s*\)/.test(code)) {
			fail(PANEL, "must prompt with tile.productId (from CoinPacks via CoinShopView)");
		}
		if (/balance\s*\+=|balance\s*=\s*balance\s*\+|\.coins\s*\+=/.test(code)) {
			fail(PANEL, "must never add Coins locally; only the server's push or published balance counts");
		}
		const finished = code.match(/PromptProductPurchaseFinished:Connect\(([\s\S]*?)\n\t\)\n/);
		if (finished && /balance\s*=|confirmed|granted\(|balanceSeen/.test(finished[1])) {
			fail(PANEL, "PromptProductPurchaseFinished must not confirm or award Coins");
		}
	}
	const shop = files.find((f) => f.rel.endsWith("Screens/Hub/CuriosityShop.luau"));
	if (shop && !/purchase\.setEnabled\(false\)/.test(shop.source)) {
		fail(shop.rel, "the Looks tab's purchase action must start disabled");
	}
}

// 16. "Beginner" is internal terminology only (docs/architecture/THE_YARD.md): no user-visible string
//     in the client or the UX view models may say Beginner, Rookie or Newbie; the place is THE
//     YARD. A string literal is user-visible when it contains whitespace. Single-token literals are
//     internal identifiers (the "Beginner" role, module and ScreenGui names, analytics event
//     names such as beginner_graduated, remote intents such as query.beginner) and "[Beginner] ..."
//     log tags are developer output. Comments are never scanned. Anything else is whitelisted
//     here, precisely (file + exact literal).
{
	const WORDS = /\b(beginners?|rookies?|newbies?)\b|beginner(?=[A-Z_ ])/i;
	const WHITELIST = new Map([
		// Eligibility's withheld REASON is an internal key (src/shared/Match/Eligibility.luau); the
		// player reads the value, "You've graduated: earn in Spookside now!".
		["src/shared/UX/SliceViews.luau", new Set(["graduated players cannot earn in the Beginner experience"])],
	]);
	const scanned = [
		...client.map((f) => f),
		...walk(join(root, "src", "shared", "UX")).map((file) => ({
			rel: relative(root, file).replaceAll("\\", "/"),
			source: readFileSync(file, "utf8"),
		})),
	];
	for (const { rel, source } of scanned) {
		if (!rel.endsWith(".luau")) continue;
		const allowed = WHITELIST.get(rel) ?? new Set();
		for (const text of strings(source)) {
			if (!/\s/.test(text) || !WORDS.test(text)) continue;
			if (text.startsWith("[") || allowed.has(text)) continue;
			fail(rel, `user-visible string "${text}" names Beginner/Rookie/Newbie; say THE YARD (docs/architecture/THE_YARD.md)`);
		}
	}
}

// DEV-ONLY Vampire (Flags/DevTestGate): the draft skin template and the opt-in attribute may be
// mounted by production-test.project.json ONLY. No other Rojo project may carry either.
{
	const projects = readdirSync(root).filter((name) => name.endsWith(".project.json"));
	for (const name of projects) {
		const text = readFileSync(join(root, name), "utf8");
		const draft = text.includes("skins_draft") || text.includes("SS_VampireTest");
		if (name === "production-test.project.json") {
			if (!(text.includes("skins_draft") && text.includes("SS_VampireTest"))) {
				fail(name, "must mount assets/skins_draft and set the SS_VampireTest attribute (the Vampire test place)");
			}
		} else if (draft) {
			fail(name, "must not mount assets/skins_draft or set SS_VampireTest: the Vampire is test-place-only until the owner approves");
		}
	}
}

// Vampire asset ownership (assets/skins_draft/vampire_assets.json): every asset id the template
// references must be listed there as owned by RolaWorks, and the superseded draft ids uploaded to
// the owner's personal account must never be referenced anywhere in src/ or assets/.
{
	const template = join(root, "assets/skins_draft/SS_Vampire_Default.rbxmx");
	const manifestPath = join(root, "assets/skins_draft/vampire_assets.json");
	const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
	const owned = new Set(
		manifest.assets
			.filter(() => manifest.owner && manifest.owner.groupId === 446344096)
			.map((a) => String(a.id)),
	);
	for (const a of manifest.animations ?? []) owned.add(String(a.id));
	const referencing = [template, join(root, "src/client/Presentation/Monsters/Vampire.luau")];
	for (const file of referencing) {
		const ids = new Set([...readFileSync(file, "utf8").matchAll(/rbxassetid:\/\/(\d+)/g)].map((m) => m[1]));
		for (const id of ids) {
			if (!owned.has(id)) fail(file, `asset ${id} is not in vampire_assets.json as RolaWorks-owned`);
		}
	}
	const forbidden = ["89182824837820", "85258232985533"];
	const walk = (dir) =>
		readdirSync(dir, { withFileTypes: true }).flatMap((e) =>
			e.isDirectory() ? walk(join(dir, e.name)) : [join(dir, e.name)],
		);
	for (const file of [...walk(join(root, "src")), template]) {
		const text = readFileSync(file, "utf8");
		for (const id of forbidden) {
			if (text.includes(id)) fail(file, `references the superseded personal-account Vampire draft asset ${id}`);
		}
	}
}

if (problems.length > 0) {
	console.log(problems.join("\n"));
	process.exit(1);
}
console.log(`ui-static-checks: clean (${files.length} UI modules)`);
