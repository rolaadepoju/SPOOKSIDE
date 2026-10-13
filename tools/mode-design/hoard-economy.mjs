// PLANNING ONLY. A four-team economy model for Pumpkin Hoard (docs/modes/HOARD_DESIGN.md).
//
// Abstract and team-level: each team splits its players into collectors, raiders and defenders
// by a simple fixed policy; trips take the route times of a map concept; grabs, fumbles and raids
// succeed at ASSUMED rates scaled by a per-match team skill. The model applies the proposed
// economy rules (harvest waves, loose cap, deposit, safe floor, raid interval, owner recovery,
// Witching Hour) and compares rule variants on snowball, comebacks, lead changes and final-minute
// volatility. Absolute numbers are not predictions; the comparison between variants is the point.

import { makeRng } from "./lib/rng.mjs";

export const HOARD_BASELINE = {
	duration: 480,
	teams: 4,
	teamSize: 4,
	openingWave: 8, // pumpkins at Live: 4 centre + 1 per border patch
	waveInterval: 45,
	waveSize: 4,
	witchingAt: 60, // seconds left when the Witching Hour starts
	witchingWave: 6,
	witchingFloor: null, // safe floor during the Witching Hour (null = unchanged; baseline keeps it)
	maxLoose: 12,
	safeFloor: 3,
	stealInterval: 1, // seconds between steals from one hoard
	ownerIdleReturn: 8, // a dropped stolen pumpkin left alone flies back to its hoard
	neutralIdleReseed: 25,
	scoring: "stock", // "stock" (count at the bell) or "deposits" (every deposit counts forever)
	spawning: "waves", // "waves" or "trickle"
	trickleSources: 6,
	trickleRefill: 8,
	raids: true,
	raidPolicy: "richest", // model assumption about players, not a rule
};

// Route times (seconds, walking) from the Carousel Crossing concept (map-checks.mjs output).
export const ROUTES = { centre: 8.8, border: 6.5, adjacent: 10.4, opposite: 17.6 };

const DT = 1;

export function simulateHoardMatch(rules, seed) {
	const rng = makeRng(seed);
	const T = rules.teams;
	const teams = [];
	for (let i = 0; i < T; i++) {
		teams.push({ stock: 0, deposits: 0, stolenFrom: 0, skill: rng.range(0.8, 1.2), trips: [] });
	}
	const loose = []; // neutral pumpkins: { zone: "centre" | border index, since }
	const ownerLoose = []; // dropped stolen pumpkins: { owner, at, returnAt }
	const history = []; // standings snapshots (stock by team) per second
	let created = 0;
	let raidsDone = 0;
	let leadChanges = 0;
	let lastLeader = null;
	let reseeds = 0;
	let idleSeconds = 0;
	let zeroSeconds = 0;
	const witchingStart = rules.duration - rules.witchingAt;
	const borders = T; // one border patch between each pair of neighbours

	const spawn = (zone, now) => {
		if (loose.length >= rules.maxLoose) return;
		loose.push({ zone, since: now });
		created += 1;
	};
	const wave = (size, now, index) => {
		// Alternating, symmetric patterns: every team is equally close to what spawns.
		if (size >= borders + 2) {
			for (let b = 0; b < borders; b++) spawn(b, now);
			for (let c = 0; c < size - borders; c++) spawn("centre", now);
		} else if (index % 2 === 1) {
			for (let b = 0; b < Math.min(size, borders); b++) spawn(b, now);
		} else {
			spawn("centre", now);
			spawn("centre", now);
			const pair = (index / 2) % 2;
			spawn(pair, now);
			spawn(pair + 2, now);
		}
	};
	const floorAt = (now) => (now >= witchingStart && rules.witchingFloor !== null ? rules.witchingFloor : rules.safeFloor);
	const lastSteal = new Array(T).fill(-Infinity);
	const leaderOf = () => {
		let best = 0;
		let tied = false;
		for (let i = 1; i < T; i++) {
			const a = score(i);
			const b = score(best);
			if (a > b) {
				best = i;
				tied = false;
			} else if (a === b) tied = true;
		}
		return tied ? null : best;
	};
	const score = (i) => (rules.scoring === "stock" ? teams[i].stock : teams[i].deposits);

	if (rules.spawning === "waves") wave(rules.openingWave, 0, 0);
	let waveIndex = 1;
	let nextWave = rules.waveInterval;
	const sources = new Array(rules.trickleSources).fill(0);

	for (let now = DT; now <= rules.duration; now += DT) {
		// Spawning.
		if (rules.spawning === "waves") {
			if (now === witchingStart) wave(rules.witchingWave, now, 99);
			else if (now >= nextWave && now < witchingStart) {
				wave(rules.waveSize, now, waveIndex);
				waveIndex += 1;
				nextWave += rules.waveInterval;
			}
		} else {
			for (let s = 0; s < sources.length; s++) {
				if (now >= sources[s] && loose.filter((p) => p.zone === `src${s}`).length === 0) {
					loose.push({ zone: `src${s}`, since: now, source: s });
					created += 1;
					sources[s] = Infinity;
				}
			}
		}
		// Neutral pumpkins left alone wilt and reseed into the next wave.
		for (let i = loose.length - 1; i >= 0; i--) {
			if (now - loose[i].since >= rules.neutralIdleReseed && rules.spawning === "waves") {
				loose.splice(i, 1);
				reseeds += 1;
			}
		}
		idleSeconds += loose.length * DT;
		// Owner-tagged loose pumpkins fly home after the idle window.
		for (let i = ownerLoose.length - 1; i >= 0; i--) {
			if (now >= ownerLoose[i].returnAt) {
				teams[ownerLoose[i].owner].stock += 1;
				ownerLoose.splice(i, 1);
			}
		}
		const leader = leaderOf();
		// Team decisions every second (cheap enough): roles by a fixed, visible-information policy.
		for (let t = 0; t < T; t++) {
			const team = teams[t];
			team.trips = team.trips.filter((trip) => trip.until > now || resolveTrip(t, trip, now));
			const busy = team.trips.length;
			const free = rules.teamSize - busy;
			if (free <= 0) continue;
			const defenders = (leader === t && team.stock > floorAt(now) + 2 ? 2 : 1) - team.trips.filter((x) => x.kind === "defend").length;
			// Raid target: "richest" raids the richest enemy above its floor; "nearest" (closer to how
			// players behave) prefers a neighbour above its floor and only crosses the map when no
			// neighbour has anything to take.
			let target = null;
			const raidable = (e) => e !== t && teams[e].stock - floorAt(now) >= 2;
			const better = (e) => target === null || teams[e].stock > teams[target].stock;
			for (let e = 0; e < T; e++) {
				const neighbour = (e - t + T) % T !== 2;
				if (raidable(e) && better(e) && (rules.raidPolicy !== "nearest" || neighbour)) target = e;
			}
			if (target === null && rules.raidPolicy === "nearest") {
				const across = (t + 2) % T;
				if (raidable(across)) target = across;
			}
			let available = free - Math.max(0, defenders);
			for (let d = 0; d < Math.max(0, Math.min(defenders, free)); d++) team.trips.push({ kind: "defend", until: now + 5 });
			while (available > 0) {
				const wantRaid = rules.raids && target !== null && (loose.length < 3 || teams[target].stock >= team.stock + 3);
				if (wantRaid && rng.chance(0.5)) {
					const far = (target - t + T) % T === 2;
					team.trips.push({ kind: "raid", target, until: now + (far ? ROUTES.opposite : ROUTES.adjacent) });
				} else if (loose.length > 0) {
					const pick = loose.splice(rng.int(loose.length), 1)[0];
					const time = pick.zone === "centre" ? ROUTES.centre : ROUTES.border;
					if (pick.source !== undefined) sources[pick.source] = now + rules.trickleRefill;
					team.trips.push({ kind: "collect", zone: pick.zone, until: now + time * rng.range(0.8, 1.2), back: time });
				} else {
					team.trips.push({ kind: "idle", until: now + 2 });
				}
				available -= 1;
			}
		}
		// Snapshot and lead changes.
		const after = leaderOf();
		if (after !== null && after !== lastLeader) {
			if (lastLeader !== null) leadChanges += 1;
			lastLeader = after;
		}
		history.push(teams.map((_, i) => score(i)));
		if (now > 120) zeroSeconds += teams.filter((x) => x.stock === 0).length;
		if (rules.audit) audit(now);
	}

	// Conservation: every neutral pumpkin ever created is banked, loose, claimed by a trip,
	// owner-loose, or reseeded. Throws when a rule change breaks it.
	function audit(now) {
		const banked = teams.reduce((n, x) => n + x.stock, 0);
		let inHand = 0;
		for (const team of teams) {
			for (const trip of team.trips) {
				if ((trip.kind === "collect") || (trip.kind === "raid" && trip.carrying)) inHand += 1;
			}
		}
		const accounted = banked + loose.length + ownerLoose.length + inHand + reseeds;
		if (accounted !== created || teams.some((x) => x.stock < 0)) {
			throw new Error(`hoard conservation broken at ${now}: ${accounted} vs ${created}`);
		}
	}

	function defendersAt(target, now) {
		return teams[target].trips.filter((x) => x.kind === "defend" && x.until > now).length;
	}

	// Returns true when the trip continues (re-queued with a new deadline), false when it ends.
	function resolveTrip(t, trip, now) {
		const team = teams[t];
		if (trip.kind === "collect") {
			if (!trip.carrying) {
				// Contest at the patch: the better team wins more scrambles; a lost scramble puts
				// the pumpkin back on the ground for the next taker.
				const contest = trip.zone === "centre" ? 0.6 : 0.75;
				if (!rng.chance(Math.min(0.95, contest * team.skill))) {
					loose.push({ zone: trip.zone, since: now });
					return false;
				}
				trip.carrying = true;
				trip.until = now + trip.back;
				return true;
			}
			const hazard = (trip.zone === "centre" ? 0.05 : 0.03) / team.skill;
			if (rng.chance(1 - Math.exp(-hazard * trip.back))) {
				loose.push({ zone: trip.zone, since: now });
				return false;
			}
			team.stock += 1;
			team.deposits += 1;
			return false;
		}
		if (trip.kind === "raid") {
			const victim = teams[trip.target];
			if (!trip.carrying) {
				const d = defendersAt(trip.target, now);
				const canSteal = victim.stock > floorAt(now) && now - lastSteal[trip.target] >= rules.stealInterval;
				const chance = 0.55 * team.skill / (team.skill + 1.3 * d * victim.skill + 0.01);
				if (canSteal && rng.chance(chance)) {
					victim.stock -= 1;
					victim.stolenFrom += 1;
					lastSteal[trip.target] = now;
					trip.carrying = true;
					trip.until = now + (Math.abs(trip.target - t) === 2 ? ROUTES.opposite : ROUTES.adjacent);
					return true;
				}
				return false;
			}
			const hazard = 0.06 / team.skill;
			const span = Math.abs(trip.target - t) === 2 ? ROUTES.opposite : ROUTES.adjacent;
			if (rng.chance(1 - Math.exp(-hazard * span))) {
				if (rng.chance(0.6)) victim.stock += 1; // the owners grab it back
				else ownerLoose.push({ owner: trip.target, returnAt: now + rules.ownerIdleReturn });
				return false;
			}
			team.stock += 1;
			team.deposits += 1;
			raidsDone += 1;
			return false;
		}
		return false;
	}

	const final = teams.map((_, i) => score(i));
	const order = [...final.keys()].sort((a, b) => final[b] - final[a] || a - b);
	const tiedTop = final.filter((v) => v === final[order[0]]).length > 1;
	const at = (seconds) => history[Math.min(history.length, seconds) - 1];
	const rank = (snap) => [...snap.keys()].sort((a, b) => snap[b] - snap[a] || a - b);
	const strongest = [...teams.keys()].sort((a, b) => teams[b].skill - teams[a].skill)[0];
	const total = final.reduce((a, b) => a + b, 0);
	return {
		final,
		winner: tiedTop ? null : order[0],
		tiedTop,
		strongest,
		leaderAt180: rank(at(180))[0],
		leaderAt60Left: rank(at(rules.duration - 60))[0],
		lastAt240: rank(at(240))[T - 1],
		finalOrder: order,
		leadChanges,
		raids: raidsDone,
		created,
		reseeds,
		leaderShare: total > 0 ? final[order[0]] / total : 0,
		avgLooseIdle: created > 0 ? idleSeconds / created : 0,
		zeroStockShare: zeroSeconds / (T * Math.max(1, rules.duration - 120)),
	};
}

export function summarizeHoard(rules, matches, seed) {
	let snowball = 0;
	let comeback = 0;
	let flip = 0;
	let ties = 0;
	let strongest = 0;
	let leadChanges = 0;
	let raids = 0;
	let share = 0;
	let created = 0;
	let idle = 0;
	let reseeds = 0;
	let zero = 0;
	for (let i = 0; i < matches; i++) {
		const m = simulateHoardMatch(rules, seed + i * 104729);
		if (m.winner !== null && m.winner === m.leaderAt180) snowball += 1;
		if (m.finalOrder.indexOf(m.lastAt240) <= 1) comeback += 1;
		if (m.winner !== m.leaderAt60Left) flip += 1;
		if (m.tiedTop) ties += 1;
		if (m.winner === m.strongest) strongest += 1;
		leadChanges += m.leadChanges;
		raids += m.raids;
		share += m.leaderShare;
		created += m.created;
		idle += m.avgLooseIdle;
		reseeds += m.reseeds;
		zero += m.zeroStockShare;
	}
	const pct = (n) => Math.round((n / matches) * 1000) / 10;
	const avg = (n) => Math.round((n / matches) * 10) / 10;
	return {
		matches,
		earlyLeaderWinsPct: pct(snowball),
		lastPlaceTop2Pct: pct(comeback),
		finalMinuteFlipPct: pct(flip),
		tiedForFirstPct: pct(ties),
		strongestWinsPct: pct(strongest),
		leadChanges: avg(leadChanges),
		raidsPerMatch: avg(raids),
		leaderSharePct: Math.round((share / matches) * 1000) / 10,
		pumpkinsCreated: avg(created),
		looseIdleSeconds: avg(idle),
		reseedsPerMatch: avg(reseeds),
		zeroStockPct: Math.round((zero / matches) * 1000) / 10,
	};
}
