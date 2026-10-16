# Post-graduation loop test (Vampire, private-dev Hub, Studio)

The first complete loop after graduation, with the dev-only Vampire: buy it, watch the physical unlock reveal, equip it in the Locker, play a Keep round as it, leave and rejoin. Studio only, in the private-dev Hub; invisible to live players (the gate cannot open on a live server). Back to [[00_HOME]]. Design and status: [vampire-production](../art/vampire/vampire-production.md) ("Post-graduation loop and the unlock reveal"). **Nothing on this page has been run in Studio yet.**

## Setup (once per Studio session)

1. In the repo: `rojo serve default.project.json`.
2. Studio: *File, Open from Roblox*, the **Hub** place of "SPOOKSIDE DEV - Platform Test" (PlaceId 79897567833540). Connect the Rojo plugin so the current `src/` is synced (the published Hub may be older).
3. Set these attributes in edit mode (Properties, Attributes, add). They live only in your open session; never publish them.

| Instance | Attribute | Type | Value | Why |
|---|---|---|---|---|
| ReplicatedStorage | `SS_VampireTest` | boolean | `true` | opts the Vampire gate in (Studio and `private-dev` only) |
| Workspace | `DevStoreEnable` | boolean | `true` | opens the store intents (`launchStore`) and the Coins/Shop dev tooling |
| ServerStorage | `SpooksidePersistence` | string | `isolated` | profile persists in the separate `studio` scope, so Stop and Play again is a real rejoin |

4. Insert the draft skin template by hand (this is the Studio-only path; the default project never mounts it): right-click **ServerStorage**, *Insert from File...*, choose `assets/skins_draft/SS_Vampire_Default.rbxmx`, and **rename the inserted model to `SS_Vampire_Default_FBX`**. At server start `Dev/DevVampireSkin` clones it into `ReplicatedStorage.MonsterSkins` (the Output shows `[DevVampireSkin] Vampire draft skin cloned...`; if it says the template is missing, the name or place is wrong). Rojo keeps unknown ServerStorage children.
5. Play (F5), one player. The Output should show `[Platform] environment private-dev` and, once the Hub is up, `[UnlockKit] published N pieces for the reveal room`. If the UnlockKit line is absent the reveal still works with TEMP greybox pieces.

## Dev commands (type in chat)

| Command | Does |
|---|---|
| `/spk status` | role, profile scope (should say `studio`), level, graduation |
| `/spk test-level5` | Level 5 (graduation pending); then **stop and Play again** to rejoin |
| `/spk test-coins <n>` | sets your Coins to exactly `n` (0 to 100000) |
| `/spk tutorial-complete`, `/spk test-fresh` | only if the Hub sends you to The First Knock first |

## The loop

1. **Level 5.** `/spk test-level5`, Stop, Play. Take the graduation welcome (*Let's go*) if it appears. Check `/spk status`: Level 5.
2. **The 599 / 600 boundary.** `/spk test-coins 599`. Open the Shop (Curiosity Shop) and find the Vampire; try to buy it. Expect the refusal "not enough Coins" and the balance still 599. If the Shop UI does not list the Vampire yet (that is the Shop worker's screen), send the same request from the client: in the Command Bar choose the **Client** context and run

   ```lua
   local c = require(game.Players.LocalPlayer.PlayerScripts.Client.Platform.PlatformClient)
   print(c.request("store.buyMonster", { requestId = "vamp-test-1", monsterId = "vampire" }))
   ```

   Expect `INSUFFICIENT_COINS`. Then `/spk test-coins 600` and buy with a **new** request id (`vamp-test-2`, or the Shop's buy button): expect `ok`, `spent = 600`, balance 0.
3. **The reveal.** Right after the purchase the screen goes dark and the 3D room appears: lock lets go, five candles wake one by one, the door opens with weight and light leaks out, a backlit silhouette steps in, the camera pushes in, the Vampire plays its Select clip then the Mastery flourish (bats stir, candles dip), then the title **VAMPIRE · THE VELVET FLICKER**, the **OWNED** stamp, and **EQUIP** / **CLOSE**. Press SKIP once to see the jump to the end state. To watch it again without buying, set the player attribute `SS_ReplayUnlock` to `vampire` on the local Player (Explorer, Players, your name, Attributes, add a string).
4. **Locker.** Press EQUIP (the button becomes VIEW IN LOCKER and your Hub body turns into the Vampire at once), then VIEW IN LOCKER (or open the Locker tab): the Vampire is listed owned and EQUIPPED. Hovering another monster only previews; equipping is a click.
5. **Play.** Press PLAY. The Hub runs a Casual Keep the Pumpkin round (private-dev starts with one player). Confirm you spawn as the Vampire, Bat Burst (the Attack button) hops, and the round ends. `/spk short` ends a running round in 20 s.
6. **Rejoin.** Stop and Play again (same Studio session attributes). `/spk status` shows `studio` scope; the Vampire is still owned, still equipped, Coins 0. Buying again is refused as already owned and charges nothing.

## What to check

- Balance after the buy is exactly 600 lower; a second request with the same id returns a replay and charges nothing.
- At 599 nothing changes (no reveal, no save). At Level 4 the Vampire is `LEVEL_LOCKED`.
- With `SS_VampireTest` unset or removed the Vampire is gone from the store, Locker and Monster Select (the gate fails closed).
- Reduced Motion on (Settings): the reveal shows no camera travel; it fades to the end state and the actions are ready in under a second.
- Phone: Studio device emulator, landscape; title, stamp and buttons clear the thumbs. Controller: focus lands on EQUIP, B closes.
- Gaps known going in: the Vampire's door is the Witch's door stand-in; the wall, posts, bats, sky and flames are TEMP greybox; the door/lock cues are silent (no approved master); the name has no drawn lettering; the reveal's seen-memory is per session.
