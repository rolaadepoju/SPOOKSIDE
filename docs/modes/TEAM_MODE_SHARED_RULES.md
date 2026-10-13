# Team-mode shared rules

The rules **Capture the Pumpkin** and **Pumpkin Hoard** share. Mode specs: [[CAPTURE_DESIGN]], [[HOARD_DESIGN]]. Every number: [[TEAM_MODE_TUNING]]. Why each rule was chosen: [[TEAM_MODE_DECISION_LOG]]. Back to [[TEAM_MODES]] (modes index) and [[00_HOME]].

This lane writes the specification only. Nothing here changes Keep the Pumpkin, MatchService, persistence, economy or any runtime code. The implementation order is in [[TEAM_MODE_IMPLEMENTATION_HANDOFF]].

## 0. Status tags used in `docs/modes/`

| Tag | Meaning | Blueprint equivalent |
|---|---|---|
| **LOCKED PRODUCT RULE** | Already locked in [[PRODUCT_BLUEPRINT]] or another canonical doc. Restated here, not decided here. | LOCKED |
| **BASELINE CANDIDATE** | This spec's recommended default. Build to it. Changing it needs a recorded decision or telemetry. | TUNABLE (recommended) |
| **PLACEHOLDER** | A number or name with no evidence behind it. Expected to move. | TUNABLE |
| **NEEDS TELEMETRY** | Only Early Access data can settle it. The metric is named in [[TEAM_MODE_ANALYTICS]]. | TUNABLE / UNRESOLVED |

A value can carry two tags (for example PLACEHOLDER + NEEDS TELEMETRY). **Nothing in `docs/modes/` is locked by this spec.** Promoting a baseline to LOCKED is the developer's call, recorded in [[DECISION_LOG]].

## 1. Canonical rules the team modes inherit (LOCKED PRODUCT RULE)

| Rule | Source |
|---|---|
| 16-player ceiling for every standard mode, Ranked and Customs. Matches may start below 16. | [[PRODUCT_BLUEPRINT]] §3 |
| Capture is 8v8 (2 × 8). Hoard supports 16. | [[PRODUCT_BLUEPRINT]] §7 |
| Third person only. Controls are Move, Jump, Dash, Grab/Throw and one Monster Attack. Nothing else is required. | [[PRODUCT_BLUEPRINT]] §4 |
| One equipped attack. Attacks are sidegrades. No Premium or Robux competitive advantage. | [[PRODUCT_BLUEPRINT]] §6, §11 |
| No health, no death, no elimination. | [[MODES_AND_MATCH_FLOW]] §3 |
| Standardized invisible gameplay bodies with client visual skins. Skins never change hitboxes or the carry point. | [[DECISION_LOG]] |
| Server Authority: the server owns possession, score, hits, drops, captures, results and rewards. Clients send intent only. | [[PRODUCT_BLUEPRINT]] §14 |
| Custom grants zero official progression of any kind. | [[PLATFORM_AND_META_SERVICES]] §7 |
| Ranked has no random join-in-progress. Only the original player reclaims their slot. | [[PLACE_AND_MATCH_ARCHITECTURE]] §6 |
| PC, mobile and console are first-class. | [[CROSS_PLATFORM_REQUIREMENTS]] |
| Figma is the source of truth for production UI. | [[FIGMA_UX_MAP]] |
| Saturated pumpkin orange is reserved for the objective. Red, magenta, yellow, cyan and orange→red are attack and Lit Fuse signal colours. | [art-bible.md](../art/art-bible.md) §5 |
| Team indicators use shape or pattern plus colour, never hue alone. | [[CROSS_PLATFORM_REQUIREMENTS]] §6 |
| A mode is a definition plus a rules module. It never reimplements movement, hits, ragdoll, carry or throw. | [[MODES_AND_MATCH_FLOW]] §1 |
| One carried pumpkin per actor. | `Modes/PumpkinHoard.MAX_CARRY`, the carry system |

Keep the Pumpkin's rules, numbers and Lit Fuse are **unchanged** by anything in this folder.

## 2. What team modes add on top of the shared mechanics

| Addition | Capture | Hoard | Section |
|---|---|---|---|
| Teams with an identity kit | 2 | 4 | §3 |
| Several pumpkin objects at once | 2 home pumpkins | up to 12 loose neutral pumpkins plus raided ones | mode docs |
| Ownership tags on pumpkins | each home pumpkin is tagged to its team | neutral, or tagged to the hoard it was banked in | §4 |
| **Fumble**: light hits can knock a carrier loose | yes | yes | §5 |
| Friendly-fire filter | yes | yes | §6 |
| **Grab-return**: grabbing your team's loose tagged pumpkin sends it home | yes | yes | §4 |
| Team-side out-of-bounds reposition | yes | yes | §8 |
| Zones | Hearth circle (capture) | hoard maw (deposit and raid) | mode docs |

## 3. Teams

### 3.1 Team identifiers and identity kits

- **BASELINE CANDIDATE:** teams are numbered `TeamId` 1..N, as in the existing contracts (`Modes/TeamAssignment`, `Modes/CaptureObjective`).
- Each team slot has a fixed **identity kit**, so a returning player learns "Team 1 is always the Moon". The kit has:
  - a name key
  - a symbol (primary identifier)
  - a pattern (for large surfaces such as banners and floor decals)
  - a colour pair (secondary identifier)
  - a pumpkin carving (the team symbol carved into its home pumpkin or hoard sign)

| Slot | Working name | Symbol | Pattern | Colour (secondary) | Tag |
|---|---|---|---|---|---|
| 1 | Moon | crescent | dots | periwinkle blue | PLACEHOLDER |
| 2 | Moss | bramble leaf | diagonal hatch | sage green | PLACEHOLDER |
| 3 | Moth | moth wing | chevrons | lilac | PLACEHOLDER |
| 4 | Bone | skeleton key | solid band | bone cream | PLACEHOLDER |

- Capture uses kits **Moon vs Bone**: the strongest luminance contrast (dark blue against light cream), so it survives every colour-vision type. Hoard uses all four.
- **Kit constraints (BASELINE CANDIDATE):**
  - No kit may use saturated orange, red, magenta, yellow or cyan, because those are reserved signals.
  - The four kits must differ in luminance steps, not only hue.
  - Each symbol must read as a silhouette at 24 px on a phone.
  - Final names, colours and symbols come from Figma and the art direction, not from this table.
- **Ally and enemy markers** differ in **shape** whatever the kit: allies get a rounded tag, enemies a pointed tag.
- **FUTURE:** a "Relative team colours" accessibility option recolours allies to one fixed ally kit.

### 3.2 Assignment

- **LOCKED PRODUCT RULE (existing contract):** assignment is server-side through `Modes/TeamAssignment.assign`. Parties stay together when they fit, teams stay as even as possible, and the result is deterministic.
- **BASELINE CANDIDATE:** which map side (Capture) or territory (Hoard) a team gets is drawn from a seeded hash of the `MatchId`. Team 1 isn't always west. Maps are symmetric, so this only prevents habits from forming around asymmetric dressing.
- Odd counts: teams differ by at most one player at match start (8v7 at 15 players; 4/4/4/3 at 15 in Hoard).

### 3.3 Minimum players (Casual)

| Mode | Start minimum | Tag | Note |
|---|---|---|---|
| Capture | 6 (3v3) | PLACEHOLDER | `ModeCatalog.minPlayers` is 4 today. 2v2 on an 8v8 map is an empty map. |
| Hoard | 8 (4 teams of 2) | PLACEHOLDER | Below 8, four teams of one or two can't defend and raid at once. |

- Below 16, join-in-progress fills teams (§10).
- Maps may author **small-lobby gates**: optional flank doors that stay shut when the match starts with eight or fewer players (FUTURE map feature, [[TEAM_MODE_MAP_REQUIREMENTS]] §1).

### 3.4 Team lock

- **BASELINE CANDIDATE:** a player's team is fixed for the whole match.
- A rejoining player goes back to their original team.
  - Their seat is held for `TEAM_SEAT_HOLD` (60 s, PLACEHOLDER). During the hold, join-in-progress can't take it.
  - After the hold, the seat is free. A player returning later is a new joiner (§10), which can only put them on the smallest team.
- So nobody can leave and rejoin to switch to the winning side.

### 3.5 Empty teams

| Mode | Rule (BASELINE CANDIDATE) |
|---|---|
| Capture | A team with no connected players for `EMPTY_TEAM_FORFEIT` (30 s, PLACEHOLDER) forfeits. The other team wins, with completion `forfeit`. Join-in-progress gets first chance to refill it during the 30 s. |
| Hoard | An empty team's hoard stays in the match. It stays raidable above the safe floor and keeps its count for the standings, but nobody can deposit into it. If fewer than two teams have connected players for 30 s, the match ends early on the current standings. |

### 3.6 Parties

- Parties are capped at 4 members on the platform (`PartyRegistry`), which is exactly one Hoard team.
- A party always fits one Capture team (8) and fits one Hoard team when it has the seats.
- Splitting a party is a last resort (`splitParties` in `TeamAssignment`). Only Hoard can need it, and only at match start in a crowded lobby.
- For join-in-progress the party must fit **one** team, or it's refused (§10).

## 4. Pumpkins, ownership and grabbing

### 4.1 Ownership tags

Every team-mode pumpkin carries one tag:

- **neutral** (Hoard only): freshly harvested and never banked.
- **team T**: Capture's home pumpkin of team T, or a Hoard pumpkin last banked in T's hoard.

The tag never changes while the pumpkin is carried or loose. It changes only when a Hoard pumpkin is banked (the tag becomes the banking team).

### 4.2 What a Grab press does (BASELINE CANDIDATE)

The **Grab/Throw** input stays contextual, as in Keep the Pumpkin: press near a pumpkin to grab it, and press and release while carrying to throw. A pumpkin is never picked up by touch.

| Pumpkin state | Tag vs grabber | Result |
|---|---|---|
| Loose, on the ground or in flight | neutral | **Pickup**: the grabber carries it |
| Loose | enemy team | **Pickup**: the grabber carries it (Capture: continuing a steal; Hoard: claiming a raided pumpkin) |
| Loose | **own team** | **Return**: it flies home (RETURNING) at once. The grabber never carries it. |
| At home (Capture pedestal) | enemy team | **Steal**: the grabber carries it |
| At home (Capture pedestal) | own team | Nothing. No prompt is shown. |
| In a hoard (Hoard) | enemy hoard, pile above the safe floor | **Raid**: the top pumpkin comes out into the grabber's hands |
| In a hoard (Hoard) | own hoard | Nothing. You can never withdraw from your own hoard. |
| Returning, sprouting or rearming | any | Nothing. It can't be grabbed. |

- **Nobody ever carries their own team's tagged pumpkin.** That one rule removes a whole family of stalls: keep-away with your own pumpkin, and carrying your own pumpkin around so it can't be stolen.
- **Contested grabs** use the existing `Pumpkin/GrabArbiter`: the closest grabber wins, and an exact tie is a deterministic seeded coin flip. A return and a pickup on the same pumpkin in the same step are one contest. Intent doesn't matter, distance does.
- **Several pumpkins in reach:** the nearest one is the target. On an exact tie, a return of your own team's pumpkin goes first, then an enemy-tagged pickup, then a neutral one. All of this is deterministic.
- **Pickup protection** (`PICKUP_PROTECTION` 0.8 s, the Keep the Pumpkin value) applies to every pickup, steal, catch and raid. During protection, hits neither drop the carrier nor count toward a Fumble.
- **Re-grab lockout** (`REGRAB_LOCKOUT` 0.6 s) applies to whoever just dropped or threw.

## 5. The Fumble rule (BASELINE CANDIDATE, NEEDS TELEMETRY)

**Problem.** Today only **heavy** hits force a drop:

- Werewolf Pounce
- a charged thrown pumpkin
- a Lit Fuse burst

Dash, Hex Gust and the Rattle Apart shove are all light (`Gameplay/Knockback`, `Gameplay/Combat`). Bodies pass through each other (`CHARACTER_COLLISION = false`), so nobody can body-block either.

In Keep the Pumpkin that works, because Lit Fuse forces the pumpkin out every few seconds. In a team mode without Lit Fuse it would make the **Werewolf the only monster that can stop a carrier**. That's a hard composition quota, which the blueprint rules out ("Roles are soft").

**Rule.**

- Each enemy **light** hit on a carrier adds one **Jostle**. Each Jostle expires `FUMBLE_WINDOW` (3.0 s) after it landed.
- When a carrier holds `FUMBLE_HITS` (2) unexpired Jostles, they **fumble**. The pumpkin pops loose exactly as a heavy-hit drop does today: same upward pop, same re-grab lockout.
- An enemy **heavy** hit still drops the carrier at once, as today.
- Hits during pickup protection don't count, and friendly hits never count.
- Light hits keep their normal knockback and stun. The Fumble rule only adds the drop. **No production number changes.**

| Source | Tier today | Team-mode effect on a carrier |
|---|---|---|
| Dash (any monster) | light | 1 Jostle |
| Hex Gust (each enemy in the cone) | light | 1 Jostle per carrier hit |
| Rattle Apart reassembly shove | light | 1 Jostle |
| Werewolf Pounce, not carrying | heavy | drop |
| Werewolf Pounce, carrier variant | light | 1 Jostle |
| Quick-thrown pumpkin | light | 1 Jostle |
| Charged-thrown pumpkin | heavy | drop |
| Phased Ghost carrier hit by a light hit | ignored (existing rule) | no Jostle while phased |
| Phased Ghost carrier hit by a heavy hit | heavy | drop |

**Readability.** At one Jostle the carried pumpkin shows a crack and a wobble, and plays a "crack" sound. The crack heals visibly when the Jostle expires. The second hit makes a distinct "fumble" pop. There's no numeric meter. See [[TEAM_MODE_HUD_REQUIREMENTS]] §5.

**Why 2 hits in 3 s.**

- One defender who lands two dashes 1.2 s apart (the dash cooldown) can stop a carrier. Two defenders who each land one hit can too.
- A carrier who keeps escorts close, who stops defenders landing a second hit, or who passes in time keeps the pumpkin.
- `VICTIM_HIT_IMMUNITY` (0.5 s) and `ANTI_CHAIN` (0.6 s) already stop two hits landing in one instant.
- The numbers are a starting point. Fumble rate per carry metre is the telemetry ([[TEAM_MODE_ANALYTICS]] §2).

## 6. Hits between teammates (BASELINE CANDIDATE)

- Friendly fire is **off**. A teammate's dash, attack or thrown pumpkin never knocks back, stuns, Jostles or drops a teammate.
- Hex Gust pushes only enemies. It still nudges **any** loose pumpkin, whatever its tag (the existing behaviour).
- The Rattle Apart shove hits only enemies.
- Bodies already pass through each other, so there's no collision to filter.
- **Custom option (FUTURE):** "Friendly knockback" for party chaos. Even then, friendly hits never count toward a Fumble and never cause a drop.

## 7. Carrier rules (both modes)

| Topic | Rule | Tag |
|---|---|---|
| Movement | The carrier keeps full walk speed, Jump and Dash, as in Keep the Pumpkin. `CARRIER_SPEED_MULT` 1.0 stays as an unused lever. | BASELINE CANDIDATE |
| Monster Attack | The catalog carrier rule applies unchanged (`AttackCatalog.carrier`): Pounce `variant`, Hex Gust `normal`, Phase Glide `normal`, Rattle Apart `dropsPumpkin`. Mode-specific overrides are a hook, not a baseline (§7.1). | BASELINE CANDIDATE |
| Throwing | Allowed. A quick tap is a light throw and a held charge is a heavy throw (existing). A throw is a **pass**: a teammate can grab it out of the air (a catch). An enemy who grabs it in flight makes an **interception**. | BASELINE CANDIDATE |
| Knockback | The existing `CARRIER_KNOCK_MULT` 1.3 applies. | existing |
| Visibility | Every carried or loose pumpkin is marked for every player through walls, with an owner symbol and a state glyph. You can't hide a pumpkin. | BASELINE CANDIDATE |
| Lit Fuse | Not used in team modes (§11). | BASELINE CANDIDATE |

### 7.1 Mode-modifier hook (FUTURE, not baseline)

Telemetry may show an attack dominating a team mode. If so, the fix is a **mode modifier keyed by attack id**, such as "light hits during Phase Glide count as Jostles while carrying". It is never a change to the attack's global tunables, and never a new attack. Modifiers live in the mode config next to the other tunables. They must stay sidegrades, and every one must name the telemetry that justified it. The candidates per attack are in [[CAPTURE_DESIGN]] §16 and [[HOARD_DESIGN]] §13.

## 8. Out of bounds, stuck pumpkins and environmental failure

| Situation | Rule (BASELINE CANDIDATE) |
|---|---|
| A player falls out of bounds | The existing OOB rule (`OOB_STUN`), but they reposition to a safe spawn in **their own team's** spawn group (`SpawnResolver.pickSafe` with the team group). |
| A carrier falls out of bounds | The pumpkin leaves their hands. Capture: it returns home. Hoard: a tagged pumpkin returns to its hoard and a neutral one wilts (gone). |
| A loose pumpkin goes below the kill height, outside the bounds or into an `OutOfBounds` volume | Handled the same way at once, with no grace period. |
| A loose pumpkin comes to rest on a `NoRest` surface (roofs, fence tops, anything marked unreachable) | Handled the same way after `NO_REST_GRACE` (3 s). |
| A loose pumpkin nobody touches | The mode's idle timer (Capture `LOOSE_RETURN`, Hoard `OWNER_IDLE_RETURN` / `NEUTRAL_IDLE_RESEED`) is the safety net for anything the volumes miss. |
| Server correction | Some invariants must always hold: a pumpkin has at most one carrier, a carrier is never on the pumpkin's own team, positions are finite, no id is in two places. If one breaks, the pumpkin is reset by the mode's rule, the event logs `reason = "correction"`, and the server records an error event. No player gains or loses credit. |

## 9. Disconnect and reconnect during Live

- **The carrier disconnects.** The pumpkin drops at the carrier's last server-authoritative position with zero velocity. It counts as a drop with no cause: nobody gets a stop credit. If that position is invalid (out of bounds, inside geometry), it resets per §8.
- **A player leaves.** Their personal counters stay in the frozen result. The existing `Match/Attendance` marks `finished = false` unless they rejoin.
- **Casual reconnect.** This keeps the existing soft preference ([[PLATFORM_AND_META_SERVICES]] §6). The rejoiner returns to their original team (§3.4). Their personal stats and played seconds carry over (existing). They get the join-in-progress spawn and protection, with no intro.
- **Ranked reconnect** (Capture only, FUTURE). Only the original player reclaims their slot within the window. There's no backfill. A team playing short is never topped up. Abandon rules stay as they are.
- **Custom reconnect.** Rejoin by code if the host allows it.
- **Reconnect abuse gains nothing:**
  - The pumpkin drops the instant the carrier is gone.
  - The seat is held only for that same user.
  - The team can't change on rejoin.
  - Rewards are prorated by the played seconds the existing `Match/Participation` already tracks.

## 10. Join in progress (Casual only)

| Topic | Capture | Hoard | Tag |
|---|---|---|---|
| Admission | Live phase only, and only if the mode allows join-in-progress | same | LOCKED PRODUCT RULE (existing) |
| Cut-off | No joins in the last 90 s of regulation, during Last Stand or during Overtime | No joins in the Witching Hour (last 60 s) or Overtime | PLACEHOLDER |
| Team choice | Smallest team; tie → the team with fewer captures; tie → lower `TeamId` | Smallest team; tie → the team with the lower hoard count; tie → lower `TeamId` | BASELINE CANDIDATE |
| Party | Must fit one team, otherwise refused ("No room for your party on one team") | same | BASELINE CANDIDATE |
| Loadout | Saved or last valid loadout, plus the existing quick-loadout window during the join transition | same | existing |
| Spawn | Own team's spawn group through `SpawnResolver.pickSafe` | same | existing + team group |
| Protection | `JIP_PROTECTION` 2 s: can't be hit, hit or grab, and it ends early on any attack, dash or grab | same | PLACEHOLDER |
| Presentation | The existing `JoinTransition` and `JoinInProgressOverlay` cues only, never the intro | same | LOCKED PRODUCT RULE |
| Overlay content | Mode, your team's kit ("You're on the Moon"), score, time left, both pumpkin states | Mode, your team's kit, standings, time left, next harvest | BASELINE CANDIDATE |
| Rewards | The existing `Match/Participation` rule: below the minimum play fraction the player is `absent` and gets no match rewards. Above it, they get the team outcome and their own capped contribution. No separate proration formula. | same | existing |

- The team-choice tie-break toward the trailing team is **stated to players** ("Joining the Moon: they need you"). It's balancing, not hidden rubber-banding.
- The platform's global Casual cut-off (30 s) still applies first. The mode cut-off is stricter.
- **Ranked: no random join-in-progress (LOCKED PRODUCT RULE).** This spec doesn't touch the Ranked runtime.

## 11. Lit Fuse in team modes (BASELINE CANDIDATE)

Lit Fuse stays **exclusive to Keep the Pumpkin**. The full evaluation is in [[TEAM_MODE_DECISION_LOG]] D-06. In short:

- Lit Fuse exists to rotate possession in a single-pumpkin FFA where holding *is* scoring.
  - Capture scores delivery, not holding. Hoard carries are short trips.
  - A 9 s fuse on a 15–21 s carrier route would force a burst mid-route, launching the carrier at random.
- Capture needs a bound on how long a stolen pumpkin stays away. That's the **Candle** ([[CAPTURE_DESIGN]] §4.4). It works per pumpkin, not per carrier, never launches anyone, and looks nothing like the fuse: a wax candle burning down, not sparks and heat.
- Keeping the fuse unique keeps Keep the Pumpkin's identity, and its "strongest presentation moment" status ([art-bible.md](../art/art-bible.md) §6).
- **Customs (FUTURE):** a "Lit Fuse" toggle may be offered for team modes as an unofficial party variant. Custom grants nothing anyway.

## 12. Contribution, individual score and anti-farm

Team outcome decides the match. **Individual score** orders players inside a team (`Modes/TeamResult.place` already sorts by team, then score, then possession, then `userId`). It also feeds the existing capped contribution in rewards and Ranked. Principles (BASELINE CANDIDATE):

1. **Credit on completion.** A steal or raid credits fully only if it leads somewhere: the pumpkin leaves the steal radius, or the raid is banked. Starting something is never enough.
2. **Distance gates.** Returns and recoveries right at your own pedestal or hoard give no individual credit. They still count as team play in analytics.
3. **No self-credit.** Self-drops (Rattle Apart, a throw nobody catches) never credit anyone. Friendly hits never count.
4. **Rate limits.** Escort credit is at most one per `ESCORT_COOLDOWN` (4 s) per player.
5. **Per-match caps** on every counter that feeds rewards ([[TEAM_MODE_TUNING]]). Raw counts stay visible on the scoreboard and in analytics.
6. **Repetition guard.** The same pumpkin id moving between the same two teams more than twice in 60 s earns no individual credit. Team state still updates. This kills trade-farming between friends on opposite teams.
7. **Custom grants nothing** (LOCKED PRODUCT RULE). Counters are still computed for the scoreboard and never persisted.

Mode stat keys (`MatchResult.modeStats`):

- Existing keys: `captures`, `returns`, `carrierStops`, `steals` (Capture) and `banked`, `stolen`, `recoveries` (Hoard).
- Proposed additive keys: `assists`, `interceptions`, `escorts` (both modes) and `raidsCompleted`, `lobDeposits` (Hoard).

The point values per mode are in [[TEAM_MODE_TUNING]].

## 13. Customs (both modes)

**Custom official progression is ZERO (LOCKED PRODUCT RULE).** Settings likely useful later (FUTURE; validated server-side against `Modes/ModePlatform` ranges):

| Setting | Capture | Hoard |
|---|---|---|
| Score target | captures to win, 1–10 (existing range) | optional early-win target, off by default (existing range 5–200) |
| Time | regulation 120–1200 s (existing range) | 120–1200 s (existing range) |
| Team assignment | auto (default), host-assigned, shuffle | same |
| Team count | 2 (fixed) | 2–4 |
| Objective count | n/a | wave size, wave interval, loose cap |
| Overtime | on/off, max length | on/off, max length |
| Home rule | on (default)/off | n/a |
| Candle | on/off, length | n/a |
| Safe floor | n/a | 0–5 |
| Friendly knockback | off (default)/on, never affects Fumble | same |
| Join in progress | host toggle (existing) | same |
| Spectators, attacks on/off, Lit Fuse | existing platform options; Lit Fuse in team modes is FUTURE | same |
| Private lobby | existing code-only join, one Custom per host | same |

## 14. Ranked

- **Capture:** `rankedEligible = true` in `ModeCatalog` (FUTURE build).
  - Parties up to one team (existing queue rule), no random join-in-progress, no backfill, slot reclaim on reconnect.
  - Team placement comes from `TeamResult`.
  - The RP formula belongs to [[RANKED_SYSTEM]] and isn't changed here.
- **Hoard:** not Ranked-eligible (BASELINE CANDIDATE, matching `ModeCatalog` today).
  - Four teams make cross-team collusion ("teaming") cheap and hard to prove.
  - Revisit only with anti-collusion telemetry.

## 15. Server step order (determinism, BASELINE CANDIDATE)

Every server step resolves in this fixed order, so the same inputs always give the same result:

1. Inputs, movement, attacks and hits (the existing simulation). Jostles are added here.
2. Grab requests for **all** pumpkins (one `GrabArbiter` contest per pumpkin), then throws, then drops (fumbles, heavy hits, self-drops, disconnects).
3. The mode objective step:
   1. RETURNING arrivals become home or banked.
   2. Timers: the Candle, idle timers and rearm locks.
   3. Out of bounds, `NoRest` and corrections.
   4. Zone checks in ascending `TeamId` against a snapshot taken at the start of this sub-step: captures, deposits, lob-ins, then raids.
4. Win and end conditions.
5. The clock: regulation end is evaluated **after** the objective step, so a capture or deposit on the final step counts.
6. Semantic events are emitted with `(matchId, seq, serverTime)`. Consumers (presentation, audio, analytics, stats) dedupe by `seq` and ignore anything stale.

## 16. Semantic events (shared vocabulary)

The pure mode logic emits these. Presentation, audio, HUD, analytics and stats consume them, and none of them decides gameplay.

| Event | Payload (beyond `matchId`, `seq`, `serverTime`) |
|---|---|
| `TeamAssigned` | userId, team, reason (`start`, `join`, `rejoin`) |
| `PumpkinStolen` | pumpkin, owner, userId (Capture pedestal steal or Hoard raid) |
| `PumpkinPickedUp` | pumpkin, tag, userId, from (`ground`, `catch`, `interception`) |
| `PumpkinThrown` | pumpkin, userId, charge |
| `Jostled` | carrier, by, count |
| `PumpkinDropped` | pumpkin, carrier, cause (`fumble`, `heavy`, `self`, `disconnect`, `outOfBounds`), by? |
| `PumpkinReturned` | pumpkin, owner, reason (`recovered`, `candle`, `idle`, `outOfBounds`, `noRest`, `scored`, `correction`), by? |
| `PumpkinHome` | pumpkin, owner, rearmUntil (Capture arrival on the stand; Hoard arrival in the pile) |
| `PumpkinWilted` | pumpkin, cause (`idle`, `outOfBounds`, `noRest`) (Hoard neutral only) |
| `CapturePending` / `CaptureReleased` | team, carrier |
| `Captured` | team, carrier, assists, phase |
| `CandleWarning` | pumpkin, secondsLeft |
| `Deposited` / `LobDeposited` | team, userId, pumpkin, tag (`neutral` or the raided team) |
| `WaveTelegraphed` / `WaveSpawned` | wave, points |
| `LeadChanged` | leader(s), standings |
| `PhaseChanged` | mode phase (`dusk`, `night`, `witchingHour`, `lastStand`, `overtime`) |
| `MatchEnded` | completion (`target`, `timer`, `lastStand`, `overtime`, `draw`, `forfeit`, `aborted`) |
