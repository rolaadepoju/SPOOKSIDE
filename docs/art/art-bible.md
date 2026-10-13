# SPOOKSIDE Art Bible

- **Status:** art direction approved 2026-10-08 (decision log item 9). This file records it.
- **Companion documents:**
  - `docs/art/rig-contract.md`: the gameplay rig, skin contract, pipeline and validators. **The rig contract always wins.**
  - `docs/spikes/character-framework.md`: the verified technical foundation.

This document separates three kinds of statement. Keep them apart when editing.

- **LOCKED:** approved art rules. Changing one needs explicit approval.
- **PROVISIONAL:** starting tuning targets. Production evidence may move them. Record every deviation and its reason in the deviation log at the end.
- **TO VALIDATE:** technical or visual claims not yet proven with real assets or devices.

> **Sacred versus tunable.** Gameplay neutrality and the character contract are sacred (`rig-contract.md` §1–8). Visual tuning values in this file are not.

---

## 1. Identity: CROOKED & CANDLELIT (LOCKED)

SPOOKSIDE is a monster neighbourhood after dark, seen as a set of premium painted collectible figures.

- crooked storybook architecture
- carved light glowing from faces and important objects
- curl-ended smoke, magic, tails and graphic accents
- moonlit plum and teal darkness, broken by warm candle and lantern pools
- **cute-creepy**, roughly **70% cute and 30% creepy**, never realistic horror
- handmade and authored, never generic Roblox

**Never:** gore, realistic horror faces, a simulator aesthetic.

### Universal visual DNA (LOCKED)

1. **Carved-light eyes.** This is a SPOOKSIDE signature. Eyes read as light glowing out of a carved opening.
   - Individual monsters and skins may change the eye shape and construction.
   - They keep the recognizable luminous carved-eye language.
2. **Crooked silhouettes.** Nothing is perfectly upright or perfectly symmetrical when a lean, taper or sag reads better.
3. **The Curl.** A recurring motif for tail tips, smoke, magic, hair tufts, hat tips and graphic accents.
   - Use it at accent points, never on every shape.
   - Rule of thumb: one to three curls per character silhouette.
4. **Painted-vinyl finish.** Collectible-figure surfaces (§4).
5. **Darkness that never costs gameplay visibility.**
   - Play lanes stay lighter than map edges.
   - Characters always separate from the background through value and rim.

## 2. Monster directions (LOCKED)

Each direction is the **default skin's identity**. Other skins may reinterpret it but must keep the core read.

### Ghost: "The Taffy Phantom"
- legless teardrop body; the gameplay legs exist invisibly
- huge, expressive carved eyes
- a curling tail
- stretchy, taffy motion
- milk-glass, spectral body
- cute thief personality

### Werewolf: "The Hunchback Hunter"
- massive hunched shoulder mass
- forward head and snout, with pointed ears
- huge hands and claws
- chunky carved fur: **sculpted clumps, never strands and never a hair-card-led solution**
- a large, expressive tail
- a powerful predator with cartoony physicality

### Witch: "The Hat That Walks"
- **A creature living in the shadow of an enormous crooked hat.** Never a humanoid girl or person in a costume.
- crescent glowing eyes and a grin
- a bell-shaped robe
- one oversized, expressive casting hand
- the hat has its own personality and secondary motion

### Skeleton: "The Rattle Bruiser"
- an oversized skull and a barrel ribcage
- chunky, toy-like bones with **visible gaps between segments**
- an expressive jaw
- a cartoony brawler built for collapse and reassembly comedy

All four must be identifiable **from silhouette alone at phone size** (rig contract §6).

## 3. Shape language (LOCKED principles)

- **Big / medium / small, roughly 60 / 30 / 10.**
  - One dominant mass per character.
  - A secondary set of forms.
  - Concentrated small detail where the eye should go: face, hands, signature feature.
- **Asymmetry with intent.** Lean, tilt or offset something on every character. Avoid perfectly symmetrical, noodle-limbed figures.
- **Chunky forms.** Limbs are never thinner than the gameplay hull suggests, so silhouettes never misrepresent it (rig contract §6).
- **Hide the R15 body.** No visible R15 construction, stock avatar proportions, Roblox-looking elbows and knees, or seams at gameplay joints.
- **Don't invent features for novelty.** No random extra eyes or teeth just to look "creative". Every feature must serve identity or readability.

## 4. Material language (LOCKED)

**Use:**
- chunky sculpted forms with soft bevels
- satin, painted surfaces with hand-painted gradients
- large-form baked shading (AO and value painted into the colour texture)
- restrained normals, controlled roughness
- carved grooves and accents

**Avoid:**
- default Plastic or SmoothPlastic as a final look
- photo textures
- noisy procedural detail and tiny realism-driven surface noise
- realistic fur strands

**Delivery:**
- Base colours don't survive the FBX import (spike finding), so every final surface is texture-driven through `SurfaceAppearance`.
- Painted gradients and baked large-form shading live in the colour map.

## 5. Colour (LOCKED rules, PROVISIONAL palettes)

### Gameplay signal colours (LOCKED)

| Signal | Colour |
|---|---|
| Pounce (Werewolf) | red |
| Hex Gust (Witch) | magenta |
| Skeleton Collapse | yellow |
| Ghost Phase | cyan |
| Lit Fuse | orange → red |

- These are **gameplay signals**, not each monster's whole palette.
- Large, saturated **emissive** areas in these colours are reserved for gameplay communication (rig contract §11).
- **During active gameplay, glowing saturated pumpkin orange is reserved for the objective.**
  - Decorative lights near play lanes use other warm values, such as candle-yellow.
  - Orange is not banned in menus, cinematics, promotional art, concepts or other non-gameplay contexts.

### World palette (PROVISIONAL)

| Role | Colour |
|---|---|
| Night base | ink-plum and deep teal |
| Moonlight | cool lavender / teal key |
| Warm pools | candle-yellow, warm cream |
| Accents | bone-cream |

## 6. Impact language: INK SNAP (LOCKED)

Attacks are authored presentation, never "the character translates forward plus particles."

**Every major attack:** anticipation → strong key pose → release → contact pose → follow-through → recovery. Plus:
- facial acting and secondary motion
- hit-stop where appropriate
- camera impulse and a sound transient
- directional VFX and an impact-frame graphic

**Impact frames darken. They don't flash white.**
- the background briefly becomes ink-plum
- the attacker's silhouette becomes graphic
- the victim's silhouette and face exaggerate
- directional shard shapes: claw rakes, hex spirals, bone bursts, ectoplasm shapes
- a localized light pulse, a small FOV punch, a camera impulse

**Forbidden:**
- repeated full-screen white flashes
- strobing (the 3 Hz limit from rig contract §11 still applies)
- unreadable particle explosions

**Lit Fuse** must become one of the strongest presentation moments in the game.

## 7. Cinematic quality (LOCKED target)

**Target or exceed the reference quality level:**
- cinematic monster reveals, and boss-style hero staging where it fits
- authored character animation
- strong camera framing, push-ins and whip pans
- title cards, and location and mode cards
- particles framing the character, and lighting cues
- polished transitions into gameplay
- short cutscene animation
- a strong winner presentation

The reference sets quality only. **Copy nothing**: no assets, characters, UI, branding or designs.

**Presentation double (LOCKED concept, implementation later):**
- Whole-body cinematics use a client-only presentation character, a clone of the skin not driven by the gameplay joints.
- This stops live gameplay bone driving from fighting cinematic animation.

## 8. UI and graphics: MIDNIGHT PAPER & INK (LOCKED direction)

**Use:**
- crooked cut-card shapes
- ink-plum surfaces with bone-cream text and borders
- carved or stamped title treatments
- tarot-like monster cards
- physical button press and squash motion
- stamped score changes
- moon and candle motifs

**Avoid:**
- glossy simulator UI
- giant rainbow gradients
- generic rounded pills
- badge spam

Final Figma production is **not started** yet.

## 9. Environment: THE CROOKED SUBURB AT THE EDGE OF THE WOODS (LOCKED direction)

**Use:**
- storybook-Victorian architecture with leaning and sagging forms
- tapered chimneys and keyhole or round windows
- spiral trees and vines, and sculpted foliage clumps
- painted cobbles
- clean, lighter play lanes with richer, darker map edges
- a huge stylized moon and layered painted clouds
- monster-world props

**Seasonal rule:**
- Halloween is a **seasonal layer**.
- The underlying world must make sense year-round.
- Seasonal dressing stays separate from gameplay geometry.

The production map **does not start** before the production-monster checkpoint.

## 10. Anti-slop rules (LOCKED)

Never accept any of these as final:

- generic low-poly asset-pack art
- visible R15 construction or stock avatar proportions
- random Toolbox models, or random styles mixed together
- default Roblox animations, or tween-only attacks
- stock-looking particles, meaningless neon, bloom everywhere, particle spam
- full-screen white flashes
- photo textures, or tiny purposeless detail
- simulator-style UI
- generic AI-looking monster designs
- perfectly symmetrical noodle-limbed monsters
- random extra teeth or eyes added for novelty

**If it looks generic, redo it.**

## 11. Self-critique checklist (LOCKED process)

Run this at every major visual pass, and fix meaningful weaknesses before moving on:

1. Does it look like SPOOKSIDE?
2. Does it look custom?
3. Is there a Roblox avatar visible underneath?
4. Does the silhouette work in flat black?
5. Does the face have personality?
6. Is detail concentrated intelligently (60 / 30 / 10)?
7. Would it hold up in a cinematic reveal?
8. Does it still read from gameplay distance and at thumbnail size?
9. Does the animation have real authored poses?
10. Does the impact feel deliberate?
11. Does anything look AI-generated or asset-pack generic?

## 12. Decision priority for autonomous art work (LOCKED)

When several options are viable, choose by, in order:

1. recognizable SPOOKSIDE identity
2. strong silhouette
3. expressive personality
4. gameplay readability
5. deformation quality
6. animation quality
7. cohesive art direction
8. mobile practicality
9. production efficiency

Don't pick the fastest option when it noticeably lowers the quality bar.

---

## 13. PROVISIONAL tuning targets

Starting values only. Move them when production evidence says so, and log the change in §15.

| Item | Starting target | Notes |
|---|---|---|
| Triangles per default skin | ≤ 8,000 | Validator hypothesis (rig contract §10 / spike §11). Don't cut triangles in ways that visibly hurt the character. |
| Materials per skin | ≤ 3 | Validator hypothesis |
| Colour atlas | 1024² | Normal map optional, 1024² |
| `SurfaceAppearance` per skin | ≤ 2 | |
| Head size, monsters with a head | about 28–35% of the visible silhouette height | Big heads read on phones. Werewolf head and snout about 25–30%, because the shoulder mass dominates. |
| Limb thickness | Never visually thinner than the gameplay part under it | Upper arms of heavy monsters about 1.2–1.6 × the R15 arm part |
| Werewolf shoulder span | about 1.25–1.5 × the hull width W at shoulder height, inside the soft envelope (≤ 1.6 × W) | |
| Character value separation | Rim and value contrast against mid-grey night ground of at least about 25% luminance difference on the silhouette edge | To measure in Studio production lighting |
| Material roughness | Satin, about 0.45–0.65 for painted vinyl. Claws, teeth and bone about 0.35–0.5. | |
| Ghost Phase minimum opacity | Not invisible. Outline or rim kept, face separately readable. | The value is open (rig contract open questions). |
| Impact hit-stop | Light 0–40 ms, heavy 60–100 ms, signature 120–180 ms | Presentation only. Gameplay timing is server-owned. |
| Impact darkening | 80–140 ms ink-plum frame, eased out | Never white |
| FOV punch | Heavy +4–6°, signature +8–10°, over about 150 ms | |
| Camera impulse | Heavy short decaying shake, about 0.15–0.25 s; signature about 0.3 s | |

## 14. TO VALIDATE (technical and visual items)

| Item | How it will be proven | Status |
|---|---|---|
| Carved-light eyes read on phone-size framing in night lighting | Gameplay-camera renders in Blender, then a Studio import and a real phone | Studio preview 2026-10-10: PASS at gameplay distance in night and dark (Neon amber plates plus separate dark pupils). Phone: UNPROVEN. |
| Painted-vinyl look survives the FBX + `SurfaceAppearance` path (base colours don't import) | Local Studio import of the Werewolf textures, with no upload | PASS on the real 3D Importer import, 2026-10-10. A colour map alone imports as a plain Plastic `TextureID`, so the FBX must carry a roughness map: the importer then builds a `SurfaceAppearance` (colour plus roughness). Emissive maps become `EmissiveMaskContent`. |
| Werewolf shoulder deformation under extreme R15 rotations and ragdoll | Blender deformation pose suite (pass G), then Studio driver test | PASS in Studio (Roblox skinning, static poses plus live knockback follow), 2026-10-10. |
| Carry clearance (0, 5.5, −1.5) / 1.75 studs against the real Werewolf ears and the Witch hat | Validator BVH check on the real meshes, plus carry and throw poses | PASS: Werewolf ≥ 1.53 in all poses, carry pose 0.63 (≥ 0.5 rule); crooked Witch hat ≥ 0.22 including the throw plus a 10° wobble. |
| Budgets (8k triangles, 3 materials, 1024²) are enough for premium collectible quality | Real Werewolf statistics, then device test later | Werewolf at 7,950 triangles and 2 materials reads premium in Studio; device test UNPROVEN. |
| Ink Snap darkening frame is readable and not uncomfortable | Prototype timing and composition first, then human review at the full-build playtest | Static ink frame PASS in Studio (no white). Timing and comfort: UNPROVEN (human review at the full build). |
| Gameplay readability with 4+ monsters on screen | Gameplay-camera multi-character renders, then a Studio test | PASS: 4 Werewolves, front and back, night and dark, Studio preview. |
| Presentation double for cinematics | Later framework work | Not started. |

## 15. Deviation log

Record every change to a PROVISIONAL target: date, item, old, new, evidence.

| Date | Item | Change | Evidence |
|---|---|---|---|
| 2026-10-08 | Triangles per default skin (≤ 8,000) | Kept. Werewolf default at **7,946** (54 headroom). The first full build was 10.5k; it was brought in through tuft segment counts, lower-res small primitives and the body decimation target, with no visible loss at gameplay distance. | `docs/art/werewolf/werewolf-production.md` (Pass B/G, Pass F); validator PASS |
| 2026-10-08 | Werewolf shoulder span (1.25–1.5 × W) | **Deviation:** shipped at **1.05 × W** (4.14 studs). Widening to 1.16 × W (shoulder mass and outer clumps out 0.22) still validated, but read as boxy boulder shoulders, the "Michelin" failure from Pass A. The mass is carried by the hump and crest instead. **Proposed:** revise the target to 1.0–1.2 × W *plus* a hump that rises above the shoulder line. | `art/renders/werewolf/sheet_g5_shoulders.png` (rejected wide test) against `b4_front.png` |
| 2026-10-08 | Werewolf head share (25–30%) | **Deviation:** **36%** including the ears (1.98 of 5.43). Kept: the ears are the wolf-identity carrier at thumbnail size (Pass A). Without the ears, the head is about 27%. | `tools/blender/werewolf` measurement; `passA2_thumb.png` |
| 2026-10-08 | Material roughness (satin 0.45–0.65) | Corrected from an initial 0.85 to **0.6**. Satin speculars define the big forms in moonlight without a plastic look. | `sheet_e2_lighting.png` |
| 2026-10-08 | Impact darkening (80–140 ms) and FOV punch (+4–6°) | The Ink Snap prototype uses 2 ink frames (67 ms) plus a 150 ms ease-out (inside the range), and the sketch now specifies a +5° FOV punch over about 150 ms. | `sheet_i1_inksnap.png` |

## 16. Blender safety rule (LOCKED, repeated from rig contract §15)

- Destructive build, reset and export scripts run **only** in a dedicated background Blender (`blender -b --factory-startup`), and the scripts refuse otherwise.
- Never factory-reset or reload an artist's interactive Blender session.
- Never close or alter unrelated Blender files, and don't change saved preferences.
- Verify the target process, file and branch or output before any destructive operation.

## 17. Authored-mesh rule for production art (LOCKED, 2026-10-13)

Final production-visible assets prefer **real authored 3D models from the Blender pipeline**: proper topology, UVs and materials, and rigging and animation where needed.

**Never final art when code-built** (Roblox Parts, procedural geometry, placeholder assemblies): monsters, future characters, hero props, buildings, major environment pieces, important cinematic assets, visually important world objects.

**Code-built geometry is fine for:** greyboxing, collision, invisible gameplay bodies, spawn markers, testing, temporary placeholders, simple non-visible helpers.

**Code still owns:** spawning and positioning modeled assets, animating runtime state, controlling materials, driving VFX, assembling gameplay state, running cinematics.

**Gate:** before calling any visible asset production-ready, check whether it should be replaced by a Blender-authored model. A code-built visible asset is a placeholder until that check says otherwise, and the decision is recorded in the asset's production doc.
