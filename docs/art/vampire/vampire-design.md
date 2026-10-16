# Vampire design sheet: "The Velvet Flicker"

- **Status:** design plus silhouette blockout round 1 (A/B/C), awaiting art critique. No rig, animation, texture or gameplay work yet.
- **Governing docs:** `docs/art/art-bible.md` (CROOKED & CANDLELIT, section 17 authored-mesh rule), `docs/art/rig-contract.md`, `docs/design/LAUNCH_ROSTER_KIT_MATRIX.md` (section 3.1 and 5.2).
- **Blockout:** `tools/blender/vampire/blockout_vampire.py`, `tools/blender/vampire/review_vampire.py`; source `art/blender/monsters/vampire/explore/SS_Vampire_Blockout.blend`; renders `docs/art/vampire/review/`.

## 1. Fantasy and personality

A weird aristocrat from the crooked house at the end of the lane: too tall, too polite, a little vain, always arriving a beat after the bat that announced it. Not a Dracula. It is a collectible figure of a creature who thinks it is far more elegant than it is.

- **Adjectives:** theatrical, fussy, flickery.
- **Hook:** "It bows before it bites the round."

Cute/creepy 70/30: the cute is the oversized bat ears, the pale round face, the vanity and the curled shoes. The creep is the tall narrow frame, the long fingers and the eyes lit from inside.

## 2. Silhouette rules

1. **Tall, narrow and crooked.** The only launch monster that is taller than wide in a lineup; Ghost is a blob, Werewolf and Skeleton are broad, Witch is a bell with a hat.
2. **Two reads at 64 px:** (a) the large bat ears, (b) one big scalloped cape form (wing, fan or swallowtail). The cape is a secondary shape, never a full cloak; it must never hide the legs or the chest line.
3. **Visible legs.** Ghost has none, Witch has a skirt, Werewolf and Skeleton are short. Long legs and curled shoes are a free differentiator.
4. **No hat, no high-collar-plus-widow's-peak.** Hair is an ink-plum cap with ONE forehead curl (the Curl motif). Collars are small bat-wing flaps at most.
5. **One lean, one asymmetry** (cocked head, one longer cape tip, one bigger ear). Never a symmetric stand-at-attention figure.
6. **Chunky, not noodle.** Limbs are at least as thick as the hull suggests; the blockout's first pass was too thin and was thickened by 35 percent, and the final mesh must go further (rounded vinyl forms, not capsules).

## 3. Proportions versus the rig contract

Blender: 1 BU = 1 stud, faces -Y, origin on the ground under the root. Hull height H 5.46, width W 3.95, carry point (0, -1.5, 8.69) with a reserved radius of 1.75.

| Rule | Limit | Blockout result (A / B / C) |
|---|---|---|
| Front reach | y >= -1.76 | -1.40 / -1.64 / -1.60 |
| Width | 1.79 to 6.31 | 4.95 / 6.13 / 5.05 |
| Height | <= 8.19 | 6.91 / 6.95 / 7.30 |
| Carry clearance | >= 1.75 | 2.28 / 1.95 / 1.93 |
| Ground contact | within 1 stud | 0.00 for all |

Target for the production skin: overall height 6.6 to 7.0 (ears included, taller than the Skeleton 6.0 and Ghost 6.2, level with the Witch's 7.0), head top near the hull's 5.5 to 6.1, body mass 1.8 to 2.0 wide at the chest, ears and cape inside the soft envelope. Base skin budget is 6,000 triangles; the blockout is 5.9k to 10.9k polys, so C's chains must be simplified.

## 4. Palette (provisional)

| Role | Hex | Notes |
|---|---|---|
| Coat, moonlit plum | `#4A2F5E` | the 60 percent mass |
| Cape and lining, teal | `#2E6A75` | secondary 30 percent; cooler value than the coat so the cape separates |
| Skin, moon-lilac | `#CDBFE0` | pale, not white; keeps the face the brightest large value |
| Hair, gloves, shoe toes | `#241733` | ink plum |
| Carved-light eyes | `#FFB347` | amber, small area, emissive |
| Candle accent (clasp, buttons) | `#F2C14E` | candle-yellow, not pumpkin orange |

No red anywhere (Pounce is red and the objective is orange). No lining in blood red; the lining is teal.

## 5. Materials

Satin painted vinyl, hand-painted gradients, baked large-form shading, restrained normals. Coat has a soft plum-to-ink gradient; the cape has a lighter teal rim along the scallop edges for separation against dark ground; gloves and shoes are a slightly glossier ink. No fabric noise, no fur. Texture-driven through `SurfaceAppearance`; max two surfaces.

## 6. Face and eyes

Pale rounded head, small button nose, slightly pointed chin, big bat ears (one taller, one bent). Carved-light eyes: amber slanted slits glowing from dark carved openings, heavier-lidded than the Ghost's, giving a sly half-lidded look; a thin, closed smirk with at most one tiny fang tip (no teeth display, no blood). The eyes carry the expression: lid control through an `X_Lid` bone or texture swaps.

## 7. Signature secondary shapes

- **Cape forms (read at phone size):** one large scalloped bat-wing form per skin, with 3 to 4 pointed lobes and concave edges. The three blockouts try three placements: a fan behind the head (A), one drooping wing off the right arm (B), swallowtail coat-tails curling like wingtips (C).
- **Bat ears:** the second signature, always large, never symmetric.
- **Forehead curl:** one ink swoosh.
- **Curled shoes:** the toe curls up (the Curl motif, C emphasises it).
- Cosmetic bones: `X_Cape_*` chain (3 to 4 bones), `X_EarL/R`, `X_Curl`. All rest-pose-safe: the skin must read with every `X_` bone at rest.

## 8. Animation personality notes

| Clip | Notes |
|---|---|
| Idle | Slow sway, one shoulder higher; checks a gloved fingernail; the cape tips flutter once per few seconds. Ears twitch on a beat offset from the sway. |
| Run | Long strides with a stiff upper body, arms trailing, cape tips streaming back; a light "tiptoe" bounce. Reads as in a hurry but dignified. |
| Carry | Walks tall and proud with the pumpkin held high; the cape is pinned back (rest-pose-safe, cape bones at stiffness) so it never crosses the carry volume. |
| Bat Burst | Anticipation is one frame of wing flare (gameplay does not wait on it); the body smears into a bat cloud along the direction, lands in a flourish pose with the cape snapping closed. Second hop is a sharper cut with a smaller flare. |
| Monster Select | Slow bow with a hand sweep, then a glance at its own reflection in a candle flame. |
| READY | A quick flick of the cape and a self-satisfied nod; eyes brighten. |
| Top Keepers | A showy pose on the podium: chin up, one hand flourished, a single bat flits past. |
| Mastery reaction | Reveals a tiny candle-amber ribbon on the coat; the Vampire tries to look unimpressed and fails (ears perk). |

## 9. Pumpkin-carry risks

- The cape or fan sits behind the shoulders, 1 to 1.5 studs from the carry point's plane, with all cape geometry at y >= +0.6 in the blockout; keep it behind the carry volume in every pose.
- Tall ears reach z 6.9 to 7.3; the carry sphere starts at z 6.94, so ears must stay behind and below. Carry distance to the nearest vertex is 1.93 to 2.28 for the blockout; keep >= 1.75 with the final ears.
- Carry and charged-throw animation raise the arms; wing membranes attached to the arms (variant B) can clip the pumpkin and must be pinned.
- Mid-hop with a lit fuse: the pumpkin glow must remain readable over the bat-cloud effect (cloud is plum and teal, low value contrast to the fuse).
- The pumpkin sits above and slightly in front of the head; the face must not be covered. Tall bat ears frame the pumpkin from behind without obstructing the face in the carry-check renders.

## 10. Reveal personality

Lights dim to ink-plum, one candle flickers; the cape silhouette appears against the door light; a small bat flits out of frame; the Vampire steps in with a flourish; the amber eyes switch on last. Cinematic cues only; gameplay timing is untouched.

## 11. Title proposal

**"The Velvet Flicker"** (kept from the kit matrix). Alternates: "The Curtsy in the Dark", "The Candle-Side Count".

## 12. Ability finalization: BAT BURST

> **Revised 2026-10-16 (PROPOSED): the BAT-ARC VAULT, section 12.5.** Hop 1 is no longer a 72 studs/s ground burst. Measured in Studio it covered 12.45 studs against the Dash's 12.6, so it read as "Dash plus light-hit immunity". Hop 1 is now a parabolic vault. Sections 12.1 to 12.4 below keep the history of the first proposal; where they disagree with 12.5 (hop 1 speed, duration, grace, the 13 stud line, Grab lock times, "window after hop 1"), **12.5 wins**.

### 12.1 Design intent

Ghost's Phase Glide is a sustained, slippery repositioning: a long, safe, straight line. Bat Burst is the opposite shape: a **short, sharp, committed** directional burst. Strong immediate dodge and spacing at the instant of the press, little distance afterwards, and a risky optional follow-up cut. It is a panic dodge and a feint, never an escape line.

### 12.2 Proposed values (code units, same as `AttackCatalog` tunables)

Everything is PROPOSED and needs a playtest. Proposed tunable names follow the `PhaseGlide` entry (`COOLDOWN`, `DURATION`, `SPEED`).

| Field | Value | Notes |
|---|---|---|
| `COOLDOWN` | 7 s | starts when the last hop ends, or when the re-hop window lapses |
| Windup | **none** (was 0.1 s in the matrix) | the burst begins on the server tick that accepts the press, so the dodge is immediate |
| `HOP1_SPEED` x `HOP1_DURATION` | 72 studs/s x 0.18 s = about 13 studs | one committed line; keeps the matrix's 13 studs |
| Steering | **direction is chosen at the press and locked**: move vector, else camera aim; none after launch | the matrix said "steerable"; this makes the burst committed and the end point readable |
| Light-hit i-frames | the whole hop plus a 0.04 s grace = about 0.22 s | heavy hits and pumpkin throws still land |
| `REHOP_WINDOW` | 0.7 s after hop 1 (was 1.0 s) | a second press fires hop 2; none means cooldown starts anyway |
| `HOP2_SPEED` x `HOP2_DURATION` | 60 studs/s x 0.1 s = about 6 studs | a short cut in a freshly chosen direction (stick or aim at press 2) |
| Hop 2 i-frames | the whole hop (0.1 s), no grace | |
| Total reach | 13 + 6 = **19 studs** max (was 26) | less than Ghost's 21 |
| Total immunity | about 0.32 s (was about 0.2 s over two hops) | against Ghost's 0.6 s |
| Impulse | none; Bat Burst never hits | |
| Forced-drop rule | none | |
| Pumpkin interaction | `normal`: allowed while carrying; carry socket unchanged; Grab/Throw locked during a hop (0.18 s and 0.1 s); **no fuse penalty**; a carried pumpkin is never dropped by the burst | the pumpkin glow stays readable |
| Telegraph | cape and wings flare in the same instant (presentation only); a plum-and-teal bat puff stays at the start point for 0.5 s as a marker; a short bat trail along the line for 0.3 s; a clear "second hop ready" ring on the Attack button and a small candle-amber glint on the Vampire for the window. No cyan, red, magenta, yellow or orange | |
| Counterplay | the first hop's end point is fixed (13 studs along a locked line) and visible from the start marker; bait hop 2 and Dash after it; **heavy hits ignore the i-frames** (Pounce, Patchwork inner ring); a chaser who stays 14+ studs away is never reached; the 7 s cooldown is the window to punish | |
| Input | one tap on `Attack` (Q, ButtonY, touch slot); a second tap within 0.7 s. Direction from the stick, else camera aim. No new button. | |
| Mobile and controller | the aim fallback means a player who only taps still bursts forward; the 0.7 s window and the ready ring on the existing Attack button avoid a second control; an accessibility option can make the second hop automatic along the first direction, or off |  |

Server validation: the client sends the press and its aim vector; the server fixes direction, clamps both hop lengths to 13 and 6 studs, enforces the window and the cooldown, and applies the i-frames. Presentation (cape flare, bat cloud) conforms to the authoritative event.

### 12.3 Vampire versus Ghost

| Axis | Ghost: Phase Glide (LIVE) | Vampire: Bat Burst (PROPOSED) |
|---|---|---|
| Role | safe, slippery escape | panic dodge and feint |
| Geometry | one straight glide, 21 studs | 13-stud burst plus an optional 6-stud cut (19 max) |
| Speed | 35 studs/s (slow, readable) | 72 studs/s, 60 studs/s (a snap) |
| Time | 0.6 s continuous | 0.18 s, then a 0.7 s decision window, then 0.1 s |
| Hit immunity | light hits for the whole 0.6 s | light hits about 0.22 s plus 0.1 s (about 0.32 s), all at the start of each hop |
| Steering | none after launch | none after launch; the second hop is a fresh direction |
| Windup | none | none |
| Carrier cost | fuse heats x2 while phased | no fuse change; Grab/Throw locked about 0.28 s |
| Skill | commit and go | baiting the chaser, picking hop 2 |
| Cooldown | 6 s | 7 s |
| Sustained movement | high | low |
| Immediate dodge | moderate (slow, long immunity) | high (instant displacement, exits a threat radius in 0.18 s) |
| Answer | wait it out, heavy hit | bait hop 2, Dash after it, heavy hit |
| Telegraph | translucent body, cyan ribbon | cape flare, bat puff marker, ready ring |

### 12.4 Conflicts with the kit matrix and the changes

Values changed in `LAUNCH_ROSTER_KIT_MATRIX.md` (section 3.1, the 5.2 table and the 5.1 fingerprint row):

1. **Windup removed** (0.1 s to none). Flag: the matrix had a readable 0.1 s windup as the counterplay. Counterplay now relies on the fixed 13 stud line, the cooldown and heavy hits. Playtest whether this feels too safe.
2. **Re-hop window 1.0 s to 0.7 s**, **second hop 13 to 6 studs**, total reach 26 to 19 studs, steering locked at the press. Reason: the brief asks for less sustained movement than Ghost; at 26 studs the Vampire out-ranged Ghost's 21.
3. **I-frames covering the whole hop** (about 0.22 s plus 0.1 s) in place of the first 0.1 s of each hop. Reason: stronger immediate dodge.
4. **Hop 1 at 72 studs/s** is close to Dash (70 studs/s, 0.18 s, 12.6 studs). The difference is the i-frames, the 7 s cooldown and the carrier rule, not the distance. This is the matrix's open playtest question 3 and is amplified here; if it feels like a Dash with immunity, drop hop 1 to 10 studs or lower the grace.
5. Scoring table: Vampire's Esc 4 stays; Mob 4 to 3 (less distance). Sum 31 to 30, which is inside the 30-34 rule. The pair distance Ghost/Vampire stays 3.

### 12.5 Revision: the BAT-ARC VAULT (PROPOSED, 2026-10-16)

Bat Burst must be a movement verb that neither Dash (a flat ground burst) nor Phase Glide (a long, sustained glide) already is. The new verb is **a short committed leap that passes over bodies**: it can carry a surrounded pumpkin holder out over a crowd, which a Dash cannot do.

| Field | Value | Notes |
|---|---|---|
| `HOP1_REACH` | 12 studs | horizontal, along a direction locked at the press (move vector, else camera aim); nothing after the press steers it |
| `HOP1_APEX` | 6.5 studs | height above the launch point at mid-flight (Dash: 0) |
| `HOP1_AIRTIME` | 0.45 s | launch speed 4 x apex / airtime = 57.8 studs/s up, gravity 8 x apex / airtime^2 = 256.8 studs/s^2; horizontal speed a steady 26.7 studs/s (Dash: 70 for 0.18 s) |
| Windup | none | the tick that accepts the press launches |
| Airborne rules | passes over other bodies; light hits ignored for exactly the airtime; heavy hits and pumpkin throws still land | no push, no damage, nobody is targeted |
| Map rules | solid map geometry is never passed: a wall stops the leap and the Vampire drops straight down; a ceiling ends the climb and it falls on; it lands on the real ground (slope, step or drop) | contact is the engine's; the step reads the result (section 12.6) |
| `HOP1_SETTLE` | 0.15 s after landing | Dash and Grab/Throw are locked: the commitment cost. Walking is free |
| `REHOP_WINDOW` | 0.7 s from the landing | a second press fires hop 2 (the settle does not delay it) |
| Hop 2 | `HOP2_SPEED` 60 x `HOP2_DURATION` 0.1 s = 6 studs | a low cut along the ground in a freshly chosen direction; light hits ignored during the cut only; not a pass-over; it ends the settle |
| `COOLDOWN` | 7 s | starts when the last hop ends, or when the unused window lapses (HUD reads 8.15 s on the first press: airtime 0.45 + window 0.7 + 7, corrected at the landing) |
| Carrier | `normal`: the pumpkin is never dropped, the fuse is untouched, score continues | Grab/Throw is deferred in the air and the settle |
| Total reach | 12 + 6 = 18 studs max | under Ghost's 21 |
| Immunity | 0.45 s (plus 0.1 s on the cut) | against Ghost's 0.6 s |

**Why it is not a Dash.** It leaves the ground (apex 6.5 against 0), it is airborne 0.45 s against 0.18 s, its horizontal speed is steady and slow (26.7 against 70), and it is the only one of the two that is explicitly in the air over other bodies (a Dash stays on the ground and can hit them). **Why it is not a Ghost glide.** It covers 12 studs against 21 and is in the air 0.45 s against 0.6 s; its immunity is airborne only and ends at the landing; it ends in a 0.15 s settle where the Ghost keeps its Dash; the line is fixed at the press (the live Ghost glide also locks its direction in code, `PhaseGlide.activate`; the older "steerable" wording in this document is about feel, not code).

**Counterplay.** The landing point is on the locked line 12 studs out and can be read from the start marker; the settle gives a chaser who is already close a 0.15 s window with no Dash; heavy hits (Pounce, Patchwork inner ring) hit the Vampire in the air; the 7 s cooldown is the punish window.

**Presentation.** The bat puff stays at the start; the ribbon trail follows the same parabola the simulation flies (beams between points on the arc). The 0.87 s `SS_Vampire_BatBurst` clip (capelet flare) still plays on the press; it was timed for a 0.18 s burst, so a **re-timed arc clip** (launch pose, a 0.45 s glide pose, a landing flourish matching the 0.15 s settle) may be wanted later. Nothing is uploaded for this revision.

### 12.6 Implementation note

`src/shared/Gameplay/AttackBehaviors/BatBurst.luau`. The simulation has no vertical model of its own: every behavior writes a velocity onto the Humanoid root each 1/60 s step and the engine integrates and collides it. The vault therefore writes the analytic velocity profile (constant horizontal speed, vertical speed `launch - gravity * t`, evaluated at the middle of the step plus the half-step the engine's own gravity will subtract) and then READS the engine's result on the next step: a horizontal speed that collapsed along the leap is a wall (`bbHold`, `bbFall`), a vertical speed that collapsed while rising is a ceiling (`bbFall`), and `Humanoid.FloorMaterial` after the apex is the landing (so a slope or a step ends the arc on the real ground; a longer drop keeps falling up to 2 airtimes). Characters are in a non-colliding collision group (`Config.CHARACTER_COLLISION` false), so bodies never block the arc; `Actor.passesOverBodies` states the rule for any future build that collides bodies. Specs: `tests/BatBurst.spec.luau` (a stand-in engine with floor, step, slope, wall, ceiling and a body obstacle). Studio feel and the real collision behaviour are not yet verified.

## 13. Blockout round 1

Three variants of "crooked aristocrat" at rig scale, simple primitives only, one lean on each. Renders in `docs/art/vampire/review/`.

| Variant | Idea |
|---|---|
| A Scallop Fan | Upright narrow coat; the collar IS the wing: a 5-point scallop fan behind head and shoulders, a short cape tail, cocked head, one forehead curl. |
| B Question Mark | Stooped S-curve: hips back, long neck, head forward and cocked; one big drooping wing off the right arm, a tuft on the left, long hanging left hand. |
| C Stork Tailcoat | Very long legs and curled shoes, small egg torso, two swallowtail coat-tails curling out and up like wingtips, small collar flaps, tall ears. |

See the report with the commit for the critique and recommendation. Next step after review: a silhouette round 2 on the chosen variant with rounded painted forms (this round is deliberately blocky).

## 14. Round 2 (2026-10-15): one refined design

**Why round 1 failed (lead review):** segmented articulated-toy body (capsule limbs, joint rings, floating ball head), upright pointed ears read as a cat, spiky crown (A, C) read as Bowser or anime hair, C's coat-tails read as tentacles, claw spikes pushed it past 70/30, and nothing had the painted-collectible chunk of the shipped four.

**What changed (`tools/blender/vampire/build_vampire_r2.py`, `review_vampire_r2.py`; source `art/blender/monsters/vampire/explore/SS_Vampire_R2.blend`; renders `docs/art/vampire/review/r2/`):**
- **Form language copied from the shipped builds** (witch_round3 / ghost_round2 vocabulary): a lofted ring mass with soft folds for the body, swept tubes for limbs, ellipsoid blobs for chunky pieces, carved dark sockets with separate amber eye plates. The head and mitten hands are voxel-remeshed and smoothed so overlapping blobs merge into one soft surface (no joints).
- **Body:** one pear-shaped frock coat, narrow at the shoulders, flaring to a six-scallop hem above the knees, amber buttons. Short soft arms, teal cuffs, mitten hands with three chubby finger nubs and a thumb, no claws. Long trousers and rounded shoes with an upturned toe (no curl).
- **Posture:** the question-mark lean on long legs: hips and feet back, chest and head forward, head cocked. Visible in the side render.
- **Head:** large egg head, real cheeks, heavy brows, asymmetric carved-light eyes (one wide, one squinting under a heavy lid), a button nose, a small crooked mouth with two tiny fang nubs. Hair is a slicked cap with one curl.
- **Ears:** droopy, notched bat ears (screen-left long, screen-right short and folded). Never upright.
- **Cape:** a short shoulder capelet with a hem of three rounded bat-wing lobes (60, 180 and 300 degrees) and a teal lining; one tall collar on one side only, rounded lobes with a rolled curl tip. No spikes.
- **Accessory:** none. A monocle or bat companion would not read at 64 px.
- **Palette:** coat `#4A2F5E`, capelet `#38234D`, teal lining `#2E7782`, lilac skin `#CDBFE0` (ear inner `#A68FC4`), ink `#241733`, amber eyes `#FFB347`, candle buttons `#F2C14E`.

**Contract numbers (R2):** front -1.67 (limit -1.76), width 4.90 (x -1.82..3.08, the collar), height 6.79, ground 0.00, **carry clearance 1.98 against the 1.75 reserve** (pumpkin surface gap about 0.73 studs). 7,404 triangles over ten meshes: over the 6,000 hypothesis; to cut in production by merging the accent, dark, cream and eyes plates and lowering the capelet and coat ring counts.

**Honest status:** a clear step toward the shipped family (soft, chunky, smooth, carved-light eyes), but it is a blockout, not production: flat materials with no painted gradients, a hard-edged flat collar plate, a coat that is still a plain tube from the front, ears that read as small wings, a capelet whose lobes barely show in front view, and the lean is gentler than the brief's question mark. The 64 px silhouette is distinct (narrow, tall head mass with ear and collar wings, visible legs) but the body below the shoulders is a rectangle.

## 15. Round 3 / 3b (2026-10-15): proportions, pose, collar vs capelet, painted gradients

**Files:** `tools/blender/vampire/build_vampire_r3.py` (first pass), `build_vampire_r3b.py` (the one allowed internal iteration after self-review), `review_vampire_r3.py`; blends `art/blender/monsters/vampire/explore/SS_Vampire_R3.blend`, `SS_Vampire_R3b.blend`; renders `docs/art/vampire/review/r3/` and `r3b/` (r3b is the current state).

**Kept from R2:** the face (asymmetric amber eyes, heavy lid, fang nubs, cheeks, droopy notched ears), enlarged 1.25x.

**Changes:**
- Squat, big-headed, matching the shipped family: total 6.1 (Skeleton 6.0, Ghost 6.0), head 40 percent of height, coat a pear widest at the hem (half-width 1.66 against 0.98 at the shoulder, about 1.7x), short stout legs (visible leg about 16 percent of height, radius about 0.44), thick sleeves, big mitten hands, shoes ending in a low toe curl.
- Pose: stoop (head forward, chin down, pupils high under the heavy lid), head cocked 10 degrees, right hand resting at the chest, left hand bent out.
- Collar and capelet are separate objects. Collar: a thick rolled stand-up funnel round the back and sides of the neck, 3 rounded lobes, tallest on the left, plum outside and teal inside, lip rolling into ONE curl. Capelet: short, 3 rounded lobes, drapes over the shoulders, amber rim trim.
- Hair: a hair shape flush to the skull with a centre parting and one curl on the crown; no volume band.
- Hem: 5 rounded scallops with an amber trim line, plus amber lapel lines (R3 first pass had the scallops inverted into a sawtooth; fixed in r3b).
- Materials: vertex-colour gradients (the `render_review.py` CORNER FLOAT_COLOR method): plum darkening to ink at the hem, warm cheeks, a teal lining glow, bright amber eye plates.
- Triangles: R3 6,190 then **R3b 5,863** over 4 meshes.

**Proportion measurements** (head from weights to the `Head` bone of each shipped mesh at rest pose, the Vampire from its own head mesh; leg is the height of the highest vertex mostly weighted to leg or foot bones, for the Vampire the lowest coat hem). Caveat: the Ghost's "head" is most of its body and the Witch's head is hidden under the hat, so their head figures are not meaningful.

| Monster | Total height | Head : total | Leg : total |
|---|---|---|---|
| Ghost | 6.02 | 16 percent (head weights only; the whole blob reads as a head) | 0 (no legs) |
| Werewolf | 5.43 | 26 percent | 46 percent |
| Witch | 6.96 (hat) | n/a (hidden by the hat) | 8 percent (robe hem) |
| Skeleton | 6.01 | 32 percent | 37 percent |
| **Vampire R3b** | **6.11** | **40 percent** | **16 percent** |

Note: the brief's "no taller than the Witch's body without its hat" is about 3.75 (the brim height), which is not reachable with the rig hull (H 5.46) and a 1.25x head, so the target used was the Skeleton and Ghost height (6.0).

**Clearance to the carried pumpkin (surface gap, pumpkin radius 1.25):** face/head 1.90, hair curl 1.46, ears 2.32, collar 3.04, capelet 4.06 studs; nearest vertex to the carry point 2.71 against the 1.75 reserve.

**Honest verdict: DOES THIS LOOK LIKE A FIFTH SHIPPED SPOOKSIDE MONSTER? NO, not yet.** It now sits in the right proportion family (squat, 40 percent head, chunky), and the hem, trim and gradients are right, but:
- the dark hair dome still reads as a beanie or helmet cap on the lilac head (the brief forbids a helmet cap);
- the collar behind the head reads as one big wing-like plate in the thumbnails, so it does not read as a head-framing petal fan;
- the ears are faceted flat panels, ragged next to the smooth shipped meshes;
- the capelet lobes are hidden by the sleeves and read as a plum blob from the front;
- the head and the coat merge in the thumbnail into a pyramid, so the "large head, drooping ears" read is weak;
- materials have gradients but no painted edge response or colour breakup, so next to the Werewolf and Witch it is cleaner but flatter, closer to well-shaded vinyl than to the shipped painted look (a FAIL on the "must not look like unshaded plastic" strictness; PASS only on large-form gradient).

Next fix list: replace the hair dome with a thin skull-hugging shape that shows the lilac forehead (or paint it into the head texture as a colour region, not a mesh), turn the collar into a lower, softer, head-wrapping roll with the lobes lit separately from the capelet, rebuild the ears as smooth remeshed lobes, pull the sleeves in so the capelet lobes read, and add painted edge darkening and colour breakup.

## 16. Round 4 (2026-10-15): thumbnail silhouette, painted hair, low collar, capelet, soft ears, painted materials

**Files:** `tools/blender/vampire/build_vampire_r4.py` (from r3b), `review_vampire_r4.py`; blend `art/blender/monsters/vampire/explore/SS_Vampire_R4.blend`; renders `docs/art/vampire/review/r4/` (prefix `r4_`: family lineup, 48/64 px thumbs and x4 copies, silhouette views, shaded front/34/side/back, carry front/side/34, proportions, material close-up, r3b-vs-r4 compare, contact sheet).

**Changes:**
- **Silhouette:** the head is raised 0.25 and the shoulders, capelet and coat top are lowered about 0.35, which opens a neck notch. The ears are rebuilt as wide soft bat lobes that droop outward and down (27 and 22 degrees, set in world space so the 10 degree head cock does not flatten one of them), with 2 soft scallops on the trailing edge, voxel-remeshed (0.2) and smoothed. The head plus ears is now the widest thing above the hem (about 4.35 wide against a 3.3 hem). Nothing pointed on top; the only bump is the small curl. At 48 and 64 px the read is an umbrella head over a pear body, the opposite of the Witch's triangle.
- **Hair:** the dark dome mesh is gone. Hair is a vertex-colour region on the head mesh (forehead and the very top stay lilac, a centre parting line, hairline sweeping lower at the temples and back) plus ONE small curl, off-centre, rising about 0.3.
- **Collar:** low and thick (0.8 to 0.9 high, below ear level), 3 rounded lobes, plum outside, teal inside, one small curl at one end, plus a neck stub that closes the gap under the chin.
- **Capelet:** short, 3 lobes, brighter plum, smoothed rings, a teal lining rim (replacing the amber rim); sleeves pulled in about 0.1 to 0.2.
- **Ears colour:** inner lilac-pink, outer plum-lilac, painted by normal.
- **Materials (vertex colours):** a baked ray-cast cavity/AO, darker value toward front and 3/4 silhouette edges, a lighter rim on top planes, low-frequency value (+-5.5 percent) and warm/cool hue breakup. Eyes are left untouched.
- **Budget:** 5,967 triangles over 4 meshes (Body 2,323, Cape 1,522, Face 536, Head 1,586), with the hands and head voxel sizes raised to pay for the ears.

**Numbers:** total height 6.46, head 36 percent (r3b 39: the raised head and lowered shoulders cost a few points), leg 15 percent; front -1.65 (limit -1.76), width 4.35, nearest vertex to the carry point 2.51 against the 1.75 reserve. Clearance to the pumpkin surface (radius 1.25), in studs: head 1.48, hair curl 1.26, ears 1.53, collar 3.91, capelet 4.37.

**Honest self-review.**
- AT 64 px, COULD IT BE MISTAKEN FOR THE WITCH? **NO.** The thumbnail is a wide round drooping-ear head over a pear body with a visible neck notch; the Witch is a single pointed triangle.
- DOES THIS LOOK LIKE A FIFTH SHIPPED SPOOKSIDE MONSTER? **NO, not yet, but much closer on silhouette.** Remaining problems: the collar still reads as thin dark tube loops (the lip tube and curl look like wire) and not as 3 chunky lobes; the capelet teal rim is a thin tube that reads as a wire outline rather than a lining edge; the painted hair is blotchy and weakly readable from the front; the ears look like floppy dog ears more than bat ears; the baked edge/AO response is present but still softer and smoother than the Werewolf and Witch, and the coat is still a large smooth plum mass.
- Next: turn the collar and capelet rim into thick sculpted forms (remesh them as chunky rolls) instead of swept tubes, paint a stronger hair silhouette with a rim light, add a bat-vein or membrane notch to the ears, and increase the painted edge/breakup contrast on the coat.

## 17. Round 5 (2026-10-15): final focused correction

**Files:** `tools/blender/vampire/build_vampire_r5.py`, `review_vampire_r5.py`; blend `art/blender/monsters/vampire/explore/SS_Vampire_R5.blend`; renders `docs/art/vampire/review/r5/` (prefix `r5_`, including `r5_face_compare.png` with the r3b, r4 and r5 head crops and `r5_compare.png` r4 vs r5).

**Changes from r4:**
- **Face restored.** The r3b eye construction was already in r4; what was lost was the heavy lid. In r3b the dark hair cap overhung the eyes and the lid blob sat on skin; in r4 the lid blob was voxel-remeshed away and the lilac skin hid it. The lid is now its own un-remeshed shell (not merged into the head remesh) plus a thin dark crease under it, and the head voxel is lowered from 0.3 to 0.27-0.31 only where the budget allowed. The face reads sleepy, suspicious and smug again: heavy lid on one eye, pupils high, fang nubs and blush cheeks.
- **Bat ears.** Same size and droop. The outline now has 3 soft rounded rib tips with concave membrane scallops between them. 3 raised membrane ribs (swept ridges on the inner face, merged by the voxel remesh) with dark painted rib lines, a dark-plum inner membrane with a lilac rim, and a plum-lilac outer face.
- **Collar.** No swept tubes. 3 thick rounded lobes made of overlapping blobs (about 0.6 thick), voxel-remeshed and smoothed; plum outside, teal inside; one chunky rolled curl at one lobe.
- **Capelet.** One shell with 3 lobes and no tube rim. A teal lining shell hugs the inside and shows as a band under the plum hem. The lobe rings are smoothed (4 passes).
- **Hair.** A solid ink-plum shell 0.03 to 0.04 off the skull with a rolled border, a centre part (groove plus a lilac line), a rounded receding hairline with no widow's peak, and a curl twice the r4 size as its own remeshed thin spiral hook, off-centre.
- **Materials.** Stronger AO (rays 1.3 long, 0.92 strength), stronger edge darkening (0.6 floor), a warm amber rim on the top planes and the same value/hue breakup.

**Numbers:** 6,311 triangles (Body 2,033, Cape+collar 1,132, Face 596, Head+ears+hair+curl+lid 2,550). That is about 300 over 6,000; the extra budget buys the 3 ribbed ears, the 3 remeshed collar lobes and the separate lid and hair shells (the coat spline was cut from 2 to 1 and several voxel sizes were raised to pay for them). Total height 6.86 (the bigger curl adds about 0.4), head 36 percent, leg 14 percent, width 4.64. Clearance to the pumpkin surface (studs): face/head 1.43, hair curl 1.30, ears 1.65, collar 3.80, capelet 4.37; the nearest vertex to the carry point is 2.08 against the 1.75 reserve.

**Self-review (honest):**
- COULD IT BE MISTAKEN FOR THE WITCH AT 64 px? **NO.** The wide drooping-ear head over a neck notch and a pear body is unchanged; the curl is a small round hook, not a point.
- DO THE EARS READ AS BAT EARS? **MOSTLY YES, from the front and 3/4:** pointed rounded tips, scalloped trailing edge, dark ribs. They are still dark and a little crinkly (voxel noise on the trailing edge), and the lilac rim barely shows at lineup size.
- DOES THIS LOOK LIKE A FIFTH SHIPPED SPOOKSIDE MONSTER? **CLOSER, but still NO.** The face is now a real character and the silhouette is distinct. Remaining gaps: the hair still reads as a beret-like cap with a visible edge at the back; the collar lobes are chunky but plain purple blobs, and the one with the curl has a pointed tip; the capelet lining band is uneven with a thin sliver at one lobe tip; the coat is still a large smooth dark mass next to the painted Werewolf fur and Witch cloth. This needs hand sculpting and texture painting in production, not more procedural iteration.
