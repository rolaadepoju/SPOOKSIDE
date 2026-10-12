# Ghost silhouette exploration: "The Taffy Phantom"

**Branch:** `art/ghost-production`, from the completed Witch checkpoint `899a581`.
**Scope:** silhouette exploration only. No full modelling yet.
**Brief (art bible):** a legless teardrop body (the gameplay legs exist invisibly), huge expressive carved eyes, a curling tail, stretchy taffy motion, a milk-glass spectral body, a cute thief personality. Cyan is the Phase gameplay signal, so the body never goes saturated cyan.
**Contract:** front ≥ −1.76, width ≤ 6.31, height ≤ 8.19, carry distance ≥ 1.75, minimum width 1.79, lowest point within about 1 stud of the ground. A strong, separately readable face that survives Phase.

## Round 1 (2026-10-11): G1–G5. REJECTED as generic

- **Script:** `tools/blender/ghost/ghost_round1.py` (reuses the Witch's lofted vocabulary).
- **Blend:** `art/blender/monsters/ghost/explore/SS_Ghost_Round1.blend`
- **Renders:** `art/renders/ghost/g1_*`

| Variant | Idea | Contract |
|---|---|---|
| G1 Classic Drop | Upright teardrop, side tail curl | OK |
| G2 Leaning Sneak | Forward tiptoe lean, S-tail, grabby arms | Front reach −1.88 (the arm) |
| G3 Taffy Twist | A twisted taffy body ending in a spiral | OK |
| G4 Sheet Peak | A floppy sheet peak on the head | OK |
| G5 Bulb Bandit | Pear bulb with a bandit mask band | OK |

**Verdict:** all five read as **a generic cute ghost** (pill or bean). This is the AI-generic look the art bible forbids.
- The front and side silhouettes are interchangeable beans.
- The curling tail is far too small to read; it vanishes in the thumbnail.
- The eyes are stock black ovals with a catch-light, not carved.
- Nothing says "taffy" or CROOKED & CANDLELIT.
- G3's twist and G4's flopping peak are the only shapes with character. G5's mask is a costume prop, not a shape.

## Round 2 direction (next)

1. **The tail is the signature**, as the hat is the Witch's: a long, stretched taffy tail curling into a large spiral loop near the ground, as big as the head. It must read from the front, the side and the thumbnail.
2. **The taffy pinch:** a candy-wrapper twist (a pinched, twisted waist) between the round head mass and the tail, with stretch and asymmetry. No straight teardrop.
3. **Carved eyes:** big, asymmetrical sockets cut *into* the milk-glass, with a heavy carved lid line for a sly, half-lidded thief look. The pupils are the bright element. One eye bigger. The face must stay readable at low opacity (Phase).
4. **A thief silhouette, made of shape:**
   - one long stretchy grabbing arm (taffy) against one tucked nub;
   - or the body leaning into a sneak.
   - Not props, not masks.
   - The arm must stay inside the front-reach limit at rest.
5. **Explore 3–4 variants** built on G3 (twist) and G4 (flop) energy.
   - Judge front, 3/4, side, back, the gameplay camera and the black thumbnail.
   - Check the carry clearance and the Phase read (a translucent pass).

## Round 2 (2026-10-11): WINNER R2H "Pull Hook"

- **Script:** `tools/blender/ghost/ghost_round2.py`.
  - The default run builds 2a (R2A–D).
  - `-- --b` builds 2b (R2E–G).
  - `-- --consolidate` builds R2H in three expressions.
- **Blends:** `art/blender/monsters/ghost/explore/SS_Ghost_Round2.blend` and `SS_Ghost_Round2b.blend`.
- **Renders:** `art/renders/ghost/g2_*`, `g2b_*`, and the winner `g2c_*` (sly, thief, Phase).
- **Body:** every variant is one continuous swept taffy body. The head mass covers the R15 head, shoulders and torso (z 2.6–6.15), the twisted waist sits at hip height (2.2–2.9), and the tail fills the leg zone.

| Variant | Read | Verdict |
|---|---|---|
| R2A Wrapper Loop | Thick tail; tiny loop holes | Rejected: no curl read from the front |
| R2B Taffy Pull | Sneak lean; the tail hooks up behind | Best side read; the base for 2b |
| R2C Peak Echo | A floppy peak echoes the tail | The peak reads as a soft-serve swirl |
| R2D Spiral Snail | A 1.5-turn spiral | It mushes into a blob in silhouette |
| R2E Pull Hook (2b) | Thinner tail, big hook | Strong side read; the front was still a blob |
| R2F Pull Hook + Peak (2b) | — | Rejected (swirl peak) |
| R2G Side Loop (2b) | The loop turned to the camera | Front read only |
| **R2H Pull Hook Diagonal** | R2E, with the tail sweeping back **and** to the left so the loop sits in a diagonal plane | **WINNER** |

**Why R2H won:**
- **Tail:** the curl reads in pure black from the front, side, back and 3/4, and at gameplay distance. It is the Ghost's anchor shape, as the hat is the Witch's.
- **Waist:** a 4-pleat candy-wrapper twist pinches the waist, breaking the bean and implying stretch.
- **Thief arm:** the arm on the character's right (−X) hangs long and hooks open at the tip.
  - The front reach is −1.67, inside the −1.76 limit, so it reads as a snatcher, not as extra range.
  - The other arm is a short tucked nub.
- **Face:** carved, not pasted on.
  - Uneven violet-black sockets are cut into the milk glass; the thief-arm side eye is 22% bigger.
  - There is no sclera. A smaller luminous moon-mint iris sits in each socket and does the glancing; both irises look the same way, and each has a hot core.
  - Slanted lid lines give a sly, half-lidded look. The mouth is a stretchy dark slit.
  - Expressions: **sly** (heavy lids, side glance), **thief** (narrower, slanted), **Phase** (eyes wide, mouth open).

**Contract:** front −1.67, width 3.88, top 6.15, lowest point 0.13, carry distance 2.77. All OK.

**Rejected round 2 ideas:**
- Closed hook arms: the 2b arm curled back into a teapot-handle loop.
- A white sclera with a dark pupil: it read as cartoon eyeballs.
- Peak swirls.
- A frayed 6-pleat wrapper.

**Self-critique:**
- The head mass is still a smooth egg. The silhouette anchor is the tail plus the pinch, and the head should get its personality from the face and from stretch in motion.
- The Phase read (translucent body, opaque face, rim) is planned for the material pass. The face plates are separate pieces, so they can stay opaque.
