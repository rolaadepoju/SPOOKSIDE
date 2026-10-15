# The Gate (Hub hero asset)

The Hub's Current Game entrance: centre stage, the warmest light in the Hub, a live board with the Current Game, and walking up to it is PLAY ([HUB_UX](../../ux/HUB_UX.md) §2; [HUB_MINIMUM_SLICE](../../reconciliation/HUB_MINIMUM_SLICE.md): "Required, hero asset … Blender, new"). It replaces the stand-in, the Crooked Suburb woods gate tagged `TEMP_GateStandIn` in `src/server/Maps/HubPlaza.luau`.

**Status (2026-10-15): v2 MODELED and validated in Blender; code integrated with a clean fallback; NOT IMPORTED.** The import uploads meshes under RolaWorks, which the lead does. Until `ServerStorage.HubKit.HUB_Gate` exists the Hub places the stand-in exactly as before.

## Why v2 (critique of v1, 2026-10-14)

v1 was two stone pillars banded with timber, a stone voussoir arch with a keystone, and a plum veil with a glowing spiral filling the arch. Against the brief:

- **Generic silhouette.** Two symmetric pillars and a round arch is every monument gate; screenshot it without UI and it reads "gate", not "SPOOKSIDE".
- **A portal, not a town.** The glowing spiral veil is a teleport effect. The Hub's Casual round plays on this server, and the Gate must never suggest travel.
- **No mechanism.** Nothing moves, so the Gate cannot answer the player. The leaves, bell and board give it something to do.
- **Cold centre.** The warm light was a rim on a dark veil; the middle of the Gate was a flat plum wall.

## Design (v2)

A crooked, asymmetric storybook **town entrance** that works like a machine. Sheet: `docs/art/reference/hub/HubGate_DesignSheet.png` (silhouette closed / open / side, and the lit states).

- **Left, the gatehouse tower.** It's slate-blue and half-timbered and leans out over the street. It has a shingled pent skirt, a jettied open belfry with a **bell**, a lit arched window, a twisted teal spire with a Curl and a crescent vane, and a big wooden **cog** on its face. The cog's chain runs to the left jamb and a stone counterweight hangs from it. This is the tallest, coolest part of the silhouette.
- **Right, the board post.** A stubby crooked stone post with a candle **lantern** on top and a bracket arm. The live **Current Game board** hangs from the arm on two chains.
- **Between them.** A sagging timber lintel and a bowed "eyebrow" timber rise to the **town crest**: a carved medallion with the gold Curl, under a little shingled birdhouse hood whose point faces the plaza. A lantern hangs over the threshold.
- **Two hinged plank leaves**, of unequal width and height. The crooked tops rise to a peak where they meet. Iron strap hinges end in Curls. Each leaf has a carved crescent window lit from behind, so the closed Gate has two sleepy eyes. They swing **away from the plaza** on real pivots.
- **A worn flagstone threshold** with a candle stand at each front corner.

The centre is warm and active: the leaves, crescents, lanterns, candles and the inner light behind the leaves. The outer silhouette is cool and moonlit: the tower, spire and stone. There is no veil, no swirl, no neon and no pumpkin orange.

## Parts, budget, validation (Blender, 2026-10-15)

| Part | Origin | Triangles |
|---|---|---|
| `Frame` (tower, post, lintel, crest, threshold, stands, chain) | base centre | 5,876 |
| `LeafL` | its hinge | 720 |
| `LeafR` | its hinge | 600 |
| `Bell` | its axle | 356 |
| `Cog` | its axle | 376 |
| `Board` | its hook | 408 |
| `Candles` (every flame; the code tints it) | base centre | 224 |
| **Total** | | **8,560** (budget 9,000; every mesh far under the 20k limit) |

- Materials: one (M_CS_Kit2, the imported **CS_KitAtlas2**). The import needs no new texture.
- Non-manifold edges and exposed inward islands: 0 on every part.
- Size: 23.7 × 30.3 × 7.3 studs (X, Y up, Z). The opening is about 9 studs wide.
- Pivots, sockets and colliders are in `assets/hub/hub_gate.json` → `rig`. The builder also generates them into `src/shared/Maps/Hub/HubGateRig.luau` for the code, so the two never drift.

**Render critique** (`art/renders/hub/hub_gate_{front,three_quarter,player_eye,open,back}.png`, read after each pass):

- **Pass 1.** The stacked straight beams and the flat hood read as a torii, which was wrong. The tower was a plain box. The crescents read as angry brows. The front camera cropped the spire, and the Gate was 448 tris over budget.
- **Pass 2.** The upper beam became a bowed timber arch rising to the crest. The tower got a pent skirt, studs and a jettied belfry. The crescents now tilt outward. Smaller Curls brought it under budget.
- **Pass 3.** The crest got a smooth full-density Curl. The hood was turned so its gable faces the plaza (a triangle, not a lid). A stray side window that read as a speaker was removed.
- **Still to push:**
  - The right post is plain.
  - The Blender review renders show the lit glass white. In Roblox the CS_KitAtlas2 EmissiveTint makes it candle amber.
  - The lit states in the sheet differ mostly by light, which the runtime adds.
  - The side depth is thin, which is natural for a gate.

## Import (lead; uploads under RolaWorks)

1. Rebuild (the FBX is gitignored):
   `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/hub/build_hub_gate.py`
2. In Studio: File → Import 3D → `art/export/hub/HUB_Gate_NoMat.fbx`.
   - Set **Creator to RolaWorks** and use **Set Pivot to Scene Origin**.
   - Keep the seven MeshPart names: `Frame LeafL LeafR Bell Cog Board Candles`.
   - Name the Model `HUB_Gate`.
3. Copy the kit's `CS_KitAtlas2` SurfaceAppearance (from any pass-2 kit mesh) onto every part **except `Candles`**. The code colours `Candles` and turns it Neon.
4. Check ownership: `MarketplaceService:GetProductInfo(<meshId>)` → RolaWorks.
5. Save the model as **`assets/hub/kit/HUB_Gate.rbxmx`** (the folder maps to `ServerStorage.HubKit` in `default.project.json`). Then set `"imported": true` in `assets/hub/hub_gate.json`.
   - **No attachments are needed.** `Maps/HubPlaza` adds them from `HubGateRig`.

## Integration (code, done; inert until the import)

- **`Maps/HubPlaza`.** When `ServerStorage.HubKit.HUB_Gate` has every part, the plaza does the following. Otherwise it places the stand-in as before (`Maps/PropKit` warns once).
  - Places the Gate facing the spawn crescent (`GATE_FRAME`, yaw 180°).
  - Adds the pivot attachments (`HingeL/R`, `BellAxle`, `CogAxle`, `BoardHook`) and the socket attachments.
  - Makes the meshes visual-only (the frame occludes the camera, `MapOccluder`) and adds the rig's invisible colliders (tower, post, jambs, sill).
  - Lights `Candles`, puts the Hub's warmest light (`GateLight`) behind the leaves, and adds an invisible `BoardFace` part for the board.
  - Moves the PLAY prompt to `PortalCentre` and moves the notice board aside.
  - Tags the Gate `HubGate`, with streaming Persistent.
- **Gate states.** `Shared/UX/HubGateView` (pure, specs in `tests/HubGate.spec.luau`) maps this player's Gate Ticket state to a mood:

  | Mood | Ticket states | Leaves | Lights |
  |---|---|---|---|
  | asleep | loading | shut | low |
  | resting | blocked, resting | shut | low candles |
  | waiting | closing, ending, full, underway | a crack open | — |
  | inviting | upcoming, loadout, live | ajar | candles lit, bell wakes |
  | called | enrolled, queued | well open | — |
  | ready | picking, ready, stepping | wide open | the way through lit |
  | away | in the round | left open | — |

  - Coming back from a round plays the **return** beat: the leaves swing in from wide open and settle heavily, the bell gives a soft ring and the candles flare once.
- **The ticket and the Gate are one object.**
  - `UI/Screens/HubScreen` hands every ticket it prints to `Presentation/Cinematic/HubGatePresentation.show`, and every accepted press to `.pressed`. A press nudges the leaves and the bell answers.
  - The hanging board prints the ticket's own kicker, word and status in a SurfaceGui, and the world PLAY prompt speaks the same word.
  - The Gate Ticket architecture is unchanged.
- **Motion.**
  - The hinges have weight: Back easing overruns and settles, and heavier swings take longer.
  - The cog winds with the leaves (2.4° per leaf degree), and the board answers the bell.
  - There is no per-frame work: tweens only.
  - Reduced Motion snaps the leaves and keeps the bell and board still. Reduced Flash skips the candle flare.
- **The stand-in.** Without the hero, only the Gate light and the prompt's word follow the mood.

**Needs Studio** (never verified here):

- The import itself, pivots after "Set Pivot to Scene Origin", and the leaves turning about the right axis and direction.
- Board text legibility from the spawn crescent, and the candle Neon look.
- The Hub republish.
