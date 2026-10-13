# Team-mode map requirements

Layout requirements and conceptual archetypes for Capture and Hoard maps. Rules: [[CAPTURE_DESIGN]], [[HOARD_DESIGN]], [[TEAM_MODE_SHARED_RULES]]. Map contract: [[MODES_AND_MATCH_FLOW]] §8. Back to [[TEAM_MODES]].

**Nothing here builds or modifies a map.** The archetypes are concepts, not production or asset commitments. Every production-visible piece follows the authored-mesh rule ([art-bible.md](../art/art-bible.md) §17). The numeric targets are checked against route-graph versions of each concept by `tools/mode-design/map-checks.mjs` (planning only). Results are in [[TEAM_MODE_MODEL_REPORT]].

## 1. Requirements for every team-mode map

| # | Requirement | Tag |
|---|---|---|
| M1 | Designed for **16 players**. Dense playground, never an empty field ([[PRODUCT_BLUEPRINT]] §13). | LOCKED PRODUCT RULE |
| M2 | **Rotational symmetry:** 180° for Capture, 90° for Hoard. Dressing may differ by side. Collision, route lengths, heights and sightlines may not. | BASELINE CANDIDATE |
| M3 | **Reachability bands.** Every surface a pumpkin or player can rest on is either reachable by **every** monster or by **none**. Until per-monster jump clearance is measured in Studio, use the greybox measurement: jump then Pounce put the feet about 6 studs above the floor, and an 8-stud crate and 12-stud wall top weren't reached ([monster-abilities.md](../greybox/monster-abilities.md), pre-playtest check 3). So keep walkable ledges ≤ 4 studs (reachable) or ≥ 10 studs (unreachable, tagged `NoRest`). Anything between needs a ramp or stairs. These margins are PLACEHOLDERs. No objective route may require a specific monster's attack. | BASELINE CANDIDATE |
| M4 | **`NoRest` surfaces** (roofs, fence tops, lamp tops, anything above the reachable band) are tagged so a pumpkin resting there is reset after 3 s ([[TEAM_MODE_SHARED_RULES]] §8). | BASELINE CANDIDATE |
| M5 | **Out of bounds:** kill height (`FloorY` / `OutOfBoundsDepth`, existing), plus `OutOfBounds` volumes for water, the woods edge and pits. Throwing over the boundary triggers them at once. | BASELINE CANDIDATE |
| M6 | **Lane widths:** ≥ 10 studs everywhere (the existing `MapLayout.MIN_LANE_WIDTH`), ≥ 14 on main routes, so one Hex Gust cone (12 range, 30° half-angle) can't seal a main lane. Every choke under 14 has a bypass. | BASELINE CANDIDATE |
| M7 | **Collision facts to design around:** bodies pass through each other (no body-blocking); a loose pumpkin collides and rolls, and the ground damping settles it in about 2 s (greybox); a carried pumpkin doesn't collide. Doors can't be held shut by standing in them. | existing |
| M8 | **Throw space:** objective rooms have at least one **throw window** or opening of 6 × 6 studs or more to the outside, so a thief can pass out of a crowded room. A charged upward throw arcs about 14 studs (greybox), so ceilings over pass lanes are either ≥ 16 studs or deliberately low to stop lobs. | BASELINE CANDIDATE |
| M9 | **Camera:** third-person camera with wall handling. Avoid lanes under 10 studs wide with ceilings under 12 (occlusion and clipping). Keep objective stands clear of overhead clutter, so the carried pumpkin (carried about 4.5–5.5 studs above the root) is never hidden inside geometry. | BASELINE CANDIDATE |
| M10 | **Readable sides:** each team's territory carries its kit symbol and pattern on banners, doors and floor decals. Lighting stays the map's plum/teal and candle palette. Team identity is never saturated orange, red, magenta, yellow or cyan. | LOCKED PRODUCT RULE (colour reservations) |
| M11 | **Landmarks:** one central landmark visible from every lane, plus one landmark per territory, for orientation on a phone screen. | BASELINE CANDIDATE |
| M12 | **Spawn rooms** have ≥ 2 exits, and at least one leads **forward without passing through the team's own objective room**. Without that, spawn-to-centre time and Hearth congestion both suffer; `map-checks` caught this in two early concepts. | BASELINE CANDIDATE |
| M13 | **Small-lobby gates (FUTURE):** optional flank doors that stay closed when a match starts with ≤ 8 players. Every route rule must hold both with the gates open and with them closed. | FUTURE |
| M14 | **Performance:** dressing within the LOW tier budget at 16 players. Hoard piles are anchored visual tiers, not 50 simulated parts. | LOCKED PRODUCT RULE (performance tiers) |
| M15 | **Lantern budget and intro markers:** per mode, the existing `MapLayout` conventions (≤ 32 lanterns, required camera markers). Team modes add markers per mode (§6). | existing + BASELINE CANDIDATE |

## 2. Capture layout specification

### 2.1 Numeric targets (BASELINE CANDIDATE; PLACEHOLDER numbers; checked by `map-checks.mjs`)

| Target | Value | Why |
|---|---|---|
| Footprint | about 300–360 × 200–240 studs | Fits three routes and a centre without empty space |
| Pedestal spacing (straight line) | 260–300 studs | Gives the carrier route below |
| **Main carrier route**, stand to stand, walking | **14–22 s** (about 225–350 studs at 16 studs/s) | Long enough for passes and interceptions, short enough for 3 captures in 8 minutes |
| Independent routes (no shared node) between the stands | **≥ 3** | No single mandatory choke |
| Second and third independent routes vs main | ≤ 1.35× and ≤ 1.6× | Flanks are real options, not detours |
| Own spawn → own stand | 3–7 s | Defence is recoverable |
| Defensive depth | Own spawn → stand ≤ 0.45 × enemy spawn → that stand | Defenders always get there first |
| Spawn → centre (first contact) | 7–13 s | Fast opening without spawn rushes |
| Hearth (objective room) exits | ≥ 3 (front, left, right), plus a throw window | Turtles can be broken (S2) |
| Main lane width | ≥ 14 studs | M6 |

### 2.2 Structure

```
 [Spawn A]─┐                                                  ┌─[Spawn B]
           │  ┌── left flank (back lanes, tower) ───────────┐  │
 [HEARTH A]┼──┼── front: yard → main street → CENTRE ──────┼──┼[HEARTH B]
   (stand +│  └── right flank (alleys, patch) ─────────────┘  │  (stand +
   circle) │        side shortcuts (porch roofs, ±5 studs)     │   circle)
```

- **Hearth (objective room).**
  - The home pumpkin's stand sits at the centre of the capture circle (radius 8, co-located: "bring theirs to yours").
  - There are three entrances (front, left, right) and a throw window.
  - Pillars or low beams break Pounce lines across the room.
  - The stand area is wide enough to path around a collapsed Skeleton.
  - The stand is visible from each entrance for its last 25–35 studs only, so there's no long sightline to it.
- **Defensive depth:** a front yard 20–40 studs deep between the Hearth and the centre lanes. Defenders can intercept carriers there without standing on the stand.
- **Centre (neutral):** a plaza with one landmark and **group-fight space**. It's the shortest path, never the only one, and it breaks sightlines between the two halves.
- **Flanks:** two flank routes, each 1.2–1.4× the main route. Under 180° symmetry, one team's left flank arrives on the other team's right. So each Hearth needs genuinely separate left and right entrances. If they merge, the flanks merge too (a failure caught during concept checks).
- **Side shortcuts:** short vertical hops (+4–6 studs by stairs or ramps) that trade exposure for time.
- **Verticality:** at least one raised route per half (balcony, gantry, terrace), reachable by everyone through ramps, with drop-downs that rejoin the main lanes.
- **Line of sight:**
  - No sightline from either spawn to the enemy stand.
  - Every carrier route has open stretches where interceptors can see and reach the carrier. No fully enclosed stand-to-stand route.
  - Long open sightlines (≥ 60 studs) exist only across the centre, where passes and interceptions should happen.
- **Carrier route timing:** main 14–22 s walking (about 15–17 s at a dash-assisted carry pace); flanks 18–28 s.

## 3. Capture archetypes (concepts)

Measured on the route-graph concepts in `tools/mode-design/maps.mjs`:

| Concept | Theme | Spacing | Main route (walk / carry) | Routes | Route ratios | Spawn → stand | Spawn → centre |
|---|---|---|---|---|---|---|---|
| **Lantern Feud** | Crooked Suburb: two cul-de-sacs facing off across Lantern Plaza | 270 | 18.6 s / 14.8 s | 3 | 1, 1.32, 1.32 | 4.0 s | 12.7 s |
| **Twin Wings** | Mansion grounds: two wings of one crooked mansion, ballroom between, gardens outside | 280 | 19.3 s / 15.4 s | 3 | 1, 1.27, 1.27 | 3.8 s | 10.1 s |
| **Last Train** | Moonlit trainyard: two depots, a turntable centre, boxcar corridor, signal gantry | 300 | 21.0 s / 16.7 s | 3 | 1, 1.25, 1.25 | 4.0 s | 9.8 s |

### Lantern Feud (Crooked Suburb)

- **Hearths:** two crooked parlours at the ends of the street, each with a porch front door, a side door into a Leaning Row lantern alley, and a side door with a window onto the back gardens.
- **Centre:** Lantern Plaza, with the shrine reused as the central landmark. The Bell Tower terrace (+5) and the pumpkin-patch mound form the two flank crossings.
- **Shortcut:** porch-roof hops (+4) between the alley and the main street.
- **Identity:** the existing suburb's district language, read across the street as "us vs them".
- **Scale note (current blockout):** the Keep the Pumpkin layout is 224 × 224 (`bounds ±112`). With stands on the existing back lanes (x = ±92), stand spacing would be about 184 studs and the main route about 12–13 s walking, **below** the 14 s target. A Capture configuration of the suburb needs the Hearths pushed out to about x = ±135, extending the street past the current woods edge. That's an environment-art decision for later; this spec doesn't modify Crooked Suburb.

### Twin Wings (mansion grounds)

- **Hearths:** two wing parlours.
  - Front: a portrait gallery leading to the grand hall and the ballroom (the main route).
  - Left: conservatory doors to the hedge garden and the hedge-maze heart.
  - Right: terrace doors to the fountain lawn, plus the stair to the balcony and the roof walk.
- **Verticality:** a chandelier catwalk spans the ballroom 18 studs up, a raised route between the roofs. Drop-downs into the ballroom are deliberate fight starters.
- **Spawn:** the servants' quarters, with a forward servants' passage to the grand hall that skips the parlour (M12).

### Last Train (moonlit trainyard)

- **Hearths:** two depot halls with a platform gate, a freight door and a ticket office.
- **Centre:** a turntable with an engine that rotates on a slow loop. It's presentation and cover only and **never moves players**.
- **Routes:**
  - Coal hills and water-tower crossings form the two flanks.
  - A signal gantry spans the turntable 14 studs up, a raised pass lane.
  - The **boxcar corridor** is a narrow (10-stud) shortcut, never the main lane.
- **Risk to watch in a real build:** long open sidings make long passes easy. Check pass completion against the target.

## 4. Hoard layout specification

### 4.1 Numeric targets (BASELINE CANDIDATE; PLACEHOLDER numbers; checked by `map-checks.mjs`)

| Target | Value | Why |
|---|---|---|
| Footprint | about 220–280 studs square | Four territories plus a centre plus an outer loop |
| Own spawn → own hoard | 2.5–6 s walking, and ≥ 25 studs apart | Safe spawns without safe hoards |
| Hoard → centre | 5–10 s | Waves are worth contesting from every hoard |
| Hoard → neighbouring hoard | 7–13 s | Raids on neighbours are a commitment, not a stroll |
| Hoard → opposite hoard | 10–18 s | Raiding across the map is possible but costly |
| Hoard exits (approaches into the yard) | ≥ 3 | Multiple raid approaches |
| Independent routes to each neighbour's hoard | ≥ 2 | No single gate between neighbours |
| Best neighbour route avoiding the centre vs best route | ≤ 1.35× | The centre is never mandatory |
| Symmetry | All four teams' hoard → centre times within 5% | Fairness |

### 4.2 Structure

```
              [T1 hoard yard]
         border ╱     │     ╲ border
      patch 4-1      mid       patch 1-2
   outer loop ─── inner ring ─── outer loop
 [T4 yard] ─ mid ── CENTRE ── mid ─ [T2 yard]
   outer loop ─── inner ring ─── outer loop
      patch 3-4      mid       patch 2-3
         border ╲     │     ╱ border
              [T3 hoard yard]
```

- **Four readable territories,** each with its kit banners, a territory landmark, and its hoard yard.
- **Hoard yard:**
  - The hoard (cellar door, cart, tent cellar or stilt-house hatch) sits with its **maw** facing into a yard with three approaches: one toward the centre and one toward each neighbouring border.
  - The hoard pile is visible from the yard approaches, and the pile's silhouette is visible from the centre (bank sightline management: you can see *how much* they have from afar, but you can't see *who is guarding* until you commit).
  - Yard cover breaks Pounce lines across the maw.
- **Spawns:** 25–50 studs from the hoard, behind the territory and not inside the yard. Defenders arrive in 2–4 s, but a spawn never doubles as a guard post.
- **Neutral centre:** the main harvest patch, plus one landmark (carousel, mill, shrine). It's the biggest group-fight space, but each wave puts half or more of its pumpkins at the borders, so holding the centre doesn't hold the harvest.
- **Border patches:** one between each pair of neighbours, equidistant from both hoards. They're where neighbours meet and where third parties arrive.
- **Outer rotation loop:** back lanes or docks around the outside connecting every territory's back gate. Raiders use it to come in from behind; defenders use it to rotate.
- **Cross-map shortcuts:** at least one raised or under route through the centre (mill loft, Ferris-wheel gantry, terrace) that's faster than walking round but exposed.
- **Verticality:** each territory has at least one raised overlook that sees its own yard and one border patch. It's reachable by everyone.
- **Movement loops:** inner ring, outer loop and border spokes, so no player has to backtrack.
- **"Four dead corners connected to a centre" is a failure.** The outer loop and border patches must carry real traffic. Telemetry: route-zone usage ([[TEAM_MODE_ANALYTICS]]).

## 5. Hoard archetypes (concepts)

| Concept | Theme | Spawn → hoard | Hoard → centre | → neighbour | → opposite | Hoard exits | Routes to neighbour |
|---|---|---|---|---|---|---|---|
| **Carousel Crossing** | Haunted fairgrounds: four sideshow tents around a crooked carousel | 4.2 s (40 studs) | 8.8 s | 10.4 s | 17.6 s | 3 | 3 |
| **Four Stilts** | Swamp town: four stilt-house hoards on a boardwalk ring around a flooded mill with a loft | 4.3 s (39 studs) | 8.8 s | 11.1 s | 17.5 s | 3 | 3 |
| **Harvest Crossroads** | Crooked Suburb: one hoard per compass district around Lantern Plaza | 4.6 s (50 studs) | 5.4 s | 9.5 s | 10.7 s | 4 | 4 |

### Carousel Crossing (fairgrounds)

- **Hoards:** each sideshow tent (fortune teller, strongman, hall of mirrors, puppet theatre) has a tent cellar.
- **Centre:** a slowly turning carousel (presentation only, never moves players) and an inner ring of game stalls. Border patches sit in the gaps between tents (pumpkin vines under bunting).
- **Outer loop:** the midway behind the tents.
- **Verticality:** the Ferris wheel is a landmark only. Raised walkways over the tents overlook the borders.

### Four Stilts (swamp town)

- **Hoards:** each stilt house holds its hoard 8 studs up, reached by **two ramps and a back dock stair** (three approaches). Raiders must climb, and defenders hold height.
- **Centre:** a flooded mill with a **loft** (a vertical shortcut). Boardwalk junctions are the border patches, and outer docks form the rotation loop.
- **Water** is an `OutOfBounds` volume. Throwing a pumpkin into the swamp wilts it (neutral) or sends it home (tagged).

### Harvest Crossroads (Crooked Suburb)

- **Hoards:** one per compass district: the Bell Tower terrace (N), the Graveyard crypt (E), the Pumpkin Patch shed (S) and a Leaning Row porch (W).
- **Spawns:** the existing back-lane district spawns (four per district).
- **Centre:** the shrine and plaza ring. Corner houses are the border patches, and the back lanes are the outer loop.
- **Fit:** this concept meets the Hoard targets at the existing 224 × 224 scale. The compact suburb suits Hoard better than Capture.
- **Caveat:** the real districts aren't rotationally symmetric (the terrace is +5, the graveyard has gates, the patch has a mound). A Hoard configuration needs a measured fairness pass so each district's hoard → centre and hoard → neighbour times stay within 5%.

## 6. Marker contract additions (for the implementation lane)

Existing `Modes/MapObjectives` kinds: `spawn` (per team), `base` (Capture capture point), `homePumpkin`, `hoardBank`, `pumpkinSpawn`. Proposed additions and clarifications (BASELINE CANDIDATE, Phase A in [[TEAM_MODE_IMPLEMENTATION_HANDOFF]]):

| Marker or attribute | Mode | Meaning |
|---|---|---|
| `base` co-located with `homePumpkin` | Capture | The capture circle is centred within 2 studs of the stand (validation rule) |
| `pumpkinSpawn` + `Patch` (`centre`, `border:1-2`, …) | Hoard | Which wave patch a point belongs to; each border patch needs ≥ 2 points, the centre ≥ 4 |
| `NoRest` (tag on parts) | both | Unreachable resting surfaces (§1 M4) |
| `OutOfBounds` (volume) | both | Instant objective reset and player reposition (M5) |
| `LobbyGate` (FUTURE) | both | Doors closed for small lobbies (M13) |
| `RouteZone` (volume with a zone id) | both | Coarse area ids for route-usage telemetry. Positions are never logged raw. |
| `CameraMarker` per mode (`capture_side_reveal_1/2`, `hoard_side_reveal_1..4`) | both | Side-reveal shots (existing marker convention) |

- Team modes also need **mode-specific layout validation**, the equivalent of `MapLayout`'s Keep rules: per-team spawn counts, Hearth exits, maw clearance, patch counts and symmetry tolerance.
- `map-checks.mjs` is the planning version. The production checker belongs in `Maps/` (Phase C/F).
