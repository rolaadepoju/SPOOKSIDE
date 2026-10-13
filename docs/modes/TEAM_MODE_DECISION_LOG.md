# Team-mode decision log

Every design decision behind [[CAPTURE_DESIGN]] and [[HOARD_DESIGN]]: the alternatives considered, what was rejected and why, and what stays open. **These are proposals (BASELINE CANDIDATE), not locked decisions.** Promoting one to LOCKED is the developer's call, recorded in the canonical [[DECISION_LOG]]. Model evidence: [[TEAM_MODE_MODEL_REPORT]]. Back to [[TEAM_MODES]].

## Shared

### D-01 The Fumble rule: light hits can knock a carrier loose

- **Chosen:** two enemy light hits within 3 s fumble a carrier; heavy hits still drop at once. Team modes only.
- **Why:** today only heavy hits drop a carrier (Pounce, charged throws, bursts). Without Lit Fuse that makes the Werewolf the only carrier stopper, a hard composition quota against "roles are soft". Bodies pass through each other, so body-blocking isn't an option either.
- **Rejected:**
  - *Heavy-only (the Keep rule)*: Werewolf quota.
  - *Any single light hit drops*: carriers would never cross an 8v8 map, and passes would be the only way to move.
  - *Hits from 2 distinct enemies*: solo defenders couldn't stop anyone without a Werewolf.
  - *Slow the carrier instead*: doesn't stop a carrier, only delays.
  - *New tackle input*: a new control, which violates the five-input rule.
- **Risk:** players must learn that drops differ from Keep. Mitigation: the crack on the pumpkin at one Jostle shows the rule as it happens.

### D-02 Grab-return instead of carry-back

- **Chosen:** an owner pressing Grab on their loose pumpkin sends it home instantly (wisp flight). Owners never carry their own pumpkin.
- **Rejected:**
  - *Carry-back*: enables keep-away with your own pumpkin, plus "carry ours so they can't steal it"; adds a second carrier type to read.
  - *Passive touch*: violates "never picked up by touch".
  - *Return channel (stand still)*: a stationary progress bar.
- **Risk:** defence near home is strong. Mitigation: throw windows; the Candle doesn't punish attackers for juggling away from the owners' reach.

### D-11 Friendly fire off

- **Chosen:** teammates never knock back, Jostle or drop each other. Gust still nudges any loose pumpkin.
- **Rejected:** *friendly knockback on* in official play: griefing, and accidental fumbles of your own carrier.
- **Kept as:** a FUTURE Custom option that never Jostles.

### D-12 Carriers keep full movement

- **Chosen:** walk speed, Jump and Dash unchanged while carrying, as in Keep.
- **Rejected:**
  - *Carrier slow*: makes captures rare in a no-death 8v8, and Keep already established full-speed carriers.
  - *No Dash while carrying*: removes the universal escape tool.
- **Kept as:** a lever (`CARRIER_SPEED_MULT`).

### D-14 No rubber-banding, nothing hidden

- **Chosen:** comebacks come only from visible systemic rules: denial, rearm, Last Stand, Sudden Death; and in Hoard the safe floor, the Crown Lantern, symmetric waves, visible counts and count-at-the-bell.
- **Rejected:** speed, knockback or attack buffs for trailing teams; score multipliers; a longer Candle for the trailing team; spawn bias; secret steal protection; catch-up pumpkins worth more.
- **Why:** hidden help feels unfair once noticed, and it breaks Ranked integrity.

### D-29 Team lock and seat hold

- **Chosen:** a fixed team for the whole match. A rejoin returns to the original team. The seat is held 60 s for the same user only.
- **Rejected:**
  - *No hold*: join-in-progress fills the seat and the rejoiner bounces to another team, so you can switch sides by leaving.
  - *Hold for the full 120 s reconnect window*: uneven teams for too long.

### D-30 Join-in-progress tie-break toward the trailing team, stated openly

- **Chosen:** smallest team; on a tie, the team with fewer captures or the lower Hoard count; the player is told ("they need you").
- **Rejected:** *always the lowest team id*. Arbitrary and slightly worse balance.
- **Why it isn't rubber-banding:** it's an assignment rule for new players, shown to them, and it changes no gameplay value.

### D-31 Team identity kits; Capture uses Moon vs Bone

- **Chosen:** fixed kit per team slot (symbol + pattern + colour). Capture pairs the two most luminance-distinct kits.
- **Constraint:** reserved signal colours can't be team colours.
- **Rejected:**
  - *Red vs blue*: red is the Pounce signal.
  - *Orange team*: orange is the objective.
  - *Kits by hue only*: violates the accessibility rule.
- **Open:** final names and art (Figma).

### D-32 Casual start minimums: Capture 6, Hoard 8

- **Chosen:** below these the maps are empty and team roles can't form. Join-in-progress fills the rest.
- **Rejected:** 4 (today's `minPlayers`): a 2v2 on an 8v8 map, or four teams of one.
- **Open:** the matchmaking wait-time cost.

### D-33 This lane doesn't edit the pure contracts

- **Chosen:** the existing `src/shared/Modes/*` contracts stay untouched. The deltas are listed in [[TEAM_MODE_IMPLEMENTATION_HANDOFF]] §2 for Phase A.
- **Why:**
  - `ModePlatform`, `ModeCatalog` and `TeamResult` are read by the platform and Match code that the local lane is integrating right now.
  - Changing them in parallel risks merge conflicts and behaviour drift.
  - The spec is useful without them.

### D-34 Planning models in `tools/mode-design/` (JavaScript, planning only)

- **Chosen:** small deterministic Node models (route graphs; a Capture rules-stress model; a Hoard economy model) that read movement constants from `Gameplay/Config.luau`.
- **Why:** to bound overtime and standoffs, compare rule variants, and sanity-check map concepts before anything is built.
- **Rejected:**
  - *Luau models in `tests/`*: they'd sit in CI next to production specs and look like contracts.
  - *No model*: the overtime bounds and variant comparisons would be unsupported claims.
- **Limits:** the rates are assumptions. See [[TEAM_MODE_MODEL_REPORT]].

## Capture

### D-03 "Your own pumpkin must be home to score": accepted

- **Chosen:** yes, in regulation. Evaluation: [[CAPTURE_DESIGN]] §5.
- **Rejected:** *capture any time*. Defence becomes optional and the mode turns into two simultaneous races. The model shows slightly shorter matches and no standoffs, at the cost of the recoverer role and the double-steal moments.
- **Risk:** stalls from double steals and leader denial. Bounded by the Candle (D-05) and by overtime lifting the rule (D-08).

### D-04 Pending capture: hold in your Hearth

- **Chosen:** a carrier who reaches their Hearth while their own pumpkin is away waits. The capture fires on the first step their pumpkin is home (rearming counts) while they're still inside and carrying.
- **Rejected:**
  - *Must re-enter after the pumpkin is home*: an arbitrary dance.
  - *The carrier is pushed out*: unreadable.
  - *The capture is "banked" for later*: decouples score from play.

### D-05 The Candle: a per-pumpkin away timer

- **Chosen:** 60 s from the steal. It never pauses or resets, and at 0 the pumpkin goes home. The earlier-stolen pumpkin returns first, so a double steal resolves toward the team that stole second.
- **Rejected:**
  - *Per-carrier timers*: reset by passing, exploitable.
  - *Carrier reveal escalation*: pumpkins are always visible anyway.
  - *"Brittle" carriers (any hit drops after N s)*: an extra rule the model showed isn't needed once the Candle bounds standoffs.
  - *Carrier damage over time*: violates no-health.
  - *No timer*: standoffs ran to 148–356 s in the model.
- **Evidence:** with vs without the Candle, win, draw and overtime rates are within noise. Only the standoff tail changes.

### D-06 Lit Fuse stays exclusive to Keep the Pumpkin

- **Evaluation:**

| Lens | Lit Fuse in Capture | Lit Fuse in Hoard |
|---|---|---|
| Readability | Two fuses plus a home rule plus Fumble is too much to read at once | Many short carries with fuses gives fuse noise everywhere |
| Balance | A 9 s fuse on 15–21 s routes forces a burst mid-route, which launches the carrier at random | Mostly irrelevant (short trips), so it's complexity for nothing |
| Mode identity | Blurs Capture into "Keep with teams" | Blurs Hoard into Keep |
| Complexity | A third timer type (fuse, Candle, rearm) | An extra system to replicate per pumpkin |
| Learning | Players would have to learn different fuse lengths per mode | same |

- **Chosen:** no Lit Fuse in either team mode. The Candle covers Capture's real need, a bound on the away-run, without bursts. Hoard needs none.
- **Kept as:** a FUTURE Custom toggle for party chaos.
- **Also:** Ghost's fuse downside disappears in team modes. That's tracked as a balance risk ([[CAPTURE_DESIGN]] §16).

### D-07 Regulation 480 s, 3 captures to win

- **Chosen:** 8 minutes, a Roblox-friendly session length; 3 captures as the existing contract has. The hard maximum is 630 s.
- **Rejected:**
  - *600 s regulation (contract today)*: fewer draws in the model but a long p90.
  - *Captures to win 5*: matches would mostly end on time.
- **Open:** 480 vs 540 (telemetry).

### D-08 Overtime: Last Stand, then Sudden Death with the home rule lifted, 120 s cap, then draw

- **Chosen:** Last Stand (≤ 30 s) when the leader by one has their pumpkin away at 0:00. Sudden Death (≤ 120 s, next capture wins, home rule lifted) on a tie. Then a draw.
- **Rejected:**
  - *Simple sudden death keeping the home rule*: more draws in the model, and double steals stall overtime.
  - *Unlimited overtime*: unbounded.
  - *Stat tie-breakers (possession, steals)*: gameable, and unclear to players.
  - *A 90 s cap*: draw rates of 6.4% / 1.2% vs 4.6% / 0.3%.

### D-09 No round reset after a capture

- **Chosen:** continuous play. The scored pumpkin rearms for 6 s.
- **Rejected:** *everyone back to spawn*. Dead time, and there are no deaths to justify it.

### D-10 Throws are passes; no throw-captures

- **Chosen:** catches and interceptions are core. A capture needs a carrier inside the circle; a long pass to a teammate standing in the Hearth is legal.
- **Rejected:** *a thrown pumpkin entering the Hearth scores*. That trivialises defence with long lobs.

### D-13 The capture circle sits on your own stand (the Hearth)

- **Chosen:** "bring theirs to yours". The most readable framing, and it concentrates the standoff in one defensible room.
- **Rejected:** *a separate capture zone*. Splits defence across two places, and it's harder to teach.

## Hoard

### D-15 Supply model C: neutral waves plus raidable hoards

See [[HOARD_DESIGN]] §1. A (collect only) and B (start with pumpkins, steal only) are rejected. Model: no raids means the early leader wins 41% and last place at 4:00 never reaches the top 2.

### D-16 4 × 4

See [[HOARD_DESIGN]] §3. 2 × 8 (identity), FFA (readability), 3 teams (16 doesn't divide; Custom only) and 8 × 2 (readability) are rejected.

### D-17 A fixed team count (4) for official play

- **Rejected:** *team count scaled by lobby size*. Teams can't be added mid-match, so join-in-progress would fill a 2-team start into 2 × 8, the rejected identity.

### D-18 Hoard count at the bell; stolen pumpkins count for their owners until banked

- **Chosen:** the count is the pile plus your team's tagged pumpkins that are out. So a raid only moves the standings when it's completed, and "touch the pile at 0:01" spite steals do nothing.
- **Rejected:**
  - *Points over time*: compounds the lead.
  - *Every deposit counts forever*: the model shows the early leader wins 45–48% and comebacks collapse.
  - *Possession time*: Keep's identity.
  - *An early-win target (contract 40)*: rewards snowball; kept as a Custom option.

### D-19 Raid interaction: Grab at the maw, instant, top of the pile

- **Chosen:** the same Grab input; the top pumpkin pops into the raider's hands if the pile is above the floor and the hoard's 1 s interval has passed.
- **Why:** action-oriented, readable, contestable, no new inputs.

### D-20 Rejected raid alternatives

- *Stationary steal channel*: a progress bar.
- *Bash the pile to spill pumpkins*: a new hit-target type, and spill RNG.
- *Hoards must be opened*: an extra step with no decision in it.
- *Multi-pumpkin raids*: `MAX_CARRY` is 1.
- *Stealing from the bottom of the pile*: provenance and anti-farm are simpler with the top.

### D-21 Safe floor of 3

- **Chosen:** the bottom 3 of every pile can't be stolen. It protects weak teams from being stripped and concentrates raids on the rich.
- **Evidence:** mixed, and depends on player behaviour. If players raid the **nearest** hoard, the floor improves comebacks (30.8% vs 22.4% last-to-top-2). If they raid the **richest**, it slightly reduces them (30.4% vs 36.6%).
- **Open:** raid-target telemetry decides between 3 and 2 (or 0). See [[TEAM_MODE_ANALYTICS]] §6.

### D-22 No buzzer-lob grace at the bell

- **Chosen:** gameplay freezes at the bell (existing `Ending`). In-flight lobs don't count.
- **Deferred:** a "lobs in the air at 0:00 resolve for ≤ 2.5 s" grace. It's fun, but needs a frozen-input, live-physics sub-phase before `Ending` that the lifecycle doesn't have. Revisit with presentation.

### D-23 The Witching Hour is presentation and supply only

- **Chosen:** the final-minute harvest of 6, a bell, and enlarged standings. **No rule change.**
- **Rejected:** *drop the safe floor to 0 in the final minute*. The model showed no measurable effect (identical in one behaviour policy, within noise in the other). One less rule to learn.

### D-24 Harvest waves instead of a trickle

- **Chosen:** announced, symmetric waves every 45 s.
- **Rejected:** *sources that refill 8 s after pickup (contract today)*. The model shows supply inflating to about 200 pumpkins, comebacks collapsing (last-to-top-2 at 2–5%), and teams farming the source nearest home (simulator feel).

### D-25 Banked pumpkins are logical, not physical

- **Chosen:** an id list per hoard, drawn as anchored visual pile tiers.
- **Why:** bank integrity (no physics can knock pumpkins out of a pile), performance (no 50 simulated parts), deterministic tests.

### D-26 Lob-in deposits

- **Chosen:** a pumpkin thrown by your team that enters your maw banks.
- **Why:** it uses the Throw that's already there, creates skill moments and defensive interceptions, and it's range-limited by maw orientation.
- **Open:** effective range in a real build.

### D-27 Sudden Harvest overtime and the tie-break chain

- **Chosen:** ties for first get ≤ 60 s of normal play plus 2 centre sprouts, and the first team strictly ahead wins. Then deposits, then fewest raids against, then shared placement.
- **Why:** the model shows about 20–23% of matches tie for first at the bell (small integer counts), so ties need a real answer.
- **Rejected:**
  - *Stat-only tie-break with no overtime*: anticlimactic for a common case.
  - *Overtime for all ties (2nd–4th too)*: drags on for teams that can't win.
  - *A coin flip*: unearned.

### D-28 Hoard isn't Ranked-eligible

Matches `ModeCatalog` today. Four teams make collusion cheap and hard to detect. Revisit with anti-collusion telemetry.

## Open questions

| # | Question | Who decides | How |
|---|---|---|---|
| Q1 | Fumble numbers: 2 hits in 3 s? | telemetry and playtest | Recovered-run share, carrier survival ([[TEAM_MODE_ANALYTICS]] §6) |
| Q2 | Candle length: 45, 60 or 75 s? | telemetry | Double-steal p90, Candle returns |
| Q3 | Capture regulation: 480 or 540 s? | developer, then telemetry | Match length p50 and draw rate |
| Q4 | Does a Werewolf-stacked defence need the Hearth-circle Pounce modifier? | telemetry | Steal success vs Werewolves defending |
| Q5 | Does a Ghost carrier need "phase protects your body, not your grip"? | telemetry | Carrier survival by monster |
| Q6 | Hoard safe floor: 3 or 2? | telemetry | Raid-target distribution |
| Q7 | Hoard wave size and cadence | telemetry | Wave pickup time, ties at the bell, winner's share |
| Q8 | Small-lobby gates: worth building? | developer | Start-minimum wait times |
| Q9 | Final team names, symbols and colours | developer + Figma + art | Colour-vision simulation |
| Q10 | Should team-mode Ranked (Capture) ship at all in Early Access? | developer | It's part of the UNRESOLVED launch slice ([[PRODUCT_BLUEPRINT]] §16) |
| Q11 | Crooked Suburb Capture scale: extend the street (Lantern Feud) or build a separate Capture map? | developer + environment art | [[TEAM_MODE_MAP_REQUIREMENTS]] §3 |
| Q12 | Buzzer-lob grace (D-22) | developer | Needs a lifecycle sub-phase |
| Q13 | Escort credit: worth its implementation cost, or count only stops? | playtest | Whether escort credit changes behaviour |
| Q14 | Do teams want voice-free pings (a "help" or "carrier here" marker)? There's no ping input today, and adding one is a sixth input. | developer | Out of scope for this spec; flagged only |
