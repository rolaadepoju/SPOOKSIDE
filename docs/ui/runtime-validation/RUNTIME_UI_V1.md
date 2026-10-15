# Midnight Paper & Ink: runtime UI V1 (implementation and validation record)

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](../SPOOKSIDE_DISPLAY_TYPEFACE.md).


Branch `integration/full-production`, starting commit `e74ac6f`. The approved direction
([FINAL_PASS_V1_1](../FINAL_PASS_V1_1.md), [previews/final-pass](../previews/final-pass/)) is now the
Roblox runtime UI. Gameplay rules are unchanged; only presentation and the copy-free Current Game
action ids changed. (Keep's win condition changed separately on 2026-10-14: it is timer-based with
no score cap, so the HUD shows the score alone.) Back to [00_HOME](../../00_HOME.md).

**Verification status.** Every headless gate passes (652 specs, lint, both type checks, static UI
checks, all seven Rojo builds, dev-place validation, balance smoke). The client UI also type-checks
against the full Roblox API definitions. **No Studio session, playtest, device test or screenshot was
possible from this cloud session** (no Studio MCP and no computer control were available), so nothing
below claims in-engine verification. §7 is the Studio checklist that still has to run.

## 1. What the runtime now has

| Design piece | Runtime module | Data |
|---|---|---|
| Tokens (night places, paper things, candle = act/you) | `src/client/UI/Theme.luau` | — |
| TEMP shape kit (face + plate, 9-slice slots) | `UI/Ink/Shapes.luau` | — |
| Ink Snap motion | `UI/Ink/Motion.luau` over `UX/MotionPolicy` | Settings: Reduced Motion, Reduced Flash |
| Type roles, icons, glyphs, focus mat | `UI/Ink/Type`, `Icons`, `Glyphs`, `Focus` | `UserInputService.PreferredInput`, live `GameplayInput` bindings |
| Buttons, seals, index tabs, steppers, toggles | `UI/Ink/Controls.luau` | — |
| Plaques, Coin chip, level hex, XP tube, stamps, toasts, doorway cards, attack card, Lit Fuse pips, live portraits | `UI/Ink/Pieces.luau` | `ReplicatedStorage.MonsterSkins` (ViewportFrame) |
| One route at a time | `UX/UiRoute` + `UI/Router` | `PlaceRole`, `CasualState`, `MatchState.Phase` |
| Layout (every major rect) | `UX/UiLayout` + `Kit.layout` / `Kit.place` | the device safe area (`ScreenInsets = CoreUISafeInsets`) |
| Hub: your corner + Settings seal | `Screens/HubScreen.luau` | `query.hub` profile (`UX/HubViews.corner`) |
| Gate Ticket (Current Game) | `Screens/Hub/GateTicket.luau`, `UX/GateTicketView` | `SpkData.CurrentGame` (`primary`/`secondary` action ids) |
| Index tabs + books (Locker, Rewards, Profile, Ranked) | `Screens/Hub/Books.luau`, `UX/HubViews`, `UX/RosterView` | `query.hub` (locker `roster`); claims via `reward.daily` / `reward.playtime`; EQUIP via `loadout.save` (live on the plaza body) |
| Settings, Feedback | `Screens/SettingsPanel.luau` (`UX/SettingsView`), `Screens/FeedbackPanel.luau` | `Input/ControlSettings`; `feedback.submit` |
| Monster select (hero, one attack card, rail, READY) | `Screens/Match/MonsterSelect.luau`, `UX/MonsterSelectView` | `RequestLoadout` (pending selection), `ReadyUp` (commits the selection); `SpkData.Roster` (owned / locked) |
| Keep HUD (strip, objective, Lit Fuse, tips, actions) | `Screens/Match/KeepHud.luau`, `UX/KeepHudView` | `MatchState` Scores, Carrier, PhaseEndsAt (no ScoreTarget: Keep is timer-based since 2026-10-14); objective `fuse` |
| Touch actions (right thumb) | `KeepHud` (InputBinding `UIButton` under each server-built InputAction) | `Settings.MobileButtonSize` |
| Action cooldowns: READY or NOT READY on Dash, Grab/Throw and the Monster Attack (§8) | `UI/Ink/ActionCooldown` (dial + tracker), `Screens/Match/ActionWatch`, `UX/ActionCooldownView` | body `dCd`, `abCd`, `lockEnd`, stun/ragdoll/attack state; pumpkin `holder`, `locked`, `noGrab`; `GameplayInput.Enabled`; `Gameplay/Simulation.clock()` |
| Top 3, Scoreboard, Rewards, choice | `Screens/Match/Postmatch.luau`, `UX/PostmatchView` | `MatchState.Results` (now with steals), `SpkData.Rewards` |
| Mastery candles (ten per monster, 2026-10-15) | `UI/Ink/MasteryCandles` (shrine + pips), `Screens/Hub/MasteryPanel` (Locker page), `Screens/Match/MasterySelectPips` (Monster Select), `Screens/Match/ProgressBand` (postmatch Account and Mastery progress), `UX/MasteryView` | `query.hub` `mastery`, `SpkData.Mastery` (snapshot), `SpkData.Rewards` `mastery` / `account` (settled before/after) |
| Through the Gate (same server) | `Screens/GateTransition.luau` | `CasualState` changes |
| Router / Ranked / Custom travel card | `Screens/TravelCard.luau` (unchanged role) | staging pushes |

Removed: the Hub sidebar and stretched PLAY card, plum cards, the old Keep HUD, loadout grid,
podium cards, text scoreboard and reward list, and the Hub's use of the travel card. Superseded
`SliceViews.currentGame` / `playStatus` are deleted; `MatchScreens` is now a router over the three
`Screens/Match` modules.

## 2. Contracts that changed

- **Current Game** (`Shared/Platform/CurrentGame`): every view carries `primary` (and `secondary`):
  `JOIN_UPCOMING`, `OPEN_LOADOUT`, `JOIN_CURRENT`, `QUEUE_NEXT`, `ALREADY_ENROLLED`, `DISABLED`,
  `READY`, `RETURN_SOCIAL`, `PLAY_NEXT`. Ids only, no copy; the legacy `action` stays for older
  clients. `CurrentGame.INTENTS` maps each to the request it sends; the server re-derives the outcome
  from its own state, so a client cannot do more by sending different words.
- **Results board** (`UX/ResultsViews.scoreboard`): adds `steals` (already tracked by the result).
- **Menus** (`UI/Kit`): a blocking menu pauses `GameplayInput` (as before), takes B as Back, and now
  also hides the Roblox touch controls (`GuiService.TouchControlsEnabled`) until the last menu closes.
  On a Hub the plaza players (social, queued, still choosing) have gameplay input off.
- **Monster Select semantics** (2026-10-15, `UX/MonsterSelectView`, `tests/MonsterSelect.spec.luau`): HOVER IS NOT SELECTION, FOCUS IS NOT SELECTION. Mouse hover, controller focus and LB / RB browsing only preview (the hero, tagged PREVIEW); a click, A or a tap selects (the SELECTED card and caption); previewing others afterwards never changes the selection; READY (Y) commits the selected monster: `ReadyUp` carries it, the server commits it for this round and saves it as the preferred (Locker-equipped) monster. No "are you sure". Locked monsters (the launch roster) are veiled with "Unlocks at Level N", previewable, never selectable; the server refuses them too. The settled selection also goes to the server (`RequestLoadout`, never saved, never worn) so the lock plays it if the timer runs out before READY; it survives tucking the Hub select away. JUMP IN (and B) on the quick select commits it. The old PICKED stamp (the body's monster) is gone.
- **Locker** (2026-10-15): OWNED / PREVIEWED / EQUIPPED / LOCKED kept apart; EQUIP saves the previewed owned monster and the plaza body wears it at once; read-only while the player is in their round ([[HUB_AND_BEGINNER]] §2.1).
- **Focus contracts** (`UX/SliceFocusMaps`): HUB-01 is the ticket + tab row + Settings seal; LS-01,
  LS-01-HUB, JIP-01, PM-10, PM-20, PM-40 and ST-01 are built and applied by `Ink/Focus.apply`.

## 3. Required specs → where they are covered

All headless (`node tools/tests/run-luau-tests.mjs`, `node tools/tests/ui-static-checks.mjs`). They
test the pure rules the screens follow, not the rendered GuiObjects.

| # | Requirement | Spec |
|---|---|---|
| 1 | Hub no longer renders the old sidebar | HubUi "no sidebar…"; ui-static-checks rule 1 |
| 2 | Gate Ticket renders for SOCIAL | GateTicket "renders for a SOCIAL player" |
| 3 | Current Game maps semantically to display state | GateTicket "state maps semantically" |
| 4 | Server button copy not needed for authority | GateTicket "carries ids only" |
| 5 | Upcoming PLAY works | GateTicket "upcoming PLAY enrolls" |
| 6 | Live JIP-open action works | GateTicket "live join-in-progress" |
| 7 | JIP-closed shows next-game | GateTicket "join closed: NEXT GAME" |
| 8 | Queued state renders | GateTicket "queued for the next round" |
| 9 | Ready state renders | GateTicket "Ready renders YOU'RE IN" |
| 10 | PLAYING suppresses Hub-only UI | MatchUi "PLAYING suppresses the Hub chrome" |
| 11 | Social player gets no Keep HUD | MatchUi "a social player … never receives the Keep HUD" |
| 12 | Keep participant gets the Keep HUD | MatchUi "a Keep participant receives the Keep HUD" |
| 13 | HUD uses real runtime score state | MatchUi "reads the runtime's real scores" |
| 14 | HUD shows the score alone (no target, no denominator) | MatchUi "Keep HUD shows the score alone: no target, no denominator (timer-based Keep)" |
| 15 | Lit Fuse has 3 stages | MatchUi "three visual stages" |
| 16 | No numeric heat | MatchUi "Lit Fuse never shows a number" |
| 17 | Exactly the canonical attack per monster | MatchUi "exactly the canonical attack" |
| 18 | Ready flow works | MatchUi "the Ready flow still works" |
| 19 | Preview, selection and READY stay apart | MatchUi "keeps the preview, the selection and READY's commitment apart"; MonsterSelect.spec (rapid check) |
| 20 | Top 3 gets real placement data | MatchUi "Top 3 receives real placement data" |
| 21 | Scoreboard highlights YOU | MatchUi "exactly one YOU row" |
| 22 | Rewards use settled data | MatchUi "settled result only, and never double up" |
| 23 | Play Next queues a same-server round | MatchUi "Play Next queues this Hub's next round" |
| 24 | Return restores social UI | MatchUi "return to social restores the Hub UI" |
| 25 | No Casual travel copy | GateTicket "no Casual copy talks about travel"; ui-static-checks rule 3 |
| 26 | Reduced Motion suppresses large motion | MatchUi "Reduced Motion suppresses large UI motion" |
| 27 | UI scale respected | UiLayout "UI scale is respected" (+ every layout spec at 0.8–1.4) |
| 28 | Focus maps for major screens | MatchUi "controller focus maps exist"; HubUi |
| 29 | Touch layout without desktop glyphs | MatchUi "touch shows no desktop glyphs"; UiLayout Keep HUD spec |
| 30 | Feedback keeps confirmed-success behaviour | HubUi "sent only when the server confirms delivery" |
| 31 | Ranked lock stays authoritative | HubUi "Ranked stays locked by the server's eligibility" |
| 32 | Settings remain functional | HubUi "Settings rows are real settings" |
| 33 | Old duplicate UI never visible together | MatchUi "never up together"; ui-static-checks rule 4 |

Layout evidence: [layout/](layout/README.md) holds 48 SVG wireframes of the real `UiLayout` rects
(Hub, Keep HUD, monster select × 8 devices × UI size 1.0/1.4), regenerated by
`node tools/tests/ui-layout-render.mjs`. They are rects, **not screenshots**.

## 4. TEMP_ART register (EXPORTED ART REQUIRED)

Everything below is drawn at runtime from Frames and carries a `TempArt` attribute; nothing was
uploaded (no image upload without approval). Replacing it is data only: put the uploaded ids in the
`ART` tables of `Ink/Shapes.luau` and `Ink/Icons.luau`.

| Item | Where | Replace with |
|---|---|---|
| Panel, sheet, ticket button, Gate Ticket (bites, perforation, crooked edge, plate), plaque, doorway arch, ribbon, index tab, slip, tag, seal, stamp frame, tube | `Ink/Shapes` (13 kinds) | FINAL_PASS §7 9-slice exports (face + plate) |
| Curl, carved eyes, Coin, XP lantern, pumpkin, lock, check, gear, back, close, tab glyphs, flame | `Ink/Icons` (15 names) | UI_ICON_DIRECTION exports |
| Focus mat glow | `Ink/Focus` | per-silhouette 9-slice mat with baked glow |
| Top 3 plinths, winner candles | `Match/Postmatch` (marked "plinth: EXPORTED/AUTHORED ART REQUIRED") | the Blender podium stage with live skins |
| Hero candle pool, attack icon tile, reward tape, checkbox, stub stamp | MonsterSelect, Pieces, Postmatch, Books, GateTicket | exported art |
| Curl wipe on Through the Gate | `GateTransition` (ink scrim fade) | Curl sprite sheet |
| Display typeface (TEMP_FONT: Merriweather Heavy) | `Shared/UX/Typography.DISPLAY` (the one definition) | the custom SPOOKSIDE Display face ([SPOOKSIDE_DISPLAY_TYPEFACE](../SPOOKSIDE_DISPLAY_TYPEFACE.md)) |
| Reward prizes: XP receipt slip, Coin token on a tag, Mastery doorway with a candle tag, Pass rosette | `Match/Postmatch` `rewardArtifact` (TempArt `…: FINAL_ART_REQUIRED`) | exported prints |
| Mastery candles (wax, drips, wick, flame, halo, V / X collars, shelf, pips) and the progress band rule | `Ink/MasteryCandles` (TempArt `masteryCandle` / `masteryShrine` / `masteryPips: FINAL_ART_REQUIRED`), `Match/ProgressBand` (`inkRule`) | exported candle prints; the states and beats stay |
| Winner halo (three rings) and the Curl sweep | `Match/Postmatch` (`winnerHalo: FINAL_ART_REQUIRED`) | the lit Blender podium stage |
| Monster result poses (rest pose today) | Top 3 portraits (`CUSTOM_RESULT_ANIMATION_REQUIRED`) | FINAL_ANIMATION_REQUIRED per monster |
| Title, objective and 3-2-1-GO cards (rounded ink slabs) | `Presentation/Cinematic/TitleCard` (TEMP_) | the Figma intro and countdown art |
| Action cooldown dial: ink shroud, veil, rim, numeral badge | `Ink/ActionCooldown` (TempArt `cooldownDial`) | the exported cooldown ring + runtime UIGradient (FINAL_PASS_V1_1 §6) |

## 5. Discrepancies against the final-pass renders

| Discrepancy | Class |
|---|---|
| Rail cards no longer page on phones: menus now hide the Roblox thumbstick/Jump, READY takes the corner, cards size to the roster | FIX NOW (done) |
| Scoreboard lacked the Steals column (the published board dropped it) | FIX NOW (done) |
| Controller hint bar (Hub) and LB/RB hint (monster select) | FIX NOW (done) |
| Coin count-up, Ready ink-darken frame, error-toast shake (MICRO-FEEDBACK) | FIX NOW (done) |
| Crooked edges, bites, perforations, chamfers, plates, stamps, focus glow are plain TEMP frames | BLOCKED BY FINAL ART |
| Top 3 plinths, starburst, candle halo; podium is UI over ViewportFrames, not the Blender stage | BLOCKED BY FINAL ART |
| Hub world tags at physical destinations (Locker wardrobe, notice board, Ranked gate) | BLOCKED BY FINAL ART (Blender props) |
| Action cooldown ring on the Keep HUD actions: built as a TEMP runtime dial on every action and input (§8); the clock question is answered (`Simulation.clock`) and still needs its Studio check | FIX NOW (done); the exported ring art is BLOCKED BY FINAL ART |
| Icons (Curl, Coin, XP lantern, tab glyphs) are TEMP shapes | BLOCKED BY ASSET UPLOAD |
| Curl wipe and transition monster line-up | BLOCKED BY ASSET UPLOAD |
| Live-JIP ticket word is JOIN NOW (render: PLAY); next-round queue reads QUEUED (render: YOU'RE IN) | ACCEPTABLE RUNTIME ADAPTATION (the brief's copy set) |
| HUD shows the score alone, with no denominator (the render showed "/2,000"): Keep is timer-based since 2026-10-14, so there is no target | ACCEPTABLE RUNTIME ADAPTATION (the real rule) |
| Monster hero is a live ViewportFrame of the default skin in its rest pose, not a beauty render | ACCEPTABLE RUNTIME ADAPTATION |
| Monster select shows Mastery as a subtle candles-lit row only (published as `SpkData.Mastery`, 2026-10-15); no title-unlock tile or challenge slip in Rewards | ACCEPTABLE RUNTIME ADAPTATION (that data is not published to match screens) |
| The rewards sheet shows no Pass XP tile: no Battle Pass at launch (`battlePass` off), so no Pass XP is banked or shown (it showed an unbanked amount before 2026-10-15) | FIX NOW (done) |
| "Back through the Gate" shows "Your haul is saved." (when saved), not a next-game countdown | ACCEPTABLE RUNTIME ADAPTATION (no next-round time is published) |
| Scoreboard rows show monster names, not per-row portraits | ACCEPTABLE RUNTIME ADAPTATION (12 ViewportFrames per sheet is too heavy) |
| Match places' monster select has no back seal (timed by the server); the Hub's tucks it away | ACCEPTABLE RUNTIME ADAPTATION |
| HUD menu seal is the Settings gear (the only menu in a match) | ACCEPTABLE RUNTIME ADAPTATION |
| The "≡ = Settings" shortcut is View (ButtonSelect): Roblox reserves Menu (ButtonStart) | ACCEPTABLE RUNTIME ADAPTATION |
| Menu buttons show glyphs for gamepad only (no keyboard key is bound to menu actions) | ACCEPTABLE RUNTIME ADAPTATION |
| Text shadow is a contextual UIStroke at 55%, not a (0,2) drop shadow | ACCEPTABLE RUNTIME ADAPTATION |
| Studio pass: scrims stopped under the Roblox top bar; tied players stood on "2" and "1"; the winner ribbon overlapped 2nd's; the phone ticket covered Jump; phone prizes ran under the buttons; hard-cornered countdown cards; flat halo and candle pool | FIX NOW (done, [studio-review](studio-review/README.md)) |
| Phone type renders at 6.5–9.6 pt for small roles at the 0.6 fit (UI_TOKENS_V1: 13 pt minimum) | FIX NOW (open, P1: needs a phone type ramp) |

## 6. Known limits

- Tips count per session (3 per tip); persisting them would need a profile field.
- The rewards sheet's choice appears when the server reaches `Closed` (it only accepts choices then).
- The "MORE" tab for a fifth destination is documented, not built (four tabs today).
- `SequencePlayer.playCue` (Presentation/Cinematic) is unchanged and documented, not fixed: it
  bakes Master × Music/SFX into each new Sound's volume instead of routing it through the
  Music/SFX SoundGroups that `Session.applySettings` drives, so a slider moved while a cue plays
  only takes effect on the next cue. It does not block Settings, and every cue slot is empty today
  (no approved audio), so it is inert until the audio pass routes cues through the groups.
- The audio branch was not merged; the Settings volume rows drive the existing sound groups.
- The gameplay region's spawn corner is very dark (world lighting, not UI).
- A join-in-progress player is registered with their saved monster at JOIN NOW and swapped when
  they pick; the server log names the first monster only (the actor itself is right).

## 7. Studio validation (run 2026-10-14)

Results, screenshots and clips: [studio-review/README.md](studio-review/README.md).

| Check | Result |
|---|---|
| 1. Full solo flow on the Hub place (same server, no teleport) | PASS: PLAY → select → READY → gate → Live → grab / Lit Fuse 1–3 / burst → `/spk short` and a natural 240 s timer end → Top 3 → Scoreboard → Rewards → PLAY NEXT (next round, same server) and the 45 s auto-return; settlement once each round |
| 2. Two players (Server + 2 Clients) | PASS: B stays social with JOIN NOW while A plays; JOIN NOW → JUMP IN → both Live; per-client HUDs; tie shown as "=1" for both; both auto-returned; the server reset to a fresh round |
| 3. Phone (iPhone 17 Pro) and tablet (iPad 10th gen) emulation | Layout PASS after two fixes (ticket vs Jump, prizes vs footer); touch cluster clear of Jump; menus hide touch controls. Type size FAIL against the 13 pt token (open P1) |
| 4. Controller | NOT RUN: no physical controller attached. **REAL CONTROLLER TEST: NO** |
| 5. HUD readability in the Crooked Suburb | PASS on the plaza; the spawn corner is too dark (world lighting) |
| 6. Fonts | PASS: Merriweather Heavy (TEMP_FONT) and Builder Sans render, no fallback seen |

### Original checklist

Build `rojo build production-test.project.json -o production-test.rbxlx` (or the Crooked Suburb
test place) and save screenshots under `docs/ui/runtime-validation/studio-review/`.

1. Full flow, one player: Hub (corner, ticket, tabs, books, Settings, Feedback) → PLAY → monster
   select (pick, READY, tuck away + reopen from the ticket) → Through the Gate → Keep HUD (score,
   leader flip, carrier, Lit Fuse 1–3, tips) → Top 3 (skip and auto-continue) → Scoreboard →
   Rewards → PLAY NEXT and BACK TO TOWN.
2. Two players (Studio Test → 2 clients): JOIN NOW mid-round (quick select, then HUD), NEXT GAME
   after the cut-off, QUEUED → brought into the next round; exactly one YOU row on each client.
3. Phone emulation (iPhone 14, iPhone SE, iPad): safe areas, ticket clear of Jump, right-thumb
   buttons fire Grab/Throw, Monster Attack and Dash through `InputBinding.UIButton`, camera drag
   still works, touch controls hide under menus and return after.
4. Controller: focus starts on PLAY, Up/Left/Right/Down follow HUB-01, Y/X/View shortcuts, B closes
   books and Settings, LB/RB/Y on monster select, B skips Top 3. **REAL CONTROLLER TEST: NO** so far.
5. HUD readability in the Crooked Suburb (dark lane, lit windows, a busy fight) at UI size 0.8 and 1.4.
6. Fonts: confirm the TEMP_FONT display face (Merriweather Heavy) and Builder Sans weights render (no fallback).

Republishing the private dev places waited for this list (checks 1–3 and 5–6 run; 4 needs hardware).

## 8. Action cooldowns: READY or NOT READY (2026-10-15)

One data-driven system for Dash, Grab/Throw and the Monster Attack, on key caps, gamepad glyphs and
touch seals alike. Headless gates pass; **nothing here has been seen in Studio yet** (the checklist
below has to run).

| Piece | Module | Role |
|---|---|---|
| View model (pure) | `src/shared/UX/ActionCooldownView.luau` | `input(id, facts)` applies the simulation's own rules; `step(memory, input)` returns the state, the remaining share, a final-seconds numeral and when to look again |
| Dial + tracker | `src/client/UI/Ink/ActionCooldown.luau` | the radial wipe ON the icon (two UIGradient rotations tweened once per cooldown), rim, veil, numeral badge; `track` steps the model on events and at `nextCheck` only |
| Watcher | `src/client/UI/Screens/Match/ActionWatch.luau` | reads the local body, the pumpkin and `GameplayInput.Enabled`; rebinds on respawn |
| Clock | `Gameplay/Simulation.clock()` | the newest simulated frame's `time()` |
| Candle Wake | `Ink/Motion.candleWake`, `UX/MotionPolicy` kind `wake` | READY AGAIN: rim flare + 0.9 → 1 snap; Reduced Motion: a 0.12 s rim fade; Reduced Flash: no brightening |

**The clock.** `dCd` (Dash, `Config.DASH_COOLDOWN`), `abCd` (the attack's catalog `COOLDOWN`),
`lockEnd` (re-grab lockout) and the pumpkin's `noGrab` are written inside the simulation step with
its `time()`. The server and the predicting client share that clock frame for frame (prediction
compares these attributes; the physics-authority spike measured zero mispredictions on dash
cooldown runs), so the client compares them with `Simulation.clock()`, its newest simulated frame:
right for a press it predicted and for a server snapshot alike. They are never compared with
`GetServerTimeNow()` (MatchState's clock).

**States.** READY · CONTEXT (Grab reads THROW while carrying) · PRESSED (≤ 0.25 s waiting for the
simulation's answer) · COOLING (ink shroud wipes away clockwise; 6–8 s attacks show a small 3, 2, 1
badge in their last three seconds, Dash never) · READY_AGAIN (0.45 s, the Candle Wake) · DISABLED
(a press would do nothing: menu open, no body, pumpkin held by someone else, match not live, stun,
ragdoll, hit-stop, the body's own attack, an attack `blocked` while carrying). A running cooldown
always shows through a transient stun; a context block (the menu) veils it while it keeps running.

**No flicker.** A cooldown end that moves by under 0.25 s is the same cooldown (re-timed, never
restarted); one withdrawn within 0.5 s of its start was a refused prediction (back to READY, no
wake); spam pressed during a cooldown never shows PRESSED; a cooldown first seen part-way shows its
true share.

**Specs.** `tests/ActionCooldown.spec.luau` (states, numeral, wake, reconciliation, each action's
rules, Reduced Motion) and `tests/GameplayCooldowns.spec.luau`: the production per-actor step
(`Simulation.stepActor`) on the server path refuses Dash and attack spam, starts and restores each
cooldown (Werewolf, Witch, Ghost and Skeleton from the catalog), and the HUD offers each action in
14 situations exactly when that step takes the press.

### Studio checklist (action cooldowns)

Build `rojo build production-test.project.json -o production-test.rbxlx`, play solo.

1. **Clock** (Werewolf, keyboard): after Shift, run on the client
   `require(game.ReplicatedStorage.Shared.Gameplay.Simulation).clock()` and read the body's `dCd`:
   `dCd - clock()` must be ≈ 1.2 and fall to 0; the wipe must take ≈ 1.2 s, matching the next
   accepted dash. Same with Q: `abCd - clock()` ≈ 7.
2. **Desktop**, each monster (Werewolf 7 s, Witch 6 s, Ghost 6 s, Skeleton 8 s): the attack plaque's
   36 px dial wipes clockwise from 12 o'clock, the Q cap and the name dim, a small 3 · 2 · 1 badge
   in the last seconds, a small wake at the end. Mash Q and Shift during cooldowns: no extra
   activations (server log), no flicker, no PRESSED during cooling. Labels fit their plaques
   (RATTLE APART, THROW, SHIFT) at UI size 0.8 and 1.4.
3. **Controller**: the same with Y / B / X glyph images dimming while not ready.
   **REAL CONTROLLER TEST: NO** until hardware is attached.
4. **Phone** (iPhone 17 Pro, iPhone SE, iPad emulation): the shroud covers each seal, its rim rides
   inside the seal edge, the Grab seal turns pumpkin while carrying and reads THROW; taps during a
   cooldown do nothing and never flash.
5. **Carrying**: grab → THROW (pumpkin edge or fill); throw → Grab cools 0.6 s then wakes; let the
   fuse burst → Grab cools 2 s for the carrier, 0.5 s for everyone else; another player carrying →
   your Grab is veiled until it drops. Skeleton's attack while carrying drops the pumpkin.
6. **Menu open**: open Settings mid-cooldown → every action veils (input is off), the wipe keeps
   running underneath and is at the right place on close.
7. **Respawn / out of bounds**: actions veil while there is no actor body, then come back READY on
   the new body; a stun or ragdoll veils Dash and the attack until it ends.
8. **Reduced Motion / Reduced Flash**: READY AGAIN is a short rim fade (nothing moves) / no bright
   flare; the wipe itself still runs.
9. **First Knock**: the Monster Hall pick relabels the attack and restores it to READY.

## 9. Mastery candles: Studio checklist (2026-10-15, not yet run)

Headless: `tests/Mastery.spec.luau` (model, anti-farming, payload, view, beats, dev tools) and `ui-static-checks` rule 11. The client modules also type-check against the full Roblox API definitions (luau-lsp 1.69). **No Studio run yet.** Set up as the 2026-10-14 review did: `rojo serve default.project.json` into Studio as the Hub place (`79897567833540`, in-memory profile store), so the Locker, Hub Casual and the `/spk test-mastery` tools (Studio + session-memory profiles) all run.

1. Locker → the Mastery page under the attack card: portrait, name, epithet · attack, ten candles on the shelf, "No candles lit yet", "500 Mastery XP to candle 1", total. Scroll (and controller Down) reaches it.
2. `/spk test-mastery` ten times (reopen the Locker each time): one more candle lit each time, the next one glows; candle 5 and 10 collars (V, X); at 10 "All ten candles lit" and the MASTERED seal; an 11th run answers UNCHANGED.
3. `/spk test-mastery-reset`, then `/spk test-mastery-near`, play one Casual round with that monster and grab the pumpkin: the rewards sheet shows ACCOUNT XP, Coins and Mastery prizes, then the band: Account (level hex, tube, +XP) | <Monster> Mastery (candle warms, sparks, catches, warm light, the monster reaction, "MASTERED CANDLE 1" stamp, the next candle glows).
4. Repeat the reaction check for Werewolf (hop), Witch (teal flicker), Ghost (drift), Skeleton (rattle); for candle 10 (`test-mastery` ×9 then `-near`): ripple and the MASTERED seal.
5. Settings → Reduced Motion on: the band shows the final candles and the line at once, no spark, reaction or ripple. Reduced Flash on (motion off): no spark or flare.
6. Idle a whole round (no grab, no hit): no Mastery band moment, no candle change. Play a round as a different monster: only that monster's candles move.
7. Monster Select (Hub PLAY): the candles-lit pips at the hero's feet follow the shown monster (hover / LB-RB), hidden before the snapshot arrives; nothing Mastery on the Keep HUD.
8. Profile book: "N / 10 candles" per monster (or "Mastered · 10 / 10") and "Candles lit N / 40".
9. Phone emulation (iPhone 17 Pro): every Mastery text ≥ 13 pt, the band fits above the footer, the Locker page fits the sheet width.
10. Leave and rejoin: the Locker shows the same candles (persistence).
