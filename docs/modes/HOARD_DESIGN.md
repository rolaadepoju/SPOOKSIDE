# Pumpkin Hoard: design spec

Four teams of four. Harvest the night, stuff your hoard, and raid whoever is getting greedy. Shared foundations: [[TEAM_MODE_SHARED_RULES]]. Numbers: [[TEAM_MODE_TUNING]]. Maps: [[TEAM_MODE_MAP_REQUIREMENTS]]. HUD, presentation, audio: [[TEAM_MODE_HUD_REQUIREMENTS]]. Model evidence: [[TEAM_MODE_MODEL_REPORT]]. Back to [[TEAM_MODES]].

Status: **specification**. Mode status in `ModeCatalog` stays `planned`. Tags are defined in [[TEAM_MODE_SHARED_RULES]] §0.

## 1. Identity

**One line:** *Harvest the night, stuff your hoard, and raid whoever is getting greedy.*

### What makes Hoard uniquely fun (BASELINE CANDIDATE pillars)

1. **Four-way pressure.** There's always someone worth raiding and someone about to raid you. Two teams hitting the same rich hoard become allies for ten seconds without agreeing to anything. A third team picks off their dropped pumpkins.
2. **Greed is visible.** Every hoard is a physical pile you can see across the map, the leader's hoard wears the **Crown Lantern**, and every count is on the HUD. The richer you are, the bigger the target. The **safe floor** only protects the poorest three pumpkins.
3. **Harvest rhythm.** Pumpkins sprout in announced **waves** at the centre and the borders between territories. Everyone converges on a wave, then scatters to bank, then raids fill the gaps. The map breathes.
4. **Count at the bell.** Only what's in your hoard when the bell tolls matters. A pumpkin you deposited at 1:00 can be gone by 7:59. A raid isn't done until the raiders bank it.

### How it differs

| Compared with | Hoard differs because |
|---|---|
| **Keep the Pumpkin** | Teams, many pumpkins, banking instead of carry-time, no Lit Fuse, and raids on stored score. |
| **Capture** | Four teams instead of two; no "own pumpkin" home requirement. Score is a **stock** (what you hold now), not a count of deliveries. Loose neutral pumpkins are the main supply, and banks are piles anyone can raid, not one flag on a stand. |
| **A simulator collection mode** | Pumpkins are contested physical objects (grab, throw, fumble). Supply comes in timed, contested waves, never a passive trickle at home. Banked score can be stolen. No upgrades, multipliers or idle income. |

### Supply model: A, B or C

| Option | What it plays like | Verdict |
|---|---|---|
| **A.** Pumpkins spawn around the map and are banked, with no stealing | Four teams racing to collect: a collection simulator. The early leader keeps the lead. | **Rejected**. Model: with no raids the early leader wins 41% (vs 28–29%), last place at 4:00 never reaches the top 2, and lead changes drop from about 11 to about 4. |
| **B.** Teams start with pumpkins and only steal | Zero-sum from second one; static opening; no neutral contests; encourages bunkering | **Rejected**. Nothing pulls teams into the open, and an early raid swing compounds. |
| **C.** Hybrid: neutral waves plus raidable hoards | Map-wide movement for waves; raids between waves; standings swing until the bell | **BASELINE CANDIDATE** |

## 2. Rules at a glance (player-facing, BASELINE CANDIDATE)

1. Four teams, four hoards. Pumpkins sprout in waves at the centre and the borders.
2. **Grab** a pumpkin and carry it into **your** hoard to bank it, or **throw** it in from close range.
3. **Grab from an enemy hoard** to steal its top pumpkin, then get it home. It still counts for them until **you bank it**.
4. Two bumps make a carrier fumble, and a heavy hit drops them at once. **Grab your team's stolen pumpkin** to send it straight back.
5. Each hoard's bottom **3** pumpkins are sealed in the cellar and can't be stolen.
6. Most pumpkins in your hoard when the bell tolls wins. A tie goes to **Sudden Harvest**.

## 3. Team structure

**BASELINE CANDIDATE: 4 teams × 4 players** (the existing working format, `PumpkinHoard.FORMAT`).

| Structure | For | Against | Verdict |
|---|---|---|---|
| **4 × 4** | Four territories map cleanly to compass districts. Third-party dynamics. Every player matters. A party (max 4) is exactly one team. Four standings rows read at a glance. | Snowball and kingmaking risk; needs about 8+ players to feel right; four kits to tell apart | **Baseline** |
| 2 × 8 | Simple; reuses Capture maps | Becomes "Capture with more pumpkins"; no third-party play; 1v1 snowball | Rejected (identity) |
| FFA (16 hoards) | No team balancing | 16 banks are unreadable. No teamwork. It repeats Keep's FFA. | Rejected |
| 3 teams (5/5/6) | Odd-team kingmaking is interesting | 16 doesn't divide; uneven teams; 3-way symmetric maps are harder | Custom only (2–4 teams) |
| 8 × 2 | Duo-friendly | Eight banks and eight kits; unreadable on a phone | Rejected |

- **Team count is fixed at 4 for official Casual.** The Casual start minimum is 8 (PLACEHOLDER). Join-in-progress fills the teams.
- **Rejected for v1: team count scaled to lobby size.** A match started with 2 teams can't add teams mid-match, so join-in-progress would turn it into 2 × 8 (see D-17).
- Customs: 2–4 teams.

## 4. Pumpkin supply (BASELINE CANDIDATE structure, PLACEHOLDER numbers)

### 4.1 Harvest schedule (480 s match)

| Phase | Time | Supply |
|---|---|---|
| **Dusk** | 0:00–0:45 | **Opening harvest: 8** pumpkins at GO (4 at the centre, 1 at each of the 4 border patches) |
| **Night** | 0:45–7:00 | A **wave every 45 s** (at 0:45, 1:30 … 6:45: 9 waves). Odd waves: 1 per border patch (4). Even waves: 2 at the centre plus 2 at an opposite pair of border patches (alternating pairs). |
| **Witching Hour** | 7:00–8:00 | **Witching harvest: 6** at 7:00 (2 at the centre, 1 at each border). No further waves. |
| Total | | **50 pumpkins** over the match |

- **Symmetric by design.** Every wave is equidistant from every hoard (border patches sit between two neighbouring territories). There's **no spawn bias** toward trailing teams (D-14).
- **Telegraph:** each wave **sprouts** for `WAVE_TELEGRAPH` (5 s) first. Vines curl up out of the ground, the pumpkin buds glow, and the HUD shows the next-harvest timer and points.
- **Loose cap:** `MAX_LOOSE` 12 neutral pumpkins. Sprouts that would exceed it **wait** for a free slot and sprout as soon as one opens (the total stays 50).
- **Within a patch**, the exact point is drawn from the map's authored points with a seeded RNG (deterministic per match).

### 4.2 Neutral pumpkins nobody wants

- A neutral pumpkin left untouched for `NEUTRAL_IDLE_RESEED` (25 s), or that goes out of bounds or rests on `NoRest`, **wilts**.
- It re-sprouts at a seeded centre or border point after the 5 s telegraph.
- **It never disappears.** That makes "throw neutrals off the map to starve the others" impossible.

## 5. Pumpkin state machine (BASELINE CANDIDATE)

Every pumpkin has a stable id from the moment it sprouts. Ids are never reused within a match (they're needed for provenance, anti-farm and duplication tests).

| State | Meaning | Grabbable by |
|---|---|---|
| **SPROUTING** | Telegraphed at a wave point for 5 s | nobody |
| **LOOSE** | On the ground or in flight. Tag: `neutral` or `team H` (stolen from H's hoard). | anyone (H players: a **return**) |
| **CARRIED** | Held by a player; the tag is kept | nobody (knock it loose) |
| **BANKED** | A logical member of hoard H's pile, shown visually. The tag becomes H. Not a simulated object. | enemies, by **raid** (top of pile, above the floor) |
| **RETURNING** | A tagged pumpkin flying back to its hoard for `RETURN_TRAVEL` (1.25 s) | nobody |
| **WILTED** | A neutral pumpkin waiting to re-sprout | nobody |

| # | From | To | Trigger and guard | Credit and event |
|---|---|---|---|---|
| H1 | SPROUTING | LOOSE (neutral) | Telegraph elapsed and a loose slot is free | `WaveSpawned` |
| H2 | LOOSE (neutral) | CARRIED | Any player wins the grab contest | `PumpkinPickedUp` |
| H3 | LOOSE (team H) | CARRIED | A non-H player wins the grab contest | `PumpkinPickedUp` |
| H4 | LOOSE (team H) | RETURNING → BANKED (H) | An H player wins the grab (**recovery**), or loose `OWNER_IDLE_RETURN` (8 s), or out of bounds / `NoRest` | `PumpkinReturned{recovered, idle, outOfBounds}`; recovery credit if ≥ 12 studs from H's maw; interception bonus if caught from an enemy throw |
| H5 | LOOSE (neutral) | WILTED → SPROUTING | Idle 25 s, out of bounds, or `NoRest` 3 s | `PumpkinWilted` |
| H6 | CARRIED | LOOSE | Throw, fumble, heavy hit, self-drop (Rattle), carrier disconnect | `PumpkinThrown`, `PumpkinDropped{cause}`; carrier-stop credit to the dropper's attacker |
| H7 | CARRIED (any tag but R) | BANKED (R) | The carrier, on team R, enters **R's maw** | `Deposited`; deposit credit; **raid completed** if the tag was another team's |
| H8 | LOOSE in flight, thrown by a team-R player | BANKED (R) | Enters R's maw volume before it comes to rest or is grabbed (**lob-in**) | `LobDeposited`; the thrower gets deposit credit |
| H9 | BANKED (H) | CARRIED (tag H) | An enemy presses Grab in H's maw. Guards: H's pile > `SAFE_FLOOR` (3), and `BANK_STEAL_INTERVAL` (1 s) since H's last steal. The top pumpkin goes to the raider with pickup protection. | `PumpkinStolen` (no credit until H7) |
| H10 | CARRIED (neutral) | WILTED | The carrier goes out of bounds | `PumpkinWilted` |
| H11 | CARRIED (team H) | RETURNING → BANKED (H) | The carrier goes out of bounds | `PumpkinReturned{outOfBounds}` |
| H12 | any | RETURNING / WILTED | Server correction: tagged pumpkins return to their hoard, neutral ones wilt | `PumpkinReturned{correction}` + error |

**Forbidden:**

- Withdrawing from your own hoard.
- Carrying your own team's tagged pumpkin.
- Depositing into another team's hoard. Entering an enemy maw while carrying does nothing.
- Banking a pumpkin twice.
- Any id in two states at once.
- Any transition outside `Live` (and Overtime).

**Same-step ordering at one hoard** (after [[TEAM_MODE_SHARED_RULES]] §15): deposits and lob-ins, then returns, then raids.

- So the floor check for a raid sees the pile *after* that step's deposits.
- Simultaneous deposits all count. They're ordered by `userId` for event sequence only.
- Simultaneous raids at one hoard: one `GrabArbiter` contest (closest to the maw wins). The others see "Sealed for a moment" and can retry after the 1 s interval.

## 6. Hoards (banking)

| Topic | Rule | Tag |
|---|---|---|
| Hoard zone | Each team's hoard has a **maw**: the deposit and raid volume, radius `BANK_RADIUS` 8 studs at the cellar door or cart | BASELINE CANDIDATE (radius existing) |
| Deposit | **Instant** on entering your own maw while carrying. No channel, no button, no progress bar. | BASELINE CANDIDATE |
| Attacking while depositing | Not applicable (deposit is instant). Your attack is never locked near your own hoard. | BASELINE CANDIDATE |
| Lob-in | A pumpkin thrown by your team that enters your maw banks (H8). Range is limited by map geometry: the maw opening faces the yard, not the rooftops. | BASELINE CANDIDATE |
| Are banked pumpkins physical? | **No.** A banked pumpkin is a logical id in the hoard's ordered pile, shown as an anchored, non-colliding visual pile. Only a raided pumpkin becomes a physical object again (H9). This guarantees bank integrity and keeps 50 simulated pumpkins off the server. | BASELINE CANDIDATE |
| Pile visuals | Tier 0 empty; 1–3 the sealed cellar (wax-sealed door, pumpkins behind slats); 4–9 a heap; 10–17 a big spilling heap; 18+ overflowing (the visual caps here, the count keeps going) | PLACEHOLDER tiers |
| Withdrawing | Never | BASELINE CANDIDATE |
| Opening a hoard | Not required. The maw is always open, which is more readable. | BASELINE CANDIDATE |

## 7. Stealing (raids)

**The exact interaction (BASELINE CANDIDATE):**

1. A raider enters an enemy maw (8 studs) and presses **Grab**. That's the same input as every other grab.
2. If the pile is above the **safe floor** (3) and the hoard's steal interval (1 s) has elapsed, the top pumpkin **pops** out of the pile into the raider's hands, with a cork-pop sound and the hoard's lantern flickering.
3. The raider has the standard pickup protection (0.8 s), then is a normal carrier: fumbleable, visible to everyone, owner symbol shown on the pumpkin.
4. **While it's carried or loose, it still counts for the owners.** It only moves in the standings when the raiders bank it (H7). An owner who grabs it sends it straight back (H4). If nobody touches it for 8 s, it flies home by itself.
5. A **third team** can grab a loose raided pumpkin and bank it themselves. That's legal and intended.

**Why it's readable and contestable:**

- It uses one input with no channel, and makes a big visible pop at a known place.
- Defenders get a clear window: the raider's protection lasts 0.8 s, then two bumps fumble them.
- The yard has three approaches (map requirement), so raiders and defenders both have choices.

**Rejected:**

- A stationary steal channel or progress bar.
- "Bash the pile to spill pumpkins": a new hit-target type, and spill RNG.
- Hoards that must be "opened".
- Stealing several pumpkins per raid (`MAX_CARRY` is 1).

See D-19 and D-20.

## 8. Score, match end and overtime

### 8.1 Score (BASELINE CANDIDATE)

**Team score = Hoard count = pumpkins banked in your hoard + your team's tagged pumpkins currently carried, loose or returning.**

- Steals change the standings only when the raid is banked.
- Deposits add at once.
- There's **no points-over-time and no possession score**.

| Alternative | Problem | Model |
|---|---|---|
| Points over time from the bank | Compounds an early lead (interest) | n/a (obviously snowballs) |
| Count every deposit forever | Raids stop mattering; early lead locks | Early leader wins 45–48% vs 28–29%; last→top-2 is 8–10% vs 30% |
| Possession or carry time | Keep's identity, and encourages hoarding carriers | n/a |
| **Count at the bell** | Volatile final minute, comebacks possible, bunkering loses to collection | Baseline |

- **Early-win score target: off in official play** (BASELINE CANDIDATE; the existing contract has `SCORE_TARGET = 40`).
- An early win rewards the snowball and deletes the final-minute drama. It stays as a Custom option.
- **Match length:** 480 s regulation (the existing contract value; BASELINE CANDIDATE + NEEDS TELEMETRY). The hard maximum is 480 + 60 overtime = **540 s**.

### 8.2 At the bell (0:00)

| Question | Answer |
|---|---|
| A pumpkin carried at the bell | A **neutral** one counts for nobody. A **tagged** one counts for its owners (it was never banked by the raiders). |
| A lob in the air at the bell | Doesn't count: gameplay freezes at the bell (existing `Ending`). A "buzzer lob" grace was considered and deferred (D-22). |
| A deposit on the final step | Counts. Objectives resolve before the clock ([[TEAM_MODE_SHARED_RULES]] §15). |
| A disconnected carrier | Their pumpkin dropped when they left (shared rules), and the same counting applies |
| Ties for first | **Sudden Harvest** overtime (§8.3) |
| Ties for 2nd–4th | The tie-break chain (§8.4). No overtime. |

### 8.3 Sudden Harvest (overtime, max `OVERTIME_MAX` 60 s)

- **Why it exists:** a tie for first is common in a count-at-the-bell game. The model puts it at about 20–23% of matches, because final counts are small integers.
- **It starts when** two or more teams are tied for the most pumpkins at 0:00. Their banners and the Crown Lantern split between them.
- **Play continues for all four teams** under all the normal rules. A team that isn't tied can still raid a tied team, and that's legitimate.
- **Two neutral pumpkins** sprout at the centre with a 2 s telegraph, so there's always something to fight over.
- **It ends** the instant any one team is **strictly ahead of every other team** (from a deposit, a completed raid or a recovery). That team wins.
- **At 60 s with no strict leader:** the tie-break chain (§8.4).
- **Bound:** at most 60 s. Join-in-progress is closed.
- **A four-way tie** is handled identically.

### 8.4 Tie-break chain (deterministic)

1. Higher Hoard count.
2. More pumpkins **deposited** over the match (raid deposits included).
3. Fewer **completed raids against** your hoard.
4. Still tied: **shared placement**. Co-winners get the win outcome, and the podium shows both banners.
   - Display order within a shared placement uses `TeamId` for layout only.
   - `Modes/TeamResult` needs a shared-placement flag for this (handoff Phase A).

### 8.5 Standings display

- A four-row compact standings strip is always visible: symbol, count, and a small "1 out" marker for pumpkins being stolen. It's sorted live, with your team highlighted. Details: [[TEAM_MODE_HUD_REQUIREMENTS]] §4.

## 9. Phases and the final minute

| Phase | Purpose | Changes |
|---|---|---|
| Dusk (0:00–0:45) | Opening rush to the centre and borders | Opening harvest of 8 |
| Night (0:45–7:00) | Wave, bank, raid cycles | A wave every 45 s |
| **Witching Hour** (7:00–8:00) | Final pressure | The Witching harvest (6). Join-in-progress closes. The bell, moon and music shift. Standings enlarge. **No rule changes.** |

- The model tested a Witching Hour rule that dropped the safe floor to 0. It changed **nothing measurable** (identical outcomes in the richest-first policy, within noise in the nearest-first one).
- So the Witching Hour is a **presentation and supply** beat only, with fewer rules to learn (D-23).
- Final-minute volatility comes from completed raids and the last wave.

## 10. Player contribution (PLACEHOLDER values)

| Action | Points | Gate |
|---|---|---|
| Deposit (carried or lob-in) | 1 | A neutral or raided pumpkin banked by you |
| Raid completed | 2 | To the **stealer**, when the stolen pumpkin is banked by their team (the depositor also gets deposit credit if it's someone else) |
| Recovery | 1 | H4 grab at least 12 studs from your maw |
| Interception | +1 | The recovery was caught from an enemy throw |
| Carrier stop | 1 | Your hit caused an enemy carrier's drop |
| Escort | 1 | A hit on an enemy within 12 studs of your team's carrier; one per 4 s, capped |

- **Anti-spam:** credit only on completion (a raid needs the deposit), distance gates, the repetition guard (the same pumpkin id moving between the same two teams more than twice in 60 s earns no individual credit), and per-match caps on reward-feeding counters ([[TEAM_MODE_TUNING]]).
- Stat keys: `banked`, `stolen` (= raids completed), `recoveries` (existing), plus the proposed `interceptions`, `escorts`, `lobDeposits`.

## 11. Comeback system

There's no rubber-banding. Everything below is **visible** to every player.

| Lever | How it helps the trailing teams | Visible? |
|---|---|---|
| **Rich teams are targets** | Only the pile above 3 is raidable, so the poorest teams lose little and the leader has the most exposed | Yes: pile sizes, counts, the cellar seal |
| **The Crown Lantern** | A lantern floats over the leading hoard (it splits when tied), so everyone knows where the raid is | Yes |
| **Exposed hoard layouts** | Every hoard yard has three approaches and no spawn on top of it | Yes (map) |
| **Spawn distribution** | Team spawns are 25+ studs from their hoard: defenders respond in 2–4 s but can't stand on the spawn and the pile at once | Yes (map) |
| **Neutral timing** | Waves are announced 5 s ahead, symmetric, centre-weighted, and the last big one comes in the final minute | Yes |
| **Bank-state visibility** | Exact counts and "being stolen" markers on the HUD | Yes |
| **Count at the bell** | Nothing is safe until the end, beyond the 3 in the cellar | Yes (rule) |

**Hidden: nothing that affects decisions.** Only the *next* wave's points are revealed (5 s ahead). Later waves aren't announced, but they're symmetric and not rigged.

**Never used:** speed, knockback or attack buffs for trailing teams; score multipliers; spawn bias toward trailing teams; secret steal protection; "catch-up" pumpkins worth more (D-14).

Model ([[TEAM_MODE_MODEL_REPORT]]):

- With the baseline, the leader at 3:00 wins about 28–29% of matches.
- Last place at 4:00 finishes top 2 in about 30%.
- There are about 11–12 lead changes per match.
- Every alternative tested (no raids, deposit scoring, trickle spawns) snowballs harder.

## 12. Degenerate behaviour and anti-stall

| # | Behaviour | Solved by | Preferred solution | Telemetry |
|---|---|---|---|---|
| H-S1 | "We got ahead early and bunker forever" | Rule | Count at the bell plus 50 pumpkins of supply: a team with four defenders collects nothing while three teams harvest. Bunkering only works in the last minute, which is legitimate. | Defenders near the hoard over time; lead at 3:00 vs result |
| H-S2 | Farming the weakest neighbour | Rule | The safe floor of 3 keeps a weak team from being stripped. The repetition guard limits farmed credit. | Raid targets by victim rank; time at ≤ 3 |
| H-S3 | Kingmaking by last place | Accepted | Social drama, not a bug. Visible standings make it a choice, not an accident. Hoard isn't Ranked. | Raids by last place against 1st vs 2nd |
| H-S4 | Cross-team collusion ("teaming") | Rule + policy | Not Ranked-eligible. Repetition guard. Existing report category `teaming`. | Repeated pairs of teams that never raid each other |
| H-S5 | Hiding a pumpkin while carrying | Rule | Pumpkins are always marked and carriers are fumbleable. There's nothing to gain from holding: it only counts once banked. | Carry time without banking |
| H-S6 | Throwing neutral pumpkins out of the map to starve others | Rule | Wilted pumpkins re-sprout (§4.2); supply is conserved | Wilts by cause |
| H-S7 | Parking raided pumpkins somewhere unreachable | Rule | `NoRest` plus the 8 s owner idle return | Owner-idle returns |
| H-S8 | Juggling a pumpkin to farm pickups | Rule | Pickups give no credit; only deposits, completed raids and gated recoveries do | Pickups per pumpkin id |
| H-S9 | Spawn camping | Design | No respawns; spawns are offset from the hoard; 2 s protection for joiners and repositions | Hits within 3 s of a spawn |
| H-S10 | The centre becomes a monopoly | Map | Centre bypasses (≤ 1.35× the best route), half of each wave at the borders, outer rotation loop | Wave pickups by team and zone |
| H-S11 | An empty team's hoard as a free buffet | Accepted with floor | Its pile above 3 is raidable; its count stands; join-in-progress refills it first | Raids against empty teams |
| H-S12 | Disconnect while carrying | Rule | Instant drop (shared rules) | Drops by disconnect |

## 13. Monster and attack balance in Hoard

No production numbers change. Candidate modifiers use the shared hook ([[TEAM_MODE_SHARED_RULES]] §7.1) only if telemetry demands it.

| Attack | Risk in Hoard | Map dependency | Candidate modifier (not baseline) | Telemetry |
|---|---|---|---|---|
| **Werewolf: Pounce** | Raid-defence dominance: one Werewolf per hoard instantly drops every raider after protection | Hoard yards with cover that breaks pounce lines; three approaches | none first; then "raider protection 1.2 s" for raids only | Raid success vs defending monster |
| **Witch: Hex Gust** | Gusting loose pumpkins away from a contested wave or out of an enemy's reach; a cone over a maw | Maws aren't in chokes; waves spread over patches | Reduced gust nudge on team-mode pumpkins | Gust nudge followed by own pickup |
| **Ghost: Phase Glide** | The best raider: phase through defender bumps right after the pop | Yards with open exits where a heavy throw or Pounce reaches | "Phase protects your body, not your grip" (as in Capture) | Raid completion by monster |
| **Skeleton: Rattle Apart** | The best maw doorstop: collapse on the pile, shove raiders | Maw radius 8 leaves a path around a collapsed Skeleton | none expected | Raid success with a Skeleton near the maw |
| **Dash** | Universal | n/a | n/a | Jostles by source |

**Future roster:** every new attack answers the same review question as in Capture ([[CAPTURE_DESIGN]] §16): *does it Jostle, drop, or dodge Jostles, and does it dominate raids or maw defence?* A new attack may need a mode modifier, never a Hoard-only effect.

## 14. Join in progress, disconnects and empty teams

- **Join in progress:**
  - The cut-off is the Witching Hour (last 60 s) and Overtime (PLACEHOLDER).
  - Joiners go to the smallest team. A tie goes to the team with the lower Hoard count (stated to the player), then the lower `TeamId`.
  - A party must fit one team.
  - The overlay shows standings, time and the next harvest.
  - **Ranked: not applicable** (Hoard isn't Ranked).
- **Disconnect and reconnect:** shared rules ([[TEAM_MODE_SHARED_RULES]] §9). The seat is held 60 s for the same user.
- **Team elimination through disconnects:**
  - The hoard stays, its count stands, and it's raidable above the floor.
  - Join-in-progress fills it first. It's the smallest team.
  - If fewer than two teams have connected players for 30 s, the match ends on the current standings (`completion = forfeit`).

## 15. Customs (Hoard)

Settings: [[TEAM_MODE_SHARED_RULES]] §13.

- Hoard-specific: team count 2–4, regulation 120–1200 s, optional early-win target (5–200), wave size and interval, loose cap, safe floor 0–5, overtime on/off and its length, lob-in on/off.
- **Progression zero.**

## 16. Presentation beats (BASELINE CANDIDATE)

Non-blocking during Live, Crooked & Candlelit, Ink Snap rules. Details: [[TEAM_MODE_HUD_REQUIREMENTS]].

| Beat | Authored content |
|---|---|
| **Intro** | A circling establishing shot over four lit territories. Each hoard's sign and cellar door light in its kit as the camera passes. The mode card "PUMPKIN HOARD: Harvest. Hoard. Raid." |
| **Neutral pumpkin reveal** | The opening harvest at GO: vines burst up at the centre and the borders, and buds swell into glowing pumpkins on a beat (5 s telegraph). |
| **Hoard presentation** | Side reveal: the camera lands on your hoard ("YOURS"), then a quick cut-around of the three rival hoards with their symbols. |
| **Deposit beat** | The pumpkin rolls onto your pile and the pile grows a tier when it crosses one. A small kit-coloured shimmer, a satisfying "thock". A lob-in gets a swish flourish and a personal "Lob!" |
| **Steal beat** | A cork-pop from the enemy pile; that hoard's lantern flickers (≤ 3 Hz); the owners get "Being raided!" with a direction marker, and their standings row shows "1 out". |
| **Raid completed** | The stolen pumpkin lands on the raiders' pile, and the victim's row ticks down with a crack sound. |
| **Lead change** | The Crown Lantern drifts from the old leader's hoard to the new one across the sky (about 1.5 s). A brief banner "MOTH TAKES THE LEAD". The standings row slides. |
| **Final minute** | Witching Hour: the bell tolls, the moon tints, ambient lanterns dim slightly while the hoards glow brighter, the standings strip enlarges, and the music shifts. |
| **Sudden Harvest** | A bell, a plate "SUDDEN HARVEST: break the tie", the two centre sprouts, and the tied teams' banners pulse (≤ 3 Hz). |
| **Outro** | Frozen result. The map end event: the winning hoard's pile swells and the Crown Lantern rises into the moon. Then Top 3 (the winning team's top 3 by individual score, with a standings strip), the scoreboard grouped by team in placement order, and rewards. Co-winners share the podium banner. |

## 17. Pacing targets (NEEDS TELEMETRY)

| Metric | Target |
|---|---|
| Lead changes per match | ≥ 4 |
| Leader at 3:00 wins | ≤ 45% |
| Last place at 4:00 finishes top 2 | ≥ 15% |
| Tie for first at the bell | ≤ 25% (overtime handles the rest) |
| Sudden Harvest resolved inside 60 s | ≥ 80% |
| Winner's share of all banked pumpkins | 28–40% |
| Completed raids per match | 8–25 |
| Average loose idle time per pumpkin | ≤ 10 s |
| Team-seconds at a count of 0 after 2:00 | ≤ 5% |

## 18. Open questions

See [[TEAM_MODE_DECISION_LOG]], "Open questions". The main ones: safe floor 3 vs 2 (depends on whether players raid the richest or the nearest hoard); wave size and cadence; lob-in range; whether the Werewolf needs the raid modifier; the minimum start of 8.
