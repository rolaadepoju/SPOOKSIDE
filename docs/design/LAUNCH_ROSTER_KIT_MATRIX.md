# Launch roster kit matrix (ten monsters)

Design groundwork for the locked ten-monster launch roster. This is a DESIGN document: nothing here is implemented, no catalog entry exists for monsters 5-10, and no number below is final. Back to [[00_HOME]]. Product rules: [[PRODUCT_BLUEPRINT]] §5-6. Data shape: [[MONSTER_AND_ATTACK_EXPANSION]]. Prices and unlock pacing: [LAUNCH_ECONOMY_PROPOSAL](../balance/LAUNCH_ECONOMY_PROPOSAL.md). Crates, catalog and Mastery rewards: [CRATE_AND_COSMETICS_RULES](CRATE_AND_COSMETICS_RULES.md).

**Tags.** **LIVE** = the value is in code today (`src/shared/Catalog/AttackCatalog.luau`, `src/shared/Gameplay/Config.luau`). **PROPOSED** = invented here to fit the same units, needs a playtest before it becomes a catalog entry. Every number in §3 is PROPOSED.

## 1. Rules every kit obeys

- No health, no elimination. Keep the Pumpkin is timer-based: the highest score at time-out wins. An ability changes position, spacing, movement, pumpkin possession, forced drops, tempo or objective pressure, never a life total.
- One Monster Attack button (keyboard `Q`, gamepad `ButtonY`, touch slot `Attack`; `InputBindings`). A kit is one press, or one press plus a second press of the same button inside a short window. No hold, no radial, no second ability button, no text input. Direction comes from the move vector, falling back to the camera aim, exactly as `PhaseGlide` does today, so thumbstick, mouse and touch need nothing extra.
- Hit tiers are the existing two. **Light** = `LIGHT_HORIZONTAL 45 / LIGHT_VERTICAL 15`, stun 0.3 s, push 0.15 s. **Heavy** = `HEAVY_HORIZONTAL 55 / HEAVY_VERTICAL 40`, ragdoll 0.75 s. **A forced drop is a heavy hit on a carrier** (`Knockback` calls `Objective.drop` on the heavy tier). Light hits never drop a pumpkin. A kit that wants drop pressure either lands a heavy tier or uses a non-hit rule (a slow, a throw cap, a grab-range cut).
- Universal anchors: walk 16 studs/s; Dash 70 studs/s for 0.18 s (about 12.6 studs), cooldown 1.2 s; carry offset 4.5 studs above the root; grab range 7; throw charge 0.8 s, heavy throw at charge 0.6; Lit Fuse 9 s. All ten monsters share one hull, so identity is never a hitbox.
- Sidegrade budget (the test every new kit must pass): the kit does not beat any other kit on the same job. Mobility kits trade hit immunity, travel distance or recovery against each other; area kits trade impulse against delay and cooldown; heavy kits pay with a long windup and cooldown. The comparison matrix in §4 checks this with a sum.
- Cosmetic rule: skins, VFX packs, poses and crate items never change a number in this document (see CRATE_AND_COSMETICS_RULES §5).

## 2. The existing four, in the same units (LIVE)

Distances are `SPEED x DURATION`. "Counterplay" is what an opponent can do about it.

| Kit | Cooldown | Windup | Reach | Impulse / displacement | Duration | Forced-drop rule | Carrier interaction | Counterplay | Telegraph |
|---|---|---|---|---|---|---|---|---|---|
| **Pounce** (Werewolf) | 7 s | 0.15 s planted crouch | lunge 75 studs/s x 0.35 s = about 26 studs; hit radius 4.5 | HEAVY 55 / 40, ragdoll 0.75 s; lift 30 | 0.35 s | Yes: heavy hit on a carrier drops it | `variant`: 40 studs/s x 0.2 s = 8 studs, lift 0, LIGHT tier, so a carrier Pounce never drops anyone | Sidestep the committed line; Dash away; out-range the 4.5 radius | crouch pose and claw wind-up before motion |
| **Hex Gust** (Witch) | 6 s | 0.2 s | cone 12 studs, half-angle 30 degrees | LIGHT 45 / 15; loose pumpkin nudged 40 horizontal, 12 up | instant after windup | None (light) | `normal` | leave the 60 degree cone; the pumpkin nudge is the only objective effect | hat-brim flare and cone decal during windup |
| **Phase Glide** (Ghost) | 6 s | none | glide 35 studs/s x 0.6 s = 21 studs | none (ignores light hits while phased) | 0.6 s | None | `normal`; fuse heats x2 while phased and carrying | it has no attack: wait out 0.6 s, or hit it heavy | translucent body and trailing taffy ribbon |
| **Rattle Apart** (Skeleton) | 8 s | none | radius 8 around the body | LIGHT shove on reassembly; ignores light hits while collapsed | 0.5 s | None | `dropsPumpkin`: using it drops the pumpkin first | stay outside radius 8; grab the dropped pumpkin | bones scatter, then snap back |

All four: input is one tap, no aim step beyond facing (Pounce, Hex Gust) or move direction (Phase Glide).

## 3. Kit specs for the launch ten

**Launch lock (2026-10-18).** The lead locked §3.2-3.6 for launch as written: Tangle Wrap keeps its current implementation as canonical, and Static Slam, Crow Scatter, Stone Drop and Sludge Slide are implemented with these values (`AttackCatalog` ids `static_slam`, `crow_scatter`, `stone_drop`, `sludge_slide`; `Gameplay/AttackBehaviors/`; headless specs `tests/StaticSlam|CrowScatter|StoneDrop|SludgeSlide.spec.luau`). Implementation choices where the tables are silent: slows never stack (the strongest of wrap, crow zone, puddle and self-slows wins, `Gameplay/Modifiers`); a hit during a Static Slam or Crow Scatter windup cancels it and spends the cooldown; any hit ends a Stone Drop flight (no shockwave) or a Sludge Slide; the crow zone's centre is fixed at the press and it exists after the 0.35 s flock flight; Stone Drop's 0.9 s is the full airtime (0.45 rise + 0.2 apex + 0.25 drop, the auto-dive starts after the apex hold) and an early dive is accepted no sooner than 0.15 s after takeoff (about 6.7 studs up, above Dash and Pounce reach, so a double tap is never a ground slam); Sludge Slide drops a puddle every 0.1 s, radius 3 (overlapping along the path). Bat Burst (§3.1) keeps its tag. Studio feel validation is still owed.

The first four are the table above. The six new kits below were written as **PROPOSED**; see the launch lock above. Every kit lists the same fields: cooldown, windup, reach, impulse, duration, forced-drop rule, carrier interaction, counterplay, telegraph and input. Server-side validation stays authoritative: the client sends only "Attack pressed" plus its aim vector, and the server clamps distances and cooldowns.

### 3.1 Vampire: BAT BURST (Coin unlock) - PROPOSED

The BAT-ARC VAULT: a short committed leap over the ground and over other bodies, plus an optional low cut (revised 2026-10-16 from a ground burst that measured the same as Dash, see docs/art/vampire/vampire-design.md sections 12.5 and 12.6). All values below are PROPOSED.

| Field | Value |
|---|---|
| Cooldown | 7 s, starts after the second hop or when the re-hop window lapses (the first press shows airtime + window + 7 = 8.15 s, corrected at the landing) |
| Windup | none: the leap starts on the tick the press is accepted (the cape flare is presentation only) |
| Reach | hop 1 = a parabolic vault, 12 studs forward, apex 6.5 studs, 0.45 s in the air (steady 26.7 studs/s horizontally), direction locked at the press (move vector, else aim); it passes over bodies, stops at a wall and drops, ends its climb at a ceiling and lands on the real ground (slope or step). Hop 2 = a low cut, 60 studs/s x 0.1 s = about 6 studs in a freshly chosen direction; 18 studs total |
| Landing settle | 0.15 s after the vault with Dash and Grab/Throw locked (the commitment cost); walking is free |
| Re-hop window | 0.7 s from the landing; a second press fires hop 2 in any direction; no second press = cooldown starts anyway |
| Impulse / displacement | none: the Vampire moves itself and never pushes anyone |
| Dodge frames | LIGHT hits only, only while airborne: the vault's 0.45 s (none before the leap or in the settle) and the cut's 0.1 s, against 0.6 s for Phase Glide; heavy hits and pumpkin throws still land |
| Forced-drop rule | none; Bat Burst never hits |
| Carrier interaction | `normal`: allowed while carrying; the pumpkin is never dropped and carrier score continues; Grab/Throw is locked in the air and the settle; no fuse penalty |
| Counterplay | the fixed 12 stud locked arc and the 7 s cooldown make the landing point readable; the 0.15 s settle (no Dash) punishes a chaser already close; hop 2 is the mind game, so a patient chaser baits it; a heavy hit (Pounce, Patchwork inner ring) hits the Vampire in the air |
| Telegraph | wings flare on the press, then a bat cloud bursts and lingers 0.5 s at the start point as a marker, and the ribbon trail follows the arc; no gameplay effect |
| Input | tap, then optionally tap again; direction from the stick or camera; no new button on touch or gamepad (same `Attack` slot) |

### 3.2 Mummy: TANGLE WRAP (Coin unlock) - LAUNCH-LOCKED 2026-10-18

A bandage line that snags one monster. Spacing and disruption, never a stun.

**Status (2026-10-16): STAGE 1 DONE, gated.** Implemented as `AttackBehaviors/TangleWrap` (catalog id `tangle_wrap`, dev-test gate `mummyTest`, monster entry `disabled` + `devOnly`), 22 headless specs in `tests/TangleWrap.spec.luau`, design in `docs/art/mummy/mummy-design.md`, greybox blockout and review sheet in `docs/art/mummy/`. Deviations from the table below: the 12 studs/s pull is dropped (it either overrides steering or cannot be verified headless), `REWRAP_GRACE` 1 s and a windup-cancel rule are added, intangible bodies (Phase Glide, Bat Burst airborne, Rattle Apart collapse, ragdoll) are passed through. Stage 2 (final model, rig, skin, animations, audio, test-place runtime) has NOT started and needs the owner's review of `mummy-review.md`.

| Field | Value |
|---|---|
| Cooldown | 8 s |
| Windup | 0.25 s (arm unwinds a bandage) |
| Reach | straight bandage, speed 55 studs/s, range 15 studs (about 0.27 s of flight), width 3 studs; first monster hit only |
| Wrap | 1.4 s: movement x0.65 (about 10.4 studs/s), plus a 12 studs/s pull toward the Mummy for 0.15 s (about 2 studs of spacing); the target keeps full steering and can always jump, Dash and Grab |
| Impulse / displacement | pull only, below a light hit; no stun, no ragdoll |
| Forced-drop rule | none by impact. A wrapped CARRIER cannot charge a throw past 0.4 (heavy throws need 0.6) for the wrap's duration, so objective pressure comes from denying the big throw, not from stealing the pumpkin |
| Carrier interaction | the Mummy may use it while carrying (`normal`); a carrying Mummy keeps full speed |
| Counterplay | Dash breaks the wrap immediately (the escape costs the 1.2 s Dash cooldown, which is the price); step out of the 3 stud line; it is blocked by the first body, so a teammate or rival can take it |
| Telegraph | arm swing and a bandage tail visible in flight; the wrapped target shows candlelit linen coils that unwind over the 1.4 s |
| Input | tap, along the facing/aim vector; assisted cone of 10 degrees on touch and gamepad (server-checked, PROPOSED) |

### 3.3 Patchwork: STATIC SLAM (Coin unlock) - LAUNCH-LOCKED 2026-10-18

An original stitched brute (see §5): heavy, slow, local. Strong when it connects, weak when read.

| Field | Value |
|---|---|
| Cooldown | 9 s (the longest kit) |
| Windup | 0.45 s, the Patchwork plants and slows to 30 percent speed during it; no hit immunity |
| Reach | centered on the body: outer ring radius 7, inner ring radius 3 |
| Impulse / displacement | outer ring LIGHT variant 38 horizontal / 20 vertical, stun 0 (pure displacement); inner ring HEAVY tier (55 / 40, ragdoll 0.75 s) |
| Forced-drop rule | a carrier inside the inner ring (radius 3) drops the pumpkin (heavy tier); a carrier in the outer ring is pushed but keeps it |
| Carrier interaction | `variant`: a carrying Patchwork has windup 0.6 s, outer radius 5, inner radius 2.5, so the brute cannot slam and carry at full strength |
| Counterplay | the 0.45 s windup is the longest and loudest in the roster; Dash out of radius 7 (or inside 3 only if you carry nothing); a Patchwork that slams empty air is helpless for 9 s; Mummy and Scarecrow slows punish the long windup |
| Telegraph | arm raise, stitches pull taut, a ring decal grows at radius 7 with a brighter core at radius 3; static sparks (amber, not white strobes) at the hit |
| Input | tap; no aim needed (radial), which keeps it the easiest heavy kit on touch |

### 3.4 Scarecrow: CROW SCATTER (Coin unlock) - LAUNCH-LOCKED 2026-10-18

A flock that settles into a lingering patch. Area and directional pressure through slowness and clutter. No blindness, no screen overlay.

| Field | Value |
|---|---|
| Cooldown | 9 s |
| Windup | 0.3 s (arms spread, a caw) |
| Reach | flock flies 14 studs along the aim vector (0.35 s at 40 studs/s) and settles into a circle of radius 6 |
| Zone | lasts 2.5 s; monsters inside move x0.75 (about 12 studs/s) and Dash travels x0.75 (about 9.5 studs); the Scarecrow is immune; crows stay below knee height and never draw over the camera |
| Impulse / displacement | none; the flock pushes nobody |
| Forced-drop rule | none; a loose pumpkin inside the zone has its grab range cut from 7 to 5 studs for everyone except the Scarecrow (clutter), which is the objective pressure |
| Carrier interaction | `normal`; a carrying Scarecrow may place the zone to cover its own retreat |
| Counterplay | the zone is visible 0.3 s before it exists and is a fixed circle; go around it, Dash through it at reduced range, or bait the placement; a 2.5 s lifetime against a 9 s cooldown means it cannot be everywhere |
| Telegraph | a ground ring grows during the windup at the placement point; crows are painted shapes with carved-light eyes, readable at 60 percent opacity |
| Input | tap, along the aim vector; fixed distance (no range slider), so no extra control on any platform |

### 3.5 Gargoyle: STONE DROP (Coin unlock) - LAUNCH-LOCKED 2026-10-18

A controlled vertical reposition that ends in a landing shockwave. Mostly up and down, never a horizontal lunge.

| Field | Value |
|---|---|
| Cooldown | 8 s, starts on landing |
| Windup | 0.25 s wing-flare crouch |
| Reach | rises about 12 studs over 0.45 s (apex held 0.2 s), horizontal air drift limited to 10 studs/s steering (about 8 studs total); drops in 0.25 s |
| Dive | a second press dives early; otherwise it dives automatically at 0.9 s total airtime |
| Airborne rule | above 6 studs the Gargoyle is out of Dash/Pounce reach (`Pounce.inReach` uses a 6 stud vertical limit) but can be hit by thrown pumpkins; Grab and Throw are locked while airborne |
| Landing | outer ring radius 5: LIGHT 30 horizontal / 12 vertical displacement, no stun; inner "landed on" ring radius 2: HEAVY tier |
| Forced-drop rule | only a carrier inside radius 2 of the landing point drops (heavy); the shockwave around it merely moves people |
| Carrier interaction | `variant`: a carrying Gargoyle rises about 8 studs, lands with outer radius 3.5 and no heavy ring |
| Counterplay | a landing ring decal appears under the Gargoyle's target point the moment the dive begins (0.25 s of warning) and tracks the 10 studs/s steer; step out of radius 5; it is slow to chain (8 s) and committed in the air |
| Telegraph | wing flare, stone dust on takeoff, a shadow-ring decal on the ground, a heavy bell sound on landing |
| Input | tap to leap, tap again to dive; stick steers in the air; same `Attack` slot on every platform |

### 3.6 Slime: SLUDGE SLIDE (Coin unlock) - LAUNCH-LOCKED 2026-10-18

A fast, low, steerable slide that leaves a sticky trail and a clumsy recovery.

| Field | Value |
|---|---|
| Cooldown | 7 s |
| Windup | none (the squash is the animation, 0 s gameplay delay) |
| Reach | 55 studs/s x 0.5 s = about 27 studs, steerable at up to 100 degrees/s |
| Trail | puddles stay 1.5 s; non-Slime monsters standing in them move x0.8; the Slime ignores them |
| Recovery | 0.3 s at x0.6 speed after the slide ("wobble"); Grab/Throw locked during the slide |
| Impulse / displacement | none; no push, no hit |
| Dodge frames | none: the Slime is hit normally while sliding |
| Forced-drop rule | none |
| Carrier interaction | `normal`: a carrier can slide, but ends the slide in the 0.3 s wobble, which is the carrier's risk window |
| Counterplay | a Slime is hittable the whole time, so the best answer is a well-timed Dash or Pounce on the wobble; trail puddles are visible and short-lived; the steering cap makes the path a gentle curve, not a dodge |
| Telegraph | the body squashes flat, then a glossy ribbon trails; a wet "slurp" cue; puddles are teal-amber painted decals |
| Input | tap; direction from stick or aim; stick steers during the slide |

## 4. Comparison matrix (1-5, higher is better for the kit)

Columns: **Mob**ility, **Obj**ective pressure, **FD** forced-drop potential, **Esc**ape, **Area** control, **Ease** of use, **Skill** ceiling, **Cnt** counterplay (5 = the kit is easy for opponents to answer and read, so a 5 is a fairness property, not a power), **CD** cooldown (5 = shortest/most frequent), **Read** visual readability.

| Monster | Mob | Obj | FD | Esc | Area | Ease | Skill | Cnt | CD | Read | Sum |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Werewolf (Pounce) | 4 | 4 | 5 | 2 | 1 | 3 | 4 | 4 | 2 | 4 | **33** |
| Witch (Hex Gust) | 1 | 3 | 2 | 3 | 5 | 4 | 3 | 4 | 3 | 4 | **32** |
| Ghost (Phase Glide) | 4 | 3 | 1 | 5 | 1 | 4 | 4 | 3 | 3 | 3 | **31** |
| Skeleton (Rattle Apart) | 1 | 3 | 2 | 5 | 4 | 4 | 3 | 3 | 2 | 4 | **31** |
| Vampire (Bat Burst) | 3 | 2 | 1 | 4 | 1 | 3 | 5 | 4 | 3 | 4 | **30** |
| Mummy (Tangle Wrap) | 1 | 4 | 2 | 2 | 3 | 4 | 4 | 5 | 2 | 4 | **31** |
| Patchwork (Static Slam) | 1 | 4 | 5 | 2 | 3 | 4 | 2 | 4 | 1 | 5 | **31** |
| Scarecrow (Crow Scatter) | 1 | 4 | 1 | 3 | 5 | 4 | 4 | 4 | 1 | 4 | **31** |
| Gargoyle (Stone Drop) | 3 | 3 | 3 | 3 | 3 | 3 | 4 | 4 | 2 | 4 | **32** |
| Slime (Sludge Slide) | 5 | 2 | 1 | 3 | 3 | 4 | 4 | 4 | 3 | 3 | **32** |

**Sum check (PROPOSED rule).** Every kit sums to 31-33 (mean 31.5). The rule: no kit may fall outside 30-34, and no kit may score 5 in more than two categories. Both hold (Werewolf: FD 5 only; Witch: Area 5 only; Ghost: Esc 5 only; Skeleton: Esc 5 only; Vampire: Skill 5 only; Mummy: Cnt 5 only; Patchwork: FD 5, Read 5; Scarecrow: Area 5 only; Gargoyle: none; Slime: Mob 5 only). Column leaders are all different monsters: Mobility Slime, Objective Werewolf/Mummy/Patchwork/Scarecrow (tied at 4), Forced drops Werewolf/Patchwork (5, and Patchwork pays 9 s plus a 0.45 s windup), Escape Ghost/Skeleton, Area Witch/Scarecrow, Ease several, Skill Vampire, Counterplay Mummy, Cooldown shortest Witch/Ghost/Vampire/Slime, Readability Patchwork.

The ratings are a design judgement used to catch lopsided kits early; they are not simulation output. The two low rows to watch in playtest are Patchwork's Skill 2 (the kit may feel too easy to use) and Scarecrow's Escape 3 (the zone is the only retreat tool).

## 5. No two kits duplicate

### 5.1 Fingerprints

Each kit is described by eight fields. Two kits "duplicate" when they agree on most of them and an opponent cannot tell the answer apart. The distance is the number of fields that differ.

| Kit | Shape | Subject | Primary effect | Hit tier | Immunity | Carrier rule | Time shape | Input shape |
|---|---|---|---|---|---|---|---|---|
| Pounce | lunge line | others | displace | heavy | none | variant | short | tap + aim |
| Hex Gust | cone | others | displace + pumpkin nudge | light | none | normal | instant | tap + aim |
| Phase Glide | glide line | self | move | none | light-immune 0.6 s | normal (fuse x2) | short | tap + move |
| Rattle Apart | self circle | self | shove | light | light-immune 0.5 s | drops pumpkin | short | tap |
| Bat Burst | arc vault + low cut | self | move | none | 0.45 s airborne dodge (+0.1 s cut) | normal | short, 2-step | tap x2 + move |
| Tangle Wrap | projectile line | others | slow + pull | none | none | normal | lingering 1.4 s | tap + aim |
| Static Slam | self circle (2 rings) | others | displace | mixed | none | variant | long windup | tap |
| Crow Scatter | placed zone | ground | slow + grab-range cut | none | none | normal | lingering 2.5 s | tap + aim |
| Stone Drop | vertical arc | self, then others | move + displace | mixed | airborne | variant | long | tap x2 + move |
| Sludge Slide | steerable slide + trail | self + ground | move + slow | none | none | normal | short + recovery | tap + move |

Minimum pairwise distance over all 45 pairs is **3** (Ghost/Vampire and Mummy/Scarecrow); no pair is closer. Those two pairs and the three the owner flagged are argued below. This is a structured argument that finds near-duplicates on paper; whether players *feel* them as distinct is a playtest question.

### 5.2 The risky pairs

**Vampire vs Ghost** (both evasive movement)

| Dimension | Ghost: Phase Glide (LIVE) | Vampire: Bat Burst (PROPOSED) |
|---|---|---|
| Geometry | one straight glide, 21 studs | a 12 stud parabolic vault (apex 6.5), then an optional 6 stud low cut; 18 studs max |
| Time | 0.6 s continuous | 0.45 s in the air, 0.15 s settle, a decision window up to 0.7 s, then 0.1 s |
| Hit immunity | light hits for the full 0.6 s | light hits only while airborne (0.45 s) and during the cut (0.1 s) |
| Carrier cost | fuse heats x2 while phased | no fuse change; Grab/Throw locked in the air and the 0.15 s settle |
| Skill | commit and go | reading the chaser, then picking hop 2 |
| Cooldown | 6 s | 7 s |
| Answer | wait it out, heavy hit | bait hop 2, Dash after it, heavy hit |
| Steering | direction locked at the press in code | direction locked at the press |
| Verdict | a straight, safe line out | a leap over the crowd, a risky decision; different role (Ghost escapes, Vampire repositions and feints) |

**Vampire vs Dash** (the owner rejected a first version that measured as a Dash with immunity: 12.45 studs against 12.6)

| Dimension | Dash (LIVE) | Vampire: Bat Burst vault (PROPOSED) |
|---|---|---|
| Shape | a flat ground burst | a parabola: apex 6.5 studs, off the ground |
| Distance | 12.6 studs | 12 studs |
| Time | 0.18 s | 0.45 s in the air |
| Horizontal speed | 70 studs/s | a steady 26.7 studs/s |
| Over bodies | stays on the ground and can hit them | passes over them; this is what lets a surrounded carrier escape |
| Immunity | none | light hits only, while airborne |
| Cost | 1.2 s cooldown | 7 s cooldown plus a 0.15 s landing settle (no Dash or Grab) |
| Map | stopped by walls | stopped by walls (then drops), ends its climb at ceilings, lands on the real ground |
| Verdict | the everyday shove-and-reposition | a rare, committed escape over a crowd; not an upgraded Dash |

**Slime vs Ghost** (both fast, no attack)

| Dimension | Ghost | Slime: Sludge Slide (PROPOSED) |
|---|---|---|
| Reach | 21 studs | 27 studs |
| Steering | none after launch | up to 100 degrees/s, gentle curve |
| Immunity | light-immune | none, fully hittable |
| Side effect | fuse x2 on a carrier | trail slows rivals x0.8 for 1.5 s |
| Ending | clean | 0.3 s wobble at x0.6 speed |
| Carrier risk | fuse heat | the wobble |
| Role | safe escape | aggressive reposition and lane denial |
| Verdict | the Ghost is safe and short; the Slime is farther, steerable and exposed. They cannot substitute for each other. |

**Gargoyle vs Werewolf** (both are one big committed move)

| Dimension | Werewolf: Pounce (LIVE) | Gargoyle: Stone Drop (PROPOSED) |
|---|---|---|
| Axis | horizontal, about 26 studs | vertical, about 12 studs up, about 8 studs of drift |
| Hit | one target, HEAVY 55/40, aimed at a body | area, LIGHT 30/12 in radius 5; HEAVY only within radius 2 |
| Reaction time for the victim | 0.15 s | 0.25 s plus a ground ring for 0.25 s on landing |
| Dodge by the user | none | out of Dash/Pounce reach while above 6 studs |
| Carrier rule | variant: 8 studs, light | variant: smaller hop, no heavy ring |
| Cooldown | 7 s | 8 s |
| Answer | sidestep a line | leave a circle; the circle follows the stick slowly |
| Verdict | Pounce is a chase tool that picks a victim; Stone Drop is a position tool that picks a spot. The Gargoyle's drop pressure is deliberately a fraction of the Werewolf's. |

**Patchwork vs Skeleton** (both radial, both shove)

| Dimension | Skeleton: Rattle Apart (LIVE) | Patchwork: Static Slam (PROPOSED) |
|---|---|---|
| Intent | defensive: collapse, ignore light hits, shove on return | offensive: wind up, then slam |
| Windup | none | 0.45 s, user slowed to 30 percent, no immunity |
| Radius | 8, one ring | 7 outer + 3 inner |
| Hit tier | LIGHT | LIGHT outer, HEAVY inner |
| Forced drop | none | inner ring on a carrier |
| User risk | drops its own pumpkin | stuck in a long windup, 9 s cooldown |
| Immunity | light-immune 0.5 s | none |
| Counter | stay out of radius 8 | Dash out of radius 7; slow it during the windup |
| Verdict | one is a panic button, the other is a committed strike; opposite risk profiles. |

**Scarecrow vs Witch** (both area pressure in front of the monster)

| Dimension | Witch: Hex Gust (LIVE) | Scarecrow: Crow Scatter (PROPOSED) |
|---|---|---|
| Shape | instant cone, 12 studs, 60 degrees | circle radius 6, placed 14 studs ahead, lasts 2.5 s |
| Effect on monsters | light shove 45/15 | none to position; slow x0.75 and Dash range x0.75 |
| Effect on the pumpkin | nudges a loose pumpkin 40/12 | cuts grab range 7 -> 5 for everyone but the owner |
| Timing | resolves once | persists, so it shapes a lane |
| Cooldown | 6 s | 9 s |
| Answer | leave a cone | walk around a visible circle |
| Verdict | the Witch moves bodies and a pumpkin once; the Scarecrow shapes the next 2.5 s of a lane and moves nobody. |

**Extra watch pairs.** *Mummy vs Scarecrow* (both slow): the Mummy tags one moving monster for 1.4 s and caps a carrier's throw; the Scarecrow sits on the ground, hits everyone who enters, and shrinks grab range. *Gargoyle vs Patchwork* (both have a landing/slam ring): the Gargoyle's heavy ring is radius 2 against Patchwork's 3, with a lighter 30/12 outer push, no windup on the user's body (it is airborne), and a vertical identity.

## 6. Art direction and personality notes (new six)

Direction: **Crooked & Candlelit**. Painted collectible, carved-light eyes, the Curl motif, moonlit plum and teal with a warm candle-amber accent, cute/creepy about 70/30, no gore, no realistic horror. Every monster shares the frozen R15 gameplay body; the silhouette is skin, mesh and animation (Blender-authored, never code-built, per the project art rule).

### Vampire: "The Velvet Flicker"

- **Fantasy and silhouette:** a theatrical, slightly-too-tall noble with a swept cape that curls into a bat-wing scallop; a pointed widow's-peak curl on the forehead; carved-light eyes in amber; a candle-stub collar. Reads at distance as a fan of curled wing points.
- **Pumpkin-carry risk:** the cape swing hides the carried pumpkin if the carry offset collides with the cape; keep the pumpkin silhouette above the shoulder line (carry offset 4.5 studs) and pin the cape back in the carry animation. Hopping with a lit fuse means the pumpkin glow must stay readable mid-hop.
- **Door reveal:** the door opens a crack, a bat shape flits out, then the Vampire steps in with a flourish and a deliberate bow, caught checking its own reflection in a candle. Sly, dramatic, a little vain.

### Mummy: "The Unwound"

- **Fantasy and silhouette:** a round, soft, ribbon-wrapped figure with a loose bandage tail that curls (the Curl motif made literal); one visible eye socket lit by a candle ember; layered linen in cream with plum shadow. The longest loose strip is the readability anchor for the Wrap.
- **Pumpkin-carry risk:** loose bandage ends can clip the pumpkin and the carry attachment (`SpikeCarry`); the tail needs a tuck-in variant while carrying, and a wrapped carrier should show linen on the pumpkin arm, not over the pumpkin.
- **Door reveal:** the door opens on a bundle of linen that slowly unspools itself and ties a bow; the Mummy peeks, shy and apologetic, and trips over its own tail. Gentle, clumsy, endearing.

### Patchwork: "Old Stitch"

- **Fantasy and silhouette:** an original stitched brute assembled from mismatched quilt panels, buttons and rope seams, with a lopsided grin and one big, one small carved-light eye. It must NOT read as Frankenstein's monster: no flat head, no neck bolts, no green skin, no lab motif. Think a storybook rag-quilt giant, heavy shoulders, stubby legs, seams that glow warm amber when it slams.
- **Pumpkin-carry risk:** broad shoulders and big hands cover a carried pumpkin; the carry pose must hold it high and in front, and its slam arm raise must not hide the pumpkin glow. The carrier variant (longer windup) needs a visibly "heavy" carry animation so the cost reads.
- **Door reveal:** the door creaks, then stalls on a shoulder that is too wide; a patched hand pushes it open and a shy giant ducks through, proudly showing a freshly sewn-on button.

### Scarecrow: "Gentleman Tatters"

- **Fantasy and silhouette:** a gangly pole-and-straw figure in a patched coat, a crooked wide-brimmed hat, a pumpkin-stalk curl for the nose; carved-light eyes like stitched Xs of amber light. A stalk of straw frays from each cuff, and a few painted crows perch as part of the model (readable shapes, not clutter).
- **Pumpkin-carry risk:** the wide hat brim and straw cuffs overlap the carried pumpkin; the hat should tilt back and the straw cuffs tuck during carry. Crow shapes must never obscure the pumpkin or the camera.
- **Door reveal:** a crow lands on the door handle, tips its hat, and the Scarecrow unfolds from the doorway like a rickety ladder, scattering a few straw bits that curl into the Curl motif.

### Gargoyle: "Grumble Perch"

- **Fantasy and silhouette:** a squat, chunky stone creature with folded wings, a wide mouth, tiny horns and big round feet; a mossy cap of plum-teal stone with candle-amber cracks. Reads from the sky as a wing-spread diamond. Cute-grumpy, 70/30.
- **Pumpkin-carry risk:** wings are wide, so the carried pumpkin must sit between the wing roots; in the air the pumpkin must stay visible below the wing flap. The stone mass makes it look heavy, so the variant hop (about 8 studs) should read as visibly labored.
- **Door reveal:** the door opens on an apparently ordinary stone statue; one eye flashes amber, it shakes off a layer of dust and hops down with a thud that rattles the door frame. Sleepy, grumpy, then proud.

### Slime: "Gloop Gobbet"

- **Fantasy and silhouette:** a glossy, translucent teal blob with a single curl of goo on top (the Curl motif), two big carved-light eyes in amber, tiny stubby arms formed from the body. Cuteness 80/20; the silhouette is a low rounded dome that flattens when it slides.
- **Pumpkin-carry risk:** a translucent body reveals the carried pumpkin through it, which is a feature (the pumpkin glow shows inside), but the pumpkin can z-fight or clip with the dome mesh; the carry pose should hold the pumpkin on top of the goo curl, and the wobble recovery must not jostle it visually into the body.
- **Door reveal:** a puddle slides under the door, rises into a dome, wobbles, then blinks one eye at a time; it deposits a lost button from somewhere in its body. Playful, curious, a bit messy (no gore, no slime-on-camera effects).

## 7. Which numbers are PROPOSED

Everything in §3.1-3.6 and the matrix ratings in §4 are PROPOSED. The numbers that most need the first playtest, in order:

1. Patchwork inner heavy radius 3 and windup 0.45 s (is the forced drop too easy or too rare in a 16-player crowd?).
2. Gargoyle airtime 0.9 s and the radius 2 heavy ring (is it too safe in the air?).
3. Vampire vault: 12 studs, apex 6.5, airtime 0.45 s, settle 0.15 s (does it read as a leap and feel distinct from Dash, which is 12.6 studs on a 1.2 s cooldown, and is the arc height right?).
4. Mummy slow x0.65 for 1.4 s and the 0.4 throw cap (does the throw cap matter, or is the slow doing all the work?).
5. Scarecrow zone 2.5 s and grab-range cut 7 -> 5 (does the zone win loose-pumpkin fights too easily?).
6. Slime trail slow x0.8 and recovery x0.6 for 0.3 s (is the slide too safe, or is the recovery punished too hard?).

The existing four are LIVE values and stay unchanged by this document. Nothing here adds a stat, a health value or an elimination.

## 8. Implementation notes for later (not done)

- Each kit is an `AttackCatalog` entry with a `behavior` module (`BatBurst`, `TangleWrap`, `StaticSlam`, `CrowScatter`, `StoneDrop`, `SludgeSlide`); the `MonsterCatalog` entries for monsters 5-10 use `status = "comingSoon"` until the kit, skin and presentation exist, so the selection grid shows them as teasers.
- The carrier rules reuse the existing `normal` / `variant` / `dropsPumpkin` values; Tangle Wrap's throw cap and Crow Scatter's grab-range cut are new objective hooks and need a spec in `Gameplay` that proves they apply only while the effect is active.
- Server validation: the client sends only the press and the aim; distances, windups, cooldowns, radii and tiers are server-owned, as with the four LIVE kits.
