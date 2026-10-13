// PLANNING ONLY. Checks the conceptual route graphs in maps.mjs against the numeric layout
// targets in docs/modes/TEAM_MODE_MAP_REQUIREMENTS.md. Movement constants are read from the
// production config (src/shared/Gameplay/Config.luau) so the timings follow any tuning change;
// nothing here is used by, or duplicates, the gameplay simulation.

import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
	buildGraph,
	disjointRoutes,
	nodeDisjointRoutes,
	nodeDistance,
	shortestPath,
} from "./lib/graph.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");

function readNumber(source, key) {
	const match = source.match(new RegExp(`\\b${key}\\s*=\\s*([0-9.]+)`));
	if (!match) {
		throw new Error(`Gameplay/Config.luau has no ${key}`);
	}
	return Number(match[1]);
}

// Walk speed, and a planning estimate of a carrier who dashes on cooldown half the time.
export function movement() {
	const config = readFileSync(join(ROOT, "src/shared/Gameplay/Config.luau"), "utf8");
	const walk = readNumber(config, "WALK_SPEED");
	const dashSpeed = readNumber(config, "DASH_SPEED");
	const dashTime = readNumber(config, "DASH_DURATION");
	const cooldown = readNumber(config, "DASH_COOLDOWN");
	const dashChain = (dashSpeed * dashTime + walk * (cooldown - dashTime)) / cooldown;
	return { walk, dashChain, practical: walk + 0.5 * (dashChain - walk) };
}

// Numeric targets (BASELINE CANDIDATE values from TEAM_MODE_MAP_REQUIREMENTS.md).
export const CAPTURE_TARGETS = {
	mainRouteSeconds: [14, 22], // pedestal to pedestal, walking
	minIndependentRoutes: 3,
	secondRouteRatio: 1.35, // second-best independent route vs the best
	thirdRouteRatio: 1.6,
	spawnToOwnPedestal: [3, 7],
	spawnToCenter: [7, 13],
	defenceDepth: 0.45, // own spawn→own pedestal ≤ 0.45 × enemy spawn→own pedestal
	minMainWidth: 14,
	minWidth: 8,
	minPedestalExits: 3,
};

export const HOARD_TARGETS = {
	spawnToOwnBank: [2.5, 6],
	minSpawnOffset: 25, // studs: no spawning on the hoard
	bankToCenter: [5, 10],
	bankToAdjacent: [7, 13],
	bankToOpposite: [10, 18],
	minBankExits: 3,
	minRoutesToAdjacent: 2, // independent routes from a hoard to each neighbour's hoard
	bypassRatio: 1.35, // best route between neighbours that avoids the centre vs best route
	minWidth: 8,
};

function within(value, [low, high]) {
	return value >= low && value <= high;
}

function seconds(length, speed) {
	return Math.round((length / speed) * 10) / 10;
}

export function analyzeCaptureMap(map, move = movement()) {
	const graph = buildGraph(map);
	const t = CAPTURE_TARGETS;
	const a = map.teams[1];
	const b = map.teams[2];
	// The three independent routes with the least total length; route 1 is not always the
	// single shortest path, so the main route is measured on its own.
	const routes = disjointRoutes(graph, a.pedestal, b.pedestal, 3);
	const main = shortestPath(graph, a.pedestal, b.pedestal);
	const independent = nodeDisjointRoutes(graph, a.pedestal, b.pedestal);
	const spawnOwn = shortestPath(graph, a.spawn, a.pedestal).length;
	const spawnEnemyToOwn = shortestPath(graph, b.spawn, a.pedestal).length;
	const spawnCenter = shortestPath(graph, a.spawn, map.center).length;
	const exits = graph.adjacency.get(a.pedestal).length;
	const narrowest = Math.min(...graph.edges.map((e) => e.width));
	const narrowMain = Math.min(...graph.edges.filter((e) => e.kind === "main").map((e) => e.width));
	const ratios = routes.map((r) => Math.round((r.length / main.length) * 100) / 100);
	const result = {
		id: map.id,
		title: map.title,
		pedestalSpacing: Math.round(nodeDistance(map.nodes[a.pedestal], map.nodes[b.pedestal])),
		mainRoute: Math.round(main.length),
		mainWalk: seconds(main.length, move.walk),
		mainCarry: seconds(main.length, move.practical),
		routeRatios: ratios,
		independentRoutes: independent,
		spawnToOwnPedestal: seconds(spawnOwn, move.walk),
		enemySpawnToPedestal: seconds(spawnEnemyToOwn, move.walk),
		spawnToCenter: seconds(spawnCenter, move.walk),
		pedestalExits: exits,
		narrowestMain: narrowMain,
		narrowest,
	};
	const checks = [
		["main route walk time", within(result.mainWalk, t.mainRouteSeconds)],
		["independent routes", independent >= t.minIndependentRoutes],
		["second route viable", (ratios[1] ?? Infinity) <= t.secondRouteRatio],
		["third route viable", (ratios[2] ?? Infinity) <= t.thirdRouteRatio],
		["spawn to own pedestal", within(result.spawnToOwnPedestal, t.spawnToOwnPedestal)],
		["spawn to centre", within(result.spawnToCenter, t.spawnToCenter)],
		["defensive depth", spawnOwn <= t.defenceDepth * spawnEnemyToOwn],
		["main lane width", narrowMain >= t.minMainWidth],
		["minimum width", narrowest >= t.minWidth],
		["pedestal exits", exits >= t.minPedestalExits],
	];
	result.failures = checks.filter(([, ok]) => !ok).map(([name]) => name);
	return result;
}

export function analyzeHoardMap(map, move = movement()) {
	const graph = buildGraph(map);
	const t = HOARD_TARGETS;
	const teams = Object.keys(map.teams).map(Number);
	const one = map.teams[1];
	const adjacent = map.teams[2];
	const opposite = map.teams[3];
	const spawnBank = shortestPath(graph, one.spawn, one.bank).length;
	const toCenter = shortestPath(graph, one.bank, map.center).length;
	const toAdjacent = shortestPath(graph, one.bank, adjacent.bank).length;
	const toOpposite = shortestPath(graph, one.bank, opposite.bank).length;
	const bypass = shortestPath(graph, one.bank, adjacent.bank, new Set([map.center]));
	const routesToAdjacent = nodeDisjointRoutes(graph, one.bank, adjacent.bank);
	const exits = graph.adjacency.get(one.bank).length;
	const offset = nodeDistance(map.nodes[one.spawn], map.nodes[one.bank]);
	// Symmetry: every team's hoard-to-centre time must match (true by construction; checked so a
	// hand-edited concept cannot drift).
	const centreTimes = teams.map((team) => shortestPath(graph, map.teams[team].bank, map.center).length);
	const spread = Math.max(...centreTimes) / Math.min(...centreTimes);
	const result = {
		id: map.id,
		title: map.title,
		spawnToOwnBank: seconds(spawnBank, move.walk),
		spawnOffset: Math.round(offset),
		bankToCenter: seconds(toCenter, move.walk),
		bankToAdjacent: seconds(toAdjacent, move.walk),
		bankToOpposite: seconds(toOpposite, move.walk),
		bypassRatio: bypass ? Math.round((bypass.length / toAdjacent) * 100) / 100 : null,
		routesToAdjacent,
		bankExits: exits,
		symmetrySpread: Math.round(spread * 1000) / 1000,
		narrowest: Math.min(...graph.edges.map((e) => e.width)),
	};
	const checks = [
		["spawn to own hoard", within(result.spawnToOwnBank, t.spawnToOwnBank)],
		["spawn offset from hoard", offset >= t.minSpawnOffset],
		["hoard to centre", within(result.bankToCenter, t.bankToCenter)],
		["hoard to neighbour", within(result.bankToAdjacent, t.bankToAdjacent)],
		["hoard to opposite", within(result.bankToOpposite, t.bankToOpposite)],
		["hoard exits", exits >= t.minBankExits],
		["independent routes to neighbour", routesToAdjacent >= t.minRoutesToAdjacent],
		["centre bypass", bypass !== null && result.bypassRatio <= t.bypassRatio],
		["symmetry", spread <= 1.05],
		["minimum width", result.narrowest >= t.minWidth],
	];
	result.failures = checks.filter(([, ok]) => !ok).map(([name]) => name);
	return result;
}
