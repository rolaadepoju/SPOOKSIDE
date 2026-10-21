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
//  15. Purchase prompts only in the purchase flows (ShopPurchase, CoinShopPanel), ids only from Economy/ProductIds, never a grant from the prompt result.
//  17. The Curiosity Shop v2: gating, ONE price with the official Robux glyph, computed honest labels and no discount copy, the centralised TEMP greybox, no per-frame work, the Blender manifest against the kit contract.
//  18. The crate reveal: centralised TEMP greybox, no per-frame work, full teardown, manifest vs kit contract,
//      the crate family's manifest vs UX/CrateTypes, presentation never reaching the roll.
//  16. "Beginner" is internal terminology only: no user-visible string says Beginner/Rookie/Newbie.
//  19. No pay-to-win: gameplay, rank, Mastery and matchmaking modules never read a purchase source.
//  20. The INACTIVE CONTRACT: hidden, covered or closing UI takes no input (one Controls.onActivated,
//      panels inert from the first frame of their close, modals registered with UI/Ink/InputGate).
//  21. Identity cosmetics: palette keys exist in Theme, nameplate / Mastery label contrast, an event-driven overhead plate.
//
// Usage: node tools/tests/ui-static-checks.mjs

import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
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
	// Keep reports false; only a Capture round (its own rules end it) may report true.
	if (!/scoreTargetReached = (false|isCapture())/.test(service) || /"ScoreTarget"/.test(service)) {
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

// 15. Purchase prompts (docs/architecture/LAUNCH_STORE.md): the ONLY places that may open a Roblox
//     purchase prompt are the Coin purchase flow of the Curiosity Shop v2 (Screens/Hub/ShopPurchase)
//     and the internal table tester's panel (Screens/Hub/CoinShopPanel), and only for a Coin pack's
//     Developer Product (or, in ShopPurchase.cosmetic, a premium cosmetic's product id from the
//     server's catalog). Ids come from Economy/ProductIds (per universe): no product id literal
//     anywhere outside ProductIds, no Game Pass / bundle / subscription prompt, and neither
//     file may grant or show Coins from the prompt result (PromptProductPurchaseFinished is read only
//     there, and only to move the flow to "waiting for the receipt"). The shop screen itself
//     (ShopV2) never touches MarketplaceService. The tester's Looks tab stays read-only with its
//     action disabled.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const PANELS = ["src/client/UI/Screens/Hub/CoinShopPanel.luau", "src/client/UI/Screens/Hub/ShopPurchase.luau"];
	const GAME_PASS_FLOW = "src/client/UI/Screens/Hub/PassPurchase.luau";
	const PREMIUM_PROMPT_FLOW = "src/client/Controllers/NativePromptController.luau";
	// Product ids are per universe and live ONLY in Economy/ProductIds (one `key = id,` line each).
	const packsFile = "src/shared/Economy/ProductIds.luau";
	const productIds = [
		...strip(readFileSync(join(root, packsFile), "utf8")).matchAll(/^\s+\w+\s*=\s*(\d{6,}),/gm),
	].map((m) => m[1]);
	if (productIds.length === 0) fail(packsFile, "no Developer Product ids found (the single source of truth)");
	for (const dir of ["client", "shared", "server"]) {
		for (const file of walk(join(root, "src", dir))) {
			const rel = relative(root, file).replaceAll("\\", "/");
			// Roblox Premium (a Roblox-owned subscription prompt, no game product) opens from ONE file.
			const raw = strip(readFileSync(file, "utf8"));
			const code = rel === PREMIUM_PROMPT_FLOW ? raw.replace(/PromptPremiumPurchase\w*/g, "") : raw;
			if (/PromptBundle|PromptSubscription|PromptPremiumPurchase/.test(code)) {
				fail(rel, "opens a Roblox purchase prompt other than a Coin pack's Developer Product or a Game Pass");
			}
			// A Game Pass prompt belongs to ONE client file (Screens/Hub/PassPurchase), with a pass id
			// the server's passes view gave (Entitlements/GamePassView.promptId); the server only
			// listens for PromptGamePassPurchaseFinished, to re-read ownership.
			if (/PromptGamePassPurchase\b/.test(code) && rel !== GAME_PASS_FLOW) {
				fail(rel, "opens a Game Pass prompt outside " + GAME_PASS_FLOW);
			}
			if (/Prompt(?!GamePassPurchase)\w*Purchase/.test(code) && !PANELS.includes(rel)) {
				fail(rel, "opens a Roblox purchase prompt outside the Coin purchase flow (" + PANELS.join(", ") + ")");
			}
			if (rel !== packsFile) {
				for (const id of productIds) {
					if (new RegExp("\\b" + id + "\\b").test(code)) {
						fail(rel, "hard-codes Developer Product id " + id + "; read it from Economy/ProductIds");
					}
				}
			}
		}
	}
	for (const panel of PANELS) {
		const panelFile = join(root, panel);
		if (!existsSync(panelFile)) {
			fail(panel, "the Coin purchase flow file is missing");
			continue;
		}
		const code = strip(readFileSync(panelFile, "utf8"));
		if (!/PromptProductPurchase\(\s*localPlayer\s*,\s*tile\.productId\s*\)/.test(code)) {
			fail(panel, "must prompt with tile.productId (from CoinPacks via CoinShopView)");
		}
		if (/balance\s*\+=|balance\s*=\s*balance\s*\+|\.coins\s*\+=/.test(code)) {
			fail(panel, "must never add Coins locally; only the server's push or published balance counts");
		}
		const finished = code.match(/PromptProductPurchaseFinished:Connect\(([\s\S]*?)\n\t\)\n/);
		if (!finished) fail(panel, "no PromptProductPurchaseFinished handler found to check");
		if (finished && /balance\s*=|confirmed|granted\(|balanceSeen|hooks\.refresh/.test(finished[1])) {
			fail(panel, "PromptProductPurchaseFinished must not confirm or award Coins");
		}
		if (!/Session\.on\(\s*\w+\.PUSH_TOPIC/.test(code) || !/PUSH_TOPIC\s*=\s*"store\.coinsGranted"/.test(code)) {
			fail(panel, "must confirm from the server's store.coinsGranted push");
		}
	}
	const shop = files.find((f) => f.rel.endsWith("Screens/Hub/CuriosityShop.luau"));
	if (shop && !/purchase\.setEnabled\(false\)/.test(shop.source)) {
		fail(shop.rel, "the Looks tab's purchase action must start disabled");
	}
	// The Game Pass flow: the id comes from the server's passes view (GamePassView.promptId, which
	// is nil for a pass with id 0 or one already owned), the prompt result is never read as
	// ownership, and no Robux number is printed (Roblox's prompt shows the real price).
	const passFile = join(root, GAME_PASS_FLOW);
	if (!existsSync(passFile)) {
		fail(GAME_PASS_FLOW, "the Game Pass purchase flow file is missing");
	} else {
		const code = strip(readFileSync(passFile, "utf8"));
		if (!/GamePassView\.promptId\(/.test(code) || !/PromptGamePassPurchase\(\s*Players\.LocalPlayer\s*,\s*gamePassId\s*\)/.test(code)) {
			fail(GAME_PASS_FLOW, "must prompt with the id from GamePassView.promptId (the server's view)");
		}
		if (/PromptGamePassPurchaseFinished|wasPurchased/.test(code)) {
			fail(GAME_PASS_FLOW, "the client never reads the prompt result as ownership; the server re-reads it");
		}
	}
	for (const rel of ["src/client/UI/Screens/Hub/PassesBook.luau", GAME_PASS_FLOW]) {
		if (existsSync(join(root, rel)) && /Robux|R\$|\.robux\b/.test(strip(readFileSync(join(root, rel), "utf8")))) {
			fail(rel, "prints a Robux price (Roblox's prompt shows the real one)");
		}
	}
}

// 17. The Curiosity Shop v2 (docs/design/SHOP_PRESENTATION_V2.md, docs/ui/SHOP_V2_RUNTIME.md).
//     * Gating: the old Coins table (CuriosityShop) is opened only by Books and only behind the
//       Studio-only DevStoreTable switch; the new shop (ShopV2) is the default behind the same
//       storePreview door.
//     * ONE price per view, the official Robux glyph (U+E002) defined once in UX/ShopSceneView, no
//       Coins-per-Robux maths and no product id in the shop's modules; the shop screen never touches
//       MarketplaceService or PromptProductPurchaseFinished.
//     * Honest labels: BEST VALUE / ROSTER VALUE are COMPUTED in UX/CoinShopView.labels and reach the
//       shop only as the slip's stamp; no MOST POPULAR claim without purchase data; no discount,
//       "% OFF", strike-through, was-price or limited-time copy.
//     * The TEMP greybox is centralised: only Presentation/Shop/ShopTempKit builds shop geometry
//       from code, every part it makes carries TempArt = "shopGreybox", and nothing under
//       Presentation/Shop or the shop screen runs per frame or names an asset id.
//     * If the Blender worker's manifest (assets/shop/shop_kit.json) exists it must satisfy the
//       kit contract (UX/ShopKitContract).
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const read = (rel) => (existsSync(join(root, rel)) ? readFileSync(join(root, rel), "utf8") : null);
	const books = strip(read("src/client/UI/Screens/Hub/Books.luau") ?? "");
	const v2 = strip(read("src/client/UI/Screens/Hub/ShopV2.luau") ?? "");
	const view = strip(read("src/shared/UX/ShopSceneView.luau") ?? "");
	const tempKit = read("src/client/Presentation/Shop/ShopTempKit.luau") ?? "";
	const presenter = strip(read("src/client/Presentation/Shop/ShopScenePresenter.luau") ?? "");
	const shopFiles = [];
	for (const file of walk(join(root, "src", "client", "Presentation", "Shop"))) {
		shopFiles.push({ rel: relative(root, file).replaceAll("\\", "/"), code: strip(readFileSync(file, "utf8")) });
	}
	if (!v2) fail("src/client/UI/Screens/Hub/ShopV2.luau", "the Curiosity Shop v2 screen is missing");
	if (!/ShopV2\.devTable\(\)/.test(books) || !/ShopV2\.open\(/.test(books)) {
		fail("src/client/UI/Screens/Hub/Books.luau", "the Hub door must open ShopV2, with the old table only behind ShopV2.devTable()");
	}
	for (const f of files) {
		if (!f.rel.endsWith("Screens/Hub/Books.luau") && /require\(script\.Parent\.CuriosityShop\)/.test(f.source)) {
			fail(f.rel, "only Books may open the internal Coins table tester (CuriosityShop)");
		}
	}
	if (!/DEV_TABLE_ATTRIBUTE\s*=\s*"DevStoreTable"/.test(v2) || !/IsStudio\(\)/.test(v2)) {
		fail("src/client/UI/Screens/Hub/ShopV2.luau", "the old table switch must be the Studio-only DevStoreTable attribute");
	}
	if (/MarketplaceService|PromptProductPurchase|\.productId\b/.test(v2)) {
		fail("src/client/UI/Screens/Hub/ShopV2.luau", "the shop screen must not touch MarketplaceService or a product id (ShopPurchase owns the flow)");
	}
	const glyphFiles = [];
	for (const dir of ["client", "shared", "server"]) {
		for (const file of walk(join(root, "src", dir))) {
			const code = strip(readFileSync(file, "utf8"));
			if (/0xE002|\\u\{E002\}|\uE002/i.test(code)) glyphFiles.push(relative(root, file).replaceAll("\\", "/"));
		}
	}
	if (glyphFiles.length !== 1 || glyphFiles[0] !== "src/shared/UX/ShopSceneView.luau") {
		problems.push("the Robux glyph (U+E002) must be defined once, in src/shared/UX/ShopSceneView.luau (found: " + (glyphFiles.join(", ") || "none") + ")");
	}
	if (!/ticket\.glyph\s*\.\./.test(v2)) fail("src/client/UI/Screens/Hub/ShopV2.luau", "the ticket price must be drawn with the ShopSceneView Robux glyph");
	for (const [rel, code] of [["src/shared/UX/ShopSceneView.luau", view], ["src/client/UI/Screens/Hub/ShopV2.luau", v2]]) {
		if (/per Robux|Coins per|coinsPerRobux|robux\s*\/\s*coins|coins\s*\/\s*robux/i.test(code)) {
			fail(rel, "Coins-per-Robux maths or copy (a pack's price stands alone)");
		}
		// Value labels are COMPUTED in UX/CoinShopView.labels from the pack data and reach the shop
		// only as the slip's stamp; the shop never names or decides one.
		if (/Best value|BEST VALUE|bestValue|Roster value|ROSTER VALUE|Most popular|MOST POPULAR/.test(code)) {
			fail(rel, "names a value label; labels are computed in UX/CoinShopView.labels only");
		}
	}
	// Honest pricing: no discount theatre anywhere in the shop's modules.
	{
		const coinView = strip(read("src/shared/UX/CoinShopView.luau") ?? "");
		for (const [rel, code] of [
			["src/shared/UX/ShopSceneView.luau", view],
			["src/client/UI/Screens/Hub/ShopV2.luau", v2],
			["src/shared/UX/CoinShopView.luau", coinView],
		]) {
			if (/%\s*off|<s>|<strike>|discount|limited time|was \d/i.test(code) || /"[^"\n]*\b(OFF|SALE)\b[^"\n]*"/.test(code)) {
				fail(rel, "discount / strike-through / limited-time copy (honest pricing labels only)");
			}
		}
		if (!/function CoinShopView\.labels\(/.test(coinView) || !/MOST_POPULAR_PACK = nil/.test(coinView)) {
			fail("src/shared/UX/CoinShopView.luau", "labels must be computed by CoinShopView.labels, with no MOST POPULAR claim before purchase data exists");
		}
	}
	if (/\b(tile|pack)\.(priceText|robux)\b/.test(v2)) {
		fail("src/client/UI/Screens/Hub/ShopV2.luau", "the price is drawn from the ticket view model only (ShopSceneView.ticket)");
	}
	// The Coin-pack art is TEMP-centralised in UX/ShopArt: the one place that names a shop image id
	// (0 until the lead uploads the PNG), every listed file exists, the screen asks ShopArt and the
	// shop modules name no rbxassetid of their own.
	{
		const artRel = "src/shared/UX/ShopArt.luau";
		const art = read(artRel);
		if (!art) fail(artRel, "missing (the one registry of the shop's authored 2D art)");
		else {
			const dir = (art.match(/local DIR = "([^"]+)"/) ?? [])[1];
			if (dir !== "art/launch/monetization/coin_packs/") fail(artRel, "DIR must point at art/launch/monetization/coin_packs/");
			const listed = [...art.matchAll(/file = DIR \.\. "([^"]+)", id = (\d+)/g)];
			if (listed.length !== 15) fail(artRel, `expected 15 listed files (5 packs x icon, card, render), found ${listed.length}`);
			for (const [, file] of listed) {
				if (!existsSync(join(root, dir ?? "", file))) fail(artRel, `lists ${dir}${file} which does not exist`);
			}
			if (/rbxassetid:\/\/\d/.test(strip(art))) fail(artRel, "ids are numbers in the table; the rbxassetid:// string is built by ShopArt.image");
		}
		if (!/ShopArt\.image\(/.test(v2)) fail("src/client/UI/Screens/Hub/ShopV2.luau", "the shop must ask UX/ShopArt for pack art (never name an id)");
		for (const dir of ["client", "server"]) {
			for (const file of walk(join(root, "src", dir))) {
				const rel = relative(root, file).replaceAll("\\", "/");
				if (/coin_packs|pocket_card|stash_card|vault_card|haul_card|pouch_card/i.test(strip(readFileSync(file, "utf8")))) {
					fail(rel, "names a Coin-pack art file; only UX/ShopArt does");
				}
			}
		}
	}
	// Centralised TEMP greybox.
	for (const { rel, code } of shopFiles) {
		if (!rel.endsWith("/ShopTempKit.luau") && /Instance\.new\(\s*"(Part|MeshPart|WedgePart|CornerWedgePart|TrussPart|SpawnLocation|UnionOperation)"/.test(code)) {
			fail(rel, "builds geometry from code outside Presentation/Shop/ShopTempKit (the one centralised TEMP greybox)");
		}
		if (/RenderStepped|Heartbeat|PreRender|PostSimulation|BindToRenderStep|Stepped/.test(code)) {
			fail(rel, "per-frame work in the shop scene (tweens and events only)");
		}
		if (/rbxassetid|MeshId|TextureID|SoundId/.test(code)) fail(rel, "names an asset id (the greybox is code geometry; real meshes arrive through ReplicatedStorage.ShopKit)");
	}
	if (/Instance\.new\(\s*"(Part|MeshPart|WedgePart)"|RenderStepped|Heartbeat/.test(v2)) {
		fail("src/client/UI/Screens/Hub/ShopV2.luau", "the shop screen builds no 3D geometry and runs nothing per frame");
	}
	const keptTemp = (tempKit.match(/Instance\.new\("Part"\)/g) ?? []).length;
	if (keptTemp !== 1 || !/part:SetAttribute\(ShopTempKit\.TEMP_ATTRIBUTE, ShopTempKit\.TEMP_VALUE\)/.test(tempKit) || !/TEMP_VALUE\s*=\s*"shopGreybox"/.test(tempKit)) {
		fail("src/client/Presentation/Shop/ShopTempKit.luau", "every greybox part must come from one constructor that marks TempArt = shopGreybox");
	}
	if (!/ShopTempKit\.load\(\)/.test(presenter)) fail("src/client/Presentation/Shop/ShopScenePresenter.luau", "the scene must take its geometry from ShopTempKit.load (the authored kit, else the TEMP greybox)");
	if (!/destroy\(\)/.test(presenter) || !/AncestryChanged/.test(presenter) || !/viewport:Destroy\(\)/.test(presenter)) {
		fail("src/client/Presentation/Shop/ShopScenePresenter.luau", "the scene must tear down fully (destroy, AncestryChanged, viewport:Destroy)");
	}
	// The Blender worker's manifest, when it exists, against the contract's names.
	const manifestPath = join(root, "assets", "shop", "shop_kit.json");
	if (existsSync(manifestPath)) {
		const contract = read("src/shared/UX/ShopKitContract.luau") ?? "";
		const required = [
			...[...contract.matchAll(/\{ name = "(SHOP_\w+)", kind = "scene" \}/g)].map((m) => m[1]),
			...[...(contract.match(/ANCHORS = table\.freeze\(\{([\s\S]*?)\}\)/)?.[1] ?? "").matchAll(/"(\w+)"/g)].map((m) => m[1]),
		];
		const names = new Set();
		try {
			const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
			for (const key of ["pieces", "anchors", "cameras"]) {
				const value = manifest[key];
				if (Array.isArray(value)) value.forEach((v) => names.add(typeof v === "string" ? v : v?.name));
				else if (value && typeof value === "object") Object.keys(value).forEach((k) => names.add(k));
			}
			// The Blender kit nests each piece's anchors under pieces.<name>.anchors.
			const pieces = manifest.pieces;
			const list = Array.isArray(pieces) ? pieces : pieces && typeof pieces === "object" ? Object.values(pieces) : [];
			for (const piece of list) {
				if (piece && typeof piece.anchors === "object") Object.keys(piece.anchors).forEach((k) => names.add(k));
			}
			for (const name of required) if (!names.has(name)) fail("assets/shop/shop_kit.json", "missing " + name + " (src/shared/UX/ShopKitContract)");
		} catch (error) {
			fail("assets/shop/shop_kit.json", "is not valid JSON: " + error.message);
		}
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

// Monster skins: every launch monster's templates ship in assets/skins, the MonsterSkins mount of
// the production project (2026-10-18). No Rojo project mounts assets/skins_draft (Blender/clip
// sources only). The DEV test-gate attributes (SS_VampireTest, SS_LaunchMonsterTest, SS_MummyTest)
// gate only the /spk grant shortcuts now, and only production-test.project.json may set them.
{
	const projects = readdirSync(root).filter((name) => name.endsWith(".project.json"));
	const gates = ["SS_VampireTest", "SS_LaunchMonsterTest", "SS_MummyTest"];
	for (const name of projects) {
		const text = readFileSync(join(root, name), "utf8");
		if (text.includes("skins_draft")) fail(name, "must not mount assets/skins_draft: skin templates ship in assets/skins");
		const setsGate = gates.some((gate) => text.includes(gate));
		if (name === "production-test.project.json") {
			if (!gates.every((gate) => text.includes(gate))) {
				fail(name, "must set SS_VampireTest, SS_LaunchMonsterTest and SS_MummyTest (the /spk grant shortcuts of the DEV test place)");
			}
		} else if (setsGate) {
			fail(name, "must not set SS_VampireTest / SS_LaunchMonsterTest / SS_MummyTest: the /spk grant shortcuts are test-place-only");
		}
	}
	const production = JSON.parse(readFileSync(join(root, "default.project.json"), "utf8"));
	if (production.tree?.ReplicatedStorage?.MonsterSkins?.$path !== "assets/skins") {
		fail("default.project.json", "must mount assets/skins as ReplicatedStorage.MonsterSkins");
	}
	// Every skin template the catalogs name ships as assets/skins/<template>.rbxmx whose root
	// instance carries the same name (the presentation finds templates by name).
	const templates = new Set();
	for (const m of readFileSync(join(root, "src/shared/Catalog/SkinCatalog.luau"), "utf8").matchAll(/template = "([A-Za-z0-9_]+)"/g)) {
		templates.add(m[1]);
	}
	const launch = readFileSync(join(root, "src/shared/Catalog/LaunchCatalog.luau"), "utf8");
	for (const m of launch.matchAll(/(alt|premium)Template = "([A-Za-z0-9_]+)",[\s\S]*?\1Art = "([A-Z]+)"/g)) {
		if (m[3] === "FINAL") templates.add(m[2]);
	}
	for (const template of templates) {
		const file = join(root, "assets/skins", `${template}.rbxmx`);
		if (!existsSync(file)) {
			fail("assets/skins", `catalog skin template ${template} has no ${template}.rbxmx`);
			continue;
		}
		const rootName = readFileSync(file, "utf8").match(/<string name="Name">([^<]*)<\/string>/);
		if (!rootName || rootName[1] !== template) fail(file, `root instance must be named ${template}`);
	}
}

// Shop kit asset ownership (assets/shop/shop_kit_assets.json): every asset id ShopKit.rbxmx
// references must be listed there, and the manifest must name RolaWorks as the owner.
{
	const kitPath = join(root, "assets/shop/ShopKit.rbxmx");
	const manifestPath = join(root, "assets/shop/shop_kit_assets.json");
	if (existsSync(kitPath)) {
		const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
		if (!manifest.owner || manifest.owner.groupId !== 446344096) fail(manifestPath, "owner must be RolaWorks (446344096)");
		const listed = new Set([...(manifest.meshIds ?? []), ...(manifest.atlasIds ?? [])].map(String));
		const ids = new Set([...readFileSync(kitPath, "utf8").matchAll(/rbxassetid:\/\/(\d+)/g)].map((m) => m[1]));
		for (const id of ids) if (!listed.has(id)) fail("assets/shop/ShopKit.rbxmx", `asset ${id} is not in shop_kit_assets.json`);
	}
}

// Coin-monster asset ownership (assets/skin_manifests/<m>_assets.json, RolaWorks group 446344096):
// every asset id a monster's templates reference must be listed in its manifest, and the manifest
// must name RolaWorks. The presentation profile (src/client/Presentation/Monsters/<Name>.luau) may
// reference only manifest ids and must carry EVERY manifest animation id but `notInProfile` (the
// Vampire's emote clip lives in EmoteClips): the clip ids are recorded in both places or it fails.
{
	const MONSTERS = {
		vampire: {
			templates: ["SS_Vampire_Default_FBX", "SS_Vampire_Skin_Alt_FBX", "SS_Vampire_Skin_Premium_FBX"],
			extra: [],
			notInProfile: ["vampire_emote_coin"],
		},
		mummy: { templates: ["SS_Mummy_Default_FBX"], extra: [] },
		patchwork: { templates: ["SS_Patchwork_Default_FBX"], extra: [] },
		scarecrow: { templates: ["SS_Scarecrow_Default_FBX"], extra: [] },
		gargoyle: { templates: ["SS_Gargoyle_Default_FBX"], extra: [] },
		slime: { templates: ["SS_Slime_Default_FBX"], extra: [] },
	};
	const idsIn = (file) => new Set([...readFileSync(file, "utf8").matchAll(/rbxassetid:\/\/(\d+)/g)].map((m) => m[1]));
	for (const [monster, spec] of Object.entries(MONSTERS)) {
		const name = monster[0].toUpperCase() + monster.slice(1);
		const manifestPath = join(root, `assets/skin_manifests/${monster}_assets.json`);
		if (!existsSync(manifestPath)) {
			fail(manifestPath, "missing: every Coin monster ships with an ownership manifest");
			continue;
		}
		const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
		if (!manifest.owner || manifest.owner.groupId !== 446344096) fail(manifestPath, "owner must be RolaWorks (446344096)");
		const owned = new Set([...(manifest.assets ?? []), ...(manifest.animations ?? [])].map((a) => String(a.id)));
		for (const a of owned) if (!/^\d+$/.test(a)) fail(manifestPath, `bad asset id ${a}`);
		const referencing = [
			...spec.templates.map((t) => join(root, "assets/skins", `${t}.rbxmx`)),
			...spec.extra.map((f) => join(root, f)),
		];
		for (const file of referencing) {
			if (!existsSync(file)) {
				fail(file, "missing");
				continue;
			}
			for (const id of idsIn(file)) if (!owned.has(id)) fail(file, `asset ${id} is not in ${monster}_assets.json as RolaWorks-owned`);
		}
		const profile = join(root, `src/client/Presentation/Monsters/${name}.luau`);
		if (!existsSync(profile)) {
			fail(profile, "missing: every Coin monster has a presentation profile");
			continue;
		}
		const used = idsIn(profile);
		for (const id of used) if (!owned.has(id)) fail(profile, `clip ${id} is not in ${monster}_assets.json as RolaWorks-owned`);
		for (const a of manifest.animations ?? []) {
			if ((spec.notInProfile ?? []).includes(a.key)) continue;
			if (!used.has(String(a.id))) fail(profile, `manifest clip ${a.clip ?? a.key} (${a.id}) is missing from the profile's CLIP_IDS`);
		}
	}
	// Personality emote clips (Presentation/EmoteClips): each entry's id must be RolaWorks-owned on the
	// record of ITS monster: the Coin monster's <m>_assets.json, or (the starters, which have no asset
	// manifest) the presentation clip upload record with that exact id.
	{
		const emotePath = join(root, "src/client/Presentation/EmoteClips.luau");
		const clipsManifest = JSON.parse(readFileSync(join(root, "assets/skin_manifests/presentation_clips_upload.json"), "utf8"));
		const uploaded = new Set(clipsManifest.clips.filter((c) => c.assetId && /RolaWorks/.test(c.uploadCreator ?? "")).map((c) => String(c.assetId)));
		const src = readFileSync(emotePath, "utf8");
		for (const m of src.matchAll(/\t(\w+)_emote_coin = \{[^}]*?monster = "(\w+)"[^}]*?rbxassetid:\/\/(\d+)/g)) {
			const [, item, monster, id] = m;
			if (item !== monster) fail(emotePath, `${item}_emote_coin is registered to ${monster}`);
			const manifestPath = join(root, `assets/skin_manifests/${monster}_assets.json`);
			let owned = uploaded.has(id);
			if (!owned && existsSync(manifestPath)) {
				const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
				owned = [...(manifest.assets ?? []), ...(manifest.animations ?? [])].some((a) => String(a.id) === id);
			}
			if (!owned) fail(emotePath, `asset ${id} (${monster}) is not on a RolaWorks ownership record`);
		}
	}
	// Assets known to be owned by the owner's PERSONAL account, never RolaWorks: the superseded
	// Vampire drafts, and a TexturePack Studio auto-created when a CS_KitAtlas2 SurfaceAppearance
	// was saved (it shipped in HUB_Gate; the RolaWorks pack 102653601653637 holds the same maps).
	const forbidden = ["89182824837820", "85258232985533", "108000362375188"];
	const walk = (dir) =>
		readdirSync(dir, { withFileTypes: true }).flatMap((e) =>
			e.isDirectory() ? walk(join(dir, e.name)) : [join(dir, e.name)],
		);
	const shipped = [
		...walk(join(root, "src")),
		...walk(join(root, "assets")).filter((file) => file.endsWith(".rbxmx")),
	];
	for (const file of shipped) {
		const text = readFileSync(file, "utf8");
		for (const id of forbidden) {
			if (text.includes(id)) fail(file, `references personal-account asset ${id} (must be RolaWorks-owned)`);
		}
	}
}

// Unlock doors ownership (assets/yard/unlock_doors_assets.json), the same rule as the kits below.
{
	const kitPath = join(root, "assets/yard/UnlockDoors.rbxmx");
	const manifestPath = join(root, "assets/yard/unlock_doors_assets.json");
	if (existsSync(kitPath)) {
		const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
		if (!manifest.owner || manifest.owner.groupId !== 446344096) fail(manifestPath, "owner must be RolaWorks (446344096)");
		const listed = new Set((manifest.meshIds ?? []).map(String));
		const ids = new Set([...readFileSync(kitPath, "utf8").matchAll(/rbxassetid:\/\/(\d+)/g)].map((m) => m[1]));
		for (const id of ids) if (!listed.has(id)) fail("assets/yard/UnlockDoors.rbxmx", `asset ${id} is not in unlock_doors_assets.json`);
	}
}

// Crate kit asset ownership (assets/crate/crate_kit_assets.json): every asset id CrateKit.rbxmx
// references must be listed there, and the manifest must name RolaWorks as the owner.
{
	const kitPath = join(root, "assets/crate/CrateKit.rbxmx");
	const manifestPath = join(root, "assets/crate/crate_kit_assets.json");
	if (existsSync(kitPath)) {
		const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
		if (!manifest.owner || manifest.owner.groupId !== 446344096) fail(manifestPath, "owner must be RolaWorks (446344096)");
		const listed = new Set([...(manifest.meshIds ?? []), ...(manifest.atlasIds ?? [])].map(String));
		const ids = new Set([...readFileSync(kitPath, "utf8").matchAll(/rbxassetid:\/\/(\d+)/g)].map((m) => m[1]));
		for (const id of ids) if (!listed.has(id)) fail("assets/crate/CrateKit.rbxmx", `asset ${id} is not in crate_kit_assets.json`);
	}
}

// 18. The crate reveal (docs/design/CRATE_REVEAL.md, docs/design/CRATE_AND_COSMETICS_RULES.md).
//     * The TEMP greybox is centralised: only Presentation/Crate/CrateTempKit builds crate geometry
//       from code, every part it makes carries TempArt = "crateGreybox" from one constructor, and
//       nothing under Presentation/Crate runs per frame or names an asset id.
//     * One owner per ScreenGui (CrateReveal) and it tears down fully (destroy, Destroying,
//       AncestryChanged, stage:destroy, Kit.closeModal).
//     * The reveal never opens a purchase prompt, and the Studio dev trigger is Studio-only.
//     * The Blender manifest (assets/crate/crate_kit.json) matches the kit contract in
//       UX/CrateRevealView: the part names, the anchor names AND values, and the camera names.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const read = (rel) => (existsSync(join(root, rel)) ? readFileSync(join(root, rel), "utf8") : null);
	const crateDir = join(root, "src", "client", "Presentation", "Crate");
	const crateFiles = existsSync(crateDir)
		? walk(crateDir).map((file) => ({ rel: relative(root, file).replaceAll("\\", "/"), code: strip(readFileSync(file, "utf8")) }))
		: [];
	const tempKitRel = "src/client/Presentation/Crate/CrateTempKit.luau";
	const tempKit = read(tempKitRel) ?? "";
	const reveal = strip(read("src/client/Presentation/Crate/CrateReveal.luau") ?? "");
	const stage = strip(read("src/client/Presentation/Crate/CrateStage.luau") ?? "");
	const controller = strip(read("src/client/Controllers/CrateController.luau") ?? "");
	const view = read("src/shared/UX/CrateRevealView.luau") ?? "";
	if (crateFiles.length === 0) fail("src/client/Presentation/Crate", "the crate reveal presentation is missing");
	for (const { rel, code } of crateFiles) {
		if (rel !== tempKitRel && /Instance\.new\(\s*"(Part|MeshPart|WedgePart|CornerWedgePart|TrussPart|SpawnLocation|UnionOperation)"/.test(code)) {
			fail(rel, "builds geometry from code outside Presentation/Crate/CrateTempKit (the one centralised TEMP greybox)");
		}
		if (/RenderStepped|Heartbeat|PreRender|PostSimulation|BindToRenderStep|Stepped/.test(code)) {
			fail(rel, "per-frame work in the crate reveal (tweens and events only)");
		}
		if (/rbxassetid|MeshId|TextureID|SoundId/.test(code)) fail(rel, "names an asset id (the greybox is code geometry; real meshes arrive through ReplicatedStorage.CrateKit)");
		if (/MarketplaceService|PromptProductPurchase|PromptPurchase/.test(code)) fail(rel, "the reveal never opens a purchase prompt (the server already charged and granted)");
	}
	const keptTemp = (tempKit.match(/Instance\.new\("Part"\)/g) ?? []).length;
	if (keptTemp !== 1 || !/part:SetAttribute\(CrateTempKit\.TEMP_ATTRIBUTE, CrateTempKit\.TEMP_VALUE\)/.test(tempKit) || !/TEMP_VALUE\s*=\s*"crateGreybox"/.test(tempKit)) {
		fail(tempKitRel, "every greybox part must come from one constructor that marks TempArt = crateGreybox");
	}
	if (!/CrateTempKit\.load\(/.test(stage)) fail("src/client/Presentation/Crate/CrateStage.luau", "the stage must take its trunk from CrateTempKit.load (the authored kit, else the TEMP greybox)");
	if (!/viewport:Destroy\(\)/.test(stage) || !/function stage\.destroy/.test(stage)) fail("src/client/Presentation/Crate/CrateStage.luau", "the stage must tear down fully");
	if (!/Kit\.closeModal\(/.test(reveal) || !/\.Destroying:Connect/.test(reveal) || !/AncestryChanged/.test(reveal) || !/stage\.destroy\(\)/.test(reveal)) {
		fail("src/client/Presentation/Crate/CrateReveal.luau", "the reveal must tear down fully (closeModal, Destroying, AncestryChanged, stage.destroy)");
	}
	const owners = [...files.filter((f) => /Kit\.screen\(\s*"SpooksideCrate"/.test(f.source)).map((f) => f.rel), ...crateFiles.filter((f) => /Kit\.screen\(/.test(f.code)).map((f) => f.rel)];
	if (new Set(owners).size > 1 || crateFiles.filter((f) => /Kit\.screen\(/.test(f.code)).length > 1) fail("src/client/Presentation/Crate", "more than one module creates a crate ScreenGui");
	// Every beat of the story is scheduled by the reveal (so its cue plays and its stage mover runs),
	// the identity showcase is torn down with it, and the Shop hands the reveal the crate it opened.
	for (const id of [...(view.match(/REQUIRED_BEATS = table\.freeze\(\{([\s\S]*?)\}\)/)?.[1] ?? "").matchAll(/"(\w+)"/g)].map((m) => m[1])) {
		if (!new RegExp(`id == "${id}"`).test(reveal)) fail("src/client/Presentation/Crate/CrateReveal.luau", `the schedule never runs the "${id}" beat (CrateRevealView.REQUIRED_BEATS)`);
	}
	if (!/showcase\.destroy\(\)/.test(reveal) || !/showcase\.final\(\)/.test(reveal)) {
		fail("src/client/Presentation/Crate/CrateReveal.luau", "the identity showcase must be torn down with the reveal and reach its end state on Skip / Reduced Motion");
	}
	{
		const shop = strip(read("src/client/UI/Screens/Hub/ShopV2.luau") ?? "");
		if (!/CrateReveal\.play\([\s\S]*?crateType\s*=/.test(shop)) fail("src/client/UI/Screens/Hub/ShopV2.luau", "the Shop must pass the opened crate's type into CrateReveal.play (the reveal stands that crate)");
		if (!/Session\.request\("store\.openCrate",\s*\{[\s\S]*?crateType\s*=[\s\S]*?monsterId\s*=/.test(shop)) fail("src/client/UI/Screens/Hub/ShopV2.luau", "store.openCrate must carry the crate type and the Monster Trunk's monster");
	}
	// Presentation only: no crate presentation module (nor the catalog) reaches the roll, the odds or
	// the server's opening; the reveal plays an answer the server already saved.
	const catalogRel = "src/shared/UX/CrateTypes.luau";
	const catalog = read(catalogRel) ?? "";
	for (const { rel, code } of [...crateFiles, { rel: catalogRel, code: strip(catalog) }]) {
		if (/Meta[.:"'\w(]*Crate\b|Crate\.roll|Crate\.odds|Session\.request\(\s*"store\.openCrate"/.test(code)) {
			fail(rel, "crate presentation reaches the roll, the odds or store.openCrate (presentation only)");
		}
	}
	if (controller && (!/IsStudio\(\)/.test(controller) || !/SS_ReplayCrate/.test(controller))) {
		fail("src/client/Controllers/CrateController.luau", "the dev replay must be Studio-only (RunService:IsStudio) and use SS_ReplayCrate");
	}
	// The manifest against the contract.
	const manifestPath = join(root, "assets", "crate", "crate_kit.json");
	if (!existsSync(manifestPath)) {
		fail("assets/crate/crate_kit.json", "the Blender kit manifest is missing (tools/blender/crate/trunk.py writes it)");
	} else {
		try {
			const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
			if (manifest.result !== "PASS") fail("assets/crate/crate_kit.json", "the kit build did not PASS: " + JSON.stringify(manifest.problems));
			if ((manifest.triangleSummary?.total ?? 1e9) > 4000) fail("assets/crate/crate_kit.json", "the trunk is over the 4,000 triangle budget");
			const piece = manifest.pieces?.CRATE_Trunk;
			if (!piece) fail("assets/crate/crate_kit.json", "missing the CRATE_Trunk piece");
			else {
				const partNames = [...(view.match(/KIT_PARTS = table\.freeze\(\{([\s\S]*?)\}/)?.[1] ?? "").matchAll(/=\s*"(CRATE_\w+)"/g)].map((m) => m[1]);
				if (partNames.length === 0) fail("src/shared/UX/CrateRevealView.luau", "KIT_PARTS not found");
				for (const name of partNames) if (!piece.parts?.[name]) fail("assets/crate/crate_kit.json", "missing part " + name + " (UX/CrateRevealView.KIT_PARTS)");
				const anchors = view.match(/KIT_ANCHOR_POS = table\.freeze\(\{([\s\S]*?)\}/)?.[1] ?? "";
				for (const m of anchors.matchAll(/(\w+) = v\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)/g)) {
					const got = piece.anchors?.[m[1]];
					const want = [Number(m[2]), Number(m[3]), Number(m[4])];
					if (!got || got.some((c, i) => Math.abs(c - want[i]) > 0.011)) fail("assets/crate/crate_kit.json", `anchor ${m[1]} is ${JSON.stringify(got)}, the contract says ${JSON.stringify(want)}`);
				}
				for (const set of ["CameraMain", "CameraPhone"]) {
					for (const key of ["approach", "hero", "reveal"]) if (!manifest.cameras?.[set]?.[key]) fail("assets/crate/crate_kit.json", `missing ${set}.${key}`);
				}
				if (piece.meta?.lidOpenDeg !== Number(view.match(/LID_OPEN_DEG = (\d+)/)?.[1])) fail("assets/crate/crate_kit.json", "lidOpenDeg differs from CrateRevealView.LID_OPEN_DEG");
			}
		} catch (error) {
			fail("assets/crate/crate_kit.json", "is not valid JSON: " + error.message);
		}
	}
	// The crate family (tools/blender/crate/crate_family.py) against the catalog (UX/CrateTypes):
	// every crate the catalog names (other than the wardrobe trunk) has a PASSing piece with the same
	// part names, anchor values, lid angle and latch numbers, under its triangle budget.
	const familyPath = join(root, "assets", "crate", "crate_family.json");
	if (!existsSync(familyPath)) {
		fail("assets/crate/crate_family.json", "the crate family manifest is missing (tools/blender/crate/crate_family.py writes it)");
	} else if (!catalog) {
		fail(catalogRel, "the crate family catalog is missing");
	} else {
		try {
			const family = JSON.parse(readFileSync(familyPath, "utf8"));
			if (family.result !== "PASS") fail("assets/crate/crate_family.json", "the family build did not PASS: " + JSON.stringify(family.problems));
			const blocks = [...catalog.matchAll(/\n\t(\w+) = \{\n\t\tid = "(\w+)",([\s\S]*?)\n\t\},/g)];
			let checked = 0;
			for (const [, key, id, body] of blocks) {
				if (key !== id) fail(catalogRel, `crate ${key} says its id is ${id}`);
				const pieceName = body.match(/piece = "(CRATE_\w+)"/)?.[1];
				const familyPrefix = body.match(/parts = family\("(CRATE_\w+)"\)/)?.[1];
				if (!familyPrefix) continue; // the wardrobe trunk is checked against crate_kit.json above
				checked += 1;
				const piece = family.pieces?.[pieceName];
				if (!piece) {
					fail("assets/crate/crate_family.json", `missing the ${pieceName} piece (UX/CrateTypes ${id})`);
					continue;
				}
				if ((piece.triangles ?? 1e9) > (family.budgetPerCrate ?? 0)) fail("assets/crate/crate_family.json", `${pieceName} is over its triangle budget`);
				const want = { body: familyPrefix, lid: familyPrefix + "_Lid", latch: familyPrefix + "_Latch", glow: familyPrefix + "_Glow", seamGlow: familyPrefix + "_SeamGlow" };
				for (const [role, name] of Object.entries(want)) {
					if (piece.partNames?.[role] !== name || !piece.parts?.[name]) fail("assets/crate/crate_family.json", `${pieceName} has no ${role} part ${name}`);
				}
				for (const m of body.matchAll(/(\w+) = v\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)/g)) {
					const got = piece.anchors?.[m[1]];
					const wantAt = [Number(m[2]), Number(m[3]), Number(m[4])];
					if (!got || got.some((c, i) => Math.abs(c - wantAt[i]) > 0.011)) fail("assets/crate/crate_family.json", `${pieceName} anchor ${m[1]} is ${JSON.stringify(got)}, UX/CrateTypes says ${JSON.stringify(wantAt)}`);
				}
				const lidDeg = Number(body.match(/lidOpenDeg = (\d+)/)?.[1]);
				if (piece.meta?.lidOpenDeg !== lidDeg) fail("assets/crate/crate_family.json", `${pieceName} lidOpenDeg ${piece.meta?.lidOpenDeg}, UX/CrateTypes says ${lidDeg}`);
				const latch = body.match(/latch = \{ style = "(\w+)"(?:, (degrees|studs) = ([-\d.]+))? \}/);
				const meta = piece.meta?.latch ?? {};
				if (!latch || meta.style !== latch[1] || (latch[2] && Math.abs((meta[latch[2]] ?? 1e9) - Number(latch[3])) > 1e-6)) {
					fail("assets/crate/crate_family.json", `${pieceName} latch ${JSON.stringify(meta)} differs from UX/CrateTypes`);
				}
			}
			if (checked !== 4) fail(catalogRel, `expected the four family crates, found ${checked}`);
		} catch (error) {
			fail("assets/crate/crate_family.json", "is not valid JSON: " + error.message);
		}
	}
}

// 19. No pay-to-win (docs/architecture/LAUNCH_STORE.md, "Launch monetization"). Nothing sold (Coins,
//     Coin packs, premium products, cosmetics, crates) may reach the modules that decide gameplay
//     numbers, cooldowns, score, rank, rating, Mastery progress or matchmaking: they never read the
//     wallet, owned cosmetics, receipts, Premium membership or any store/monetization module.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const guarded = [
		"src/shared/Gameplay",
		"src/shared/Ranked",
		"src/shared/Matchmaking",
		"src/shared/Match",
		"src/shared/Pumpkin",
		"src/shared/Spawning",
		"src/shared/Leaderboards",
		"src/shared/Meta/MonsterMastery.luau",
		"src/server/Match",
		"src/server/Objective",
		"src/server/Casual",
		"src/server/Input",
	];
	const banned =
		/\bWallet\b|Inventory\.Cosmetics|Store\.Receipts|\b(CoinPacks|ProductIds|LaunchStore|CoinPackReceipts|CosmeticInventory|CosmeticPricing|PurchaseEntitlements|ReceiptRouter|MarketplaceService)\b|Meta\.Crate\b|MembershipType|\b(GamePass\w*|UserOwnsGamePass\w*|LoadoutPresets|ProfileShowcase)\b/;
	for (const target of guarded) {
		const full = join(root, target);
		if (!existsSync(full)) continue;
		const list = target.endsWith(".luau") ? [full] : walk(full);
		for (const file of list) {
			const rel = relative(root, file).replaceAll("\\", "/");
			const hit = strip(readFileSync(file, "utf8")).match(banned);
			if (hit) fail(rel, `gameplay/rank/Mastery/matchmaking code reads a purchase source (${hit[0]}): no pay-to-win`);
		}
	}
}

// 20. The INACTIVE CONTRACT (Shared/UX/InputOwnership, UI/Ink/InputGate): UI that is not on screen,
//     is covered by a modal or is closing takes no input. The pure rules are in the headless specs;
//     here the source must keep routing through the one mechanism.
//       a. Nothing connects MouseButton1Click or TouchTap (a press is Activated through
//          Controls.onActivated, which asks InputGate first).
//       b. Raw `.Activated:Connect(` outside Ink/Controls and Ink/Feel is a RATCHET: the files below
//          still hold some (they belong to the Shop / Locker / Monster Select / tutorial work); a
//          file may not gain one, and every one that moves to Controls.onActivated can lower its
//          number (or leave the list). Owned, migrated files hold none.
//       c. Motion.panelOut and Motion.dismiss make the panel inert (InputGate.makeInert) BEFORE
//          anything else: inert from the first frame of the close, not the end of the animation.
//       d. Kit.openModal registers the modal with the gate, Kit.closeModal begins its close there,
//          Kit.backdrop's scrim is Active, and Kit.registerUnderlay exists.
//       e. Ink/Controls connects presses only through Controls.onActivated (button, seal, tab).
//       f. The Hub registers its own chrome as the covered layer, and the Gate Ticket's PLAY goes
//          through Controls.onActivated.
//       g. A file that opens a Kit modal also closes it.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const RAW_ACTIVATED_BASELINE = {
		"src/client/UI/Ink/MasteryStage.luau": 1,
		"src/client/UI/Screens/Beginner/RosterChoice.luau": 1,
		"src/client/UI/Screens/Hub/CuriosityShop.luau": 1,
		"src/client/UI/Screens/Match/MasteryMoment.luau": 1,
	};
	for (const { rel, source } of files) {
		const code = strip(source);
		if (/MouseButton1Click|TouchTap/.test(code)) fail(rel, "connects MouseButton1Click/TouchTap; use Controls.onActivated (the INACTIVE CONTRACT)");
		if (rel.endsWith("/Ink/Controls.luau") || rel.endsWith("/Ink/Feel.luau")) continue;
		const raw = (code.match(/\.Activated:Connect\(/g) ?? []).length;
		const allowed = RAW_ACTIVATED_BASELINE[rel] ?? 0;
		if (raw > allowed) fail(rel, `${raw} raw .Activated:Connect (allowed ${allowed}); use Controls.onActivated so a hidden or covered control never fires`);
		const opens = (code.match(/Kit\.openModal\(/g) ?? []).length;
		if (opens > 0 && !/Kit\.closeModal\(/.test(code)) fail(rel, "opens a Kit modal but never closes one");
	}
	const find = (suffix) => files.find((f) => f.rel.endsWith(suffix));
	const motion = find("UI/Ink/Motion.luau");
	if (motion) {
		const code = strip(motion.source);
		if (!/function Motion\.panelOut\([^\n]*\n\s*InputGate\.makeInert\(object\)/.test(code)) fail(motion.rel, "Motion.panelOut must start with InputGate.makeInert(object): a closing panel is inert from its first frame");
		if (!/function Motion\.dismiss\([^\n]*\n[\s\S]{0,400}?InputGate\.makeInert\(/.test(code)) fail(motion.rel, "Motion.dismiss must make the closing layer inert at once (InputGate.makeInert)");
	}
	const kit = find("UI/Kit.luau");
	if (kit) {
		const code = strip(kit.source);
		if (!/InputGate\.openModal\(id, root[,)]/.test(code)) fail(kit.rel, "Kit.openModal must register the modal with InputGate");
		if (!/InputGate\.beginClose\(id\)/.test(code)) fail(kit.rel, "Kit.closeModal must begin the close in InputGate (inert from the first frame)");
		if (!/scrim\.Active = true/.test(code)) fail(kit.rel, "Kit.backdrop's scrim must be Active so clicks do not reach what is under it");
		if (!/function Kit\.registerUnderlay\(/.test(code)) fail(kit.rel, "Kit.registerUnderlay is how a screen declares the layer modals cover");
	}
	const controls = find("UI/Ink/Controls.luau");
	if (controls) {
		const code = strip(controls.source);
		const raw = (code.match(/\.Activated:Connect\(/g) ?? []).length;
		const guarded = (code.match(/Controls\.onActivated\(hit,/g) ?? []).length;
		if (raw !== 1) fail(controls.rel, `${raw} raw .Activated:Connect in Controls (only Controls.onActivated may connect one)`);
		if (guarded < 3) fail(controls.rel, "button, seal and tab must all fire through Controls.onActivated");
		if (!/InputGate\.allows\(hit, "fire"\)/.test(code)) fail(controls.rel, "Controls.onActivated must ask InputGate.allows before it fires");
	}
	const hubScreen = find("Screens/HubScreen.luau");
	if (hubScreen) {
		const code = strip(hubScreen.source);
		if (!/Kit\.registerUnderlay\(refs\.ticket\.holder[,)]/.test(code)) fail(hubScreen.rel, "the Hub must register the Gate Ticket as the layer modals cover (Kit.registerUnderlay)");
		if (/CustomSeal|CustomPanel\.attach/.test(code)) fail(hubScreen.rel, "Custom lives on PLAY's mode card, not as a seal on the Hub");
	}
	const ticket = find("Screens/Hub/GateTicket.luau");
	if (ticket && !/Controls\.onActivated\(hit, onPress\)/.test(strip(ticket.source))) fail(ticket.rel, "PLAY must fire through Controls.onActivated");
}

// 21. Identity cosmetics (Catalog/IdentityStyles drawn by UI/Ink/Identity and the overhead plate):
//     every palette key a recipe or renderer default names exists in Theme.palette, nameplate text
//     and Mastery badge labels read on their own face, and the overhead plate is event-driven.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const find = (suffix) => files.find((f) => f.rel.endsWith(suffix));
	const theme =readFileSync(join(ui, "Theme.luau"), "utf8");
	const palette = new Map();
	for (const m of theme.matchAll(/^\s+(\w+) = hex\("(#[0-9A-Fa-f]{6})"\)/gm)) palette.set(m[1], m[2]);
	const luminance = (hex) => {
		const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
		return 0.2126 * r + 0.7152 * g + 0.0722 * b;
	};
	const contrast = (a, b) => {
		const [hi, lo] = [luminance(palette.get(a)), luminance(palette.get(b))].sort((x, y) => y - x);
		return (hi + 0.05) / (lo + 0.05);
	};
	const stylesRel = "src/shared/Catalog/IdentityStyles.luau";
	const viewRel = "src/shared/UX/IdentityView.luau";
	const styles = strip(readFileSync(join(root, stylesRel), "utf8"));
	const view = strip(readFileSync(join(root, viewRel), "utf8"));
	for (const [rel, code] of [[stylesRel, styles], [viewRel, view]]) {
		for (const m of code.matchAll(/\b(?:face|ink|base|accent|paper|night|gilt)\s*=\s*"(\w+)"/g)) {
			if (!palette.has(m[1])) fail(rel, `palette key "${m[1]}" is not in Theme.palette`);
		}
	}
	// The shop's physical identity display tints its kit meshes with fixed palette keys of its own.
	{
		const displayRel = "src/shared/UX/IdentityDisplayView.luau";
		const display = strip(readFileSync(join(root, displayRel), "utf8"));
		const keys = [...display.matchAll(/\bkey\s*=\s*"(\w+)"/g)];
		if (keys.length === 0) fail(displayRel, "no tint keys found: the display must tint from palette keys");
		for (const m of keys) {
			if (!palette.has(m[1])) fail(displayRel, `palette key "${m[1]}" is not in Theme.palette`);
		}
	}
	// Text on a nameplate face, and the label of a Mastery badge, must be readable (WCAG AA text).
	for (const m of styles.matchAll(/^\s*(\w+) = \{ shape = "(\w+)", face = "(\w+)", ink = "(\w+)", flourish/gm)) {
		if (contrast(m[3], m[4]) < 4.5) fail(stylesRel, `nameplate ${m[1]}: ${m[4]} on ${m[3]} is ${contrast(m[3], m[4]).toFixed(2)}:1 (needs 4.5:1)`);
	}
	for (const m of styles.matchAll(/\{ shape = "(\w+)", face = "(\w+)", ink = "(\w+)", mark = "candle", label = initials \}/g)) {
		if (contrast(m[2], m[3]) < 4.5) fail(stylesRel, `mastery ${m[1]} label: ${m[3]} on ${m[2]} is ${contrast(m[2], m[3]).toFixed(2)}:1 (needs 4.5:1)`);
	}
	const identityInk = find("UI/Ink/Identity.luau");
	if (!identityInk) fail("src/client/UI/Ink/Identity.luau", "missing: the identity renderers");
	const controllerRel = "src/client/Controllers/NameplateController.luau";
	const controllerPath = join(root, controllerRel);
	if (!existsSync(controllerPath)) fail(controllerRel, "missing: the overhead nameplate controller");
	else {
		const code = strip(readFileSync(controllerPath, "utf8"));
		if (/RenderStepped|Heartbeat|PreRender|PostSimulation|BindToRenderStep|Stepped|while\s+true|task\.wait\(/.test(code)) {
			fail(controllerRel, "the overhead plate is event-driven: no per-frame or polling work");
		}
		if (!/"Match"/.test(code)) fail(controllerRel, "the overhead plate must stay off Match places");
		if (!/OVERHEAD_MAX/.test(code) || !/MaxDistance\s*=\s*IdentityView\.OVERHEAD_DISTANCE/.test(code)) {
			fail(controllerRel, "plates are capped (OVERHEAD_MAX) and distance-culled (MaxDistance)");
		}
		if (!/ShowOthersFlair/.test(code)) fail(controllerRel, "the plate must honour the ShowOthersFlair setting");
	}
	if (identityInk && /RenderStepped|Heartbeat|PreRender|Stepped|while\s+true|task\.wait\(/.test(strip(identityInk.source))) {
		fail(identityInk.rel, "identity renderers build once: no per-frame or polling work");
	}
}

// 22. Shop merchandising (the Patron shelf, the room scenery, the bundle packaging): the scenery and
//     piece tables in UX/ShopMerchView are written from the Blender manifest (no drift), the pass shelf
//     prompts only through PassPurchase and does no per-frame work, every prop and scenery piece is
//     built through ShopTempKit.merchPiece (the one TEMP greybox constructor), and ShopV2 mounts the
//     shelf on its PATRON tag.
{
	const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
	const read = (rel) => (existsSync(join(root, rel)) ? readFileSync(join(root, rel), "utf8") : "");
	try {
		const { generate, normalise } = await import(pathToFileURL(join(root, "tools/shop/sync-merch-view.mjs")).href);
		const viewRel = "src/shared/UX/ShopMerchView.luau";
		const source = read(viewRel);
		const begin = "-- BEGIN GENERATED\n";
		const a = source.indexOf(begin) + begin.length;
		const b = source.indexOf("-- END GENERATED");
		if (normalise(source.slice(a, b)) !== normalise(generate())) {
			fail(viewRel, "drifted from assets/shop/shop_kit.json: run node tools/shop/sync-merch-view.mjs");
		}
	} catch (error) {
		fail("tools/shop/sync-merch-view.mjs", "could not compare ShopMerchView with the manifest: " + error.message);
	}
	const perFrame = /RenderStepped|Heartbeat|PreRender|Stepped|while\s+true|task\.wait\(/;
	const shelfRel = "src/client/UI/Screens/Hub/ShopPassShelf.luau";
	const shelf = strip(read(shelfRel));
	if (shelf === "") fail(shelfRel, "missing: the Patron shelf");
	else {
		if (/MarketplaceService|PromptGamePassPurchase/.test(shelf)) fail(shelfRel, "the only Game Pass prompt lives in Screens/Hub/PassPurchase");
		if (!/PassPurchase\.prompt\(/.test(shelf)) fail(shelfRel, "GET must go through PassPurchase.prompt");
		if (perFrame.test(shelf)) fail(shelfRel, "the shelf redraws from events: no per-frame or polling work");
		if (/ROBUX_GLYPH|robuxPrice|\.robux\b/.test(shelf)) fail(shelfRel, "no Robux number is drawn: Roblox's prompt shows the real price");
	}
	for (const rel of ["src/client/Presentation/Shop/PassShelfDisplay.luau", "src/client/Presentation/Shop/ShopSceneryPresenter.luau"]) {
		const code = strip(read(rel));
		if (code === "") fail(rel, "missing");
		else if (!/ShopTempKit\.merchPiece\(/.test(code)) fail(rel, "pieces come from ShopTempKit.merchPiece (the one TEMP greybox constructor)");
		if (perFrame.test(code)) fail(rel, "no per-frame or polling work");
	}
	const v2 = strip(read("src/client/UI/Screens/Hub/ShopV2.luau"));
	if (!/ShopPassShelf\.mount\(/.test(v2) || !/ShopSceneView\.passesOn\(/.test(v2)) fail("src/client/UI/Screens/Hub/ShopV2.luau", "ShopV2 must mount the Patron shelf while its tag is open");
	if (!/ShopSceneryPresenter\.build\b/.test(strip(read("src/client/Presentation/Shop/ShopScenePresenter.luau")))) fail("src/client/Presentation/Shop/ShopScenePresenter.luau", "the scene must place the room scenery");
}

// 23. Midnight Mail pass art: Catalog/PassArt is the ONE registry. A skin may be `final = true` only when its template exists in
//     assets/skins and its root is named like the registry; a clip id in the registry must be recorded in
//     assets/skin_manifests/pass_clips_upload.json (assetId) and match the authored length and loop rule; both manifests list
//     exactly the registry's pieces, name the same templates, and carry no id while the registry holds none.
{
	const passArtPath = join(root, "src/shared/Catalog/PassArt.luau");
	const skinsManifestPath = join(root, "assets/skin_manifests/pass_skins_upload.json");
	const clipsManifestPath = join(root, "assets/skin_manifests/pass_clips_upload.json");
	if (!existsSync(passArtPath)) {
		fail("src/shared/Catalog/PassArt.luau", "missing: the pass art registry");
	} else if (!existsSync(skinsManifestPath) || !existsSync(clipsManifestPath)) {
		fail("assets/skin_manifests", "pass_skins_upload.json and pass_clips_upload.json must exist");
	} else {
		const src = readFileSync(passArtPath, "utf8");
		// StyLua may wrap each entry over several lines, so the patterns allow any whitespace between fields.
		const skins = [...src.matchAll(/\n\t(mm_skin_[a-z_]+) = \{\s*monster = "([a-z]+)",\s*template = "([A-Za-z0-9_]+)",\s*final = (true|false),?\s*\}/g)].map((m) => ({ itemId: m[1], monster: m[2], template: m[3], final: m[4] === "true" }));
		const clips = [...src.matchAll(/\n\t(mm_(?:emote|ready|pose)_[a-z_]+) = \{\s*monster = "([a-z]+)",\s*role = "([a-z]+)",\s*id = "([^"]*)",\s*seconds = ([0-9.]+),\s*loop = (true|false),?\s*\}/g)].map((m) => ({ itemId: m[1], monster: m[2], role: m[3], id: m[4], seconds: Number(m[5]), loop: m[6] === "true" }));
		if (skins.length !== 7) fail("src/shared/Catalog/PassArt.luau", `expected 7 pass skins in SKINS, found ${skins.length}`);
		if (clips.length !== 9) fail("src/shared/Catalog/PassArt.luau", `expected 9 pass clips in CLIPS, found ${clips.length}`);
		const skinManifest = JSON.parse(readFileSync(skinsManifestPath, "utf8"));
		const clipManifest = JSON.parse(readFileSync(clipsManifestPath, "utf8"));
		for (const s of skins) {
			const rule = "SS_" + s.itemId.split("_").map((p) => p[0].toUpperCase() + p.slice(1)).join("_") + "_FBX";
			if (s.template !== rule) fail("src/shared/Catalog/PassArt.luau", `${s.itemId}: template ${s.template} must follow the SkinTemplates rule (${rule})`);
			const entry = (skinManifest.skins ?? []).find((e) => e.itemId === s.itemId);
			if (!entry) fail(skinsManifestPath, `no manifest entry for ${s.itemId}`);
			else if (entry.templateName !== s.template || entry.monster !== s.monster) fail(skinsManifestPath, `${s.itemId}: template/monster differ from PassArt`);
			if (s.final) {
				const file = join(root, "assets/skins", `${s.template}.rbxmx`);
				if (!existsSync(file)) fail("src/shared/Catalog/PassArt.luau", `${s.itemId} is final but assets/skins/${s.template}.rbxmx does not exist`);
				else {
					const rootName = readFileSync(file, "utf8").match(/<string name="Name">([^<]*)<\/string>/);
					if (!rootName || rootName[1] !== s.template) fail(file, `root instance must be named ${s.template}`);
				}
			}
		}
		for (const c of clips) {
			const entry = (clipManifest.clips ?? []).find((e) => e.itemId === c.itemId);
			if (!entry) {
				fail(clipsManifestPath, `no manifest entry for ${c.itemId}`);
				continue;
			}
			if (entry.monster !== c.monster || entry.registryKey?.role !== c.role) fail(clipsManifestPath, `${c.itemId}: monster/role differ from PassArt`);
			if (Math.abs(entry.seconds - c.seconds) > 0.011 || entry.loop !== c.loop) fail(clipsManifestPath, `${c.itemId}: authored length/loop differ from PassArt (${entry.seconds}s loop ${entry.loop} vs ${c.seconds}s loop ${c.loop})`);
			if (!existsSync(join(root, entry.file))) fail(clipsManifestPath, `${c.itemId}: ${entry.file} does not exist`);
			if (c.id === "") {
				if (entry.assetId !== null) fail(clipsManifestPath, `${c.itemId}: the manifest holds an id the registry does not`);
			} else {
				const digits = c.id.match(/^rbxassetid:\/\/([1-9][0-9]{5,19})$/);
				if (!digits) fail("src/shared/Catalog/PassArt.luau", `${c.itemId}: ${c.id} is not a well-formed Animation id`);
				else if (String(entry.assetId) !== digits[1]) fail(clipsManifestPath, `${c.itemId}: registry id ${digits[1]} is not recorded as assetId in the manifest`);
			}
		}
		for (const e of clipManifest.clips ?? []) {
			if (e.assetId === null && e.status !== "PENDING_OWNER_UPLOAD") fail(clipsManifestPath, `${e.itemId}: no id yet but status ${e.status}`);
		}
	}
}

// 24. Monster Mastery clips: Catalog/MasteryArt is the ONE registry of the forty animated rungs (candle 2 emote, 5 result pose, 6
//     social idle, 9 READY animation x ten monsters). Every registry id must equal the manifest's uploaded assetId (and the other way
//     round), with the manifest's monster, role, authored length and loop flag; the manifest holds nothing the registry lacks.
{
	const masteryPath = join(root, "src/shared/Catalog/MasteryArt.luau");
	const manifestPath = join(root, "assets/skin_manifests/mastery_clips_upload.json");
	const rel = "src/shared/Catalog/MasteryArt.luau";
	if (!existsSync(masteryPath)) {
		fail(rel, "missing: the Mastery clip registry");
	} else if (!existsSync(manifestPath)) {
		fail("assets/skin_manifests/mastery_clips_upload.json", "must exist");
	} else {
		const src = readFileSync(masteryPath, "utf8");
		const clips = [...src.matchAll(/\n\t([a-z]+_(?:(?:emote|pose|idle|ready)_mastery|pose_mastered)) = \{\s*monster = "([a-z]+)",\s*role = "([a-z]+)",\s*id = "([^"]*)",\s*seconds = ([0-9.]+),\s*loop = (true|false),?\s*\}/g)].map((m) => ({ itemId: m[1], monster: m[2], role: m[3], id: m[4], seconds: Number(m[5]), loop: m[6] === "true" }));
		const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
		const roleOfKind = { emote: "emote", resultPose: "result", socialIdle: "idle", readyAnim: "ready" };
		if (clips.length !== 50) fail(rel, `expected 50 Mastery clips in CLIPS, found ${clips.length}`);
		const byId = new Map(clips.map((c) => [c.itemId, c]));
		if (byId.size !== clips.length) fail(rel, "an item id is registered twice");
		for (const c of clips) {
			const entry = (manifest.clips ?? []).find((e) => e.itemId === c.itemId);
			if (!entry) {
				fail(rel, `${c.itemId}: no entry in mastery_clips_upload.json`);
				continue;
			}
			if (entry.monster !== c.monster || roleOfKind[entry.kind] !== c.role) fail(rel, `${c.itemId}: monster/role differ from the manifest`);
			if (!c.itemId.startsWith(c.monster + "_")) fail(rel, `${c.itemId}: not this monster's item id`);
			if (Math.abs(entry.seconds - c.seconds) > 0.011 || entry.loop !== c.loop) fail(rel, `${c.itemId}: authored length/loop differ from the manifest`);
			const digits = c.id.match(/^rbxassetid:\/\/([1-9][0-9]{5,19})$/);
			if (!digits) fail(rel, `${c.itemId}: ${c.id} is not a well-formed Animation id`);
			else if (String(entry.assetId) !== digits[1]) fail(rel, `${c.itemId}: registry id ${digits[1]} is not the manifest assetId ${entry.assetId}`);
			if (entry.status !== "UPLOADED_2026-10-20") fail(rel, `${c.itemId}: manifest status ${entry.status} is not an uploaded clip`);
		}
		// An uploaded clip must be registered; one still PENDING_OWNER_UPLOAD (no id yet) may not be.
		for (const e of manifest.clips ?? []) {
			if (e.assetId !== null && !byId.has(e.itemId)) fail(rel, `${e.itemId} is in the manifest but not in the registry`);
		}
		const read = (r) => readFileSync(join(root, ...r.split("/")), "utf8");
		const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
		const catalog = strip(read("src/shared/Catalog/LaunchCatalog.luau"));
		if (!/MasteryArt\.finished\(/.test(catalog)) fail("src/shared/Catalog/LaunchCatalog.luau", "Mastery rungs must be FINAL through MasteryArt.finished");
		if (!/MasteryArt\.CLIPS/.test(strip(read("src/client/Presentation/EmoteClips.luau")))) fail("src/client/Presentation/EmoteClips.luau", "the emote wheel must read the Mastery emotes from MasteryArt");
	}
}

// 25. Monster Collection clips: Catalog/CollectionArt is the ONE registry of the thirty Coin animation cosmetics (social idle, READY
//     animation, result pose x ten monsters; the Monster Trunk pool). Every row must match assets/skin_manifests/collection_clips_upload.json
//     (monster, role, authored length, loop flag); a registered id must equal the manifest's uploaded assetId, and an empty id is allowed
//     only while the manifest has no id (the item then stays PLANNED: not sold, never rolled).
{
	const rel = "src/shared/Catalog/CollectionArt.luau";
	const registryPath = join(root, rel);
	const manifestPath = join(root, "assets/skin_manifests/collection_clips_upload.json");
	if (!existsSync(registryPath)) {
		fail(rel, "missing: the Monster Collection clip registry");
	} else if (!existsSync(manifestPath)) {
		fail("assets/skin_manifests/collection_clips_upload.json", "must exist");
	} else {
		const src = readFileSync(registryPath, "utf8");
		const clips = [...src.matchAll(/\n\t([a-z]+_(?:idle|ready|pose)_coin) = \{\s*monster = "([a-z]+)",\s*role = "([a-z]+)",\s*id = "([^"]*)",\s*seconds = ([0-9.]+),\s*loop = (true|false),?\s*\}/g)].map((m) => ({ itemId: m[1], monster: m[2], role: m[3], id: m[4], seconds: Number(m[5]), loop: m[6] === "true" }));
		const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
		const roleOfKind = { resultPose: "result", socialIdle: "idle", readyAnim: "ready" };
		if (clips.length !== 30) fail(rel, `expected 30 Collection clips in CLIPS, found ${clips.length}`);
		const byId = new Map(clips.map((c) => [c.itemId, c]));
		if (byId.size !== clips.length) fail(rel, "an item id is registered twice");
		for (const c of clips) {
			const entry = (manifest.clips ?? []).find((e) => e.itemId === c.itemId);
			if (!entry) {
				fail(rel, `${c.itemId}: no entry in collection_clips_upload.json`);
				continue;
			}
			if (entry.monster !== c.monster || roleOfKind[entry.kind] !== c.role) fail(rel, `${c.itemId}: monster/role differ from the manifest`);
			if (!c.itemId.startsWith(c.monster + "_")) fail(rel, `${c.itemId}: not this monster's item id`);
			if (Math.abs(entry.seconds - c.seconds) > 0.011 || entry.loop !== c.loop) fail(rel, `${c.itemId}: authored length/loop differ from the manifest`);
			if (c.id === "") {
				if (entry.assetId !== null) fail(rel, `${c.itemId}: uploaded as ${entry.assetId} but not registered`);
				continue;
			}
			const digits = c.id.match(/^rbxassetid:\/\/([1-9][0-9]{5,19})$/);
			if (!digits) fail(rel, `${c.itemId}: ${c.id} is not a well-formed Animation id`);
			else if (String(entry.assetId) !== digits[1]) fail(rel, `${c.itemId}: registry id ${digits[1]} is not the manifest assetId ${entry.assetId}`);
		}
		const read = (r) => readFileSync(join(root, ...r.split("/")), "utf8");
		const strip = (text) => text.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
		if (!/CollectionArt\.finished\(/.test(strip(read("src/shared/Catalog/LaunchCatalog.luau")))) fail("src/shared/Catalog/LaunchCatalog.luau", "Collection rows must be FINAL through CollectionArt.finished");
		if (!/CollectionArt\.forRole\(/.test(strip(read("src/client/Presentation/EmoteClips.luau")))) fail("src/client/Presentation/EmoteClips.luau", "roleClip must read the Collection clips from CollectionArt");
		if (!/CollectionArt\.forRole\(/.test(strip(read("src/shared/Meta/CosmeticLook.luau")))) fail("src/shared/Meta/CosmeticLook.luau", "the server must verify equipped Collection clips through CollectionArt");
	}
}

if (problems.length > 0) {
	console.log(problems.join("\n"));
	process.exit(1);
}
console.log(`ui-static-checks: clean (${files.length} UI modules)`);
