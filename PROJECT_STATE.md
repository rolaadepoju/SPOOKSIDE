# SPOOKSIDE Project State

> Superseded (2026-10-19): this page is a historical snapshot from 2026-10-12. the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md. the Ranked ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend; III is the entry division. The Wick, Haunted and Crowned ladder, RP and Night Fare no longer exist. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches). First Night is a free early-player reward and the paid Founder concept is dead. Casual is same-server in the Hub; Ranked and Custom use the reserved Match place.

Last updated: 2026-10-12

## Project

- **Name:** SPOOKSIDE
- **Git branches:** `main` is production. The throwaway monster greybox lives on `greybox/monster-abilities`.
- **Git remote:** none configured yet
- **Phase:** preproduction and game design. The physics spike and the monster greybox are done. Production gameplay implementation has not started.

## Product blueprint (2026-10-12)

[docs/PRODUCT_BLUEPRINT.md](docs/PRODUCT_BLUEPRINT.md) is now the canonical full-game direction, with the architecture docs in `docs/architecture/` and the UI contract in `docs/ux/FIGMA_UX_MAP.md`. Where this file's older decisions conflict with the blueprint (6–8 player counts, no hub, one fixed ability per monster, Keep the Pumpkin as the only mode, PC-and-mobile-only, no Ranked), the blueprint wins; see its "Superseded assumptions" table. The Early Access launch slice and date below are **not** changed by the blueprint; which blueprint systems ship at Early Access is an open scope decision.

## Production constraints (locked)

- **Team:** one primary developer, using Claude Code heavily for engineering, tooling, documentation, testing, Roblox Studio workflows, Figma and Blender.
- **Capacity:** there is no fixed cap on weekly hours. That is not a reason to overscope. Scope must stay realistic for one person to polish, test and maintain.
- **Principle:** design big, launch small, expand fast. Design the complete long-term game first. The architecture must support the full vision without building all of it before Early Access.
- **Quality bar:** anything that can't be polished properly moves to post-launch updates. Cut features rather than ship unfinished or generic content.

## Early Access launch target (locked)

- **Target:** public Early Access around October 18–21, 2026, while Halloween 2026 is still relevant. This date is intentionally aggressive.
- **Launch slice:** a sharply reduced slice of the full game, not the full long-term game.
  - Mode: Keep the Pumpkin (the flagship).
  - Map: 1 highly polished map, likely Trick-or-Treat Street.
  - Monsters: 4 (Ghost, Werewolf, Witch, Skeleton). Pumpkin was removed from the playable roster. See Decision 2.
- **Launch priorities:**
  - fun core movement
  - grabbing, carrying and throwing
  - knockback and physics
  - readable abilities
  - strong map interactions
  - custom characters and assets authored in Blender
  - a polished HUD and menu designed in Figma
  - PC and mobile support
  - strong VFX, audio and animation feedback
  - basic progression and mastery
  - a small, high-quality cosmetic set
  - enough polish that creator clips look intentional and production-quality
- **Post-launch candidates:** Midnight Carnival, plus more modes and maps, as fast updates after launch or during Halloween week if needed.

## Decision 2: audience, skill and identity (locked)

### Primary audience

- **Primary:** roughly ages 9–15. Mobile is the most important accessibility constraint.
- **Secondary, and still important:** teens, older players, creators and more competitive players.
- The game must be understandable almost immediately. Movement, positioning, throwing, map knowledge and ability timing should give it enough depth to stay fun after many matches.
- When accessibility conflicts with hardcore complexity, readability and fun win. Don't flatten the skill ceiling unnecessarily.

### Skill philosophy

- Easy to learn.
- Skill comes from movement, positioning, throwing, timing, map knowledge and ability use.
- No complicated combo systems or hidden techniques are required to enjoy the game.
- No hidden randomness decides competitive outcomes.
- Environmental chaos is visible, understandable and mostly triggered by players.
- Short rounds make losses cheap.
- Active participation progresses mastery even when a player loses.
- No ranked mode and no skill-based matchmaking at Early Access. *(Superseded 2026-10-12: Ranked is part of the product, see [RANKED_SYSTEM.md](docs/architecture/RANKED_SYSTEM.md); its launch timing is part of the open launch-slice decision.)*
- **Not locked yet:** how throw aim assist works. Mobile will need assistance. The greybox prototype will decide its strength and whether PC, controller and mobile differ.

### Permanent identity

- SPOOKSIDE is a year-round, spooky-cute monster world.
- Halloween is the launch season and the strongest initial visual theme. It does not limit the game permanently.
- Where practical, seasonal decorations and content are kept separate from map geometry that matters to gameplay.
- Future seasonal updates fit into the same monster world. They don't reskin the game's identity.

### Early Access roster

1. Ghost
2. Werewolf
3. Witch
4. Skeleton

- Pumpkin was removed as a playable monster because it conflicts visually with the Keep the Pumpkin objective. It can return later if its design is made unmistakably different from the carried objective, or if objective variants make the ambiguity irrelevant.
- Skeleton should eventually lean into expressive physical comedy and strong personality, such as bones separating and reassembling. Its full kit is not designed yet.

## Decision 3: core gameplay loop (locked)

Items marked *prototype candidate* or *tuning candidate* are directions to test, not final mechanics.

### Universal verbs

- **Locked verbs:** Move, Jump, Dash, Grab/Throw, and one Monster Ability. *(2026-10-12: one **equipped** Monster Attack from a growing per-monster set, see [MONSTER_AND_ATTACK_EXPANSION.md](docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md).)*
- **Cut from Early Access:**
  - a dedicated punch
  - block or parry
  - crouch or slide
  - double jump
  - wall-tech inputs
  - grabbing other players
- No complicated combo inputs.
- Dash is mainly a movement verb. When it validly collides with another player, it can also cause a light bump.

### Movement

- The Early Access prototype uses Roblox's standard character foundation (the Humanoid), not a fully custom character controller.
- *Prototype candidate:* a short dash that works on the ground and in the air, with a cooldown.
- All monsters use a standardized gameplay rig and collision footprint, even when their visual meshes and silhouettes differ a lot.
- Unique silhouettes must not create competitive hitbox advantages.

### Grab and Throw (one context input)

- **Near a loose objective:** GRAB.
- **While carrying:** THROW.
- **Near an eligible throwable prop:** GRAB.
- The objective is never picked up automatically by touch.
- The server decides contested pickups.
- Short re-pickup lockouts are used where needed to prevent pickup and drop spam.

### Throwing

- Throws follow the camera's direction.
- *Prototype candidate:* tap for a quick throw, hold to charge.
- Throw strength, arc, charge duration and aim assistance are tuned through the greybox.
- Aim assist strength is not locked.

### Hit model

- **Locked:** no health bars, and no Smash-style damage percentage that accumulates, for Early Access.
- **Prototype:** two readable impact tiers.
  - **Light:** shove and stagger.
  - **Heavy:** launch plus a brief ragdoll.
- No hidden randomness determines hit outcomes.
- Cooldowns and hit validation control dash spam.

### Ragdoll

- Heavy impacts may trigger a ragdoll.
- *Prototype first:* recovery in roughly 0.6–0.9 seconds.
- After recovery, a brief window prevents another ragdoll immediately.
- Characters that get stuck or go out of bounds are recovered automatically.
- Visual comedy matters, but the time a player loses control stays short.

### Respawning

- Keep the Pumpkin has no permanent elimination and no waiting as a spectator.
- Hazards and going out of bounds cause a brief penalty, then a reposition or reset.
- Prefer repositioning or resetting the existing character over a full rebuild, when that is technically safe and reliable.

### Objective carrier

- **No movement-speed penalty yet.** The prototype starts with normal speed.
- **Starting carrier disadvantages:**
  - the objective is always readable, with a visible beacon
  - the carrier is more vulnerable to knockback
  - heavy hits force a drop
  - *tuning candidate:* pressure that increases the longer they hold, if testing supports it
- Monster abilities are **not** disabled globally while carrying. If balance requires it, each ability can later get its own carrier-safe behavior or restriction.
- Carrying must stay one of the fun parts of the game, not a punishment.
- *Tuning candidate:* a short protection window after pickup, to prevent drop loops that repeat every frame.

### Player grabbing

- Cut from Early Access. It stays a post-launch experimental mechanic only.

### Technical prototype requirements

- **Investigate both physics approaches before locking one.** Roblox's *current* Server Authority model has to be investigated and prototyped, not only traditional client network ownership.
- **Review the current official Roblox documentation** for:
  - `Workspace.AuthorityMode = Server`
  - NextGenerationReplication
  - `PlayerScriptsUseInputActionSystem`
  - fixed simulation
  - prediction
  - RunService simulation bindings
- **Compare the two approaches** on SPOOKSIDE's two critical cases: character knockback and the thrown objective. Neither approach is assumed correct until tested.
- **Security stays server-authoritative** whichever physics approach feels best. The server validates every contact and action the client reports.

### Greybox validation order

1. responsive movement and dash
2. reliable dash impacts that the server validates
3. light and heavy knockback
4. short ragdoll and recovery
5. objective grab, drop and throw
6. contested pickups and pickup lockouts
7. thrown-object physics, and who has control or authority over it
8. throw feel with mouse, touch and controller
9. mobile control ergonomics
10. out-of-bounds reset and repositioning
11. performance and replication with multiple simulated players

**Gate:** about 2–3 days for the physics and core-interaction greybox, as a hard go/no-go. If full ragdoll or aggressive physics can't become responsive and stable quickly, simplify how they look rather than delaying the Early Access launch.

## Decision 4: physics greybox acceptance criteria (locked)

### Test conditions

- **Lag profiles:** use Studio's simulated incoming-replication lag.
  - **L0:** none.
  - **L1:** about 100 ms. This is the main target.
  - **L2:** about 250 ms. This is the stress test.

  PASS means it passes at L1 and is still playable at L2.

  **Superseded:** artificial latency testing (Network Simulator and lag profiles) was later ruled out of scope by project decision. Judge the criteria below without L1 and L2.
- **Players:** at least 4 clients in a local Studio server, and 8 if the machine can handle it.
- **Debug overlay:** the prototype shows the server's view of the current pickup owner, hit tier, cooldowns and lockouts. It also counts validated and rejected hits, with reasons.
- **Repetitions:** use the stated repetition counts, because rates matter more than single impressions.
- **Exploit checks:** a test-only client script fakes reports to the server. It must be removed before Early Access.

### Pass and fail summaries

1. **Movement and dash**
   - **PASS:**
     - your own character responds with no delay you can notice at L1
     - dash fires on the first press, 20 out of 20 times
     - dash distance varies by about 10% or less
     - the server enforces the cooldown
     - no visible snap-back in 20 dashes
   - **FAIL:** input lag equal to the ping, frequent snap-back, clipping through walls, or a bypassable cooldown.
2. **Dash impacts validated by the server**
   - **PASS:**
     - at least 18 of 20 clean hits register, and both sides agree
     - at most 1 of 20 near-misses registers
     - every faked report is rejected and logged
   - **NEEDS TUNING:** 15–17 of 20.
   - **FAIL:** fewer than 15 of 20, more than 2 of 20 hits on clear misses, or any faked report accepted.
3. **Light and heavy knockback**
   - **PASS:**
     - an observer names the tier correctly 10 out of 10 times
     - knockback is consistent within about 15%
     - light hits never ragdoll, and heavy hits always ragdoll outside the anti-chain window
     - no snap-back at L1
   - **FAIL:** knockback fails to apply in more than 1 of 20 hits, snapping at L1, unpredictable launches into geometry, or a client can cancel knockback without the server detecting it.
4. **Ragdoll and recovery**
   - **Test:** 30 heavy hits across varied terrain.
   - **PASS:**
     - every one recovers in 0.6–0.9 seconds plus the get-up
     - no stuck characters, unintended flings or fall-throughs
     - control returns immediately
   - **FAIL:** a stuck state the safety net misses, any fall-through, more than 1 fling in 30, or control lost for more than about 1.5 seconds.
   - **Fallback:** a scripted tumble animation.
5. **Grab, drop and throw the objective**
   - **PASS:**
     - the GRAB prompt appears only in range, for the nearest eligible item
     - uncontested grabs succeed 20 out of 20 times
     - the carried pumpkin stays steady
     - heavy hits always cause a drop, and light hits never do
     - throws follow the camera
     - the overlay shows every client agreeing on the owner
   - **FAIL:** disagreement about the owner for more than about 0.5 seconds, any duplicate, or any loss without recovery.
6. **Contested pickups and lockouts**
   - **Test:** 20 trials of 2–4 players mashing GRAB.
   - **PASS:** exactly one holder every time, clear feedback for the others, lockouts and post-pickup protection enforced, and no rapid hand-off loops.
   - **NEEDS TUNING:** the low-ping player wins almost every time. Decide how much ping bias is acceptable.
   - **FAIL:** two holders, stuck "held by nobody", or a client can bypass the lockout.
7. **Thrown-object physics and authority**
   - **PASS:**
     - the throw releases immediately for the thrower
     - the server-authoritative result converges consistently across clients within a short observable window
     - small temporary prediction differences are acceptable if they resolve cleanly
     - clients can't control where the objective is
   - **FAIL:** duplicate objects, persistent disagreement, large teleports, or a client gains authority over the objective that it could exploit.
   - Record the divergence actually observed and tune from real results. There's no fixed stud threshold.
8. **Mouse, touch and controller throw feel**
   - **Test:** throws at dummies 10, 20 and 30 studs away, plus a moving one.
   - **PASS:** touch reaches at least about 70% of the mouse hit rate, and testers say "it went where I meant".
   - **FAIL:** an input method can't realistically hit moving targets, or touch aiming is ambiguous.
   - A physical controller is not required for the first gate, but controller support must be tested before Early Access.
9. **Mobile ergonomics**
   - **PASS:**
     - on a real phone, the thumbstick and 4 buttons are reachable without moving your hands
     - you can dash and charge-throw while moving
     - at most 1 accidental press in 5 minutes
     - nothing overlaps Roblox's built-in UI
     - works in both landscape orientations and with notches
   - **FAIL:** a core action needs three thumbs.
   - **First risk to test:** with throws that follow the camera, the right thumb has to steer the camera and press throw at the same time.
10. **Out-of-bounds reset**
    - **Test:** 20 falls into hazards, out of bounds, the void, and via the Reset button.
    - **PASS:**
      - every one repositions the player within the target penalty time of about 2 seconds
      - a falling carrier drops the pumpkin
      - a pumpkin that goes out of bounds resets
      - player state is preserved
      - Reset uses the same path
      - the player is never respawned next to the pumpkin or an attacker
    - **FAIL:** a player stuck in the void, a double respawn, a lost objective, or a broken state that forces a rebuild.
11. **Server health and replication**
    - **Judged by:**
      - stable frame and simulation timing
      - no sustained backlog
      - no replication delay that keeps accumulating
      - no growing memory use
      - no noticeable gameplay degradation during the test
    - Record whatever Studio and server metrics are available at test time. There is no single universal threshold.
    - Multi-client Studio testing on one PC is valid for replication and server behavior, but **not** for client FPS or device performance.

### Physics-model comparison

1. Review the *current* official Roblox documentation for Server Authority and traditional network ownership.
2. Build the smallest isolated experiments that compare:
   - local movement responsiveness
   - validated dash impact
   - knockback
   - ragdoll
   - ownership and authority of the thrown objective
3. Choose the more promising architecture and use it for the full greybox.
4. Go back to the other architecture only if the chosen one hits a blocking failure.

Two complete parallel implementations will not be built.

### Device testing

- **Real phones:** testing on a real phone is required before public Early Access. Studio's touch emulation is not sufficient evidence of good mobile UX.
- **Private test place:** published on 2026-10-07 with explicit approval. See "Roblox Studio" below. Nothing else is published without explicit approval immediately before that specific action.
- **Human judgment is deferred.** Criteria that rely on human judgment ("an observer names the tier", "testers say it went where I meant") wait for the full-build playtest under "Testing policy" below. The mechanical parts of every criterion keep being verified internally.

### Go/no-go at the end of the gate (about October 10)

- **GO:**
  - criteria 1, 2, 3, 5, 6 and 7 are PASS or NEEDS TUNING
  - criterion 4 passes or has adopted its fallback
  - no security FAIL
- **SIMPLIFY:**
  - if ragdoll fails, use the tumble animation
  - if knockback fails, use reduced knockback
  - either way, the launch date holds
- **SCOPE CONVERSATION:** if criterion 1 or 5 fails, the core isn't working, so we reassess the launch slice.

## Testing policy (locked 2026-10-07)

### Human playtesting is deferred

- Human and external playtesting is deferred until the full Early Access build is assembled and substantially complete.
- During intermediate development, don't ask the developer to recruit testers, add friends as collaborators, or run outside playtests.
- Until that full-build playtest, never claim that humans have validated fun, balance, readability or role identity. Mechanical results are reported as mechanical results only.

### Internal verification continues throughout

- Roblox Studio solo tests
- Studio multi-client tests, wherever automation and tooling can drive them
- dummies and test harnesses
- automated mechanical checks
- exploit and security tests
- replication checks
- UI verification
- regression testing
- performance checks
- mobile layout and input verification, once those systems exist

### Development environment

- The private **SPOOKSIDE DEV – Greybox Test** experience stays available as a development environment.
- Don't configure outside playtesters or collaborators on it for now.

## Monster customization (locked 2026-10-07)

Character customization is a core long-term requirement. Every monster must eventually support meaningful custom skins and customization without changing competitive gameplay.

### Principles

- Each launch monster (Ghost, Werewolf, Witch, Skeleton) has its own recognizable base design.
- Each monster eventually gets multiple skins designed specifically for that character.
- Skins feel authored and intentional. They are not simple recolors, and not generic accessories slapped onto every monster.
- Some cosmetics can be shared across monsters where they naturally fit. Not every cosmetic has to work on every monster.
- Monster-specific skins are expected, and the character architecture supports them cleanly.

### Gameplay neutrality

- Cosmetics never change:
  - gameplay hitboxes
  - collision footprint
  - ability range
  - movement stats
  - any other competitive advantage
- All gameplay uses the shared standardized rig and collision rules already locked in Decision 3.
- Visual meshes can vary a lot, as long as the shared gameplay skeleton and hull are preserved.

### Customization categories to plan for

- full monster skins
- alternate heads or faces, where appropriate
- hats and head accessories
- back accessories
- trails
- ability VFX variants
- throw and objective effects
- ragdoll and reassembly effects
- emotes
- victory poses
- player banners and cards
- titles
- goal and score celebration effects
- voice or sound packs, later and only if appropriate

### Per-monster cosmetic plan (eventually)

- a default base skin
- several unlockable cosmetic directions
- at least one premium, high-value skin concept
- mastery-related cosmetics
- seasonal variants
- recolors only where they genuinely look good, never as filler

### Production character architecture (requirement)

- The production character architecture supports monster-specific skins **from the beginning**. Adding skins later must not require rewriting the character system.
- The full cosmetic system is not built yet. Only the architecture has to be ready for it.

### Sources of truth

- **Blender** is the source of truth for custom 3D monster assets and skins.
- **Figma** is the source of truth for polished UI covering:
  - monster selection
  - the locker and customization
  - skin previews
  - mastery
  - the shop
  - cosmetic rarity and display
  - equipped items
- Blender production modeling and final cosmetic creation don't start until the production character framework is ready.

## Character rig and skin contract (principles locked 2026-10-07)

The full contract is in `docs/art/rig-contract.md`. It keeps locked requirements, measurements, hypotheses and open questions apart. Only the locked requirements are summarized here.

### Gameplay rig

- One frozen, standardized gameplay template for every monster and skin, on the proven R15-compatible Humanoid foundation, under Server Authority.
- It is never built from a player's avatar proportions.
- Skins can never change:
  - hitboxes
  - collision
  - movement
  - jump
  - mass
  - ability range
  - ability timing
  - ragdoll behavior
  - gameplay sockets
  - competitive advantage
- Hit detection stays server-side and independent of visual geometry.

### Body and skin

- **Locked:** the separation between the standardized gameplay body and a replaceable visual skin.
- **Not locked:** whether visuals are built on the server, the client or both, and how meshes are bound to the body.

### Ragdoll

- Ragdoll acts through the gameplay rig only.
- Skins add no mass, collision, constraints or physics.
- Skeleton's scatter is presentation only.

### Skeleton contract

- An R15-compatible contract skeleton. Names come from the verified reference rig.
- Optional `X_` cosmetic bones are allowed. They're never needed for gameplay, and they must be rest-pose safe: a skin looks acceptable with every `X_` bone at rest.

### Carry and sockets

- A universal carry-clearance envelope. The carry position moves up or forward for everyone, and skins are never squashed to fit it. The exact transform comes from the spike.
- Gameplay sockets (carry, nameplate, telegraph, beacon) belong to the rig. Cosmetic sockets can vary per skin within the bounds.

### Art and production

- **Meshes:** the simplest technique that achieves the look. Rigid, skinned and hybrid are all allowed. Priority: recognizable art, then robustness, then mobile performance, then speed.
- **Budgets:** they must exist, but the exact numbers aren't locked yet. Device-dependent budgets stay provisional until real-device testing.
- **Telegraphs:** fixed telegraph shape and timing, no flashing above 3 Hz, and no large emissive areas in reserved telegraph colours.
- **Animation:** shared animation architecture. Idle, locomotion and ability are custom per monster for Early Access. The victory slot is supported, with no custom clip required. Animation never drives gameplay timing.
- **Pipeline:** Blender `.blend` and texture sources are canonical, `.blend` files go in Git LFS, and exports are generated.
- **Validation:** two stages, Blender before export and Studio after import.

### Presentation quality (locked 2026-10-07)

- **Target:** presentation polish at the level of your video reference, or better. It's a benchmark only: nothing is copied, and SPOOKSIDE keeps its own art direction.
- **Eventually supported:**
  - cinematic monster reveals
  - in-engine cutscenes, and map and mode intros
  - hero poses
  - authored camera paths with FOV, impulse and framing
  - animated title cards and layered UI motion
  - lighting cues and authored VFX
  - winner sequences
  - a high-quality Lit Fuse presentation
  - presentation specific to each monster
- **Later framework:** a reusable Presentation/Cinematic framework with cancellation, gameplay-camera restoration and multiplayer sync where needed.
- **Constraints:**
  - Monsters must never be limited to stiff, default-R15-looking motion.
  - Gameplay timing stays server-authoritative.
  - Mobile keeps the composition and readability cues.
- **Details:** `docs/art/rig-contract.md`, section 17.

### Combat and ability animation (locked 2026-10-07)

- **Custom-authored attacks:** every monster's attacks and abilities are custom-authored, with anticipation, release, impact, follow-through and recovery.
- **Not allowed:** stock Roblox attacks, tween-only motion, or reused arm swings.
- **Impact treatment:** authored to the keyframe, in light, heavy and signature tiers (the Lit Fuse burst is signature).
- **Flashes:** controlled and short. No full-screen strobing, and the 3 Hz limit still applies.
- **Motion identity:** each monster must be recognizable from its motion alone.
- **Animation markers:** presentation-only. The server owns gameplay timing and hit validation.
- **Extensibility:** the animation framework must support future melee, lunge, slam, cast, charge, multi-stage and cinematic attacks.
- **Details:** `docs/art/rig-contract.md`, section 18.

## Art direction: CROOKED & CANDLELIT (approved 2026-10-08)

The full rules are in `docs/art/art-bible.md`, which keeps LOCKED rules, PROVISIONAL tuning targets and TO VALIDATE items apart. The rig contract always wins over the art bible.

- **Locked:** identity (cute-creepy at about 70/30, no gore, no realistic horror, no simulator look); carved-light eyes as a signature; the Curl motif, used sparingly; painted-vinyl material language; the four monster directions; gameplay signal colours, with glowing pumpkin orange reserved for the objective during gameplay; Ink Snap impacts that darken rather than flash white; the presentation-double concept for cinematics; Midnight Paper & Ink UI; the Crooked Suburb environment with Halloween as a seasonal layer; anti-slop rules; the self-critique checklist; the autonomous decision priority.
- **Provisional:** triangle, material and texture budgets, proportion ratios, roughness, impact timings, FOV punch and camera values. Deviations are logged in the art bible, section 15.
- **To validate:** eye readability on phones, the painted look through FBX and `SurfaceAppearance`. Werewolf deformation, carry clearance and multi-character readability passed in the Studio preview (2026-10-10).
- **Production order:** Werewolf first, on branch `art/werewolf-production`. The map and final UI wait for the production-monster checkpoint.

### Werewolf "The Hunchback Hunter" production status (2026-10-10)

The branch is `art/werewolf-production`, not merged. Production `src/`, main and `greybox/monster-abilities` are untouched. **Nothing has been uploaded.** The real Studio 3D Importer import (local, Upload to Roblox verified off) passed on 2026-10-10 (Pass L). **Status: PRODUCTION-READY DEFAULT MONSTER** (2026-10-10, Pass M: runtime playback, markers, transitions and multi-client verified), pending real-device phone and performance validation. Clips are RolaWorks dev assets (IDs in the Werewolf log). The full log is in `docs/art/werewolf/werewolf-production.md` (Pass K). The roadmap is in `docs/ROADMAP.md`.

| Area | Status | Evidence |
|---|---|---|
| Silhouette, rig, validator | DONE: frozen R15 plus 8 `X_` bones, 7 sockets; validator PASS (7,950 triangles, 2 materials, carry gap 2.41) | `validate_skin.py` |
| Face | PASS: the jaw-cavity blend fixed the wide-jaw separation; amber Neon eyes with dark pupils read in Studio | `studio/s1_face_attack.jpg`, `s1_eyes_pupils.jpg` |
| Fur, material | PASS on the real import: `SurfaceAppearance` with colour plus a baked roughness map (satin painted vinyl); the spine band separates a night pack | `studio/s2_import_eyes_satin.jpg`, `s2_import_night_pack_beacon.jpg` |
| Deformation, ragdoll | PASS in Studio (Roblox skinning): shoulders (bunching fixed), armpits, neck, hips, jaw, Pounce keys, ragdolls; live knockback follow | `studio/s1_shoulders.jpg`, `s1_ragdolls.jpg`, `s1_runtime_play.jpg` |
| Gameplay neutrality | PASS with the werewolf skin live: mass 14.2551, heavy/light/ragdoll inside the no-skin spread, 0 visual query hits | Pass K |
| Animation | PASS in real Roblox playback: idle, run v2 (speed-matched lope), upper-body carry v2, Pounce; markers ≤ 20 ms; transitions and multi-client verified | Pass M, `studio/s3_runtime_*.png` |
| Carrier presentation | PASS: carry pose, pumpkin-orange beacon outline and curl tether (`spikes/character/shared/Presentation.luau`) | `studio/s1_night_pack_beacon.jpg` |
| Ink Snap | PASS for the static ink frame on the real import; the claw slashes are counter-tinted to read signal red under the plum grade. Runtime timing, camera and sound are UNPROVEN. | `studio/s2_inksnap_red_*.jpg` |
| 3D Importer local import | **PASS**: 24 bones, 7 sockets exact, Studio SkinValidator PASS, V2import runtime neutral, Upload verified off | Pass L, `studio/s2_importer_upload_off.png` |
| Witch carry blockout | DONE: the crooked, bent-back, curl-tipped hat clears rest, carry, throw and a 10° forward wobble at 2.0 and 2.6 (minimum margin 0.22) | `docs/art/witch/witch-carry-clearance.md` |

| Witch silhouette Round 3 | DONE: C6 Corkscrew Sack (face hollow under the brim, lumpy bell, corkscrew crown that reads crooked from the front) | `docs/art/witch/witch-silhouette.md` |
| Witch rig-fit blockout | DONE: R15 buried, hat chain on UpperTorso, Hex Gust poses, validator PASS (7,430 tris); carry PASS in every carrying pose (throw 0.49) | `docs/art/witch/witch-rigfit.md` |

| Witch face and casting-hand rig | DONE: carved-light eyes and grin on X_Eye/X_Lid/X_Grin (6 expressions), X_Finger/X_Thumb (fist, claw, splay); validator PASS | `docs/art/witch/witch-production.md` |

| Witch materials (first cut) | DONE: felt/wool painted atlas, roughness map, emissive glow; Werewolf lineup reviewed; validator PASS (7,765 tris) | `docs/art/witch/witch-production.md` |

| Witch deformation, clips, export | DONE: sweep-parameter weights, stretch-checked pose suite; idle, run, upper-body carry and Hex Gust (0.2 s windup) clips; FBX round-trip PASS (28 bones, 7 sockets) | `docs/art/witch/witch-production.md` |

| Witch Studio validation, round 1 | PARTIAL: neutrality, Hex Gust timing and VFX pass. The first clip uploads play flipped (FBX animation import rest mismatch), so the clips were rebuilt as KeyframeSequences. Three skin fixes (missing bones, hat hole, glow) are ready for re-import. | `docs/art/witch/witch-production.md` |

| Witch Studio validation, round 2 (runtime) | PASS: re-imported skin (28 bones), neutrality, idle, run, carry, Hex Gust, markers (release aligned within 1 ms), VFX, transitions. The true 2-client run is outstanding (needs the Studio Test UI). | `docs/art/witch/witch-production.md` |

| Witch 2-client gate | PASS: remote idle, run, carry, Hex Gust (all four phases plus markers), ragdoll and get-up, re-grab; drift 0; no stuck tracks | `docs/art/witch/witch-production.md` |

**Witch status: PRODUCTION-READY DEFAULT WITCH** (2026-10-11), pending real-device phone and performance validation.

| Ghost 2-client gate | PASS: remote idle, run, carry, Phase (markers, ForceField look, echo), heavy hit → ragdoll → get-up, carry → drop → re-grab, Phase while carrying; drift 0; no doubled or stuck tracks | `docs/art/ghost/ghost-production.md` |

**Ghost status: PRODUCTION-READY DEFAULT GHOST** (2026-10-12), pending real-device phone and performance validation.

| Skeleton production (D "Maw Bruiser") | DONE: rig-fit, face rig, builder, material, deformation (rigid, overlap-checked), clips (idle, run, carry, Rattle Apart), FBX; inside-out normals found in Studio and fixed | `docs/art/skeleton/skeleton-production.md` |

| Skeleton single-client runtime | PASS: RolaWorks clips, Rattle over the collapse ragdoll, markers, heavy-hit break, carry, neutrality | `docs/art/skeleton/skeleton-production.md` |

| Skeleton 2-client gate | PASS: remote idle, run, carry, Rattle (reassembly and shove from server state), heavy-hit break, carry chain, beacon ownership swap; drift 0; no doubled or stuck tracks | `docs/art/skeleton/skeleton-production.md` |

**Skeleton status: PRODUCTION-READY DEFAULT SKELETON** (2026-10-12), pending real-device phone and performance validation.

**Next:** all four launch monsters are production-ready. The next roadmap phase (production gameplay, map, UI, presentation) has not started.

## Monetization: cosmetic only (locked 2026-10-07)

This locks the monetization principle within Decision 10. Prices, currencies and the catalog are still open.

- Early Access monetization is cosmetic only.
- No paid stat advantages.
- No stronger monsters sold for Robux.
- No paid abilities.
- No pay-to-win progression.
- All launch monsters remain free.
- Revenue can come from desirable skins, effects, animations, banners, emotes and similar customization.

## Repository

- The base Rojo scaffold is committed and the working tree is clean.

## Toolchain

Installed versions:

| Tool | Version |
|---|---|
| Rojo | 7.7.0 |
| Wally | 0.3.2 |
| Selene | 0.31.0 |
| StyLua | 2.5.2 |

## Roblox Studio

- The Roblox Studio MCP is connected and verified.
- A fresh Roblox Baseplate is open.
- `rojo serve` was tested successfully.
- Studio is connected to Rojo, and the repo synced correctly to:
  - `ReplicatedStorage.Shared`
  - `ServerScriptService.Server`
  - `StarterPlayer.StarterPlayerScripts.Client`
- **Greybox place:** `greybox-monsters.rbxlx`, synced from `greybox-monsters.project.json` by `rojo serve` on port **34874**. The production project is never served into it.
- **Published development experience (2026-10-07, with explicit approval):**
  - **Name:** SPOOKSIDE DEV – Greybox Test
  - **Owner:** the RolaWorks group (446344096)
  - **Universe id:** 10769820302
  - **Root place id:** 120497627415625
  - **Privacy:** Private and not discoverable, with no monetization
  - **Team Create:** on, the dialog's default
  - It holds only the greybox content. No production SPOOKSIDE experience exists yet.
- **Private dev platform experience (2026-10-13, authorized by the developer for persistence verification):**
  - **Name:** SPOOKSIDE DEV - Platform Test
  - **Owner:** the RolaWorks group (446344096), checked per place with `GetProductInfo`
  - **Universe id:** 10770745836
  - **Places:** Router (start) 102083241386412, Beginner 117252960645693, Hub 79897567833540, Match 131727241603398
  - **Privacy:** private ("Only available to you and your collaborators"), not released, no monetization, no products
  - **Team Create:** off; builds are published from the repo with *Publish As*
  - **Studio API access:** on (HTTP, third-party sales and teleports off)
  - Test infrastructure only: wired into `PlaceConfig` under its own universe entry with profile scope `dev`. Verification record: `docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md`.
  - **Builds:** `node tools/roblox/build-dev-places.mjs`. Since 2026-10-14 the Router, Hub and Match places build from `default.project.json` (the Match place carries the Crooked Suburb kit and builds its reserved map), and Beginner from `production-test.project.json` (DEV GREYBOX YARD). Earlier builds used `production-test` for Match too. Republished 2026-10-14 (UTC) with the place-role gate, the Router arrival loop and the dev place label, then again from `24eaa12` on TextChatService (`ChatVersion = TextChatService`, set in the Rojo projects) with `/spk` answered only to allow-listed developer UserId 1400765970.
- **Dev test assets (2026-10-08, character-framework spike):** owned by RolaWorks and off sale. Not production assets.

  | Asset | ID |
  |---|---|
  | SPOOKSIDE DEV - Animation Marker Test | 97335531929808 |
  | SPOOKSIDE DEV - Animation Playback Test | 81163407061992 |

  No mesh assets were uploaded for the spike. The Crooked Suburb kit meshes and atlases were imported under RolaWorks on 2026-10-13 (ids in `assets/environment/crooked_suburb/`). The hero Keep pumpkin is modeled but **not imported** (`docs/art/objective/hero-pumpkin.md`).
- **Character spike place:** `character-spike.rbxlx`, local and never published, served on port **34875**.

## Blender

- Blender 5.2.2 LTS is installed.
- The MCP for Blender addon (version 1.8) is connected on port 9876 and was verified through Claude.
- Custom 3D assets will be authored in Blender rather than relying on random Toolbox assets.
- **Safety rule (locked 2026-10-08):**
  - Destructive build, reset and export scripts run only in a dedicated background Blender (`blender -b --factory-startup`).
  - Never factory-reset or reload the interactive session, and never alter unrelated files or saved preferences.
  - Verify the target before destructive operations.
  - See `docs/art/rig-contract.md`, section 15.

## Figma

- The Figma MCP is authenticated and verified.
- Design file: https://www.figma.com/design/rKQFL22WY1iGJOyYzX5gtP/SPOOKSIDE-UI?node-id=0-1&p=f&m=draw
- The file is currently blank. It will become the source of truth for UI design.
- The P0 slice screens exist in code ahead of Figma (2026-10-14, at the developer's request). They are **provisional, not approved**: `docs/reconciliation/FIGMA_PRIORITY_SLICE.md` §9.

## Not built yet (updated 2026-10-14)

The production code now has the gameplay simulation, Keep the Pumpkin, the four monsters, persistence, the platform (Router, Beginner, Hub, Match), progression and economy, and provisional P0 slice screens. Current state: `docs/reconciliation/CANONICAL_STATE.md` ("Since this snapshot") and `docs/reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md`.

Still missing:

- **Approved UI.** Figma is blank; the code-built screens are provisional.
- **Audio.** None exists; the brief is proposed in `docs/art/audio-brief.md`.
- **Analytics delivery.** Events are validated and buffered, never sent (`docs/testing/ANALYTICS_AUDIT.md`).
- **Quality tiers (HIGH / MEDIUM / LOW) and any device performance test** (`docs/testing/PERF_SNAPSHOT_2026-10-14.md`).
- **Final environments:**
  - the Beginner Yard (dev greybox yard only);
  - the Hub (a dev plaza from kit pieces with a stand-in Gate);
  - the hero pumpkin import (modeled, not uploaded).
- **Content:** alternative attacks, cosmetics, Shop and Battle Pass content.
- **Modes and lobbies:** the Capture and Hoard runtimes (Keep the Pumpkin is the only runtime mode); a live Ranked queue (needs 8 accounts); Customs UI.
- **Live verification of Hub → Match → Hub** (prepared: `docs/testing/MORNING_LIVE_TEST.md`).

## Preproduction decision log

Decisions are resolved in this order. A decision is marked locked only once it has been approved.

1. Constraints: team, timeline, launch target, platforms. **Locked.**
2. Audience, skill philosophy, and permanent monster identity versus seasonal Halloween identity. **Locked.**
3. Core loop: shared verbs, hit model, elimination. **Locked.**
4. Physics and network feasibility greybox. **Acceptance criteria locked.**
   - The spike is closed and **Server Authority is selected** (`docs/spikes/physics-authority.md`).
   - The monster-ability greybox is built and mechanically checked (`docs/greybox/monster-abilities.md`).
   - *The formal go/no-go result is not recorded yet.*
5. Keep the Pumpkin ruleset.
6. Session structure.
7. Monster framework. Must meet the "Production character architecture" requirement above.
   - The rig and skin contract principles are locked.
   - The character-framework spike is **complete** (2026-10-08, `docs/spikes/character-framework.md`).
   - **Locked and verified:**
     - frozen R15 gameplay rig (`art/rig/rig_reference.json`)
     - separation of visual skin and gameplay body
     - visual body: an imported FBX skin, built on each client and driven every frame from the gameplay joints
     - **FBX** as the production format, with exact export and import settings
     - gameplay neutrality
     - socket contract, with sockets travelling as `<Socket>_Att` markers
     - animation-controller direction: the server plays gameplay-body clips; client presentation clips play on the skin's own Animator
     - marker behaviour: markers fire where a track plays and don't replicate
     - Blender and Studio validators
   - **Provisional:**
     - carry transform (0, 5.5, −1.5) with a 1.75-stud clearance radius, until the real Witch and the other launch monsters are validated
     - budgets
     - Ghost phase opacity
     - anything device-dependent
   - **Unproven until real monsters or devices exist:**
     - Werewolf deformation
     - Witch robe and hat
     - Ghost readability in production lighting
     - Skeleton scatter
     - final animation and art quality
     - device performance
8. Map framework.
9. Art direction. **Approved 2026-10-08: CROOKED & CANDLELIT** (`docs/art/art-bible.md`), with locked rules, provisional tuning targets and items to validate kept separate. Monster directions locked: Ghost "The Taffy Phantom", Werewolf "The Hunchback Hunter", Witch "The Hat That Walks", Skeleton "The Rattle Bruiser". Impact language Ink Snap, UI Midnight Paper & Ink, environment The Crooked Suburb at the Edge of the Woods.
10. Progression and monetization. *The cosmetic-only principle is locked.* The catalog, currencies and pricing are open.
11. Launch scope, confirmed against the actual schedule.
12. Clip and social features.
13. The GDD.

## How to maintain this file

Update this file after:

- a meaningful milestone that has been verified
- a major architectural decision
- a change to the tools or the pipeline

Record only facts that have been verified, and update the "Last updated" date with each change.
