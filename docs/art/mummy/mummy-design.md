# Mummy design sheet: "The Unwound"

- **Status:** STAGE 1 only (design, ability, greybox blockout, review). No final Blender model, no rig, no skin, no upload, no player-facing exposure. The Mummy is gated and disabled (section 9).
- **Governing docs:** `docs/art/art-bible.md` (CROOKED & CANDLELIT, section 17 authored-mesh rule), `docs/art/rig-contract.md`, `docs/design/LAUNCH_ROSTER_KIT_MATRIX.md` (sections 3.2, 5.2, 6). Template followed: `docs/art/vampire/vampire-design.md` and `vampire-production.md`.
- **Blockout:** `tools/blender/mummy/blockout.py` (background Blender only); source `art/blender/mummy/Mummy_Blockout.blend`; renders in `docs/art/mummy/`. The blockout is explicitly NOT production art: primitives, about 20k triangles, no topology, UVs or rig.
- **Review sheet for the owner:** `docs/art/mummy/mummy-review.md`.

## 1. Fantasy and personality

A shy, apologetic bundle of linen from the attic of the crooked house: it is mostly bandage, a little creature, and it is forever tripping over its own loose end. It is not a menacing tomb horror and not a generic bandaged zombie: it never reaches out with stiff arms, it never groans. It is a collectible figure of someone who wound themselves up too tight and is trying very hard to be helpful.

- **Adjectives:** soft, clumsy, tangled.
- **Hook:** "It never means to snag you."
- Cute/creepy 80/20: the cute is the round soft mass, the stubby feet, the single shy ember eye and the trailing tail; the creep is the one covered eye and the way a bandage end moves by itself.

## 2. Roster-kit role (kit matrix section 3.2)

**Tagger / slower.** The only launch kit whose whole effect is a timed status on SOMEONE ELSE's movement. It does not move its own body, hits nobody, drops nothing and grants no dodge frames. It trades distance and speed for spacing and a denied heavy throw. Coin unlock (600 Coins, Level 5), like the Vampire; pricing and the store gate are out of scope for stage 1.

## 3. Silhouette rules

Distinct from the five existing monsters at gameplay distance (lineup: `mummy_lineup_front.png`, `mummy_lineup_front_64px.png`).

1. **Squat, wide, round-bottomed.** Ghost is a teardrop with no legs, the Werewolf is a hunched fur mass, the Witch is a tall cone, the Skeleton is a skull on a barrel, the Vampire is tall with a cape. The Mummy is the only low, heavy barrel on two short wide feet.
2. **A flat-topped, flared head.** Every other monster has a round, pointed or eared head. The headcloth is a wide trapezoid with a flat top: the unique 64 px read. (Direction C; A and B do not have it, see section 5.)
3. **One long loose tail with a Curl** behind the body, readable from the side and 3/4, and one short bandage end looping at a shoulder (front-view read). One to three Curls total (art bible).
4. **No outstretched arms, no stiff walk, no lurch.** Arms hang forward and slightly out like a toddler's; this is what keeps it off the generic-zombie shelf.
5. **One lean, one asymmetry** (loose end on one side only, one eye covered, a verdigris bead off-center).
6. **Chunky, not noodle.** Limbs at least as thick as the hull implies; mitten hands and feet.
7. **Not the Skeleton's white.** Linen is tea-dyed ochre, not bone-cream; the Skeleton owns bone.

## 4. Proportions versus the rig contract

Blender: 1 BU = 1 stud, faces -Y, origin on the ground under the root. Carry point (0, -1.5, 8.69), reserved radius 1.75. Measured by the blockout script (all three directions pass every limit):

| Rule | Limit | A (Spool) | B (Bow Bundle) | C (Headcloth) |
|---|---|---|---|---|
| Front reach | y >= -1.76 | -1.70 | -1.60 | -1.57 |
| Width | 1.79 to 6.31 | 5.77 | 5.77 | 5.77 |
| Height | <= 8.19 | 6.98 | 6.65 | 6.82 |
| Carry clearance | >= 1.75 | 2.10 | 2.45 | 2.14 |
| Ground contact | within 1 stud | -0.03 | -0.03 | -0.03 |

Existing monsters, measured the same way: Ghost 6.15, Werewolf 5.43, Witch 6.98, Skeleton 6.01, Vampire 6.84 tall. Production target for the Mummy: height 6.0 to 6.4 (shorter than the Vampire and Witch so the flat headcloth is the top of the lineup's low end), body mass about 3.4 wide, ears none. The 5.77 width includes the shoulder streamer; the body itself is about 3.9. The blockout is about 20k triangles because it is stacked ellipsoids; the base skin budget is 6,000.

## 5. Three concept directions

Renders: `mummy_{A,B,C}_{front,side,back,34}.png`, `mummy_contact_sheet.png`, `mummy_{A,B,C}_carry_{front,side}.png`.

| | A: Spool | B: Bow Bundle | C: Headcloth |
|---|---|---|---|
| Idea | bobbin torso with two flange discs, yarn-ball head | lumpy egg with a bandage bow under the chin | squat barrel, flat-topped flared headcloth, lappets |
| Unique 64 px read | the flange discs (a wide-narrow-wide stack) | the bow band across the chest | the trapezoid head and flat top |
| Risk | reads as a robot or a toy; discs are fragile in animation and clip the carried pumpkin arm | reads as a plain round blob (close to the Ghost's mass); the bow is a small detail | reads as a bucket or box unless the headcloth is softened and the lappets drape; the Egyptian headcloth must stay a storybook shape, not a costume |
| Wrap-readability | tail + shoulder streamer | tail + shoulder streamer | tail + shoulder streamer |
| Carry | clearance 2.10 | clearance 2.45 | clearance 2.14 (top of headcloth z 6.8, 1.9 below the carry sphere) |

**Recommendation: C (Headcloth), with the tail and shoulder-streamer Curls from all three.** It is the only direction whose head is a different SHAPE from every existing monster (the lineup shows A and B differing only by body detail from the round Ghost and Skeleton heads), it needs no tiny detail to read at phone size, and a headcloth says "mummy" to a child without making it a bandaged zombie. Honest weakness seen in the renders: the blockout headcloth looks like a plain bucket; production must give it a softened crown, draped lappets and a slight lean, and the covered-eye bump looks goofy as two balls (production eye is one ember in a carved slit, the other eye just a linen fold). The tail currently reads as a thick bent arm from the side; production makes it a flat ribbon with a visible spiral.

## 6. Palette (provisional, CROOKED & CANDLELIT)

The runtime UI is Midnight Paper & Ink (ink-plum surfaces, bone-cream text); the Mummy's card art and skin use these values so it sits on those surfaces.

| Role | Hex | Notes |
|---|---|---|
| Linen, tea-dyed | `#D9BE8C` | the 60 percent mass; warmer and darker than the Skeleton's bone |
| Plum-brown wrap bands and shadow | `#6B4A5E` | the 30 percent; wrap grooves read as plum, never black |
| Ink-plum | `#2A1B33` | face slit, mitten hands, gaps |
| Carved-light ember eye | `#FFB347` | one eye, emissive, small area |
| Verdigris bead / scarab | `#3E8E8A` | the 10 percent accent, off-center |

No red (Pounce), magenta (Hex Gust), yellow-signal (Rattle Apart), cyan (Phase Glide) or pumpkin orange (objective). The wrap telegraph on a target uses the linen and plum palette, never a saturated signal colour.

## 7. Materials, face and eyes

Painted-vinyl linen: hand-painted gradient, baked large-form shading, wrap grooves as carved lines with a plum shadow; restrained normals; no fabric noise, no photo texture, no gore. Max two surfaces (body, headcloth/accents). One carved-light ember eye in a dark slit, the other covered by a fold; the mouth is hidden. Lid control through an `X_Lid` bone or a texture swap.

## 8. Ability: TANGLE WRAP

### 8.1 Intent

A bandage line that snags one monster. It is spacing and disruption, never a stun: a short, readable, dodgeable throw whose reward is a 1.4 s slow and the loss of the target's heavy throw. It is deliberately the weakest kit at deciding a chase and the only one that answers a carrier's big throw without touching their pumpkin.

### 8.2 Proposed values (all PROPOSED; need a playtest)

Implemented as `src/shared/Gameplay/AttackBehaviors/TangleWrap.luau`, catalog id `tangle_wrap` in `AttackCatalog`, headless specs in `tests/TangleWrap.spec.luau`.

| Tunable | Value | Meaning |
|---|---|---|
| `COOLDOWN` | 8 s | from the press (longer than any other kit but Rattle Apart's equal 8) |
| `WINDUP` | 0.25 s | an arm unwinds the bandage; Dash locked; a hit, stun or ragdoll CANCELS the throw (cooldown spent) |
| `SPEED` x `RANGE` | 55 studs/s x 15 studs | about 0.27 s of flight; direction locked at the press (camera aim; no steering) |
| `WIDTH` | 3 studs | first eligible body inside the line is wrapped; `REACH_UP` 6 studs vertical |
| `WRAP_DURATION` | 1.4 s | the slow and the throw cap last this long |
| `SLOW_MULT` | 0.65 | walk 16 -> 10.4 studs/s: 7.84 studs lost over the wrap |
| `THROW_CAP` | 0.4 | a wrapped carrier cannot release a throw charge above 0.4 (heavy throws need 0.6) |
| `REWRAP_GRACE` | 1 s | after a wrap ends no one can wrap that target again (stops several Mummies chain-slowing one player) |
| Carrier rule | `normal` | the Mummy may use it carrying and keeps full speed |

Changes from the kit matrix (3.2): the 12 studs/s pull toward the Mummy is DROPPED. Either it overrides the target's steering for 0.15 s (breaking "the target keeps full steering") or it is an additive velocity whose engine behaviour cannot be verified headless; revisit in Studio at stage 2. A `REWRAP_GRACE` and a windup-cancel rule are added.

### 8.3 What it does and does not do

- Moves nobody, hits nobody: no Knockback, no hit event, no stun, no ragdoll, no forced drop, no score. The specs prove the target's `hStart`, `kEnd`, `stunEnd`, `ragEnd` stay 0 and the pumpkin holder is unchanged.
- Passes through intangible bodies: a Phase Glide, a Bat Burst vault, a Rattle Apart collapse or a ragdoll is not wrapped and the line flies on (the Mummy is not a hard counter to the evasion kits).
- Stopped by walls (engine ray under the character collision group; Studio-verified at stage 2) and by the first eligible body.
- Server authority: the client sends only "Attack pressed" plus its aim. The server keeps the bandage in flight, clamps range, speed, width, windup and cooldown from the catalog, and writes the wrap onto the victim (`twEnd`, `twMult`, `twCap`, `twFree`). The slow and the throw cap are read by the replicated simulation on both sides, so the victim predicts them without a correction.

### 8.4 Non-overlap (numbers)

| Kit | Self displacement | Window | Immunity | Hit tier | Cooldown | Effect on others |
|---|---|---|---|---|---|---|
| Dash (everyone) | 70 x 0.18 = 12.6 studs | 0.18 s | none | none (a Dash hit exists) | 1.2 s | shove on contact |
| Pounce | 75 x 0.35 = 26.25 studs, 0.15 s windup | 0.35 s | none | HEAVY 55/40, ragdoll | 7 s | forced drop on a carrier |
| Hex Gust | none | cone 12 studs, 0.2 s windup | none | LIGHT 45/15 | 6 s | shove + pumpkin nudge |
| Phase Glide | 35 x 0.6 = 21 studs | 0.6 s | light hits, 0.6 s | none | 6 s | none |
| Rattle Apart | none (in place) | 0.5 s | light hits, 0.5 s | LIGHT shove radius 8 | 8 s | shove on reassembly |
| Bat Burst | 12 studs arc (+6 cut), apex 6.5 | 0.45 s air | light hits, 0.45 s (+0.1 s) | none | 7 s | none |
| **Tangle Wrap** | **none** | 0.25 s windup, 0.27 s flight | **none** | **none (below a light hit)** | **8 s** | **speed x0.65 for 1.4 s (7.84 studs lost) + throw cap 0.4** |

Why it is not a duplicate: five kits change a body's position or give the user dodge frames; the only kits that act on others (Pounce, Hex Gust, Rattle Apart) do it with an impulse. Tangle Wrap is the only one with zero self displacement, zero immunity, zero impulse and a lingering status on another player. Its 7.84 studs of lost speed is below one Dash (12.6) and a third of a Pounce (26.25), and any Dash cancels it at the price of the 1.2 s Dash cooldown. Closest on paper: Scarecrow's Crow Scatter (kit matrix 5.2), a placed zone with a different shape, subject and timing.

### 8.5 Counterplay and fairness

- Step out of the 3 stud line; the bandage is slow enough (0.27 s) to read and sidestep; it flies on past intangible bodies; the first body in the line takes it (a rival can shield you).
- Hit it in the 0.25 s windup (any light or heavy hit, Dash included) and the throw is lost.
- Dash breaks the wrap at once (price: the 1.2 s Dash cooldown); a grace of 1 s after the wrap prevents chaining.
- The wrap never stops you jumping, steering, Grabbing or Dashing; it never drops your pumpkin; a wrapped carrier can still make a light throw (0.4) or Dash.
- No pay-to-win: skins, VFX and crate items never change a number (`CRATE_AND_COSMETICS_RULES` section 5); the kit is Coin-unlocked and Coins are also earned; no stat, health or elimination exists.
- Accessibility: the Mummy's aim is the camera/stick like Phase Glide; the touch/gamepad aim assist (10 degree cone in the matrix) is NOT implemented in stage 1 and is a stage-2 decision.
- Server cost: at most one bandage per Mummy (cooldown 8 s, flight 0.27 s); each tick tests the other actors (at most 15) plus one ray.

## 9. How it is gated (fail closed)

- `Flags/DevTestGate.mummyTest()`: the Vampire's rule (Studio AND an unpublished or private-dev place AND the opt-in attribute `SS_MummyTest` on ReplicatedStorage). No project file sets `SS_MummyTest`. `FeatureFlags.resolve` forces `mummyTest` to that answer, so no live config, override or client can turn it on.
- `AttackCatalog` `tangle_wrap` carries `featureFlag = "mummyTest"`; `Loadout` rejects it while the flag is off.
- `MonsterCatalog` `mummy` is `status = "disabled"`, `devOnly = true`, `featureFlag = "mummyTest"`: it is never in `playable()`, the roster, Locker, Monster Select or the store, even if the gate were opened. It has no default skin and no presentation. The store now refuses to sell it (it was previously sellable by catalog data only while `launchStore` is off; `tests/LaunchStore.spec.luau` uses Patchwork as its representative coin monster and asserts the Mummy is absent).
- The simulation itself (`TangleWrap`, the walk-speed and throw-cap hooks) is data-driven and inert for every body without a `twEnd` attribute; nothing sets that attribute except a Mummy's bandage.

## 10. Carry crown socket plan

The carried pumpkin sits above and slightly in front of the head (carry point 4.5 studs above the root, clearance radius 1.75).
- The headcloth top must stay at z <= 6.8 and inside y -1.0..+1.0 so the nearest vertex is >= 1.9 from the carry point (blockout C: 2.14).
- In the carry and charged-throw poses the shoulder streamer and the tail tuck in (rest-pose-safe `X_` bones at stiffness) so no linen crosses the carry volume; the arms raise with mitten hands, no loose ends on the forearms.
- A wrapped carrier shows candlelit linen coils on the pumpkin ARM, never over the pumpkin or the face; the wrap telegraph must not hide the pumpkin glow.
- The crown socket is the headcloth's flat top: a flat, level surface the pumpkin visually rests above with a 1-stud gap (the gameplay carry point is unchanged).

## 11. Animation list

| Clip | Notes |
|---|---|
| Idle | slow roll side to side; the loose tail drifts and curls and uncurls; the covered eye twitches |
| Run | short, quick, waddling steps; the tail streams behind; arms swing loosely; trips over its own tail once in a while (idle only) |
| Carry | holds the pumpkin high with both mitten hands; tail and streamer tucked; careful, proud |
| Tangle Wrap | 0.25 s windup: the arm unwinds a bandage (gameplay does not wait on the clip); a flick throws it; the bandage tail visible in flight |
| Wrapped (victim) | linen coils on the target's body, unwinding over the 1.4 s; dissolves into cream ribbon curls on a Dash break |
| Monster Select | shy wave, trips over its own tail, recovers |
| READY | ties a bow in its own tail, pleased |
| Top Keepers | a proud wobble on the podium, tail curled into a tidy spiral |
| Mastery reaction | a verdigris bead appears on the sash; the Mummy admires it with its one eye |
| Reveal (door) | a linen bundle unspools itself and ties a bow; the Mummy peeks, apologetic, and trips over its own tail |

## 12. Sound needs (nothing approved or uploaded)

Reuse an approved cue for the throw until the owner approves new audio (`MonsterAudioCues` reuses `Ability_Werewolf` for the Vampire; the Mummy has no entry yet and the gap is documented, not silent). Wanted at stage 2: a paper-soft cloth whip for the throw, a papery snag when the wrap lands, a small unwinding rustle for the wrap's end, a clumsy tripping thump for the reveal, a shy hum motif. Every sound needs owner approval before any upload (`docs/audio/AUDIO_RUNTIME.md`).

## 13. Title proposal

**"The Unwound"** (kept from the kit matrix). Alternates: "The Loose End", "Mind the Tail".
