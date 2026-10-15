# Cross-platform requirements

PC, mobile and console are first-class targets. A system is not done if it only works properly on mouse/keyboard or a high-end PC. Back to [[00_HOME]]. Product rule: [[PRODUCT_BLUEPRINT]] §2.

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**.

## 1. Definition of done for any player-facing system (LOCKED)

- [ ] Usable with keyboard + mouse, touch, and gamepad, with no input method required that another platform lacks.
- [ ] Readable on a phone screen and on a TV at couch distance.
- [ ] Respects safe areas (notches, TV overscan) and never overlaps Roblox's built-in UI.
- [ ] Gamepad focus navigation works on every interactive screen (no hover-only affordances).
- [ ] Runs within the LOW quality tier budget on a supported lower-end phone.
- [ ] Survives reconnect and network instability without leaking state.
- [ ] Honors accessibility settings (§7).

## 2. Input architecture (LOCKED)

- Gameplay reads **actions**, never devices. The five universal actions are `Move`, `Jump`, `Dash`, `GrabThrow`, `MonsterAttack`; debug actions stay Studio-only.
- Actions use the Roblox **Input Action System** (`InputContext` / `InputAction` / `InputBinding`) under Server Authority, proven in the greybox (`greybox/server/init.server.luau`). Contexts are created per player on the server, as the Server Authority model requires.
- All bindings come from one data table (`src/shared/Input/InputBindings.luau`) listing, per action, its keyboard keys, gamepad buttons and touch button slot. No `KeyCode` literals in gameplay code.
- Touch buttons are bound to the same actions as keys and pad buttons. Their layout is Figma-owned; their **existence** is guaranteed by the binding table (every gameplay action has a touch slot).
- Menus and gameplay never both take a button (`src/shared/UX/MenuInput.luau`, applied by `UI/Kit`): the Hub plaza keeps the gameplay actions off, a blocking menu turns each action off (gamepad B is Back there), and a menu never cuts a held press: an action held as the menu opens stays live until the player lets go, so a charged throw is thrown by its own release, never by a menu opening.
- No engine Shift Lock: its default key is Left Shift, which is Dash. The game's own camera locks the cursor (§3a).
- **UNRESOLVED:** throw aim assist strength per input method ([PROJECT_STATE.md](../../PROJECT_STATE.md) Decision 2: "Not locked yet"). The architecture keeps an `aimAssist` profile per input type so tuning never edits gameplay code.
- **Rebinding (FUTURE):** stored in `Settings.Controls` as action → binding overrides, validated against the action list.

Working default bindings (TUNABLE):

| Action | Keyboard/mouse | Gamepad | Touch |
|---|---|---|---|
| Move | WASD | Left stick | Thumbstick |
| Jump | Space | A / Cross | Jump button |
| Dash | Left Shift | B / Circle | Dash button |
| Grab / Throw (hold to charge) | E | X / Square | Grab button |
| Monster Attack | Q | Y / Triangle | Attack button |

## 3. Camera (LOCKED)

- Third person only. No first-person, and `CameraMaxZoomDistance`/`MinZoomDistance` are bounded so no zoom gives a tactical advantage (TUNABLE limits).
- Behind/above framing, camera-relative movement, wall handling (no seeing through walls).
- Throws and aimed attacks follow the camera direction; the server reads the camera direction it is given and clamps it (the greybox reads `Player:GetCameraState()`).
- Gamepad camera uses stick sensitivity curves; touch uses drag on the free screen area. Equivalent visibility across platforms.
- Reduced Camera Motion and Camera Shake settings scale every authored impulse and FOV punch.

Code: `src/shared/Input/CameraConfig.luau` (every camera tunable: zoom limits, shoulder framing, FOV, collision, look rates, FOV punch cap) and `src/shared/Input/ControlSettings.luau` (per-device sensitivity, gamepad deadzone, invert, zoom preference, Reduced Camera Motion, Camera Shake, UI scale, mobile button size, volumes; `sanitize` clamps untrusted values). Specs: `tests/Controls.spec.luau`, `tests/Camera.spec.luau`.

### 3a. The gameplay shoulder camera (implemented 2026-10-15, Studio check pending)

SPOOKSIDE owns its third-person camera. Shift Lock is never offered (`StarterPlayer.EnableMouseLockOption` is off; it was bound to Left Shift, which is Dash).

| Piece | Owns |
|---|---|
| `Shared/UX/CameraPolicy` (pure) | Who owns the camera and the pointer, from facts: **shoulder** whenever the local body is a simulation actor (The First Knock, the Beginner Yard, Casual Keep on a Match server and in the Hub's round, Ranked, Custom); **standard** (Roblox's own camera, free cursor) for a Hub social body; **cinematic** (hands off) while an authored sequence holds the camera |
| `Shared/Input/CameraRig` (pure) | Look input to yaw/pitch (mouse px, stick with deadzone and curve, touch drag rate), pitch limits, basis, collision easing |
| `client/Camera/ShoulderCamera` | The Scriptable camera: pivot at head height, `SHOULDER_OFFSET` right, `DISTANCE` behind; look from the locked mouse, the right stick or a touch drag (a `TouchDelta` binding below the touch thumbstick's sinking context, like Roblox's camera) |
| `client/Controllers/CameraController` | Applies the decision every frame: camera type, cursor lock, the body's facing, restores on hand-back |

Rules:

- **Mouse:** cursor locked to the centre and hidden in gameplay; the mouse turns the camera. **Gamepad:** never locked, the right stick turns it. **Touch:** never locked; a drag on free screen area turns it.
- **Released, framing kept:** any UI/Kit modal (Monster Select, the Hub books, Settings, Feedback, Results/Postmatch, the tutorial reward sheet and gate notice, the first pick), the results and select routes even before their modal, a pointer request (`Kit.requestPointer`: The First Knock's CHOOSE), the Roblox menu, or **holding Alt** (to click the HUD's Settings seal). Closing them restores the lock with the first mouse deltas dropped (no jolt).
- **Hub plaza:** Roblox's standard camera and a free cursor, by decision: a social space full of pointer UI with nothing aimed and its gameplay actions off. Its zoom is held between `MIN_ZOOM` and `MAX_ZOOM` (no first person).
- **Facing:** over the shoulder the body faces the camera's yaw through the engine's own synced rotation input (`UserGameSettings.RotationType`, which the Server Authority PlayerModule replicates as its `RotationAction` / ControlState and applies in the simulation on both sides). Nothing sets a body CFrame from the camera. Facing returns to physics while ragdolled or in hit-stop (the PlayerModule would otherwise hold a ragdoll upright) and while a fresh body waits for its spawn placement.
- **Collision** mirrors Roblox's Poppercam rules the maps are authored against (Maps/MapVisuals): opaque collidable parts block (kit occluders, terrain), characters and the pumpkin body never do, see-through collidable parts (invisible layout colliders) are passed, non-collidable art never blocks. It pulls in at once and relaxes out.
- **No moonwalking** (Presentation/Stride): backing up plays the run clip in reverse; strafes and diagonals turn the skin's hips toward the movement (presentation only).

## 4. UI (LOCKED rules, visuals Figma-owned)

- All production UI comes from Figma ([[FIGMA_UX_MAP]]), designed per Desktop, Mobile and Console/TV.
- Scale with screen size and a user UI-scale setting. Minimum touch target and minimum TV text size are design-system tokens (TUNABLE).
- Every screen declares its gamepad focus order and back behavior.
- No information carried by hover alone, color alone or sound alone.

## 5. Performance (LOCKED intent, numbers TUNABLE)

- Production target: a **16-player** stress case with 16 skins, custom animation, cosmetics, several attacks, the pumpkin, Lit Fuse, map FX, lighting, UI and cinematics.
- Quality tiers **HIGH / MEDIUM / LOW**. Decorative effects reduce first. Gameplay readability (telegraphs, carrier beacon, team indicators, hit tiers) never reduces.
- Real tests required later on PC, console, mobile and a lower-end supported phone. Multi-client Studio on one PC verifies replication and server behavior, not device performance.
- Per-frame client work scales with visible players; presentation controllers must skip off-screen and far actors (FUTURE LOD rules).

## 6. Readability (LOCKED)

- Team indicators use shape/pattern plus color.
- The pumpkin's glowing orange is reserved for the objective during gameplay ([art-bible.md](../art/art-bible.md)).
- Meaningful audio cues (Lit Fuse heat, incoming heavy attack) have a visual equivalent and optional text.

## 7. Accessibility settings (LOCKED list, defaults TUNABLE)

| Setting | Effect |
|---|---|
| Reduced Camera Motion | Shortens or replaces cinematic camera moves; disables FOV punch |
| Camera Shake | 0–100% scale on all impulses |
| Reduced Flash / Effects | Caps flash intensity and particle density |
| Audio categories | Master, Music, SFX, Voice/UI, Ambience |
| UI Scale | User multiplier on top of automatic scaling |
| Controller navigation | Always on for gamepad; focus visuals always visible |
| Mobile button size | Small / Default / Large |
| Subtitles / cue text | Text for meaningful audio cues |
| Haptics | Supplementary only; never the only signal |

These live in `Settings` in the profile ([[PLAYER_DATA_AND_PROGRESSION]]).

## 8. Network instability (LOCKED)

- Clients send intent only; a dropped packet never corrupts authoritative state.
- Reconnect rules per match type: [[PLACE_AND_MATCH_ARCHITECTURE]] §9.
- No simulated-latency profiles are used in testing (project decision); instability handling is verified with real disconnect/rejoin flows.
