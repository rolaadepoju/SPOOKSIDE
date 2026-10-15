# Screens 2: Hub HUD, PLAY / Current Game, Monster + Attack select, Ready, match loading

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


Part of the [overnight player-slice spec](README.md). Same 13-field blocks; runtime facts from `feb2b5c`; **I** implemented, **M** missing. Copy keys: [COPY_DECK.md](COPY_DECK.md). Focus contracts: [INPUT_MATRIX.md](INPUT_MATRIX.md) and `src/shared/UX/SliceFocusMaps.luau`.

Screens here: `HUB-01` Hub HUD · `CG-01…07` PLAY status and `CG-10` joining · `LD-02` match travel · `LS-01` Monster select · `LS-02` Attack strip · `LS-03` Ready · `LS-05` Locked · `MT-01` match transition (Loading → Intro → Countdown) · `JIP-01` quick loadout.

## What the Hub is today (read this before building `HUB-01`)

- The Hub place exists in the private dev universe (`PlaceConfig`, I) and answers `query.hub`, `casual.join`, `graduation.complete` and the party intents (I).
- It **never** starts the match runtime (`PlaceDirectory.runsMatchRuntime`, `3614376`, I). So in the Hub: no `GameplayInput` context, no monster skins (characters are stock Roblox avatars), no `RequestLoadout`, no `UpdateSettings` (OPS-06, OPS-08).
- `casual.join` answers `MATCH_UNAVAILABLE` for everyone until a map is `live`: `crooked_suburb` is still `planned` in `MapCatalog` (C-30, still true). **PLAY cannot start a match on the dev universe today.**
- No client code calls any intent or listens to any push (`PlatformClient` is unused, I).

The minimum Hub below is honest about all of that: every visible control works, and anything that cannot work yet is absent, not faked.

---

## HUB-01 Hub HUD (minimum shell)

| Field | Spec |
|---|---|
| **Purpose** | Make PLAY the obvious next action from the first frame, show the player's level and Coins, and nothing that does not work yet. |
| **Player state** | On the Hub, graduated (or graduation just completed), profile ready. |
| **Hierarchy** | 1. **PLAY** (`Btn/HUDPlay`) with its status line (§ `CG-*`). 2. **Next Up** line beside PLAY (only priorities that can happen in the slice: first match after graduation, rewards ready if a reward flag is on). 3. Profile chip: portrait, display name, level number in an XP ring. 4. Coins chip with a `?` note. 5. Menu: **Settings**, **Help** (controls card). 6. Party chip only when the player is in a party (runtime exists). 7. One toast slot. |
| **Primary action** | **PLAY** (`casual.join`). |
| **Secondary actions** | Settings; Help; Coins `?` note; Party chip (view members, leave). **Absent in the slice:** Monster/Locker (no Hub save path, F-07), More ways to play / Ranked (unreachable: no player can finish the tutorial, so Ranked eligibility can never pass), Rewards (flags off by default), Shop, Pass, Customs, Leaderboards. Each appears only when its runtime path works. |
| **Copy** | `hub.play` "PLAY" · status lines `cg.*` · `next.firstMatch` "Play your first Spookside match" · `next.rewards` "{n} rewards ready" · `hub.coins.note` "Save Coins for attacks and style, coming soon." · `hub.menu.settings` "Settings" · `hub.menu.help` "Help" · `hub.levelChip` "Level {level}". |
| **Error state** | `PROFILE_NOT_READY` from `query.hub`: HUD skeleton, profile chip shows the blinking eyes, PLAY disabled with "Loading your stuff…"; after 30 s → `ERR-01b`. Read-only profile (`query.hub.readOnly`): the view model disables PLAY (`actions["casual.join"].code = PROFILE_NOT_READY` for read-only, I), so PLAY shows the reason and the banner reads "Your progress can't save right now. Try rejoining soon." (OPS-37). `teleportFailed` push: banner "Couldn't reach that game. Try again?" (`HUB-14`, 6 s), PLAY re-enabled. Level 1–4 player on the Hub (the Hub's one `toBeginner` teleport gave up; read-only Level 1–4 profiles are kept on the Hub by design): one card "Let's get you to First Haunt" + **Go** for the non-read-only case (needs a runtime re-route, OPS-14). |
| **Controller** | Free roam: left stick moves, **Y** = PLAY (Hub only), **View/Back** opens the menu (verify on a device; `GuiService` automatic selection disabled so our focus system owns navigation). Menu contract: initial focus **PLAY**; order PLAY → Settings → Help (→ Party when present); B closes the menu. |
| **Landscape phone** | PLAY ≥ 72 pt above-left of Jump, status line above it, Next Up as a one-line chip above that; profile chip top-left after Roblox's buttons inside the safe area; Coins chip + Menu button top-right; thumbstick zone bottom-left left empty; toasts top-centre. |
| **Accessibility** | PLAY's disabled state always shows its reason as text. One pulsing element at most (PLAY's first-match pulse ≤ 1 Hz, stops after 20 s). HUD hides while the graduation sequence plays. Reduced Motion: no deal-in; instant appear. |
| **Transition in / out** | In: from `LD-01`/`LD-04` (ink wipe out) or `GRAD-01` hand-off. Out: PLAY → `CG-10` → `LD-02`. |
| **Runtime data** | `query.hub` (I; `version` 1): `profile { level, xp, xpToNext, coins, card }`, `arrival`, `currentGame`, `party`, `readOnly`, `serverTime`, `actions["casual.join"] = { enabled, code }`. Refresh: on arrival, after every intent answer and push, and every 5 s while the HUD is visible (the `query` bucket allows 15 burst / 90 per minute, I). The portal itself refreshes every 10 s server-side (I). Hub characters as monsters: **M** (Hub social mode, OPS-06). |
| **Analytics** | Existing `hub_entered { graduation }` (server, I). Proposed `ux_play_pressed { source = "hud" / "gate" / "nextUp", portalKind, secondsSinceArrival }`. |

---

## CG PLAY status line and joining

The status line under PLAY and the Gate board (when the Hub has one) render `query.hub.currentGame` (`HubPortal.view`, I): `kind`, `modeId`, `mapId`, `phase`, `players`, `capacity`, `liveEndsAt`, `reason`, `stale`. The server picks the match; the client never chooses one.

| ID | When (`currentGame`) | Status line | PLAY does |
|---|---|---|---|
| `CG-01` | `kind = lobby`, `phase = Waiting` | `Starting soon · 6/16` | `casual.join` |
| `CG-02` | `kind = lobby`, `phase = Loadout` | `Picking monsters · 11/16` (the portal carries no loadout deadline, so no countdown here) | `casual.join` (a late arrival can be bounced, OPS-36) |
| `CG-03` | `kind = inProgress` | `In progress · 2:10 left` (from `liveEndsAt` via `Countdown`) | `casual.join` (join in progress) |
| `CG-06` | `kind = newGame` | `New game · be first in` | `casual.join` (the server reserves a new Match server) |
| `CG-07` | `kind = unavailable` | `Matches are resting. Back soon.`; when `reason = maintenance`: `Spookside is getting a tune-up. Back soon.` PLAY disabled with that reason | none |
| `CG-08` | `stale = true` | Last line + `Updating…` | still works (the join re-plans atomically) |

Removed versus [HUB_UX](../HUB_UX.md) §7.1: **`CG-04` Ending soon, `CG-05` Full, `CG-09` Party doesn't fit** never reach the client. The portal already rejects ending, full, cut-off and too-small listings and picks another or `newGame` (`CasualMatchRegistry.select`, I), and `casual.join` never returns those per-listing reasons (I). Do not design states the client cannot receive.

### CG-10 Joining

| Field | Spec |
|---|---|
| **Purpose** | Confirm the press instantly and hold the player calmly until travel starts. |
| **Player state** | `casual.join` sent; awaiting the answer, then the `staging` push `teleporting` (I). |
| **Hierarchy** | PLAY's label becomes "Joining…" with the blinking-eyes mark; the rest of the HUD stays usable. |
| **Primary action** | None (no cancel once sent; travel is seconds away). |
| **Secondary actions** | None. |
| **Copy** | `cg.joining` "Joining…" · `cg.heading` "Heading to {map}". |
| **Error state** | Mapped from the codes `casual.join` can actually return (I): `MATCH_UNAVAILABLE` / `QUEUE_MODE_UNAVAILABLE` → `CG-07`; `SERVICE_UNAVAILABLE` / `INTERNAL` / `REQUEST_INVALID` → toast "Something went bump. Try again."; `PARTY_NOT_LEADER` → "Your party leader starts games."; `PARTY_BUSY` → "Someone in your party is busy. Try again soon."; `TELEPORT_IN_PROGRESS` / `QUEUE_ALREADY_JOINED` → stay on "Joining…"; `TELEPORT_FAILED` → `HUB-14`; `RATE_LIMITED` → "One sec…", button locked 2 s; `MAINTENANCE` → "Spookside is getting a tune-up. Back soon.". `MATCH_FULL`, `MATCH_ENDING`, `MATCH_NOT_JOINABLE` and `PROFILE_NOT_READY` do not come back from `casual.join` in practice (OPS-18); any unknown code → the generic toast. Request timeout 10 s → generic toast, PLAY re-enabled. |
| **Controller** | PLAY keeps focus; inputs ignored while in flight (one request per press). |
| **Landscape phone** | Same position as PLAY; label shrinks to fit within the button, never the type. |
| **Accessibility** | The in-flight state is text + mark, not a spinner alone. |
| **Transition in / out** | In: PLAY press (or walking into the Gate past a 1 s step-back window, when the Gate exists). Out: `staging teleporting` → ink wipe → `LD-02`. |
| **Runtime data** | `casual.join { modeId? }` → `{ inProgress }` (I); `staging` push `{ flow = casualFresh / casualJoinInProgress, stage = teleporting, modeId, mapId }` (I). |
| **Analytics** | Proposed `ux_play_pressed`; existing `match_joined`, `teleport_started`, `teleport_failed` (server, I). |

---

## LD-02 Match travel card

| Field | Spec |
|---|---|
| **Purpose** | Carry the player from the Hub to the match with the map's identity, so the trip feels like going somewhere. |
| **Player state** | Teleport started (`staging teleporting`) until the first match-side screen is ready. On the Match server, staging is `arriving` only when admitted in `Waiting`, otherwise `loadoutSelect` or `quickLoadout`, and pushes ride a 2 s tick, so switch on `MatchState.Phase` as soon as it replicates. |
| **Hierarchy** | Map art (from approved Figma export) · map name (`MapCatalog` display name) · mode name · one mode tip line · loading mark. |
| **Primary action** | None. |
| **Secondary actions** | None. |
| **Copy** | Map and mode names from catalogs · `ld.tip.keep.*` (one of: "Hold the pumpkin to score.", "Too hot? Throw it before it pops.", "Loose pumpkin? Grab it!") · `ld.still` after 20 s. |
| **Error state** | Teleport gives up (`teleportFailed` push on the Hub): back to `HUB-01` with `HUB-14`. **Refused on arrival**: a Casual arrival during `Locked`, `Loading`, `Intro` or `Countdown` (a 16 s window right after the loadout), or after `Live` ended, is refused `notJoinable` and silently sent back to the Hub (`MatchAdmission.arrive`, `MatchTypes.acceptsJoiner`, I). Pressing PLAY late in a 20 s loadout, or off a portal snapshot up to 10 s old, can land in that window (OPS-36). Client mitigation, no server change: set a "joining" marker before `casual.join` (same carrier as the Play Again marker), clear it when the Match server admits the player; a Hub arrival that still carries it shows `HUB-11P` in its "started without you" variant and re-joins after 3 s unless cancelled. |
| **Controller** | No nodes. |
| **Landscape phone** | Map art full-bleed, text block lower-left inside the safe area. |
| **Accessibility** | No moving art beyond a slow parallax (Reduced Motion: static). No tip walls. |
| **Transition in / out** | In: ink wipe from PLAY. Out: on the Match server, the card stays until the first `LS-01` frame (or `JIP-01` for join in progress) is ready, then wipes out. Carried across the teleport as the teleport GUI (verify the API in Studio). |
| **Runtime data** | `staging` `{ modeId, mapId }` (I); `MapCatalog`/`ModeCatalog` display names (I). |
| **Analytics** | Existing `teleport_started` / `teleport_failed` (server). |

---

## LS-01 Monster select (match loadout)

| Field | Spec |
|---|---|
| **Purpose** | Let every player confirm or change their monster quickly, against a visible server timer, with a strong 3D look at their pick. |
| **Player state** | On a Match server (`staging loadoutSelect`) or the Beginner place (`MatchState.Phase` `Waiting`/`Loadout`, no staging there). In `Waiting` the picker is already usable (the server accepts picks in `Waiting` and `Loadout`, I). |
| **Hierarchy** | 1. Title "Choose your monster" + **timer** (from `PhaseEndsAt` in `Loadout`; in `Waiting`: "Waiting for more monsters…" with "{n} here"). 2. **Hero stage**: the focused monster in 3D (skin from `assets/skins/`), name, title, role line. 3. **Attack strip** (`LS-02`). 4. **Monster rail**: four live tarot cards + four "???" teasers (`coming_soon_5…8`, focusable, not selectable). 5. **READY** (`LS-03`). |
| **Primary action** | **READY**. |
| **Secondary actions** | Focus a card (preview); select a card (A / click / tap: becomes the pick and is sent). B un-readies when ready. |
| **Copy** | `ls.title` "Choose your monster" · `ls.waiting` "Waiting for more monsters…" · `ls.here` "{n} here" · `ls.startsIn` "Starts in {time}" · names/titles/roles from `MonsterCatalog` · `ls.comingSoon.monster` "More monsters are on the way." · `ls.ready` "READY". |
| **Error state** | `RequestLoadout` answers raw reason strings, not `ErrorCodes` (I): `locked` → the lock already happened, show `LS-05`; `rateLimited` → keep the local pick and resend after 1 s; `notInMatch` → "Joining the match…" and retry once; any catalog reason (`monsterUnavailable`, `attackNotOwned`, …) → revert to the last accepted pick with "That one's resting right now."; `error` / timeout → keep the local pick, resend once; the server's lock still resolves to the last valid saved choice or the default (I). Read-only profile: picks apply in this match only and are re-resolved at the lock (a read-only pick is not saved, so the lock may revert it; OPS-15) → show the banner "Your progress can't save right now." |
| **Controller** | Initial focus: the card of the **current pick** (from the character's `mon` attribute, else the saved loadout, else the first card). Left/right through the rail (8 cards, wraps); up from the rail → attack strip; up from the attack strip → nothing (hero is not focusable); right from the last live card continues into the teasers; **X** = READY from anywhere (glyph shown on READY); down from the rail → READY. Back: un-ready if ready, otherwise nothing (`none`, reason "match loadout is timed by the server"). |
| **Landscape phone** | Hero left 55% (monster ≥ 45% of screen height), name/title over it; attack strip right column; rail along the bottom, swipe to scroll (≈ 4.5 cards visible); READY ≥ 56 pt bottom-right, never under the rail; timer top-right inside the safe area. |
| **Accessibility** | Current pick = check stamp + carved notch; focus = candle ring + lift; teasers = "???" text + silhouette. Timer is text. Reduced Motion: no card turn, hero holds idle; rail tilt static. Reduced Flash: the hero's attack loop plays without impact darken. |
| **Transition in / out** | In: travel card wipes out; cards deal in (30 ms stagger; Reduced Motion: instant). Out: `Locked` → `LS-05`. |
| **Runtime data** | `MatchState.Phase`, `PhaseEndsAt` (I). Catalogs (I). Current pick: character attributes `mon`, `atk`, `skn` (I). `RequestLoadout { monster, attack, skin }` (I, Beginner/Match only). Player count: the client shows how many are here, never "n more", because the server's minimum counts rostered present members against `ModeCatalog` `minPlayers` (2) on platform Match servers but a map `DevMinPlayers` attribute elsewhere (1 on the dev Beginner yard) (I). Gameplay input is **not** gated by phase (I): the character can move and attack behind this screen (OPS-16). |
| **Analytics** | Existing `loadout_locked` (server, at the lock). Proposed `ux_loadout_ready { secondsToReady, autoLocked, changedMonster }`. |

## LS-02 Attack strip

| Field | Spec |
|---|---|
| **Purpose** | Show the focused monster's attack (name, what it does, how it behaves with the pumpkin) so players learn it before the match, and be ready for more attacks later without faking any now. |
| **Player state** | Inside `LS-01` (and the first pick's hero preview, without the strip). |
| **Hierarchy** | One **Equipped** attack card (starter): icon with its signal-colour stripe, name, the one-line description, one carrier tag. Then one **"More attacks coming"** teaser card. No numbers, no power bars, no rarity. |
| **Primary action** | None today: each monster has exactly one attack (all four are `starter`, I), so there is nothing to choose. |
| **Secondary actions** | Focus the teaser → note "New attacks are on the way." |
| **Copy** | Names and descriptions from `AttackCatalog` (Pounce: "Crouch, then lunge. Lands one heavy hit on the first monster in reach."; Hex Gust: "A cone of wind that shoves monsters away and nudges a loose pumpkin."; Phase Glide: "Glide through the night, shrugging off light hits. The fuse burns faster."; Rattle Apart: "Fall to pieces, ignore light hits, then snap back together with a shove.") · carrier tags derived from the catalog carrier rule: `normal` → `ls.tag.keeps` "Works while carrying", `variant` → `ls.tag.variant` "Softer while carrying", `dropsPumpkin` → `ls.tag.drops` "Drops the pumpkin" · `ls.equipped` "Equipped" · `ls.comingSoon` "New attacks are on the way." |
| **Error state** | Attack unavailable (flagged off): card shows "Resting for now" and the server's fallback picks the starter (I). |
| **Controller** | Part of `LS-01`: down → rail, left/right between the two cards. |
| **Landscape phone** | Right column under the timer, two stacked cards, each ≥ 44 pt tall. |
| **Accessibility** | Signal colour is a stripe plus the attack's icon and name (never colour alone). Description ≤ 90 characters, wraps to two lines at +35% localization. |
| **Transition in / out** | Updates when the focused monster changes (cross-fade 120 ms). |
| **Runtime data** | `AttackCatalog` entries for the monster (I). Equipped = character `atk` or the monster's `starterAttack` (I). Qualitative tags beyond the carrier rule: **M** (F-22). |
| **Analytics** | None in the slice. |

## LS-03 Ready (and LS-05 Locked)

The runtime has **no ready signal** (`Staging.loadoutDeadline` is never called; no ready remote; Loadout is a fixed 20 s, I). So READY in the slice means "my pick is in", never "everyone is waiting on you".

| Field | Spec |
|---|---|
| **Purpose** | Let the player commit their pick and relax until the match starts, with an honest line about when that is. |
| **Player state** | `LS-01` with a pick sent and accepted by `RequestLoadout`. |
| **Hierarchy** | READY becomes a stamped "Ready!" state; the pick's card shows the check stamp; line under it: "Starts in 0:12" (the server timer, unchanged). When the runtime ships F-06: add "8/12 ready" and the timer shrinks when everyone is ready. |
| **Primary action** | **READY** (sends the current pick if the last accepted pick differs, then shows the Ready state). |
| **Secondary actions** | **Change** (B / tap the stamp) returns to picking; the timer keeps running. |
| **Copy** | `ls.ready` "READY" · `ls.readyDone` "Ready!" · `ls.change` "Change" · `ls.startsIn` "Starts in {time}" · `ls.readyCount` "{n}/{max} ready" (F-06 only) · `ls.locked` "Locked in!" · `ls.pickedForYou` "We picked for you: {monster}". |
| **Error state** | Send fails: READY stays pressed-looking with the loading mark; on failure show "Couldn't lock that in. Your last pick counts." (true: the lock resolves the saved pick). |
| **Controller** | Ready state: focus on **Change**; Back = action `unready`. |
| **Landscape phone** | Same slot as READY; "Starts in" line above it. |
| **Accessibility** | Ready = stamp + text, not colour. Reduced Motion: no stamp overshoot. |
| **Transition in / out** | In: READY press. Out: `Locked` (1 s) → **LS-05**: the locked card stamps "Locked in!"; if the character's `mon` after the lock differs from the player's last pick (fallback), show "We picked for you: {monster}" → `MT-01`. |
| **Runtime data** | `RequestLoadout` answer (I). Locked result: character `mon`/`atk` after `Locked` (I; the server re-resolves every member at the lock). Ready count and timer shrink: **M** (F-06). |
| **Analytics** | Proposed `ux_loadout_ready`. |

---

## MT-01 Match transition: Loading → Intro → Countdown

| Field | Spec |
|---|---|
| **Purpose** | Hide spawn placement, play the map's authored intro once for everyone in sync, and count down to GO so the start is fair and readable. |
| **Player state** | Phases `Loading` (4 s: players are placed on spawns, I), `Intro` (8 s; Crooked Suburb's authored intro is 5.6 s, I), `Countdown` (3 s, I), then `Live`. |
| **Hierarchy** | Loading: full-screen card (map art, map name, mode name, objective line) hiding the spawn teleport. Intro: the authored sequence with map, mode and objective title cards (TEMP today). The ~2.4 s gap after the authored 5.6 s: the camera is back behind the player; show the objective line as a small card. Countdown: 3-2-1 stamps against the server deadline, `GO!` at `Live`. |
| **Primary action** | None. The intro is shared and not skippable. |
| **Secondary actions** | None. |
| **Copy** | Crooked Suburb strings (PROVISIONAL in `Maps/CrookedSuburb/Presentation`, I): "THE CROOKED SUBURB", "KEEP THE PUMPKIN", "HOLD THE PUMPKIN TO SCORE" · `mt.countdown.3/2/1` · `mt.go` "GO!". Beginner matches add `TIP-01` to the objective card: "Hold the pumpkin to earn points. When time runs out, the highest score wins." (Keep is timer-based since 2026-10-14; no score target) |
| **Error state** | Late loader: joins the intro part-way (I); a client arriving after 5.6 s sees no intro and lands on the objective card. No map sequence: generic title cards (I). |
| **Controller** | No nodes. Gameplay input is live during these phases in the runtime (OPS-16); the transition must not invite input (no glyph hints until `GO!`). |
| **Landscape phone** | Title cards centred upper-half inside the safe area; countdown stamp centre at `display-xl`; touch buttons fade in at `GO!` (hidden during Loading and Intro). |
| **Accessibility** | Reduced Camera Motion (and today also Camera shake at 0%, OPS-38): glides become cuts (I in `CinematicCamera`; only effective once the client loads settings, OPS-08). Title-card fades and lantern tweens ignore Reduced Motion today (I) → must honour it. Countdown is text + a tick sound with a caption. |
| **Transition in / out** | In: `LS-05`. Out: `GO!` → `HUD-K`. |
| **Runtime data** | `MatchState.Phase`, `PhaseEndsAt` (I); `MapSequences`/`SequenceRegistry` (I); authored intro (I, Studio-verified single client). Loading cover: **M** (no client presentation for `Loading`, I). |
| **Analytics** | None client-side. Server `match_started` (I). |

## JIP-01 Quick loadout (join in progress)

Kept from [HUB_UX](../HUB_UX.md) §7.3 with runtime corrections: the server lets a joiner change once (`canChoose`, I) and plays them immediately with their resolved loadout; the 8 s `quickLoadout` stage is pushed by `StagingPublisher` (I). **Jump in as {monster}** (primary, A) / **Change** (X; compact rail + strip, one change). `JoinTransition` / `JoinInProgressOverlay` cues are only logged server-side (M), so the client derives the join from `staging quickLoadout`. Spawn protection does not exist (M, C-31): never promise it in copy. `JIP-03` banner: "Match in progress · 2:10 left" (leader progress only once scores are published, OPS-04). Beginner join in progress is not decided (D-06).
