#!/usr/bin/env node
// PLANNING-ONLY content-economy model for docs/content/. It reads the documented economy inputs and
// the content plan in ./inputs, and answers: how long Mastery rewards take to reach, how much
// Coin-priced content exists per release window, what each spending scenario wants against what it
// earns, and how much production each window needs. It never reads or changes production code or
// config; nothing here is used by the game. Deterministic: same inputs, same output.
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
const inPlan = (row, which) => row.plan === "lean" || which === "full";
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
		if (!["lean", "full"].includes(row.plan)) problems.push(`${row.id}: plan must be lean or full`);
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
	const firstAlt = (id, style) => {
		const m = dayForXp(econ.attackBands.early.mastery > 0 ? masteryXp[econ.attackBands.early.mastery - 1] : 0, dailyMastery(id, econ.styleShare[style].favourite));
		const c = Math.round(econ.attackBands.early.coins / coinsPerDay(id));
		return Math.max(m, c);
	};
	const simAttacks = M * Object.values(econ.attackBands).filter((b) => typeof b === "object" && b.coins).reduce((s, b) => s + b.coins, 0);
	const grinderLeft = arche.grinder.seasonCoins - simAttacks;
	const inRange = (v, [m, lo, hi]) => (v >= lo && v <= hi ? "yes" : "**no**");
	const rows = [
		["Grinder Coins left after the sim's 12 alternatives (3 per monster, all bands)", fmt(an.grinderUnspentWith12Attacks), fmt(grinderLeft), grinderLeft === an.grinderUnspentWith12Attacks ? "exact" : "**no**"],
		["Regular (favourite half the time): first alternative, day", `${an.regularFirstAltDay[0]} (${an.regularFirstAltDay[1]}–${an.regularFirstAltDay[2]})`, String(firstAlt("regular", "explore")), inRange(firstAlt("regular", "explore"), an.regularFirstAltDay)],
		["Regular main: first alternative, day", `${an.regularMainFirstAltDay[0]} (${an.regularMainFirstAltDay[1]}–${an.regularMainFirstAltDay[2]})`, String(firstAlt("regular", "main")), inRange(firstAlt("regular", "main"), an.regularMainFirstAltDay)],
		["Regular rotating: first alternative, day", `${an.regularRotateFirstAltDay[0]} (${an.regularRotateFirstAltDay[1]}–${an.regularRotateFirstAltDay[2]})`, String(firstAlt("regular", "rotate")), inRange(firstAlt("regular", "rotate"), an.regularRotateFirstAltDay)],
		["Casual best Mastery at season end", String(an.casualBestMastery), String(bestMasteryBy(econ.seasonDays.value, dailyMastery("casual", econ.styleShare.explore.favourite))), bestMasteryBy(econ.seasonDays.value, dailyMastery("casual", econ.styleShare.explore.favourite)) === an.casualBestMastery ? "yes" : "**no**"],
		["Regular best Mastery at season end", String(an.regularBestMastery), String(bestMasteryBy(econ.seasonDays.value, dailyMastery("regular", econ.styleShare.explore.favourite))), bestMasteryBy(econ.seasonDays.value, dailyMastery("regular", econ.styleShare.explore.favourite)) === an.regularBestMastery ? "yes" : "**no**"],
		["Grinder best Mastery at season end", String(an.grinderBestMastery), String(bestMasteryBy(econ.seasonDays.value, dailyMastery("grinder", econ.styleShare.rotate.favourite))), bestMasteryBy(econ.seasonDays.value, dailyMastery("grinder", econ.styleShare.rotate.favourite)) === an.grinderBestMastery ? "yes" : "**no**"],
	];
	return table(["Check", "Balance report", "This model", "Match"], rows);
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
const buildWindow = (row) => row.buildIn || row.window;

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

// Rows built during window `w`. Season 1 also builds the next season's pass (the steady-state
// pass rows), exactly as every later season builds the one after it.
function builtIn(w, which) {
	const own = plan.rows.filter((r) => buildWindow(r) === w && inPlan(r, which));
	if (w !== "S1") return own;
	return own.concat(plan.rows.filter((r) => r.window === "SEASON" && isPass(r) && inPlan(r, which)));
}

function productionBlock() {
	const disciplines = ["3D", "Anim", "VFX", "2D"];
	const cap = plan.capacity;
	const rows = [];
	for (const w of ["EA", "PRE", "S1", "SEASON"]) {
		for (const which of ["lean", "full"]) {
			const list = builtIn(w, which);
			const by = Object.fromEntries(disciplines.map((d) => [d, 0]));
			for (const r of list) {
				const d = kindOf(r).discipline;
				if (by[d] !== undefined) by[d] += effort(r);
			}
			const total = disciplines.reduce((s, d) => s + by[d], 0);
			const weeks = plan.windows[w].weeks;
			const available = cap.producerEquivalents * cap.daysPerWeek * weeks;
			const needed = total / (cap.daysPerWeek * weeks);
			rows.push([
				`${plan.windows[w].label} (${which})`,
				...disciplines.map((d) => fmt1(by[d])),
				`**${fmt1(total)}**`,
				`${fmt1(available)}`,
				`${fmt1(needed)}${needed > cap.producerEquivalents ? " ⚠" : ""}`,
				fmt1(total / (cap.producerEquivalents * cap.daysPerWeek)),
			]);
		}
	}
	return [
		table(
			[
				"Build window (plan)",
				"3D",
				"Anim",
				"VFX",
				"2D",
				"Total producer-days",
				`Available (${cap.producerEquivalents} × ${cap.daysPerWeek} d/wk)`,
				"Producer-equivalents needed",
				`Weeks it takes at ${cap.producerEquivalents} producer-equivalents`,
			],
			rows,
		),
		"",
		`Build window = when content must be made: the S1 pass is built in the preseason, and Season 1 also builds the next season's pass. Window lengths: EA day 1 ${plan.windows.EA.weeks} week, preseason ${plan.windows.PRE.weeks}, seasons ${plan.windows.S1.weeks} (PLACEHOLDER). Effort per item is PLACEHOLDER (content-plan.json \`kinds\`); attacks are the gameplay lane's and excluded. ⚠ = needs more than the assumed capacity (${cap.producerEquivalents} producer-equivalents, PLACEHOLDER).`,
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

function cosmeticDemand(s, rows) {
	return rows.filter(isCoin).reduce((sum, r) => sum + r.count * mid(kindOf(r).band) * wantRate(s, r), 0);
}

const netCell = (n) => (n >= 0 ? `+${fmt(n)} surplus` : `${fmt(n)} backlog`);

function scenarioTable(which) {
	const preWeeks = plan.windows.PRE.weeks;
	const s1Weeks = plan.windows.S1.weeks;
	const rows = scen.list.map((s) => {
		const weekly = arche[s.archetype].seasonCoins / seasonWeeks;
		const earnPre = weekly * preWeeks * scen.preseasonCoinShare.value;
		const earnS1 = earnPre + weekly * s1Weeks;
		const rowsPre = plan.rows.filter((r) => ["EA", "PRE"].includes(r.window) && inPlan(r, which));
		const rowsS1 = plan.rows.filter((r) => WINDOW_ORDER.includes(r.window) && inPlan(r, which));
		const wantPre = attackDemand(s, rowsPre) + cosmeticDemand(s, rowsPre);
		const attS1 = attackDemand(s, rowsS1);
		const wantS1 = attS1 + cosmeticDemand(s, rowsS1);
		return [
			s.label,
			fmt(earnPre),
			fmt(wantPre),
			netCell(earnPre - wantPre),
			fmt(earnS1),
			`${fmt(wantS1)} (${fmt(attS1)} attacks)`,
			netCell(earnS1 - wantS1),
			fmt1(wantS1 / weekly),
		];
	});
	return table(
		["Scenario", "Earned by S1 start", "Wants by S1 start", "At S1 start", "Earned by S1 end", "Wants by S1 end", "At S1 end", "Weeks of its earning to buy all it wants"],
		rows,
	);
}

function scenariosBlock() {
	return [
		"**Full plan**",
		"",
		scenarioTable("full"),
		"",
		"**Lean plan**",
		"",
		scenarioTable("lean"),
		"",
		`Preseason ${plan.windows.PRE.weeks} weeks (PLACEHOLDER) then a ${plan.windows.S1.weeks}-week S1. "Wants" = attacks it would unlock plus the Coin price of the share of Coin-priced cosmetics it wants (band midpoints × want rate × appeal). Surplus = Coins it holds with nothing it wants left to buy; backlog = wants it cannot afford yet. Expected values, NEEDS TELEMETRY.`,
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
			const full = plan.rows.filter((r) => r.priority === p && f(r)).reduce((s, r) => s + r.count, 0);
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
