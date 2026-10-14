#!/usr/bin/env node
// PLANNING-ONLY content-economy model for docs/content/. It reads the documented economy inputs and
// the content plan in ./inputs, and answers: how long Mastery rewards take to reach, how much
// Coin-priced content exists per release window, what each spending scenario wants against what it
// earns, how much production each package needs and when the milestones land at a given capacity.
// It never reads or changes production code or config; nothing here is used by the game.
// Deterministic: same inputs, same output.
//
//   node tools/content-economy/run.mjs            print every generated block
//   node tools/content-economy/run.mjs --write    refresh the generated blocks in docs/content/*.md
//   node tools/content-economy/run.mjs --check    exit 1 if any generated block is stale
//
// A generated block sits between `<!-- content-economy:begin NAME -->` and
// `<!-- content-economy:end NAME -->`.

import { readFileSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const docsDir = join(here, "..", "..", "docs", "content");
const load = (name) => JSON.parse(readFileSync(join(here, "inputs", name), "utf8"));

const econ = load("economy-baseline.json");
const plan = load("content-plan.json");
const scen = load("scenarios.json");

// ---------------------------------------------------------------- helpers

function fmt(n) {
	const sign = n < 0 ? "−" : "";
	const s = String(Math.round(Math.abs(n)));
	return sign + s.replace(/\B(?=(\d{3})+(?!\d))/g, ",");
}
const fmt1 = (n) => (Math.round(n * 10) / 10).toFixed(1);
const fmtDays = (n) => (n < 1 ? n.toFixed(2) : fmt1(n));
const table = (head, rows) =>
	[
		"| " + head.join(" | ") + " |",
		"| " + head.map(() => "---").join(" | ") + " |",
		...rows.map((r) => "| " + r.join(" | ") + " |"),
	].join("\n");

const M = plan.monsters;
const seasonWeeks = econ.seasonDays.value / 7;
const arche = econ.archetypes.list;
const bands = econ.cosmeticBands;
const mid = (band) => (bands[band][0] + bands[band][1]) / 2;
const kindOf = (row) => plan.kinds[row.kind];
const isCoin = (row) => plan.coinSources.includes(row.source) && kindOf(row).band;
// lean rows ship in both plans, full rows only in the full plan, leanOnly rows only in the lean plan
// (a cheaper stand-in the full plan replaces).
const inPlan = (row, which) =>
	row.plan === "lean" || (row.plan === "full" && which === "full") || (row.plan === "leanOnly" && which === "lean");
const WINDOW_ORDER = ["EA", "PRE", "S1"];

// ---------------------------------------------------------------- validation

function validate() {
	const problems = [];
	const ids = new Set();
	const forbidden = ["stat", "stats", "power", "rp", "xpBoost", "multiplier", "speed", "cooldown", "damage"];
	const attackSources = new Set(["unlock"]);
	for (const row of plan.rows) {
		if (ids.has(row.id)) problems.push(`duplicate row id ${row.id}`);
		ids.add(row.id);
		if (!plan.kinds[row.kind]) problems.push(`${row.id}: unknown kind ${row.kind}`);
		if (!plan.windows[row.window]) problems.push(`${row.id}: unknown window ${row.window}`);
		if (!["lean", "full", "leanOnly"].includes(row.plan)) problems.push(`${row.id}: plan must be lean, full or leanOnly`);
		if (!["account", "monster"].includes(row.scope)) problems.push(`${row.id}: bad scope`);
		if (!(row.count > 0)) problems.push(`${row.id}: count must be positive`);
		for (const key of Object.keys(row)) {
			if (forbidden.includes(key)) problems.push(`${row.id}: forbidden field ${key} (cosmetics carry no power)`);
		}
		if (row.kind === "attack" && !attackSources.has(row.source)) {
			problems.push(`${row.id}: attacks only come from Mastery + Coins unlocks, never ${row.source}`);
		}
		if (row.kind === "attack" && !econ.attackBands[row.attackBand]) {
			problems.push(`${row.id}: unknown attack band`);
		}
		if (plan.coinSources.includes(row.source) && kindOf(row) && !kindOf(row).band) {
			problems.push(`${row.id}: Coin-priced row without a price band`);
		}
		if (kindOf(row)?.band && !bands[kindOf(row).band]) problems.push(`${row.id}: band ${kindOf(row).band} missing`);
	}
	return problems;
}

// ---------------------------------------------------------------- Mastery timing

const masteryXp = econ.masteryLevelXp.value;
function dailyMastery(archetypeId, share) {
	const a = arche[archetypeId];
	return (a.matchesPerWeek * econ.xpPerMatch.value * econ.masteryMatchShare.value * share) / 7;
}
// The day a cumulative XP total is reached, to the nearest day. Nearest (not rounded up) keeps the
// model on the report's medians; for content deadlines the earlier side is the safe side.
const dayForXp = (xp, perDay) => Math.max(1, Math.round(xp / perDay));
function bestMasteryBy(day, perDay) {
	let best = 1;
	masteryXp.forEach((xp, i) => {
		if (perDay * day >= xp) best = i + 1;
	});
	return best;
}

const MASTERY_PROFILES = [
	["Regular, one-monster main", "regular", "main", "favourite"],
	["Regular, favourite (plays it half the time)", "regular", "explore", "favourite"],
	["Regular, one of its other monsters", "regular", "explore", "other"],
	["Regular, rotating all four", "regular", "rotate", "favourite"],
	["Casual, favourite", "casual", "explore", "favourite"],
	["Engaged, favourite", "engaged", "explore", "favourite"],
	["Grinder, rotating all four (each monster)", "grinder", "rotate", "favourite"],
];

function masteryBlock() {
	const head = ["Player", ...masteryXp.slice(1).map((_, i) => `M${i + 2}`)];
	const rows = MASTERY_PROFILES.map(([label, id, style, part]) => {
		const perDay = dailyMastery(id, econ.styleShare[style][part]);
		const cells = masteryXp.slice(1).map((xp) => {
			const d = dayForXp(xp, perDay);
			return d > econ.seasonDays.value ? `${d}*` : String(d);
		});
		return [label, ...cells];
	});
	return [
		table(head, rows),
		"",
		`Day of the season each Mastery level is reached (model: matches per week × ${econ.xpPerMatch.value} XP × the monster's share of play; curve ${masteryXp.slice(1).map(fmt).join(" / ")}). \`*\` = after a ${econ.seasonDays.value}-day season. DERIVED and NEEDS TELEMETRY; calibrated against the balance report in CONTENT_ECONOMY_SCENARIOS.md.`,
	].join("\n");
}

// ---------------------------------------------------------------- calibration

function calibrationBlock() {
	const an = econ.anchors;
	const coinsPerDay = (id) => arche[id].seasonCoins / econ.seasonDays.value;
	const early = econ.attackBands.early;
	const masteryDay = (id, style) => dayForXp(masteryXp[early.mastery - 1], dailyMastery(id, econ.styleShare[style].favourite));
	const coinDay = (id) => Math.round(early.coins / coinsPerDay(id));
	const firstAlt = (id, style) => Math.max(masteryDay(id, style), coinDay(id));
	const limit = (id, style) => (masteryDay(id, style) >= coinDay(id) ? "Mastery rate" : "Coin rate");
	const simAttacks = M * ["early", "mid", "specialist"].reduce((s, b) => s + econ.attackBands[b].coins, 0);
	const grinderLeft = arche.grinder.seasonCoins - simAttacks;
	const inRange = (v, [, lo, hi]) => (v >= lo && v <= hi ? "yes" : "**no**");
	const best = (id, style) => bestMasteryBy(econ.seasonDays.value, dailyMastery(id, econ.styleShare[style].favourite));
	const rows = [
		["Grinder Coins left after the sim's 12 alternatives", fmt(an.grinderUnspentWith12Attacks), fmt(grinderLeft), grinderLeft === an.grinderUnspentWith12Attacks ? "yes" : "**no**", "input consistency only (earnings − 52,000); not a validation"],
		["Regular (favourite half the time): first alternative, day", `${an.regularFirstAltDay[0]} (${an.regularFirstAltDay[1]}–${an.regularFirstAltDay[2]})`, String(firstAlt("regular", "explore")), inRange(firstAlt("regular", "explore"), an.regularFirstAltDay), limit("regular", "explore")],
		["Regular main: first alternative, day", `${an.regularMainFirstAltDay[0]} (${an.regularMainFirstAltDay[1]}–${an.regularMainFirstAltDay[2]})`, String(firstAlt("regular", "main")), inRange(firstAlt("regular", "main"), an.regularMainFirstAltDay), limit("regular", "main")],
		["Regular rotating: first alternative, day", `${an.regularRotateFirstAltDay[0]} (${an.regularRotateFirstAltDay[1]}–${an.regularRotateFirstAltDay[2]})`, String(firstAlt("regular", "rotate")), inRange(firstAlt("regular", "rotate"), an.regularRotateFirstAltDay), limit("regular", "rotate")],
		["Casual best Mastery at season end", String(an.casualBestMastery), String(best("casual", "explore")), best("casual", "explore") === an.casualBestMastery ? "yes" : "**no**", "Mastery rate, long horizon"],
		["Regular best Mastery at season end", String(an.regularBestMastery), String(best("regular", "explore")), best("regular", "explore") === an.regularBestMastery ? "yes" : "**no**", "Mastery rate, long horizon"],
		["Grinder best Mastery at season end", String(an.grinderBestMastery), String(best("grinder", "rotate")), best("grinder", "rotate") === an.grinderBestMastery ? "yes" : "**no**", "Mastery rate (saturates at 10)"],
	];
	return [
		table(["Check", "Balance report", "This model", "Match", "What it tests"], rows),
		"",
		"The first row only shows the inputs agree. The Mastery-rate rows are the real checks: the rotating player's first alternative is Mastery-limited, and the season-end levels test the rate over a long horizon. No anchor covers a pure one-monster main's Mastery 10 directly; that day is the same validated rate applied to a 100% share.",
	].join("\n");
}

// ---------------------------------------------------------------- price bands

const PRICE_CLASSES = [
	["Low", ["Title", "ProfileBadge", "Banner"]],
	["Medium", ["Emote", "PumpkinSkin", "SkinRecolor", "Eyelight"]],
	["High", ["VictoryPose", "PodiumEffect", "AttackVFX", "SkinStandard"]],
	["Prestige", ["SkinPremiumEarnable"]],
];

function priceBlock() {
	const perHour = econ.anchors.regularCoinsPerHour;
	const regWeek = arche.regular.seasonCoins / seasonWeeks;
	const rows = PRICE_CLASSES.map(([name, list]) => {
		const lo = Math.min(...list.map((b) => bands[b][0]));
		const hi = Math.max(...list.map((b) => bands[b][1]));
		return [
			`**${name}**`,
			list.join(", "),
			`${fmt(lo)}–${fmt(hi)}`,
			`${fmt1(lo / perHour)}–${fmt1(hi / perHour)} h`,
			`${fmt1(lo / regWeek)}–${fmt1(hi / regWeek)}`,
		];
	});
	return [
		table(["Class", "CosmeticPricing bands (PLACEHOLDER)", "Coins", "Regular play to earn", "Regular weeks"], rows),
		"",
		`Regular player: ${fmt(perHour)} Coins/hour, about ${fmt(regWeek)} Coins/week (all sources, balance report). "Eyelight" is this lane's proposed band; every other band is \`Economy/CosmeticPricing\` as published (PLACEHOLDER).`,
	].join("\n");
}

// ---------------------------------------------------------------- catalog and production

function effort(row) {
	const k = kindOf(row);
	if (k.discipline === "Gameplay") return 0;
	const per = k.days + (k.perMonster ? k.perMonster * M : 0);
	return per * row.count;
}

function catalogBlock() {
	const rows = [];
	for (const w of ["EA", "PRE", "S1", "SEASON"]) {
		for (const which of ["lean", "full"]) {
			const list = plan.rows.filter((r) => r.window === w && inPlan(r, which) && r.kind !== "attack");
			const coin = list.filter(isCoin);
			const value = coin.reduce((s, r) => s + mid(kindOf(r).band) * r.count, 0);
			const lo = coin.reduce((s, r) => s + bands[kindOf(r).band][0] * r.count, 0);
			const hi = coin.reduce((s, r) => s + bands[kindOf(r).band][1] * r.count, 0);
			const skins = list.filter((r) => kindOf(r).group === "skin").reduce((s, r) => s + r.count, 0);
			const anim = list.filter((r) => kindOf(r).group === "animation").reduce((s, r) => s + r.count, 0);
			rows.push([
				`${plan.windows[w].label} (${which})`,
				fmt(list.reduce((s, r) => s + r.count, 0)),
				fmt(coin.reduce((s, r) => s + r.count, 0)),
				`${fmt(value)} (${fmt(lo)}–${fmt(hi)})`,
				fmt(skins),
				fmt(anim),
			]);
		}
	}
	return [
		table(["Window (plan)", "Cosmetics added", "Coin-priced", "Coin value at band midpoints (min–max)", "Skins (not finishes)", "Animations"], rows),
		"",
		"Counts include every source (shop, Mastery, pass, Ranked, events, founder, group, Premium). Only shop and event-shop rows are Coin sinks. Attacks are counted separately (attack lane).",
	].join("\n");
}

const isPass = (row) => row.source === "passPremium" || row.source === "passFree";
const days = (rows) => rows.reduce((sum, r) => sum + effort(r), 0);
const perWeek = (pe) => pe * plan.capacity.daysPerWeek;

// Work packages in the order they are built: the day-1 list, the Mastery set with anything urgent
// (Hallows' Eve), the rest of the preseason drops, the S1 pass. Season 1 in-season work also builds the next season's pass, as
// every later season does.
function packages(which) {
	const pick = (f) => plan.rows.filter((r) => inPlan(r, which) && kindOf(r).discipline !== "Gameplay" && f(r));
	return {
		day1: pick((r) => r.window === "EA"),
		mastery: pick((r) => r.window === "PRE" && (r.source === "mastery" || r.urgent === true)),
		drops: pick((r) => r.window === "PRE" && r.source !== "mastery" && r.urgent !== true),
		pass: pick((r) => r.window === "S1" && isPass(r)),
		season1: pick((r) => (r.window === "S1" && !isPass(r)) || (r.window === "SEASON" && isPass(r))),
		steady: pick((r) => r.window === "SEASON"),
	};
}

// Weeks after EA each milestone is reached at `pe` producer-equivalents, building in order from
// today (the EA window's weeks of lead time). S1 never starts before the preseason floor.
function timeline(which, pe) {
	const p = packages(which);
	const lead = plan.windows.EA.weeks;
	const at = (d) => d / perWeek(pe) - lead;
	const d1 = days(p.day1);
	const dm = d1 + days(p.mastery);
	const dd = dm + days(p.drops);
	const dp = dd + days(p.pass);
	return { day1: at(d1), mastery: at(dm), complete: at(dd), s1: Math.max(plan.windows.PRE.weeks, at(dp)) };
}

const EA_DATE = Date.parse(plan.eaDate.value + "T00:00:00Z");
const dateAfter = (weeks) => new Date(EA_DATE + Math.round(weeks * 7) * 86400000).toISOString().slice(0, 10);
const whenCell = (w) => (w <= 0 ? `before EA (${fmt1(w)} wk)` : `week ${fmt1(w)} (${dateAfter(w)})`);

function productionBlock() {
	const disciplines = ["3D", "Anim", "VFX", "2D"];
	const cap = plan.capacity;
	const labels = {
		day1: "EA day-1 list",
		mastery: "Mastery set (M5–M10, all four) and Hallows' Eve",
		drops: "Other preseason drops (shop, events, group, milestones)",
		pass: "Season 1 pass (built in the preseason)",
		season1: "Season 1 in-season (shop, Ranked, and the S2 pass)",
		steady: "Each later season (shop, event, Ranked, next pass)",
	};
	const rows = [];
	for (const key of Object.keys(labels)) {
		for (const which of ["lean", "full"]) {
			const list = packages(which)[key];
			const by = Object.fromEntries(disciplines.map((d) => [d, 0]));
			for (const r of list) by[kindOf(r).discipline] += effort(r);
			const total = days(list);
			const seasonal = key === "season1" || key === "steady";
			const need = seasonal ? total / (cap.daysPerWeek * plan.windows.S1.weeks) : null;
			rows.push([
				`${labels[key]} (${which})`,
				...disciplines.map((d) => fmt1(by[d])),
				`**${fmt1(total)}**`,
				fmt1(total / perWeek(cap.producerEquivalents)),
				need === null ? "—" : `${fmt1(need)}${need > cap.producerEquivalents ? " ⚠" : ""}`,
			]);
		}
	}
	return [
		table(
			["Work package (plan)", "3D", "Anim", "VFX", "2D", "Producer-days", `Weeks at ${cap.producerEquivalents} producer-equivalents`, `Producer-equivalents for an ${plan.windows.S1.weeks}-week season`],
			rows,
		),
		"",
		`Content art and animation only (Figma screens, code and uploads are not counted: see ASSET_PRODUCTION_BACKLOG.md §4). Effort per item and capacity (${cap.producerEquivalents} producer-equivalents × ${cap.daysPerWeek} days a week) are PLACEHOLDER. ⚠ = a season needs more than the assumed capacity. Attacks are the gameplay lane's and excluded.`,
	].join("\n");
}

function timelineBlock() {
	const rows = [];
	for (const pe of [1.5, 2, 3, 4]) {
		for (const which of ["lean", "full"]) {
			const t = timeline(which, pe);
			rows.push([
				`${pe}${pe === plan.capacity.producerEquivalents ? " (assumed)" : ""}`,
				which,
				whenCell(t.day1),
				whenCell(t.mastery),
				whenCell(t.complete),
				`**${whenCell(t.s1)}**`,
			]);
		}
	}
	return [
		table(["Producer-equivalents", "Plan", "Day-1 list done", "Mastery set and Hallows' Eve done", "EA content complete", "Season 1 can start"], rows),
		"",
		`Weeks after EA (${plan.eaDate.value}, PLACEHOLDER), building in order from today with ${plan.windows.EA.weeks} week of lead time: the day-1 list, then the Mastery set and Hallows' Eve, then the other preseason drops, then the S1 pass. Season 1 never starts sooner than ${plan.windows.PRE.weeks} weeks after EA. Art and animation only.`,
	].join("\n");
}

function rosterScalingBlock() {
	const universal = (which) => {
		const count = (kind) =>
			plan.rows
				.filter((r) => r.kind === kind && inPlan(r, which) && WINDOW_ORDER.includes(r.window))
				.reduce((s, r) => s + r.count, 0);
		return { emotes: count("emoteUniversal"), poses: count("poseUniversal") };
	};
	const e = plan.kinds.emoteUniversal;
	const p = plan.kinds.poseUniversal;
	const rows = [4, 8, 12, 20].map((n) => {
		const lean = universal("lean");
		const full = universal("full");
		const backfill = (u) => u.emotes * e.perMonster + u.poses * p.perMonster;
		return [
			String(n),
			fmt1(e.days + e.perMonster * n),
			fmt1(p.days + p.perMonster * n),
			`${fmt1(backfill(lean))} / ${fmt1(backfill(full))}`,
		];
	});
	return [
		table(["Roster size", "One universal emote (producer-days)", "One universal victory pose", "Backfill per new monster for the S1 universal set (lean / full)"], rows),
		"",
		"Every account-wide emote or pose needs a version for every monster, so each one costs more as the roster grows and every new monster inherits a backfill bill. Monster-specific (signature) animations do not.",
	].join("\n");
}

// ---------------------------------------------------------------- scenarios

function wantRate(s, row) {
	const k = kindOf(row);
	const appeal = s.ignoreAppeal ? 1 : scen.appeal[k.group] ?? 1;
	if (row.scope === "account") return s.want.account * appeal;
	const fav = 1 / M;
	const other = (M - 1) / M;
	if (s.style === "rotate") return s.want.favourite * appeal;
	return (fav * s.want.favourite + other * s.want.other) * appeal;
}

function attackDemand(s, rows) {
	let total = 0;
	for (const r of rows.filter((x) => x.kind === "attack")) {
		const price = econ.attackBands[r.attackBand].coins;
		const perMonster = r.count / M;
		let monsters = 0;
		if (s.attacks === "all") monsters = M;
		else if (s.attacks === "mainAll") monsters = 1;
		else if (s.attacks === "favAllOthersEarly") monsters = r.attackBand === "early" ? M : 1;
		else if (s.attacks === "favEarly") monsters = r.attackBand === "early" ? 1 : 0;
		total += perMonster * monsters * price;
	}
	return total;
}

function cosmeticDemand(s, rows, price = (band) => mid(band)) {
	return rows.filter(isCoin).reduce((sum, r) => sum + r.count * price(kindOf(r).band) * wantRate(s, r), 0);
}

const netCell = (n) => (n >= 0 ? `+${fmt(n)} surplus` : `${fmt(n)} backlog`);

const priceMid = (band) => mid(band);
const priceMax = (band) => bands[band][1];

// Coins a scenario earns and wants by the start and the end of Season 1, for a plan, at a capacity
// (which sets the preseason length) and a price point.
function seasonOne(s, which, pe, price = priceMid) {
	const weekly = arche[s.archetype].seasonCoins / seasonWeeks;
	const pre = timeline(which, pe).s1;
	const earnPre = weekly * pre * scen.preseasonCoinShare.value;
	const earnS1 = earnPre + weekly * plan.windows.S1.weeks;
	const rowsPre = plan.rows.filter((r) => ["EA", "PRE"].includes(r.window) && inPlan(r, which));
	const rowsS1 = plan.rows.filter((r) => WINDOW_ORDER.includes(r.window) && inPlan(r, which));
	const wantPre = attackDemand(s, rowsPre) + cosmeticDemand(s, rowsPre, price);
	const attS1 = attackDemand(s, rowsS1);
	const wantS1 = attS1 + cosmeticDemand(s, rowsS1, price);
	return { pre, weekly, earnPre, wantPre, earnS1, wantS1, attS1 };
}

function scenarioTable(which) {
	const pe = plan.capacity.producerEquivalents;
	const rows = scen.list.map((s) => {
		const r = seasonOne(s, which, pe);
		return [
			s.label,
			fmt(r.earnPre),
			fmt(r.wantPre),
			netCell(r.earnPre - r.wantPre),
			fmt(r.earnS1),
			`${fmt(r.wantS1)} (${fmt(r.attS1)} attacks)`,
			netCell(r.earnS1 - r.wantS1),
			fmt1(r.wantS1 / r.weekly),
		];
	});
	return table(
		["Scenario", "Earned by S1 start", "Wants by S1 start", "At S1 start", "Earned by S1 end", "Wants by S1 end", "At S1 end", "Weeks of its earning to buy all it wants"],
		rows,
	);
}

function scenariosBlock() {
	const pe = plan.capacity.producerEquivalents;
	return [
		`**Full plan** (preseason ${fmt1(timeline("full", pe).s1)} weeks at ${pe} producer-equivalents)`,
		"",
		scenarioTable("full"),
		"",
		`**Lean plan** (preseason ${fmt1(timeline("lean", pe).s1)} weeks at ${pe} producer-equivalents)`,
		"",
		scenarioTable("lean"),
		"",
		`The preseason lasts as long as the content takes to build at the assumed capacity (timeline block), then an ${plan.windows.S1.weeks}-week S1. "Wants" = attacks it would unlock plus the Coin price of the share of Coin-priced cosmetics it wants (band midpoints × want rate × appeal). Surplus = Coins it holds with nothing it wants left to buy; backlog = wants it cannot afford yet. Expected values, NEEDS TELEMETRY.`,
	].join("\n");
}

function sensitivityBlock() {
	const pick = (id) => scen.list.find((s) => s.id === id);
	const rows = [];
	for (const pe of [1.5, 2, 3, 4]) {
		for (const which of ["lean", "full"]) {
			const net = (id, price) => {
				const r = seasonOne(pick(id), which, pe, price);
				return r.earnS1 - r.wantS1;
			};
			rows.push([
				`${pe}${pe === plan.capacity.producerEquivalents ? " (assumed)" : ""}`,
				which,
				fmt1(timeline(which, pe).s1),
				netCell(net("multi", priceMid)),
				netCell(net("multi", priceMax)),
				netCell(net("main", priceMid)),
				netCell(net("collector", priceMid)),
				netCell(net("grinder", priceMid)),
			]);
		}
	}
	return [
		table(
			["Producer-equivalents", "Plan", "Preseason weeks", "Multi-monster regular (band midpoints)", "Multi-monster regular (band tops)", "One-monster main", "Collector", "Grinder"],
			rows,
		),
		"",
		"Net Coins at the end of Season 1. More capacity shortens the preseason (fewer Coins earned before S1) and is the same content, so it is the main lever; pricing at the top of each band is the second. Expected values, NEEDS TELEMETRY.",
	].join("\n");
}

function steadyBlock() {
	const ceiling = scen.targets.surplusCeiling;
	const rowsFor = (which) => plan.rows.filter((r) => r.window === "SEASON" && inPlan(r, which));
	const dropValue = (which) => rowsFor(which).filter(isCoin).reduce((s, r) => s + r.count * mid(kindOf(r).band), 0);
	const rows = scen.list.map((s) => {
		const earn = arche[s.archetype].seasonCoins;
		const full = rowsFor("full");
		const lean = rowsFor("lean");
		const att = attackDemand(s, full);
		const cos = cosmeticDemand(s, full);
		const leanWant = attackDemand(s, lean) + cosmeticDemand(s, lean);
		const eff = cos / dropValue("full");
		const need = (target) => {
			const v = (earn - att - target) / eff;
			return v <= 0 ? "none" : fmt(v);
		};
		return [
			s.label,
			fmt(earn),
			fmt(leanWant),
			netCell(earn - leanWant),
			fmt(att + cos),
			netCell(earn - att - cos),
			need(ceiling),
			need(0),
		];
	});
	return [
		table(
			[
				"Scenario (veteran owning the back catalog)",
				"Earns per season",
				"Wants from a lean drop",
				"Net (lean)",
				"Wants from a full drop",
				"Net (full)",
				`Smallest season drop for ≤ ${fmt(ceiling)} surplus`,
				"Smallest season drop for no surplus",
			],
			rows,
		),
		"",
		`Planned Coin value of one later season's drop: lean ${fmt(dropValue("lean"))}, full ${fmt(dropValue("full"))} (band midpoints, shop + event shop; plus the season's new attacks). "Smallest season drop" scales the full drop's mix until the scenario's surplus reaches the target ("none" = no Coin content needed for that target); compare it with the planned drop.`,
	].join("\n");
}

function backlogBlock() {
	const groups = [
		["Skins", (r) => kindOf(r).group === "skin"],
		["Finishes", (r) => kindOf(r).group === "finish"],
		["Pumpkin skins", (r) => kindOf(r).group === "pumpkin"],
		["Emotes and poses", (r) => kindOf(r).group === "animation"],
		["Podium effects", (r) => kindOf(r).group === "podium"],
		["Eyelights", (r) => kindOf(r).group === "eyelight"],
		["2D (titles, stamps, banners)", (r) => ["profile", "banner"].includes(kindOf(r).group)],
		["Alternative attacks", (r) => kindOf(r).group === "attack"],
	];
	const rows = ["P0", "P1", "P2", "P3"].map((p) => {
		const cells = groups.map(([, f]) => {
			const lean = plan.rows.filter((r) => r.priority === p && inPlan(r, "lean") && f(r)).reduce((s, r) => s + r.count, 0);
			const full = plan.rows.filter((r) => r.priority === p && inPlan(r, "full") && f(r)).reduce((s, r) => s + r.count, 0);
			return lean === full ? fmt(full) : `${fmt(lean)} / ${fmt(full)}`;
		});
		const days = (which) => plan.rows.filter((r) => r.priority === p && inPlan(r, which)).reduce((s, r) => s + effort(r), 0);
		return [p, ...cells, `${fmt1(days("lean"))} / ${fmt1(days("full"))}`];
	});
	return [
		table(["Priority", ...groups.map(([n]) => n), "Producer-days (lean / full)"], rows),
		"",
		"Cells show lean / full where they differ. P3 is one later season's steady drop.",
	].join("\n");
}

// ---------------------------------------------------------------- sink efficiency

const MONSTER_KINDS = new Set(["finish", "costume", "remake", "heirloom", "emoteSignature", "poseSignature"]);

function efficiencyBlock() {
	const ref = scen.list.find((s) => s.id === "multi");
	const mainRef = scen.list.find((s) => s.id === "main");
	const rows = Object.entries(plan.kinds)
		.filter(([, k]) => k.band)
		.map(([name, k]) => {
			const row = { kind: name, scope: MONSTER_KINDS.has(name) ? "monster" : "account", count: 1 };
			const days = k.days + (k.perMonster ? k.perMonster * M : 0);
			const price = mid(k.band);
			return {
				name,
				cells: [
					name,
					row.scope === "monster" ? "monster" : "account",
					fmt(price),
					fmtDays(days),
					fmt(price / days),
					fmt((price * wantRate(ref, row)) / days),
					fmt((price * wantRate(mainRef, row)) / days),
					k.perMonster ? "grows with roster" : "flat",
				],
				score: (price * wantRate(ref, row)) / days,
			};
		})
		.sort((a, b) => b.score - a.score);
	return [
		table(
			["Kind", "Scope", "Price (band midpoint)", "Producer-days (4 monsters)", "Coins of catalog per producer-day", "Coins a multi-monster regular wants per producer-day", "…a one-monster main", "Cost vs roster"],
			rows.map((r) => r.cells),
		),
		"",
		"Ranked by what a multi-monster regular actually wants per producer-day (price × want × appeal ÷ effort). It is a sink-efficiency view only: the most efficient kinds are not automatically the most desirable, and skins stay the identity headline. Eyelight is a proposed category (PRODUCT DECISION REQUIRED).",
	].join("\n");
}

// ---------------------------------------------------------------- output

const blocks = {
	"price-bands": priceBlock,
	"mastery-timing": masteryBlock,
	calibration: calibrationBlock,
	catalog: catalogBlock,
	production: productionBlock,
	"roster-scaling": rosterScalingBlock,
	scenarios: scenariosBlock,
	steady: steadyBlock,
	"backlog-summary": backlogBlock,
	efficiency: efficiencyBlock,
	timeline: timelineBlock,
	sensitivity: sensitivityBlock,
};

const problems = validate();
if (problems.length > 0) {
	console.error("content plan problems:\n- " + problems.join("\n- "));
	process.exit(1);
}

const rendered = Object.fromEntries(Object.entries(blocks).map(([k, f]) => [k, f()]));
const mode = process.argv[2];

if (mode !== "--write" && mode !== "--check") {
	for (const [name, text] of Object.entries(rendered)) {
		console.log(`\n## ${name}\n\n${text}`);
	}
	process.exit(0);
}

let stale = [];
let found = new Set();
for (const file of readdirSync(docsDir).filter((f) => f.endsWith(".md")).sort()) {
	const path = join(docsDir, file);
	const before = readFileSync(path, "utf8");
	const after = before.replace(
		/<!-- content-economy:begin ([\w-]+) -->\n[\s\S]*?<!-- content-economy:end \1 -->/g,
		(whole, name) => {
			if (!rendered[name]) {
				console.error(`${file}: unknown generated block ${name}`);
				process.exit(1);
			}
			found.add(name);
			return `<!-- content-economy:begin ${name} -->\n${rendered[name]}\n<!-- content-economy:end ${name} -->`;
		},
	);
	if (after !== before) {
		if (mode === "--write") writeFileSync(path, after);
		stale.push(file);
	}
}

if (mode === "--check") {
	if (stale.length > 0) {
		console.error("stale generated blocks in: " + stale.join(", ") + " (run with --write)");
		process.exit(1);
	}
	console.log(`content-economy blocks up to date (${found.size} block kinds)`);
} else {
	console.log(stale.length > 0 ? "updated: " + stale.join(", ") : "nothing to update");
}
