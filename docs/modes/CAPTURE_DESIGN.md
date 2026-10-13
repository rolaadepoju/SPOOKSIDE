# Capture the Pumpkin: design spec

8v8. Steal their pumpkin, get it home through the chaos, and keep yours on its stand. Shared foundations: [[TEAM_MODE_SHARED_RULES]]. Numbers: [[TEAM_MODE_TUNING]]. Maps: [[TEAM_MODE_MAP_REQUIREMENTS]]. HUD, presentation, audio: [[TEAM_MODE_HUD_REQUIREMENTS]]. Model evidence: [[TEAM_MODE_MODEL_REPORT]]. Back to [[TEAM_MODES]].

Status: **specification**. Mode status in `ModeCatalog` stays `planned`. Tags are defined in [[TEAM_MODE_SHARED_RULES]] §0.

## 1. Identity

**One line:** *Steal theirs, pass it through the chaos, bring it home while yours is still on its stand.*

### Pillars (BASELINE CANDIDATE)

1. **Relay, not a solo run.** A thrown pumpkin is a pass. The fastest way across the map is a chain of catches, and the most exciting defence is an interception. That's SPOOKSIDE's Grab/Throw doing the work a flag mode usually gives to kills.
2. **Any monster can stop a carrier.** Two light bumps make a carrier fumble ([[TEAM_MODE_SHARED_RULES]] §5). Werewolves are great at it, but they aren't required.
3. **Nothing is lost forever.** Both pumpkins are always marked. A stolen pumpkin's **Candle** burns down from the moment it's stolen, and when it gutters out the pumpkin goes home. No standoff, hiding spot or keep-away lasts longer than one Candle.
4. **Nobody dies.** Space opens through knockback, ragdoll and fumbles, never elimination. A defence is never "wiped". It's scattered for a few seconds.

### How it differs

| Compared with | Capture differs because |
|---|---|
| **Keep the Pumpkin** | Two team-owned pumpkins instead of one shared one. You score by **delivering**, not by holding. Team identity. No Lit Fuse; the Candle bounds a whole team's away-time instead of one carrier's heat. |
| **Generic CTF** | No kills or respawn timers: pressure comes from knockback and fumbles. Passes and interceptions are core. The Candle replaces the "return timer, carrier death" loop. Captures can wait in your Hearth for your pumpkin to come home (§5). |
| **Domination / zone control** | No points for standing anywhere. Zones only matter at the two Hearths. |

### Roles emerge from the rules, with no quotas

| Role | Why it exists without a class system |
|---|---|
| **Attacker / thief** | Steals need someone within grab range of the enemy pedestal. Phase Glide (ignores light hits) and Pounce (scatters a defender) make Ghosts and Werewolves natural thieves. Anyone can steal. |
| **Defender** | Your pumpkin must be home for you to score. That one rule makes defence worth something every second. |
| **Escort** | Two light hits fumble a carrier, so a teammate who knocks defenders off the carrier (light pushes, Gust, Rattle shove) keeps the run alive, and gets escort credit. |
| **Interceptor** | When attackers pass your stolen pumpkin, grabbing it out of the air sends it straight home (an interception return, with bonus credit). Passes fly through the open, so interceptors read throws and stand in passing lanes. |
| **Recoverer** | When your pumpkin is stolen, someone must fumble that carrier and **grab** the loose pumpkin to send it home. That's a separate job from attacking. |

## 2. Rules at a glance (player-facing, BASELINE CANDIDATE)

1. Two teams, two pumpkins. Each team's pumpkin sits on a stand in its **Hearth**.
2. **Grab** the enemy pumpkin and get it into **your** Hearth circle to score. **Throw** to pass it to a teammate.
3. **Your pumpkin must be home to score.** If it's been stolen, hold their pumpkin in your Hearth until yours comes back, or go get yours.
4. **Two bumps and the carrier fumbles**, and a heavy hit drops them at once. **Grab your own pumpkin** when it's loose to send it straight home.
5. A stolen pumpkin's **Candle** burns down. When it runs out, the pumpkin goes home by itself.
6. First to **3 captures** wins. If time runs out tied: **Sudden Death**, where the next capture wins.

## 3. Team setup (Capture specifics)

Shared rules: [[TEAM_MODE_SHARED_RULES]] §3.

| Topic | Rule | Tag |
|---|---|---|
| Teams | 2 teams, up to 8 each | LOCKED PRODUCT RULE |
| Kits | Team 1 Moon, team 2 Bone (placeholder kits) | PLACEHOLDER |
| Sides | Seeded per match; maps are symmetric under a 180° rotation | BASELINE CANDIDATE |
| Casual start minimum | 6 (3v3) | PLACEHOLDER |
| Odd counts | 8v7 at 15 players, and so on; never more than one apart at start | BASELINE CANDIDATE |
| Small lobbies | Maps may close optional flank gates when the match starts with eight or fewer players | FUTURE |
| Ranked | Parties up to one team, no random join-in-progress, no backfill (FUTURE build) | LOCKED PRODUCT RULE (existing queue rules) |

## 4. Objective state machine (BASELINE CANDIDATE)

There's one state machine per team pumpkin. "Owner" means the team whose pumpkin it is. "Enemy" means the other team.

### 4.1 States

| State | Meaning | Physical? | Grabbable by |
|---|---|---|---|
| **HOME** | On its stand in the owner's Hearth | anchored on the stand | enemies (a steal), unless rearming |
| **HOME (rearming)** | Home, but locked for `HOME_REARM` (3 s) after a return, or `CAPTURE_REARM` (6 s) after it was captured. **Counts as home** for the capture condition. | anchored | nobody |
| **CARRIED** | Held by an enemy player | attached to the carry point | nobody (it must be knocked loose) |
| **LOOSE** | Dropped, thrown, or popped out by a fumble. On the ground or in flight. | simulated (existing loose-pumpkin physics and damping) | enemies (pickup or catch) and owners (a **return**) |
| **RETURNING** | Travelling home as a will-o'-wisp for `RETURN_TRAVEL` (1.25 s). Carries a `reason`. **Counts as away.** | presentation path, no collision | nobody |

**Considered and rejected as states:**

- *Capturable* isn't a pumpkin state. It's a team predicate: `canCapture(team)` (§5).
- *Scored* and *Resetting* aren't states either. They're `RETURNING` with `reason = "scored"` and the other reset reasons. One travel state with a reason keeps the machine to five states, and still gives presentation everything it needs.

### 4.2 The away-run and the Candle

- A pumpkin's **away-run** starts when it's stolen (HOME → CARRIED) and ends when it starts RETURNING for any reason.
- The **Candle** belongs to the away-run:
  - It starts at `CANDLE_TIME` (60 s, BASELINE CANDIDATE + NEEDS TELEMETRY) and burns at a constant rate.
  - It **never pauses and never resets** inside a run: not on a pass, not on a drop, not on a re-pickup, not while loose.
  - At 0 the pumpkin starts RETURNING with `reason = "candle"`.
  - At `CANDLE_WARNING` (10 s left) it gutters. That's purely visual and audio; there's no gameplay change.
- The away-run also records the **stealer** and an ordered list of **carriers** (relay credit).

### 4.3 Transitions (exhaustive)

The guards are checked in the server step order of [[TEAM_MODE_SHARED_RULES]] §15. Any transition not in this table is forbidden.

| # | From | To | Trigger and guard | Effects | Credit and event |
|---|---|---|---|---|---|
| T1 | HOME | CARRIED | An enemy wins the grab contest within `GRAB_RANGE` of the stand, and the pumpkin isn't rearming | Away-run and Candle start; pickup protection on | `PumpkinStolen`; steal credit on T1a |
| T1a | (CARRIED) | (CARRIED) | The pumpkin first moves more than `STEAL_CREDIT_DISTANCE` (20 studs) from its stand during this run | none | the stealer gets steal credit, once per run |
| T2 | CARRIED | LOOSE | The carrier throws (quick or charged) | `thrownBy` set; existing throw physics | `PumpkinThrown` |
| T3 | CARRIED | LOOSE | The carrier fumbles (two Jostles) or takes a heavy hit after protection | Existing drop pop; re-grab lockout for the dropper | `PumpkinDropped{fumble or heavy, by}`; carrier-stop credit to `by`, stop assist to the other Jostler |
| T4 | CARRIED | LOOSE | The carrier uses Rattle Apart (`dropsPumpkin`) | Existing self-drop | `PumpkinDropped{self}`; no credit |
| T5 | CARRIED | LOOSE | The carrier disconnects | Drops at the last server position with zero velocity | `PumpkinDropped{disconnect}`; no credit |
| T6 | CARRIED | RETURNING | The carrier goes out of bounds | none | `PumpkinReturned{outOfBounds}` |
| T7 | LOOSE | CARRIED | An enemy wins the grab contest (from the ground, or a catch in flight) | Pickup protection; added to the run's carriers | `PumpkinPickedUp{ground or catch}` |
| T8 | LOOSE | RETURNING | An **owner** wins the grab contest (grab-return) | none | `PumpkinReturned{recovered, by}`; return credit if the pumpkin was ≥ `RETURN_CREDIT_DISTANCE` (15 studs) from its stand; interception bonus if it was in flight from an enemy throw |
| T9 | LOOSE | RETURNING | Loose for `LOOSE_RETURN` (12 s) without an enemy picking it up | none | `PumpkinReturned{idle}` |
| T10 | LOOSE | RETURNING | Out of bounds, kill height or an `OutOfBounds` volume (at once), or resting on `NoRest` for `NO_REST_GRACE` (3 s) | none | `PumpkinReturned{outOfBounds or noRest}` |
| T11 | CARRIED, LOOSE | RETURNING | The Candle reaches 0 | Carrier, if any, released; dropper lockout doesn't apply | `PumpkinReturned{candle}` |
| T12 | CARRIED | RETURNING | **Capture:** the carrier is inside their own Hearth circle (`CAPTURE_RADIUS`), and `canCapture(carrier's team)` (§5) | Carrier's team +1; scored pumpkin rearms `CAPTURE_REARM` on arrival | `Captured{carrier, assists}`; capture and assist credit (§6) |
| T13 | any but HOME | RETURNING | Server correction ([[TEAM_MODE_SHARED_RULES]] §8) | Error event logged | `PumpkinReturned{correction}`; no credit |
| T14 | RETURNING | HOME (rearming) | `RETURN_TRAVEL` elapsed | `rearmUntil = now + HOME_REARM`, or `+ CAPTURE_REARM` if `reason = scored` | `PumpkinHome` |
| T15 | HOME (rearming) | HOME | The rearm time passed | none | none |

**Forbidden, by construction:**

- HOME → LOOSE. A home pumpkin is only ever stolen.
- An owner carrying their own pumpkin. An owner's grab is always T8.
- CARRIED → HOME directly. Every path home goes through RETURNING.
- Grabbing a RETURNING or rearming pumpkin.
- Any transition outside the `Live` phase, or after a winner is decided.
- One player carrying two pumpkins.

### 4.4 Edge cases (exact answers)

| Question | Answer |
|---|---|
| Return timer? | `LOOSE_RETURN` 12 s for a loose pumpkin nobody picks up. The Candle (60 s from the steal) bounds the whole run. |
| Does touching your dropped pumpkin return it? | **Grabbing** it does, instantly, with no carry. Walking past does nothing; pumpkins are never picked up by touch. |
| Must it be carried home? | No. Owners never carry their own pumpkin. |
| Can defenders throw their pumpkin? | No. They can never hold it. |
| Can you pick up your own pumpkin? | Never. At home: no-op. Loose: return. |
| Both pumpkins stolen at once? | A **double steal**. Neither team can capture under the home rule. Each team must get its own pumpkin back: fumble the carrier and grab-return it, or wait for the Candle. Carriers may wait in their Hearth (a pending capture). The pumpkin stolen first runs out of Candle first and goes home, which immediately makes the **other** team's waiting carrier score. So the team that stole first is under the clock to resolve it. Model: standoffs end within 60 s by construction; without a Candle they ran to 148–356 s ([[TEAM_MODE_MODEL_REPORT]]). |
| Both carriers reach their Hearths in the same step? | **Impossible under the home rule**: each team's own pumpkin is the one the other team carries, so neither `canCapture` holds. In Sudden Death (home rule lifted) it's possible. Both captures count in the same step, the score stays tied, both pumpkins return, and Sudden Death continues on the same clock. |
| A pumpkin lands home in the same step a carrier enters their Hearth? | Returning arrivals resolve before zone checks ([[TEAM_MODE_SHARED_RULES]] §15). The pumpkin counts as home and the capture scores. |
| Two players grab the same loose pumpkin in one step? | One `GrabArbiter` contest: closest wins, and an exact tie is a seeded coin flip, whether it was a return or a pickup. |
| Steal and return in the same step? | They're different pumpkins, so they're independent contests. |
| A carrier passes into their own Hearth circle and a teammate catches it inside? | A catch is T7, and the next zone check captures (T12) if `canCapture`. A long pass to a teammate standing in the Hearth is a legitimate capture. |
| A thrown enemy pumpkin rolls into your Hearth on its own? | Nothing. Only a **carrier** inside the circle captures. A loose pumpkin in the circle is just loose. |

## 5. The capture condition: "your own pumpkin must be home"

**Decision: ACCEPT as BASELINE CANDIDATE** (`REQUIRE_HOME_TO_CAPTURE = true`, as the existing contract already defaults).

| Lens | Evaluation |
|---|---|
| **Readability** | One sentence covers it: "yours must be home to score". The HUD shows a lock on your Hearth circle whenever your pumpkin is away. Players learn it in one failed capture. |
| **Tactics** | Defence matters every second. It creates the recoverer role and the double steal, the mode's best moments, and it makes passing to escape a recovery worth doing. Without it, Capture becomes two simultaneous races where defence is optional. |
| **Anti-stall risk** | The double-steal standoff, plus the leader using a held pumpkin to deny the trailing team. Both are bounded by the Candle (60 s), and the standoff resolves toward the team that stole second (§4.4). The model shows the Candle doesn't change win and loss rates. It only bounds the standoffs. |
| **Comeback** | A trailing team can **deny** a leader by stealing and holding the leader's pumpkin, which blocks the leader's captures for up to one Candle. That's a defensive comeback tool, and it never gives free points. The leader can't use the same tool to run out the clock forever, because the Candle returns the trailing team's pumpkin. |
| **Model** ([[TEAM_MODE_MODEL_REPORT]]) | "Capture any time" gives slightly shorter matches and short standoffs, at the cost of defence meaning. With the home rule, the p90 pending wait is 22–26 s and the longest standoff is the Candle. |

**A carrier reaches their Hearth while their own pumpkin is missing:**

- They're **pending**. The HUD prompt reads: "Your pumpkin is gone. Hold here until it's back, or go get it."
- Nothing is consumed and no timer starts.
- The capture fires on the **first server step** in which the carrier is still inside the circle, still carrying, and their own pumpkin is HOME, rearming included. In practice that's the moment the recovered pumpkin lands on its stand.
- If the carrier leaves the circle, the pending state ends silently. Coming back in resumes it.
- Pending carriers can still be fumbled. Defending a pending carrier is the standoff.
- **In Sudden Death the home rule is lifted** (§11): any carrier in their Hearth scores.

## 6. Scoring

| Item | Value | Tag |
|---|---|---|
| Team score | Captures | LOCKED PRODUCT RULE (direction) |
| Captures to win | 3 (the match ends at once) | BASELINE CANDIDATE |
| Regulation | 480 s (existing contract: 600) | BASELINE CANDIDATE + NEEDS TELEMETRY |
| Hard maximum | 480 + 30 Last Stand + 120 Sudden Death = **630 s** | BASELINE CANDIDATE |
| Typical match | 5–8 min (model p50: 308 s in the even profile, 480 s in the defence-heavy profile) | NEEDS TELEMETRY |

Individual score (orders players within a team, and feeds capped contribution). All values are PLACEHOLDER:

| Action | Points | Definition and gate |
|---|---|---|
| Capture | 5 | The carrier at T12 |
| Capture assist | 2 | The run's stealer, plus each other carrier who held the pumpkin ≥ 2 s or moved it ≥ 20 studs in this run. Up to 3 assists per capture. |
| Steal | 2 | T1a: the pumpkin left the 20-stud steal radius |
| Carrier stop | 2 | Your hit caused T3 (the finishing Jostle or the heavy hit) |
| Stop assist | 1 | Your unexpired Jostle contributed to someone else's T3 |
| Return | 2 | T8 at least 15 studs from your stand |
| Interception | +1 | T8 on a pumpkin in flight from an enemy throw |
| Escort | 1 | A light or heavy hit on an enemy within `ESCORT_RADIUS` (12 studs) of your team's carrier. At most one per 4 s per player, and capped per match. |

Anti-farm specifics (on top of [[TEAM_MODE_SHARED_RULES]] §12):

- A steal–return loop between friends on opposite teams yields nothing. The steal needs 20 studs of travel, the return needs 15 studs from home, and the repetition guard catches the rest.
- Captures can't be farmed: each needs the enemy's pumpkin, which rearms 6 s after every capture.
- Per-match caps on reward-feeding counters: [[TEAM_MODE_TUNING]].

## 7. Carry rules (Capture specifics)

Shared carry rules: [[TEAM_MODE_SHARED_RULES]] §7. In short: full movement and Dash, the catalog attack carrier rules, passes allowed, Fumble at two Jostles, heavy hits drop, pickup protection 0.8 s. Per-attack notes are in §16.

## 8. Respawn and reset

There's **no elimination loop**, so players never respawn. They only reposition: out of bounds goes to their own team's safe spawn, and the stuck-character safety net is the existing one.

What "reset" means for each cause:

| After | What happens | Rearm |
|---|---|---|
| A score | The scored pumpkin goes RETURNING{scored} to its stand. Players stay where they are. No round reset. | 6 s |
| Environmental failure (out of bounds, kill height, `NoRest`) | RETURNING{outOfBounds or noRest} | 3 s |
| Stuck objective (nobody can reach it) | `NoRest` handles it in 3 s; otherwise the 12 s idle return | 3 s |
| Disconnected carrier | Loose at the last valid position (T5). An invalid position becomes RETURNING{correction}. | 3 s |
| Server correction | RETURNING{correction}, error logged, no credit | 3 s |

**Rejected:** an Overwatch-style "everyone back to spawn after each capture". It adds 10–15 s of dead time per capture, kills momentum, and SPOOKSIDE has no deaths to justify a reset.

## 9. Match opening

Built on the existing lifecycle (`Loadout → Locked → Loading → Intro → Countdown → Live`).

| Beat | Duration | Content | Tag |
|---|---|---|---|
| Loadout + Team Huddle | 15 s (existing TUNABLE) | Your team's cards (monster, attack, ready), your kit banner, the map card. Teammates' picks are visible so soft roles can form. No forced composition. | BASELINE CANDIDATE |
| Intro | ≤ 8 s | The per-map Capture intro: establishing shot, both Hearths ignite in their kits, the mode card "CAPTURE THE PUMPKIN: Steal theirs. Bring it home. Keep yours." | BASELINE CANDIDATE |
| Side reveal | 3 s | Personal: the camera lands at **your** Hearth (your pumpkin, a "DEFEND" glyph), then cuts to the enemy pumpkin's silhouette across the map (a "STEAL" glyph). Reduced Camera Motion uses cuts, not whips. | BASELINE CANDIDATE |
| Countdown | 3 s (existing) | Players in their spawn rooms; spawn gates closed | existing |
| GO | 0 s | Gates open, stand candles flare, and both pumpkins are stealable at once. First contact at the centre in about 10–13 s (map target). | BASELINE CANDIDATE |

- **Spawn protection at GO isn't needed.** Nobody can reach an enemy spawn room before about 20 s.
- Only join-in-progress players and out-of-bounds repositions get protection.
- Total dead time after loadout is about 14 s plus loading.

## 10. Anti-stall design

| # | Degenerate behaviour | Solved by | Preferred solution (BASELINE CANDIDATE) | Telemetry |
|---|---|---|---|---|
| S1 | Both teams hide with each other's pumpkins | Rule + timer | Pumpkins are always marked, so you can't hide. The Candle returns the earlier-stolen pumpkin within 60 s, which resolves the standoff. | `double_steal_seconds` distribution, Candle returns per match |
| S2 | One team camps its base forever | Map + time | No-death means a full turtle can't be wiped. So: Hearths have three entrances plus a throw window, a thief has pickup protection, a pass out of the window escapes, and a team that never attacks can't win more than its current lead. Lever if needed: longer steal protection at the stand. | Defenders within the Hearth by score state; steal success vs defender count |
| S3 | Carriers hide in unreachable edge space | Map + rule | Reachability bands (every ledge is reachable by everyone or by no one), `NoRest`, out-of-bounds volumes, and the Candle bound | Carrier time in tagged "edge" areas |
| S4 | Defensive turtling while leading | Rule + time | Leading by holding is legitimate. The Candle limits denial by holding the enemy pumpkin, and the trailing team keeps full attack tools. Last Stand and Sudden Death decide close finishes. | Hold time while able to capture ("kite time"); comeback rate |
| S5 | Deliberate juggling of a dropped objective | Timer | The Candle never resets inside a run, so juggling only spends your own Candle. The idle return covers abandoned juggles. Credit gates stop it farming. | Pickups per run; Candle returns |
| S6 | Spawn camping | Design | Players never respawn. Only joiners and out-of-bounds repositions spawn, with 2 s protection. Spawn rooms are set back, with two exits. | Hits on players within 3 s of a spawn |
| S7 | One choke controls the map | Map | ≥ 3 node-disjoint routes between the stands; second and third routes ≤ 1.35× and 1.6× the main; main lanes ≥ 14 studs, so one Gust cone can't cover a lane. Checked by `tools/mode-design`. | Route usage share per lane; captures per route |
| S8 | A team refuses to return its own objective | Rule | Pointless: a loose own pumpkin either goes home after 12 s or gets re-taken, and your own pumpkin must be home for **you** to score. | Owner-loose idle seconds |
| S9 | Throwing the pumpkin out of the playspace | Rule | Out of bounds sends it **home** (good for its owners), so attackers never gain from it. Owners can't throw their own. | Out-of-bounds returns by thrower team |
| S10 | Disconnect while carrying | Rule | Instant drop at the last valid position; no credit to anyone; team seat held only for that user | `PumpkinDropped{disconnect}` per match |
| S11 | Reconnect abuse | Rule | Team lock, owner-only seat hold, prorated rewards; no benefit to leaving | Rejoin count per player per match |
| S12 | The leader kites the enemy pumpkin to run the clock | Rule | Bounded by the Candle (≤ 60 s per steal, and each new steal must break the defence again). Candidate lever if telemetry flags it: the Candle burns 2× while the carrier's team *could* capture (`KITE_BURN_MULT`, not baseline). | Kite time per match |

No "suddenly you die" mechanic, damage over time or forced teleport exists anywhere in this design. The Candle is the only clock, and it's visible from the moment of the steal.

## 11. Overtime (BASELINE CANDIDATE)

### 11.1 Regulation end (evaluated after the objective step of the final step)

| State at 0:00 | Outcome |
|---|---|
| A team already reached 3 | The match had already ended |
| Scores tied | **Sudden Death** (§11.3) |
| Leader ahead by ≥ 2 | The leader wins (`timer`) |
| Leader ahead by exactly 1 **and the leader's pumpkin is away** (carried by the trailing team, or loose) | **Last Stand** (§11.2) |
| Leader ahead by exactly 1, and the leader's pumpkin is home or returning | The leader wins (`timer`) |

Each situation the brief asks about:

- **One team carrying the enemy pumpkin at 0:00.** If the carrier is on the trailing team, a 1-point gap goes to Last Stand. If the carrier is on the leading team, the leader wins.
- **Both teams carrying.** Last Stand if the gap is 1. Sudden Death if tied, and carries continue.
- **A pumpkin dropped near a score zone.** The leader's pumpkin loose counts as "away", so Last Stand. The trailing team's pumpkin loose is no threat, so the leader wins.

### 11.2 Last Stand (max `LAST_STAND_MAX` 30 s)

- **Why it exists:** a live equalising run is never cut off by the buzzer.
- It ends at the first of these:
  - The leader's pumpkin starts RETURNING for any reason (return, Candle, idle, out of bounds): **the leader wins**.
  - The trailing team captures, making the score tied: **Sudden Death** begins at once.
  - 30 s pass: **the leader wins**.
- All regulation rules apply, the home rule included.
- Join-in-progress is closed.

### 11.3 Sudden Death (max `OVERTIME_MAX` 120 s)

- **The next capture wins.**
- **The home rule is lifted.** Any carrier in their own Hearth scores, which resolves double steals by racing instead of waiting.
- Everything carries over from regulation, with no reset: positions, carries and Candles. A team carrying at 0:00 earned that position.
- A same-step double capture leaves the score tied. Both pumpkins return and Sudden Death continues on the same clock.
- At 120 s with no capture: **draw** (`completion = draw`, both teams get the draw outcome).
- Join-in-progress is closed.
- **Disconnect during overtime:** normal rules (instant drop). An empty team forfeits after 30 s as in regulation.
- **Bound:** no state can extend play beyond 480 + 30 + 120 = **630 s**. `tools/mode-design/check.mjs` asserts this over thousands of seeded matches.

Model ([[TEAM_MODE_MODEL_REPORT]]):

- A 120 s cap gives 4.6% draws in the defence-heavy profile and 0.3% in the even one. A 90 s cap gives 6.4% and 1.2%.
- Keeping the home rule in overtime adds slightly more draws.

### 11.4 Why the player knows overtime is on

- A bell tolls, and the clock plate becomes a **state plate**: "SUDDEN DEATH: next capture wins. Your pumpkin doesn't need to be home." or "LAST STAND: Moon's pumpkin is still out."
- Each plate shows role text for your team: "Bring yours home to win" or "Capture to force Sudden Death".
- The same text is shown as subtitles. Audio never carries this alone.
- Details: [[TEAM_MODE_HUD_REQUIREMENTS]] §3.
- **Naming (PLACEHOLDER copy):** "Sudden Death" is the universally understood "next point wins" term, but this game has no death loop. The UX copy pass should test a themed alternative, such as "Midnight Toll", against plain readability for younger players. Hoard's equivalent is already themed ("Sudden Harvest").

## 12. Comeback behaviour

Systemic tools, all visible:

1. **Denial by stealing.** A trailing team that holds the leader's pumpkin blocks the leader's captures, for up to one Candle.
2. **Capture rearm.** The scored-on team's pumpkin rearms for 6 s, while the scoring team's attackers are deep in enemy land after the capture.
3. **Last Stand.** A live run isn't cut by the clock.
4. **Sudden Death** lifts the home rule, so a team that's been turtled still has a straight race.

**Rejected:** trailing-team speed or knockback buffs, score multipliers, a longer Candle for the trailing team, spawn advantages, and anything hidden ([[TEAM_MODE_DECISION_LOG]] D-14).

## 13. Join in progress (Capture specifics)

Shared table: [[TEAM_MODE_SHARED_RULES]] §10.

- The cut-off is 90 s before regulation ends, and closed through Last Stand and Sudden Death (PLACEHOLDER).
- Joiners go to the smaller team. A tie goes to the team with fewer captures (stated to the player).
- The joiner overlay shows the score, time, both pumpkin states, and "You're on the Moon".
- **Ranked: none.**

## 14. Customs (Capture)

Settings: [[TEAM_MODE_SHARED_RULES]] §13.

- Capture-specific: captures to win 1–10, regulation 120–1200 s, home rule on/off, Candle on/off and its length, Last Stand on/off, overtime on/off and its length, friendly knockback (FUTURE).
- **Progression zero.**

## 15. Presentation beats (BASELINE CANDIDATE)

All beats follow Crooked & Candlelit and Ink Snap: dark plum separation, no white flashes, no strobing above 3 Hz. They're **non-blocking**: no camera takeover and no input freeze during Live. Full HUD and audio requirements are in [[TEAM_MODE_HUD_REQUIREMENTS]].

| Beat | Authored content |
|---|---|
| **Intro** | Establishing shot of the two Hearths at either end of a crooked street. Each Hearth's lanterns light in its kit, outside-in. The mode card. |
| **Objective reveal** | Each home pumpkin flares on its stand with the team symbol carved into its face. A brief "theirs and ours" framing (side reveal, §9). |
| **Team presentation** | Team Huddle in Loadout. In the intro's last beat, your teammates' silhouettes are rim-lit in your kit. |
| **Steal beat** | The stand's candle gutters; a crack-of-wood sound at the owner's Hearth. Owners get "Your pumpkin was stolen!" with a direction marker. |
| **Pass and catch** | The thrown pumpkin leaves a short wisp trail in the thrower's kit. A clean catch gets a tiny ink-snap flourish on the catcher. |
| **Scoring beat** | The enemy pumpkin is drawn into your pumpkin's light and bursts into wisps that fly back to its own stand. Your Hearth lanterns flare in your kit. A 2 s top-centre banner "MOON CAPTURES · 2–1" with the symbol. A personal "Capture!" for the scorer. A short sting. |
| **Recovery beat** | Grab-return: the pumpkin shrinks into a will-o'-wisp and arcs home along a visible trail (1.25 s), landing on its stand with a soft thunk. A warm chime for the owners, a short "denied" pluck for the attackers. |
| **Candle beat** | The wax visibly burns down on the stolen pumpkin. At 10 s it gutters (visual flicker ≤ 3 Hz, plus sound). At 0 it goes out with a curl of smoke and the pumpkin wisps home. |
| **Overtime beat** | A bell tolls, and the clock plate turns into the Sudden Death or Last Stand plate. Both Hearths' lanterns burn tall. The music shifts. |
| **Outro** | Frozen result. The map end event: the winning Hearth erupts in kit-coloured lantern fire and the losing pumpkin droops on its stand. Then Top 3 (the winning team's top 3 by individual score, under the team banner), the scoreboard grouped by team, and rewards (existing order). A draw shows both banners side by side. |

## 16. Monster and attack balance in Capture

No production numbers change. These are the risks to watch, the map dependencies, and the **candidate** mode modifiers that would go through the hook in [[TEAM_MODE_SHARED_RULES]] §7.1 only if telemetry demands it.

| Attack | Carrying | Defending / intercepting | Risk | Map dependency | Candidate modifier (not baseline) | Telemetry |
|---|---|---|---|---|---|---|
| **Werewolf: Pounce** | Carrier variant: short, flat lunge, a light hit (1 Jostle on an enemy carrier) | Heavy hit = instant drop after protection. The best carrier stopper, with about 30-stud reach. | **Defence dominance** if a team stacks Werewolves around the Hearth | Hearth pillars and low ceilings break pounce lines; three entrances | "Pounce on a carrier inside the carrier's own Hearth circle is light" (protects pending captures) | Drop causes by attack; win rate vs Werewolves per team; steal success vs Werewolves defending |
| **Witch: Hex Gust** | Normal: one cone shoves defenders | Light, 1 Jostle per enemy carrier in the cone. Nudges loose pumpkins, so it can push a loose pumpkin away from its owners. | **Choke control**: a cone over a narrow door. Keep-away nudging. | Main lanes ≥ 14 studs; every choke has a bypass | Reduced gust nudge on team-mode pumpkins | Gust nudge followed by a pickup by the gusting team; time a lane is held by Gusts |
| **Ghost: Phase Glide** | Normal. **No fuse cost** in team modes, so the carrier downside from Keep is gone. Immune to Jostles for 0.6 s. | Phase ignores light hits, a strong thief (steal under fire) | **Escape dominance**: Ghost carriers hard to fumble | Open lanes where heavy throws and Pounces reach | "Phase protects your body, not your grip": light hits during phase count as Jostles while carrying | Carrier survival distance by monster; captures by carrier monster |
| **Skeleton: Rattle Apart** | `dropsPumpkin`: a self-drop, no credit. A poor carrier ability, by design. | Collapse ignores light hits, and the reassembly shove (light AoE) Jostles several. A strong Hearth defender. | **Hearth doorstop**: collapse spam on the stand (8 s cooldown limits it) | The stand area is wide enough to path around a collapsed Skeleton | none expected | Steal success with a Skeleton within 8 studs of the stand |
| **Dash (everyone)** | Escape, 12.6 studs | 1 Jostle | Everyone has it; the baseline tool | n/a | n/a | Jostles by source |

**Future roster:**

- Every new attack declares its carrier rule in `AttackCatalog`, as today.
- Team modes add one review question per attack: *does it Jostle, drop, or dodge Jostles, and is it a sidegrade in Capture?*
- A new attack may need a mode modifier. It never gets a new team-mode-only effect.

## 17. Pacing targets (NEEDS TELEMETRY)

| Metric | Target |
|---|---|
| Median match length | 5–8 min |
| Matches with at least 1 capture | ≥ 85% |
| Matches decided by reaching 3 | 40–70% |
| Reach overtime | ≤ 20% |
| Draws | ≤ 5% |
| Double-steal standoff, median | ≤ 25 s |
| Candle returns per match | ≤ 0.5 (more means the Candle is too short or stalls are common) |
| Pass completion | ≥ 40% |

Model results under three assumed skill profiles are in [[TEAM_MODE_MODEL_REPORT]]. They're bounded and directionally consistent with these targets, but they aren't evidence of real behaviour.

## 18. Open questions

See [[TEAM_MODE_DECISION_LOG]], "Open questions". The main ones: Fumble numbers; Candle length; regulation 480 vs 540; whether a Werewolf-stack defence needs the Hearth-circle modifier; small-lobby gates.
