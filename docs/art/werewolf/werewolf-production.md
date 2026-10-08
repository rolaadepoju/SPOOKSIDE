# Werewolf production log: "The Hunchback Hunter" (default skin)

- **Branch:** `art/werewolf-production`
- **Rules:** `docs/art/art-bible.md` and `docs/art/rig-contract.md`
- **Status words:** VERIFIED / IMPLEMENTED, NOT YET VERIFIED / UNPROVEN

All renders live in `art/renders/werewolf/` (Git LFS). They come from background Blender only.

## Pass A: silhouette exploration (done 2026-10-08)

**Scripts:**
- `tools/blender/werewolf/blockout_variants.py` (round 1)
- `tools/blender/werewolf/blockout_round2.py` (round 2)

**Sources:** `art/blender/monsters/werewolf/explore/*.blend`

**Contract limits checked on every variant** (Blender space): front reach y ≥ −1.76, width ≤ 6.31, height ≤ 8.19, and nothing within 1.75 of the carry point (0, −1.5, 8.69). All passed.

### Round 1: five rough blockouts

| Variant | Idea |
|---|---|
| V1 Gorilla Hunch | massive hump, knuckle-low arms |
| V2 Barrel Brute | chest-led, no hump |
| V3 Lean Stalker | arched back, long limbs |
| V4 Crescent Hunch | C-curve hump over a low, forward head, Popeye forearms, curl tail |
| V5 Mane Triangle | mane collar on a narrow waist |

**Renders:**
- `passA_silhouette_{front,34,side}.png`
- `passA_shaded_{front,34}.png`
- `passA_gameplay.png`
- `passA_thumb.png`

**Critique:**
- At gameplay distance and thumbnail size, V1, V2, V4 and V5 read as gorilla, bear or "Michelin man", not wolf.
- V3 read most wolf-like, because its tall ears and snout survive, but it lost the mass.
- V4's crescent hunch was the most distinctive "Hunchback" shape in side and 3/4 views, but its hump hid the head and ears from the front.
- All legs read as stacked R15 capsules.
- V1 and V4 tails curled upward like a flexed arm.

### Round 2: refine V4 and compare

**Variants:**
- **V6 Hunter:** V4's crescent mass with the hump lowered so tall, outward-swept ears break above it; a projecting snout and jaw; carved fur clumps (shoulders, back ridge, cheeks, elbows, hip skirt); haunch legs; a low tail ending in a curl. The body is voxel-remeshed and smoothed into one sculpted mass.
- **V7 Prowler:** V6 with the head 0.25 lower and longer arms.

**Renders:** `passA2_*.png`.

### Decision: V6 body with V7's lower head

**Why it's strongest:**
1. Black silhouette: it is the only one that reads as *wolf* (ears plus snout) and *hunchback* (crescent hump above the head) at once, from every angle.
2. The ears survive at thumbnail and gameplay distance; in round 1 they vanished.
3. The curl-tipped tail reads as a tail, not an arm, and carries the Curl motif.
4. The mass is top-heavy and predatory, and the shoulders hide the R15 torso.
5. It stays well inside every contract limit, with a carry distance of 3.07 or more.

**Weaknesses found by self-critique, to fix in the production build:**
- The fur clumps are straight cones and read as spikes or armour (Bowser), not fur. They need curved, teardrop "carved clumps", with curls on only a few tips.
- The snout is a stubby nub. It needs a broader, longer wedge with a nose and brow, inside the reach limit.
- The legs are thin stems with flat disc feet. They need thicker shins, a fur skirt over the hip joint, and chunky paws with toe pads.
- The hands read as boxing gloves. They need broad paws with knuckle bumps and longer, curved claws.
- V7's lower head is more predatory in side view, so it's adopted.

## Pass B (rig fit) and Pass G (deformation suite), first round (2026-10-08)

**Status:** IMPLEMENTED, Blender evidence only. Not yet verified in Studio.

**Scripts:**
- Builder: `tools/blender/werewolf/build_werewolf.py`. Its output is `art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend`.
- Review renders: `tools/blender/werewolf/render_review.py`, with poses from `tools/blender/werewolf/poses.py`.

**Rig:**
- The frozen R15 gameplay rig is unchanged.
- Cosmetic `X_` bones, all rest-pose safe, chain depth ≤ 3:
  - `X_Tail_01..03`
  - `X_Ear_L/R`
  - `X_Jaw`
  - `X_Brow_L/R`
- All seven sockets travel as markers.

**Validator:** `validate_skin.py` gives **PASS**.
- 7952 triangles (≤ 8000).
- Carry gap 2.41 (≥ 1.75).
- Bounds (−2.18, −1.73, 0) to (2.18, 2.80, 5.43).

### Deformation history

| Round | Weighting | Result | Renders |
|---|---|---|---|
| g1 | heat weights (ARMATURE_AUTO) | **FAIL**: massive leakage. Thigh/hip webs stretched to the wrists in arms_up and shoulder_extreme; arms_forward dragged the hump, head and chest. | deleted |
| g2 | authored region weights: each sculpt primitive declares the bones it may follow; vertices blend only within their nearest primitive's region, then are smoothed over adjacency | Leakage gone, but **webbing remained**. Root cause was fused geometry, not weights: the single voxel remesh welded the hanging forearm to the haunch. | deleted |
| g3/g4 | separate remesh **shells** (core, left arm, right arm; arm roots sink into the torso-biased shoulder mass), weighted per shell; surface fur pieces copy the body weights at their sunk base as a whole | **PASS (visual)**: no webbing and no candy-wrapping in arms up, forward and back, shoulder extreme, elbows bent, crouch, twist, the 5 Pounce keys, heavy hit and both ragdolls. | `g4_<pose>_{front,34}.png` |

### Known weaknesses (next round)
- With arms forward, the shoulder shingles bunch where the shoulder mass carries arm weight. Readable, but lumpy.
- The arm shell interpenetrates the shoulder mass at shoulder-extreme angles. It is hidden by the fur shingles in the 3/4 view, but needs a check in the side view.
- The review camera is fixed on the origin, so `pounce_flight`, `pounce_impact` and `pounce_recover` partly leave the frame. The camera should track the root (tooling fix).
- The cream panel's edge is jagged because paint is per face. Pass E will replace it with smooth texture masks.
- Budget headroom is only 48 triangles. Any further accents must be paid for elsewhere.
