# Skeleton silhouette exploration: "The Rattle Bruiser"

**Branch:** `art/skeleton-production`, from the production-ready Ghost checkpoint `30b6f17`.
**Scope:** silhouette exploration only. No full modelling yet.
**Brief (art bible):** an oversized skull, a barrel ribcage, chunky toy-like bones with **visible gaps between segments**, an expressive jaw, a cartoony brawler built for collapse-and-reassembly comedy. Gameplay: Rattle Apart (`SimConfig` skel: DURATION 0.5, RADIUS 8, COOLDOWN 8), a scramble brawler and stubborn defender. Collapse colour is yellow (art bible impact table).
**Contract:** front ≥ −1.76, width ≤ 6.31, height ≤ 8.19, carry distance ≥ 1.75 from `(0, 5.5, −1.5)`, minimum width 1.79, feet on the ground; identifiable from silhouette alone at phone size.

## Round 1 (2026-10-12): S1–S5. REJECTED as generic

- **Script:** `tools/blender/skeleton/skeleton_round1.py` (the Witch's lofted vocabulary; every piece a separate chunk so the gaps are real).
- **Blend:** `art/blender/monsters/skeleton/explore/SS_Skeleton_Round1.blend`
- **Renders:** `art/renders/skeleton/s1_*`

| Variant | Idea | Contract |
|---|---|---|
| S1 Bulldog | Knuckle-walker: skull low and forward on a big barrel, huge fists near the ground, underbite | OK (front −1.75) |
| S2 Bobblehead | Giant cranium on a small body, jaw hanging open and off to one side | OK |
| S3 Barrel Drum | The ribcage is the character: a huge rib barrel, small crooked skull, club fists | OK |
| S4 Leaning Stack | Crooked stack of floating chunks leaning forward, skull cocked | OK |
| S5 Lantern Jaw | Nutcracker: the jaw bigger than the cranium, one fist up in guard | OK |

All five pass the contract (blockout density 12.6k–13.5k triangles; production cuts it, as for the Ghost and Witch).

**Verdict:** they read as **a stock cartoon skeleton toy**, the generic look the art bible forbids.
- The skull is a plain ball with googly sockets; no brow, cheekbones or carved character. It isn't CROOKED & CANDLELIT.
- The ribs read as a ladder or radiator (flat horizontal bars), not a barrel, from the front and the thumbnail.
- The limbs read as bead chains (sausage bones with knob balls): many small even gaps instead of a few big, deliberate ones.
- The jaws are too small to be expressive, except S5.
- What works: S1's knuckle-walking fists and forward skull (a brawler stance), S3's barrel mass, S5's lantern jaw. Gaps do read in the silhouette; they just need to be fewer and bigger.

## Round 2 direction (next)

1. **Skull as the signature:** a heavy, crooked, carved-feeling skull with a thick brow ridge, chunky cheekbones and an asymmetric socket pair (one squinting, one wide). No round ball, no googly eyes. Ember pupils deep in the sockets.
2. **The jaw is the expression engine:** a big, separate, under-slung jaw (S5 scale) that can drop, grin and clack; a few chunky, uneven teeth, one missing.
3. **A barrel, not a ladder:** ribs that curve around a rounded barrel volume (bowed hoops seen in 3/4, ends that taper toward a sternum), with 3 big gaps, not 5 thin slats.
4. **Fewer, bigger gaps:** two or three segments per limb with one bold gap at each joint; big brawler fists and boot-like feet. Gaps sized to read at phone size and to set up Rattle Apart.
5. **Brawler stance with intended asymmetry:** S1's knuckle-walk and forward skull, mixed with S5's jaw; one fist bigger; a lean.
6. **Explore 3–4 variants** on S1 × S5 energy. Judge front, 3/4, side, back, the gameplay camera and the black thumbnail.

## Round 2 (2026-10-12): A–C rejected, sub-round 2b: D wins

- **Script:** `tools/blender/skeleton/skeleton_round2.py` (`-- --b` for 2b). Every piece is a carved superellipse slab or a single-shaft bone; pieces stay separate so the gaps are real.
- **Blends:** `art/blender/monsters/skeleton/explore/SS_Skeleton_Round2.blend`, `SS_Skeleton_Round2b.blend`
- **Renders:** `art/renders/skeleton/s2_*`, `s2b_*`, including `*_lineup_silhouette.png` and `*_lineup_night.png` beside the production Werewolf, Witch and Ghost.

| Variant | Verdict |
|---|---|
| A Knuckle Bruiser | Rejected: too boxy (reads as a robot/golem); the skull is lost in the silhouette; fists planted like extra feet |
| B Lantern Maw | Rejected, but its domed skull and jaw read best: carried into 2b |
| C Crooked Tank | Rejected: a lopsided blob in silhouette; the skull merges with the big shoulder |
| D Maw Bruiser (2b) | **Winner** |
| E Maw Guard (2b) | Rejected: the guard fists cover the jaw and face (also a carry-readability risk) |

2b fixes from A–C: rounder carved vinyl forms; a bigger skull whose dome rises above the brow; ribs that wrap a dark plum core and thin toward a tapered sternum; one thick, near-straight shaft per limb segment (the dog-bone flare made beads on short bones); knuckles forward; the pelvis tucked under the barrel; size matched to the other three.

**D, the Maw Bruiser:**
- **Skull:** a domed, slightly crooked cranium over a heavy brow shelf; chunky cheekbones (the right chipped smaller); uneven plum sockets (left squinting) with ember carved-light slits; a nose notch; an upper tooth row.
- **Jaw (the signature):** a huge separate lantern jaw, wider at the chin, jutting and slightly skewed, one tooth missing. Reads front, 3/4, side and in the thumbnail.
- **Barrel:** three wide rib bands wrapping a dark core; a chest mass, not a ladder.
- **Limbs and gaps:** big elbow, wrist, waist and knee gaps; broad forearms; oversized fists hanging low, the right one bigger; short thick legs; boot feet.
- **Stance:** shoulders and skull pitched forward, low and broad.
- **Contract:** front −1.66, width 5.11, top 6.11, carry distance 2.70: OK.
- **Lineup:** distinct from all three (the only bony, gapped, knuckle-walking mass), the same toy scale and carved-light face language.

**To carry into production:** fists need carved finger and knuckle breaks (they read as balls); the rib bands should sweep more diagonally; one skull crack and a higher left shoulder for asymmetry; triangle count down from ~35k blockout density.
