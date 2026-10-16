// Cuts the Shop v2 design-sheet lettering with the SAME in-house letterform engine as
// tools/ui-art/lettering.mjs (single-stroke crooked capitals, ink outline, ink drop shadow), for
// the words the sheet needs that the runtime set does not have (category tags, pack names, Coin
// and Robux numbers, VAMPIRE, stamps).
//
// It does not touch assets/ui/lettering or the runtime registry: it derives a temporary module
// from lettering.mjs (WORDS, SIGNS, the output folder and the registry check are replaced, digits
// and the comma are added to the glyph table), runs it, and deletes it. Output:
//   docs/art/reference/store/shop_v2_lettering/<word>.png   (white face, tinted in the render)
//
//   node tools/blender/store/make_shop_lettering.mjs
//
// Nothing here uploads anything. These words are design-sheet art only; if the shop ships, they
// join tools/ui-art/lettering.mjs through the normal pending-upload path.

import { execFileSync } from "node:child_process";
import { readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..", "..");
const uiArt = join(root, "tools", "ui-art");
const outDir = join(root, "docs", "art", "reference", "store", "shop_v2_lettering");

// [name, text, cap px, tilt, forms2]
const SPEC = [
	["tag_featured", "FEATURED", 96, 1, 0],
	["tag_monsters", "MONSTERS", 96, 1, 0],
	["tag_skins", "SKINS", 96, 1, 1],
	["tag_animations", "ANIMATIONS", 90, 1, 0],
	["tag_emotes", "EMOTES", 96, 1, 0],
	["tag_profile", "PROFILE", 96, 1, 1],
	["tag_crates", "CRATES", 96, 1, 0],
	["tag_coins", "COINS", 96, 1, 0],
	["pack_pocket", "POCKET", 120, 1, 1],
	["pack_pouch", "POUCH", 120, 1, 1],
	["pack_stash", "STASH", 120, 1, 1],
	["pack_haul", "HAUL", 120, 1, 1],
	["pack_vault", "VAULT", 120, 1, 1],
	["num_300", "300", 120, 1, 0],
	["num_650", "650", 120, 1, 0],
	["num_1750", "1,750", 120, 1, 0],
	["num_3750", "3,750", 120, 1, 0],
	["num_8000", "8,000", 120, 1, 0],
	["num_600", "600", 120, 1, 0],
	["num_250", "250", 120, 1, 0],
	["num_49", "49", 120, 1, 0],
	["num_99", "99", 120, 1, 0],
	["num_249", "249", 120, 1, 0],
	["num_499", "499", 120, 1, 0],
	["num_999", "999", 120, 1, 0],
	["word_coins", "COINS", 80, 0.9, 0],
	["word_robux", "ROBUX", 70, 0.9, 0],
	["word_buy", "BUY", 120, 1.2, 0],
	["word_vampire", "VAMPIRE", 120, 1, 1],
	["word_title_flicker", "THE VELVET FLICKER", 62, 0.9, 1],
	["word_bat_burst", "BAT BURST", 70, 0.9, 0],
	["word_mastery", "MASTERY", 70, 0.9, 0],
	["word_odds", "ODDS", 100, 1.1, 0],
	["word_crate", "THE WARDROBE TRUNK", 62, 0.9, 1],
	["word_curiosity_shop", "CURIOSITY SHOP", 110, 1, 1],
	["word_current", "CURRENT", 90, 1, 0],
	["word_preview", "PREVIEW", 90, 1, 1],
	["word_concept_skin", "CONCEPT SKIN", 70, 1.1, 1],
	["word_concept", "CONCEPT", 70, 1.1, 1],
	["word_playing", "PLAYING", 80, 1, 1],
	["stamp_owned", "OWNED", 84, 1.4, 1],
	["stamp_selected", "SELECTED", 84, 1.4, 1],
	["word_featured_hero", "THE VELVET FLICKER", 62, 0.9, 1],
	["word_velvet_bow", "THE VELVET BOW", 70, 0.9, 1],
	["word_werewolf_skin", "MOONLIT PELT", 70, 0.9, 1],
	["word_new", "NEW", 100, 1.2, 1],
	["word_total", "TOTAL", 70, 1, 0],
	["cap_landing", "1 SHOP LANDING", 70, 1, 1],
	["cap_pocket", "2 COINS POCKET", 70, 1, 1],
	["cap_vault", "3 COINS VAULT", 70, 1, 1],
	["cap_monster", "4 MONSTER", 70, 1, 1],
	["cap_skin", "5 SKIN PREVIEW", 70, 1, 1],
	["cap_anim", "6 ANIMATION", 70, 1, 1],
	["cap_crate", "7 CRATE", 70, 1, 1],
	["cap_phone", "8 PHONE COINS", 70, 1, 1],
	["cap_title", "CURIOSITY SHOP V2 DESIGN SHEET", 90, 1, 1],
	["word_open", "OPEN", 120, 1.2, 0],
	["word_sale", "FOR SALE", 80, 1.2, 1],
];

const words = SPEC.map(
	([name, text, cap, tilt, forms], i) =>
		`\t{ name: ${JSON.stringify(name)}, text: ${JSON.stringify(text)}, cap: ${cap}, seed: ${301 + i * 3}, tilt: ${tilt}${forms ? ", forms: 2" : ""}, use: "shop v2 sheet" },`,
).join("\n");

const DIGITS = `
	"0": { w: 0.62, s: [arc(0.31, 0.5, 0.31, 0.5, 0, 360, 22)] },
	"1": { w: 0.34, s: [[[0.0, 0.24], [0.32, 0], [0.32, 1]]] },
	"2": { w: 0.62, s: [curve([[0.02, 0.22], [0.14, 0.03], [0.44, 0.02], [0.58, 0.22], [0.44, 0.46], [0.02, 1]]), [[0.02, 1], [0.62, 1]]] },
	"3": { w: 0.6, s: [curve([[0.04, 0.1], [0.2, 0], [0.5, 0.02], [0.56, 0.24], [0.3, 0.48]]), curve([[0.3, 0.48], [0.6, 0.64], [0.58, 0.9], [0.3, 1], [0.02, 0.9]])] },
	"4": { w: 0.64, s: [[[0.46, 1], [0.46, 0], [0.0, 0.68], [0.64, 0.68]]] },
	"5": { w: 0.6, s: [[[0.56, 0], [0.08, 0], [0.05, 0.46]], curve([[0.05, 0.46], [0.3, 0.4], [0.58, 0.56], [0.58, 0.8], [0.3, 1], [0.02, 0.9]])] },
	"6": { w: 0.6, s: [curve([[0.5, 0.03], [0.2, 0.2], [0.05, 0.55], [0.1, 0.9], [0.3, 1], [0.54, 0.9], [0.57, 0.62], [0.3, 0.46], [0.08, 0.62]])] },
	"7": { w: 0.62, s: [[[0, 0], [0.62, 0], [0.22, 1]]] },
	"8": { w: 0.6, s: [arc(0.3, 0.26, 0.24, 0.26, 0, 360, 18), arc(0.3, 0.75, 0.29, 0.25, 0, 360, 18)] },
	"9": { w: 0.6, s: [curve([[0.08, 0.97], [0.4, 0.8], [0.57, 0.45], [0.52, 0.1], [0.3, 0], [0.08, 0.1], [0.05, 0.38], [0.3, 0.54], [0.54, 0.38]])] },
	",": { w: 0, s: [[[0.02, 0.92], [-0.05, 1.14]]] },
`;

let source = readFileSync(join(uiArt, "lettering.mjs"), "utf8");
const swap = (re, to, label) => {
	if (!re.test(source)) throw new Error(`lettering.mjs changed: cannot patch ${label}`);
	source = source.replace(re, to);
};
swap(/export const WORDS = \[[\s\S]*?\n\];/, `export const WORDS = [\n${words}\n];`, "WORDS");
swap(/export const SIGNS = \[[\s\S]*?\n\];/, "export const SIGNS = [];", "SIGNS");
swap(/const OUT = join\(root, "assets", "ui", "lettering"\);/, `const OUT = ${JSON.stringify(outDir)};`, "OUT");
swap(/const REGISTRY = [^\n]*;/, 'const REGISTRY = "";', "REGISTRY");
swap(/problems\.push\("src\/shared\/UX\/Lettering\.luau is missing"\);/, "", "registry problem");
swap(/const GLYPHS = \{\n/, `const GLYPHS = {${DIGITS}`, "GLYPHS");
// Fresh ids: this set is never uploaded.
swap(/return same && prior \? \{ id: prior\.id, status: prior\.status \} : \{ id: 0, status: "pending-upload" \};/, 'return { id: 0, status: "design-sheet-only" };', "upload");

const tmp = join(uiArt, ".shop_lettering.tmp.mjs");
writeFileSync(tmp, source);
try {
	execFileSync(process.execPath, [tmp], { stdio: "inherit", cwd: root });
} finally {
	rmSync(tmp, { force: true });
}
