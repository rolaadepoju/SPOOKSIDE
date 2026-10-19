# Beginner production brief: First Haunt

> Superseded (2026-10-19): this page is a historical snapshot. the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md. The Hub tabs are PLAY, LOCKER, SHOP, MASTERY, PROFILE with no physical Ranked portal. the Ranked ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend; III is the entry division. The Wick, Haunted and Crowned ladder, RP and Night Fare no longer exist. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches).

What the Beginner place needs to be built for the [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md): a real SPOOKSIDE location, not a grey training room. This is a production brief, not final art. Lesson behaviour is specified in [FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md); this page turns it into a place, a layout, an asset list and acceptance. Art rules: [art-bible.md](../art/art-bible.md) (Crooked & Candlelit, §17 authored meshes). Back to [CANONICAL_STATE](CANONICAL_STATE.md).

## 1. What First Haunt is

- **First Haunt** is the Beginner place (Levels 1–4): **the Yard** (the tutorial loop) plus **the match street**, where Beginner matches run.
- **The match street is the Crooked Suburb**, unchanged: the same layout, colliders, spawns, shrine, lighting profile and intro/outro. Learners learn the map they will keep playing after graduation, and no second 16-player layout has to be built, validated and lit for the slice. (A dedicated Beginner-only map is a later, larger project.)
- **The Yard is a separate pocket** in the same place, outside the Crooked Suburb bounds, entered from the porch spawn and left through the **Match Gate**. Walking through the gate is a join request; the server places the player with the match's own spawn picking. Nothing is cut into the Crooked Suburb's woods ring and its bounds and rules do not change.
- One place, two gameplay contexts. Keeping Yard learners fully isolated from a live Keep match is the main technical risk; Phase 1 spikes it before art is committed ([NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §5, decision D-01).

## 2. Theme

The back garden of the corner house at the edge of the woods, at dusk going on night. Lanterns light one at a time as the learner arrives: the neighbourhood waking up for its newest monster. Cute-creepy at about 70/30, painted vinyl, carved-light eyes on the scarecrows' pumpkin-free heads (sackcloth with stitched eyes, never a pumpkin head: orange is reserved for the objective), the Curl in fence finials and lantern hooks. Year-round: no Halloween props baked into the geometry. Across a dark river, on the far bank, the lit town square of Spookside and its lantern bridge are visible from the porch: the promise of graduation.

Never: a grey box, floating 3D arrows (except the L3 fallback), text walls, Toolbox props, decor pumpkins that glow orange.

## 3. Layout (RECOMMENDATION, to blockout)

```
                 far bank: Spookside silhouette, the Gate's glow, lantern bridge (closed, look-only)
   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ river (backdrop, not walkable) ~~~~~~~~~~~~~~~~~~~~~~~~~~~
   PORCH ── lantern path ── crooked fence ── leaf pile ── pumpkin stump ── wheelbarrow
   (16 spawns,                                                                  │
    4 tarot easels)                                                     scarecrow row
     │                                                              (per-monster setups)
   MATCH GATE ◀── snatch scarecrow ◀── THE RING (hold to score, Lit Fuse) ◀────┘
     │
     └─▶ the Crooked Suburb back lane (the match street)
```

| Element | Target (PROVISIONAL, check in the blockout) |
|---|---|
| Pocket size | about 80 × 160 studs, one loop, no dead ends |
| Path width | ≥ 12 studs (four learners abreast; the map rule minimum is 10) |
| Station spacing | 15–25 studs, each station visible from the previous one |
| Walk time porch → gate (no lessons) | ≤ 45 s; a competent player finishes the Yard in about 75 s |
| The Ring | about 24 studs across, enclosed by a visible low fence plus an invisible collider wall tall enough that a Lit Fuse burst launch cannot leave it |
| Light budget | ≤ 8 dynamic lights in the Yard (stations and porch); other lanterns are emissive only. The place total stays inside the map rule of 32 |
| Sightlines | the next station's candle-yellow cue is visible from the current one; the far-bank Gate glow is visible from the porch |

## 4. 16-player support

- **The server ceiling is 16 players in total**, split between the Yard and the match street. The Yard must handle all 16 at once (a fresh server filling with new players): 16 `YardSpawn` points in a crescent on the porch and lawn, facing the lantern path.
- **Personal practice objects** (F-11): each learner gets their own practice pumpkin and their own reaction state at each station. Other learners' objects render translucent for them. Station props (scarecrows, fence, wheelbarrow) are shared meshes with per-learner reactions played on that learner's client.
- **No player-to-player knockback in the Yard**; learners can see each other (it feels alive) but cannot shove, steal or block each other.
- **Not rostered:** a learner is added to the Beginner match only after the `practice` stage completes and they pass the gate.
- **Practice pumpkins need N objective instances in one simulation**, each owned by one learner. That is the same capability Capture and Hoard need ([TEAM_MODE_IMPLEMENTATION_HANDOFF](../modes/TEAM_MODE_IMPLEMENTATION_HANDOFF.md) Phase C, "N objectives"), so building it once serves both.
- Performance cases (16 players in total): all 16 in the Yard (16 practice pumpkins, up to 16 personal fuses); and a split such as 6 learners in the Yard while 10 play the match on the street. Measured in [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) §3.

## 5. Attack demonstration station (canonical contract)

The `attack` stage is **"Use your monster attack"**, completed by a server-observed `AttackDemonstrated` event ([CANONICAL_STATE](CANONICAL_STATE.md) §4). Practice scarecrows are station props checked geometrically against the attack's own server events; they are not gameplay bodies.

| Monster | Station setup | Prompt (`tutorial.attack.*`, ≤ 5 words + glyph) | Demonstrated when | Fallback | Cue |
|---|---|---|---|---|---|
| **Werewolf** (Pounce) | Three scarecrows 10–20 studs away in a loose arc | `[Attack] Pounce a scarecrow` | The lunge executed and its path came within 4.5 studs of a scarecrow | Second completed lunge | Red wind-up telegraph; Ink Snap on the scarecrow; it tumbles and its hat flies |
| **Witch** (Hex Gust) | Three scarecrows in a cluster 6–10 studs ahead | `[Attack] Gust the scarecrows` | The gust released with a scarecrow inside the cone (12 studs, 30° half-angle) | Second release | Magenta cone; hats fly, scarecrows spin |
| **Ghost** (Phase Glide) | A scarecrow swinging a broom across a narrow lane | `[Attack] Glide through the broom` | A full-length glide crossed the broom lane | Second completed glide in the station | Cyan phase; the broom passes through with a "whiff" puff; if the Ghost walks into the broom unphased, a harmless comic bonk (no knockback) |
| **Skeleton** (Rattle Apart) | Two scarecrows close together | `[Attack] Rattle apart near them` | Reassembly shove fired with a scarecrow inside 8 studs | Second completed collapse | Yellow collapse; bones scatter and snap back; scarecrows wobble |

Rules: success never requires damage (there is none) or a hit on a gameplay body; the copy never says "hit" for all monsters; the L3 assist moves the scarecrows closer (Ghost: the broom slows); every future attack adds its own row as catalog data (`tutorialDemo`).

## 6. Teaching stations (the existing `TutorialFlow` order)

| # | Stage | Station | Shared/unique asset | Success (server) | L3 environment assist |
|---|---|---|---|---|---|
| 1 | `intro` | Porch | Porch facade, 4 tarot easels | Reveal ended or skipped (`IntroSeen`, F-10) | n/a |
| 2 | `movement` | Lantern path | Path lanterns (kit) | Walked ≥ 8 studs | Next lantern hops toward the player |
| 3 | `jump` | Crooked fence (about 1.5× step height) | Tutorial fence segment (new) | A jump | Fence sags with a creak |
| 4 | `dash` | Leaf pile | Leaf pile (new) + leaf burst VFX | A dash | A second pile appears in front |
| 5 | `grab` | Pumpkin stump | Stump (new), practice pumpkin (the objective model) | Grabbed own practice pumpkin | Pumpkin rolls to the player's feet |
| 6 | `throw` | Wheelbarrow 12–15 studs away with a candle ring | Wheelbarrow (new) | A throw (landing is a bonus flourish) | Barrow rolls closer, ring widens |
| 7 | `attack` | Scarecrow row | Practice scarecrow variants (new) | §5 | §5 |
| 8 | `possession` | The Ring | Ring enclosure | 5 s of possession; the real score element (practice variant) ticks | Pumpkin rolls to the player |
| 9 | `litFuse` | The Ring | Practice pumpkin heat states (shared with the match pumpkin) | Own practice pumpkin bursts while held | Early throw → returns; re-grab keeps heat |
| 10 | `practice` | Snatch scarecrow | Snatch scarecrow carrier (new) | Grabbed the pumpkin within the steal window after it came loose | Faster cycle, then the loose pumpkin rolls closer |

The snatch drill teaches the universal truth (the pumpkin comes loose, whoever is closest snatches it). Only the Werewolf gets the extra line `[Attack] Or Pounce it!` ([CANONICAL_STATE](CANONICAL_STATE.md) §5).

## 7. Objective areas, paths and spawns

| Area | Yard | Match street |
|---|---|---|
| Objective | The Ring (practice, personal pumpkins) | The Pumpkin Shrine (Crooked Suburb `PumpkinHome`) |
| Spawns | 16 `YardSpawn` points on the porch; returning players (`BEG-05`) spawn there facing the open gate | Crooked Suburb's 16 FFA spawns, hidden from the shrine, unchanged |
| Paths | One loop with ink footprints toward the next station; after 20 s off-route a lantern ahead flares | Crooked Suburb lanes and loops, unchanged |
| Between matches | `BEG-03` Yard free play: every station stays usable; a practice pumpkin sits in the Ring; the gate shows `Next match in 0:40` | n/a |

New marker conventions (map data, read like the existing `SpawnPoint` and `PumpkinHome` markers): `YardSpawn`, `YardStation` (attribute `Stage`), `YardTarget` (scarecrow anchor, attribute `Station`), `BroomLane` (volume), `RingBounds` (volume), `MatchGate` (trigger). Checked at load like `Server/Maps/MapMarkers`.

## 8. Graduation exit and transition

- Graduation is a **teleport**, never a walk. The lantern bridge seen from the porch stays closed and look-only.
- After the Level 5 match closes: `GRAD-00` `Spookside is calling…` over the bridge art → `LD-GRAD` (the bridge at night, lanterns lighting as loading progresses) → Hub arrival → `GRAD-01` crossing.
- The far-bank Hub silhouette must agree with the Hub's own lighting hierarchy: **the Gate is the brightest light**. Build the backdrop as a silhouette band with lit windows and one Gate glow, so it does not lock the Hub's final layout.

## 9. Visual scope

- One small pocket (§3) dressed from the Crooked Suburb kits on the shared `CS_Kit2` atlas; one material and one `SurfaceAppearance` for every new mesh where possible.
- No new monster art, no new animation for the four monsters (existing idle, run, carry and attack clips).
- Lighting: the Crooked Suburb profile with Yard-local lantern pools; a separate "First Haunt dusk" grade is P1 polish, not required.
- The decor pumpkin saturation issue on the Crooked Suburb (pumpkins and hay mound reading saturated under patch lanterns) must not be repeated in the Yard: decor stays muted; only the practice pumpkin may glow.

## 10. Blender asset needs

**Reuse from the Crooked Suburb kits (no new modelling):** house builder for the porch/back facade, rustic rail fences, light iron fence, double lanterns, ground tiles and dirt lanes, grass/leaf/root/stone scatter, hay bales, pumpkin cart and toy wagon (props, muted), dead trees and snags, the woods band and far silhouettes, `CS_WoodsGate2` (base for the Match Gate), notice board (the Road to Spookside signboard), mailboxes, barrels, crates, planters.

**Unique, new for First Haunt (all Blender, background build, validated before export):**

| # | Asset | Notes | Complexity |
|---|---|---|---|
| B-01 | **Objective pumpkin** (shared with every match) | Hero asset: carved face, stem with the fuse anchor, heat states driven by material (glow orange → red, ≤ 3 Hz pulse at max), loose and carried readability, carry clearance. The practice pumpkin uses the same model. Blocks the whole slice, not only the Yard | MEDIUM–HIGH |
| B-02 | Practice scarecrow | Rigid, 3–4 separable parts (sack head with stitched carved-light eyes, hat, two arms) for code-driven reactions; tint variants | LOW–MEDIUM |
| B-03 | Broom-swing scarecrow (Ghost station) | B-02 variant with a broom arm on a pivot | LOW |
| B-04 | Snatch scarecrow carrier | B-02 variant posed to carry; waddle is code-driven | LOW |
| B-05 | Pumpkin stump | Practice pumpkin rest | LOW |
| B-06 | Wheelbarrow target | Candle-ring rim | LOW |
| B-07 | Tutorial fence segment | Jumpable height, hinge for the sag assist | LOW |
| B-08 | Leaf pile | Plus the leaf sprite shared with the Crooked Suburb drifting-leaves polish (one upload, approval needed) | LOW |
| B-09 | Ring enclosure | Curved fence or hedge segments; reuse a hedge mesh if one exists in the kit, else new | LOW |
| B-10 | Tarot easels × 4 | 3D easel; the card faces are 2D paintings (the same paintings serve the monster rail portraits) | LOW (3D) + 2D |
| B-11 | Far-bank backdrop | River band, closed lantern bridge, Spookside silhouette with lit windows and the Gate glow | MEDIUM |
| B-12 | Match Gate | `CS_WoodsGate2` variant with an open/close hinge and a status sign | LOW |

Optional (cut first if capacity is short): the crow on the fence post; the "First Haunt dusk" grade.

## 11. Audio, VFX and animation for the Yard

| Kind | Needs | Shared with the match? |
|---|---|---|
| Audio | Yard ambience bed; lantern creak (rising pitch); fence crow caw or creak; whoosh + leaf crunch; hollow thunk and pumpkin hum on grab; charge creak; wheelbarrow clonk; scarecrow "oof"; lesson stamp pop; gate swing; fuse crackle, hiss and pop | Fuse, grab, throw and pop are shared |
| VFX | Ink footprints; candle-yellow world-cue glint; leaf burst; translucent ink-sketch demo monster (L2); "loose!" ring; heat visuals on the pumpkin; burst | Loose ring, heat and burst are shared |
| Animation | Scarecrow tumble, hat fly, wobble, broom swing, waddle-carry; gate open; fence sag (all code-driven on authored meshes) | No new monster clips |

## 12. Not invented here

No Beginner-only rules (Beginner matches use the same Keep rules, [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §5); no bots; no second map; no Hub layout (only its far silhouette); no final art (this is a brief for the blockout and the asset pass).

## 13. Acceptance

- The blockout passes the station walk-through: every station's cue visible from the previous one; porch to gate ≤ 45 s without lessons.
- A fresh profile completes the Yard as each of the four monsters on keyboard, emulated touch and gamepad; the Ghost completes `attack` without hitting anything.
- Four learners in the Yard at once cannot affect each other; a learner in the Yard is never rostered; a Lit Fuse burst never leaves the Ring.
- Every visible asset in the Yard is a Blender mesh (code-built geometry only for colliders, markers and volumes).
- With 16 players in the Yard, and with a Yard/match split of 16 players in total, server step time and client frame time stay within the targets in [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) §3.
