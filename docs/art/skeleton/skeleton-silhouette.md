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
