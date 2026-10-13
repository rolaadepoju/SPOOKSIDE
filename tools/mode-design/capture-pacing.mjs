// PLANNING ONLY. A rules-stress model for Capture the Pumpkin (docs/modes/CAPTURE_DESIGN.md).
//
// Abstract and team-level: no players, no physics, no hit detection. Two teams attack each
// other's pumpkin at ASSUMED rates; the model applies the proposed objective rules (Candle,
// own-pumpkin-home, pending capture, Last Stand, Sudden Death, draw bound) and reports how the
// rules shape match length, captures, overtime and standoffs. The rates are guesses, so the
// output answers "are the rules bounded, and which way does a knob push", never "what will real
// matches look like". Real values come from Early Access telemetry (TEAM_MODE_ANALYTICS.md).

import { makeRng } from "./lib/rng.mjs";

export const CAPTURE_BASELINE = {
	duration: 480, // regulation seconds
	capturesToWin: 3,
	candle: 60, // seconds a stolen pumpkin may stay away from home (Infinity = off)
	homeRule: true, // own pumpkin must be home to capture (regulation)
	overtimeRelaxesHome: true, // Sudden Death lifts the home rule
	lastStand: true,
	lastStandMax: 30,
	overtimeMax: 120,
	returnTravel: 1.25,
	homeRearm: 3,
	captureRearm: 6,
	looseReturn: 12,
};

// Assumed play rates (per second unless noted). "medium" is the reference profile.
// routeTime is the concept maps' main carry time (map-checks.mjs: 14.8-16.8 s at carry pace).
export const OFFENCE_PROFILES = {
	defenceHeavy: { steal: 1 / 70, fumble: 0.07, zoneFumble: 0.05, routeTime: 16 },
	even: { steal: 1 / 45, fumble: 0.05, zoneFumble: 0.07, routeTime: 16 },
	offenceHeavy: { steal: 1 / 30, fumble: 0.035, zoneFumble: 0.09, routeTime: 16 },
};

const DT = 0.25;

function newPumpkin() {
	return { state: "home", rearmUntil: 0, awayStart: 0, progress: 0, resolveAt: 0, returnAt: 0 };
}

export function simulateCaptureMatch(rules, profile, seed) {
	const rng = makeRng(seed);
	const p = { 1: newPumpkin(), 2: newPumpkin() };
	const score = { 1: 0, 2: 0 };
	const log = { captures: [], candleReturns: 0, doubleSteals: [], pendingWaits: [], events: 0 };
	// Per-match skill spread so the stronger side is not always team 1.
	const skill = { 1: rng.range(0.85, 1.15), 2: rng.range(0.85, 1.15) };
	let phase = "regulation";
	let phaseEnds = rules.duration;
	let now = 0;
	let doubleSince = null;
	let winner = null;
	let endReason = null;

	const homeOf = (team) => p[team].state === "home";
	const canCapture = (team) => homeOf(team) || (phase === "overtime" && rules.overtimeRelaxesHome) || !rules.homeRule;
	const away = (team) => p[team].state === "carried" || p[team].state === "loose";
	const sendHome = (team, reason) => {
		const pk = p[team];
		if (pk.waitingSince !== undefined) {
			log.pendingWaits.push(now - pk.waitingSince);
			pk.waitingSince = undefined;
		}
		pk.state = "returning";
		pk.idleAt = undefined;
		pk.returnAt = now + rules.returnTravel;
		pk.rearmAfter = reason === "scored" ? rules.captureRearm : rules.homeRearm;
		if (reason === "candle") log.candleReturns += 1;
	};

	while (winner === null && endReason === null) {
		now += DT;
		const capturedThisStep = [];
		// 1. Returning pumpkins land home.
		for (const team of [1, 2]) {
			const pk = p[team];
			if (pk.state === "returning" && now >= pk.returnAt) {
				pk.state = "home";
				pk.rearmUntil = now + pk.rearmAfter;
				pk.progress = 0;
			}
		}
		// 2. Candle expiry.
		for (const team of [1, 2]) {
			if (away(team) && now - p[team].awayStart >= rules.candle) sendHome(team, "candle");
		}
		// 3. Play: steals, carries, fumbles, scrambles (team = owner of the pumpkin in play).
		for (const team of [1, 2]) {
			const pk = p[team];
			const attacker = 3 - team;
			if (pk.state === "home" && now >= pk.rearmUntil) {
				let rate = profile.steal * skill[attacker] / skill[team];
				if (away(attacker)) rate *= 0.6; // attackers peel back to recover their own
				if (score[team] > score[attacker]) rate *= 0.75; // the leader defends harder
				if (rng.chance(rate * DT)) {
					pk.state = "carried";
					pk.awayStart = now;
					pk.progress = 0;
					pk.route = profile.routeTime * rng.range(0.9, 1.5);
					log.events += 1;
				}
			} else if (pk.state === "carried") {
				const inZone = pk.progress >= 1;
				const hazard = (inZone ? profile.zoneFumble : profile.fumble) * skill[team] / skill[attacker];
				if (rng.chance(hazard * DT)) {
					pk.state = "loose";
					pk.resolveAt = now + rng.range(1.5, 3);
					if (pk.waitingSince !== undefined) {
						log.pendingWaits.push(now - pk.waitingSince);
						pk.waitingSince = undefined;
					}
				} else if (!inZone) {
					pk.progress = Math.min(1, pk.progress + DT / pk.route);
				}
			} else if (pk.state === "loose") {
				if (pk.idleAt !== undefined && now >= pk.idleAt) {
					pk.idleAt = undefined;
					sendHome(team, "idle");
				} else if (pk.idleAt === undefined && now >= pk.resolveAt) {
					// Owners near home recover easily; deep in enemy land they rarely do.
					const recover = 0.85 - 0.5 * pk.progress;
					const roll = rng.next();
					if (roll < recover) {
						sendHome(team, "recovered");
					} else if (roll < 0.95) {
						pk.state = "carried";
						pk.progress = Math.max(0, pk.progress - 0.05);
					} else {
						pk.idleAt = now + rules.looseReturn; // nobody reached it: idle return
					}
				}
			}
		}
		// 4. Captures (team 1 then team 2 in the same step; both are evaluated before scoring so
		// the order cannot matter).
		for (const team of [1, 2]) {
			const pk = p[team];
			const attacker = 3 - team;
			if (pk.state === "carried" && pk.progress >= 1) {
				if (canCapture(attacker)) capturedThisStep.push(attacker);
				else if (pk.waitingSince === undefined) pk.waitingSince = now;
			}
		}
		for (const attacker of capturedThisStep) {
			score[attacker] += 1;
			log.captures.push({ team: attacker, at: now, phase });
			sendHome(3 - attacker, "scored");
		}
		// Double-steal standoff tracking.
		if (away(1) && away(2)) {
			if (doubleSince === null) doubleSince = now;
		} else if (doubleSince !== null) {
			log.doubleSteals.push(now - doubleSince);
			doubleSince = null;
		}
		// 5. Win and clock (after objectives, so a capture on the final step counts).
		const leader = score[1] === score[2] ? null : score[1] > score[2] ? 1 : 2;
		if (phase === "regulation" && (score[1] >= rules.capturesToWin || score[2] >= rules.capturesToWin)) {
			if (score[1] === score[2]) {
				phase = "overtime"; // simultaneous target (only possible with the home rule off)
				phaseEnds = now + rules.overtimeMax;
			} else {
				winner = leader;
				endReason = "target";
			}
		} else if (phase === "overtime" && capturedThisStep.length > 0 && leader !== null) {
			winner = leader;
			endReason = "overtime";
		} else if (phase === "lastStand") {
			const held = log.lastStandLeader;
			if (score[held] === score[3 - held]) {
				phase = "overtime"; // the trailing team equalised: Sudden Death
				phaseEnds = now + rules.overtimeMax;
			} else if (!away(held) || now >= phaseEnds) {
				winner = held; // the threat ended (their pumpkin is returning or home) or time ran out
				endReason = "lastStand";
			}
		}
		if (winner === null && endReason === null && now >= phaseEnds) {
			if (phase === "regulation") {
				if (leader === null) {
					phase = "overtime";
					phaseEnds = now + rules.overtimeMax;
				} else if (rules.lastStand && score[leader] - score[3 - leader] === 1 && away(leader)) {
					phase = "lastStand";
					log.lastStandLeader = leader;
					phaseEnds = now + rules.lastStandMax;
				} else {
					winner = leader;
					endReason = "regulation";
				}
			} else if (phase === "overtime") {
				endReason = "draw";
			}
		}
	}
	if (doubleSince !== null) log.doubleSteals.push(now - doubleSince);
	return { winner, endReason, length: now, score, skill, log };
}

function percentile(values, q) {
	if (values.length === 0) return 0;
	const sorted = [...values].sort((a, b) => a - b);
	return sorted[Math.min(sorted.length - 1, Math.floor(q * sorted.length))];
}

export function summarizeCapture(rules, profile, matches, seed) {
	const lengths = [];
	const totals = [];
	const doubles = [];
	const waits = [];
	const reasons = { target: 0, regulation: 0, lastStand: 0, overtime: 0, draw: 0 };
	let reachedOvertime = 0;
	let lastStands = 0;
	let candleReturns = 0;
	let zeroCapture = 0;
	let strongerWon = 0;
	for (let i = 0; i < matches; i++) {
		const m = simulateCaptureMatch(rules, profile, seed + i * 7919);
		lengths.push(m.length);
		const total = m.score[1] + m.score[2];
		totals.push(total);
		if (total === 0) zeroCapture += 1;
		reasons[m.endReason] += 1;
		if (m.log.captures.some((c) => c.phase === "overtime") || m.endReason === "draw") reachedOvertime += 1;
		if (m.log.lastStandLeader !== undefined) lastStands += 1;
		candleReturns += m.log.candleReturns;
		doubles.push(...m.log.doubleSteals);
		waits.push(...m.log.pendingWaits);
		const stronger = m.skill[1] >= m.skill[2] ? 1 : 2;
		if (m.winner === stronger) strongerWon += 1;
	}
	const pct = (n) => Math.round((n / matches) * 1000) / 10;
	return {
		matches,
		lengthP50: Math.round(percentile(lengths, 0.5)),
		lengthP90: Math.round(percentile(lengths, 0.9)),
		lengthMax: Math.round(Math.max(...lengths)),
		capturesP50: percentile(totals, 0.5),
		zeroCapturePct: pct(zeroCapture),
		endTargetPct: pct(reasons.target),
		endRegulationPct: pct(reasons.regulation),
		lastStandPct: pct(lastStands),
		overtimePct: pct(reachedOvertime),
		drawPct: pct(reasons.draw),
		doubleStealP50: Math.round(percentile(doubles, 0.5)),
		doubleStealMax: Math.round(doubles.length ? Math.max(...doubles) : 0),
		pendingWaitP90: Math.round(percentile(waits, 0.9)),
		candleReturnsPerMatch: Math.round((candleReturns / matches) * 100) / 100,
		strongerTeamWonPct: pct(strongerWon),
	};
}
