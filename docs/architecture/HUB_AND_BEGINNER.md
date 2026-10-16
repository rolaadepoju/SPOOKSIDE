# Hub and Beginner place foundations

The non-art runtime for the Main Hub and the Beginner place (levels 1–4): boot, arrival, the state/action layer the Figma screens consume, and the graduation hand-off. Back to [[00_HOME]]. Place rules: [[PLACE_AND_MATCH_ARCHITECTURE]]. Screen contracts: [[SCREEN_STATE_CONTRACTS]]. Persistence: [[PERSISTENCE]].

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [[HUB_HOSTED_CASUAL]].
>
> **Updated 2026-10-15:** the Beginner place is now **THE YARD** around the real Crooked Suburb Keep arena, and the graduation hand-off waits for the graduate's own gate beat. See [THE_YARD](THE_YARD.md).
>
> **Updated 2026-10-14:** first-time players now play **The First Knock** once, solo, in the private `Tutorial` place, and arrive in Beginner afterwards with the tutorial already complete. Existing profiles are grandfathered and never see it. See [THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md).

**No environment art and no final UI here.** The Hub and Beginner places get their geometry from Blender-authored assets and their screens from Figma; this layer is what both plug into.

## 1. Boot (both places)

Same production codebase on every place; the role comes from `Platform/Roblox/PlaceConfig` (validated by `Platform/PlaceDirectory`, [[PLATFORM_AND_META_SERVICES]] §16.1). With the slot unset the place is inert.

```
server start → ProfileSystem (storage backend, autosave, shutdown)
             → PlatformSystem (role from PlaceConfig; inert if absent)
player joins → ProfileSystem.load (session lock; kick with a code if it cannot load)
             → PlatformRuntime.playerAdded (adopt a travelling party)
             → PlatformRuntime.route every second until the profile is ready:
                 ArrivalRouter: live Ranked reconnect slot first → that match
                 Router/Hub: First Knock not completed → Tutorial (reserved server per player)
                 Hub:      levels 1–4 → Beginner; graduation pending → stay + push `graduation`
                 Beginner: First Knock not completed → Tutorial;
                           level 5+ or graduated → Hub at once (re-entry prevention)
                 Tutorial: completed → Beginner (levels 1–4) or Hub (admitToTutorial)
```

A player whose profile is not ready is never routed: `ArrivalRouter` answers `wait`, every profile-dependent intent answers `PROFILE_NOT_READY`, and `query.hub` does too.

## 2. Hub state and actions (`query.hub`)

`Platform/HubState.build` returns one versioned view model (`version = 2` since 2026-10-14: `currentGame` is this Hub's own round) per player, built only from server state. Adding a field is compatible; changing or removing one bumps the version.

| Section | Contents | Screen |
|---|---|---|
| `profile` | level, XP, XP to next level, coins, own profile card | HUD, Profile |
| `arrival` | graduation status, `graduationPending`, onboarding snapshot | Tutorial / Graduation |
| `currentGame` | this Hub server's own round as a `CurrentGame.View` (`admission`, `state`, `action`, `reason`, mode, map, phase, participants/capacity, `endsAt`; [[HUB_HOSTED_CASUAL]] §6) | Current Game |
| `ranked` | eligibility and unmet requirements, rank, RP, peak, season, playable Ranked modes, queue state | Ranked Portal |
| `customs` | enabled | Customs |
| `party` | members, leader, invites, queue state | Party |
| `locker` | saved (equipped) loadout, `roster` (`MonsterRoster.view`: owned, locked with the level each unlocks at, the open choice), owned counts, owned cosmetics by category | Locker |
| `shop` | `open` and configured product ids/kinds (empty until real products exist) | Shop |
| `battlePass` | season, tier, XP, next tier XP, premium owned (only with a running pass and the flag) | Battle Pass |
| `rewards` | daily status, playtime (today's seconds, milestones reached/claimed, reset time), Premium claimed flags, group configured + rewards claimed | Rewards |
| `quests` | challenge views (empty while the `challenges` flag is off) | Quests |
| `mastery` | per playable monster: level, XP, next level XP, claimed milestones | Monster Mastery |
| `settings` | the saved settings table | Settings |
| `actions` | per intent: `{ enabled, code }`; `code` is the `ErrorCodes` value the request would get now | every button |

Never included: MMR, ledger keys, access codes, private server ids, other players' data (asserted by a spec). Membership (Premium, group) is not shown as a fact because it is only ever verified at claim time.

**Current Game** (2026-10-14): the Hub hosts its own public Casual round (`Casual/HubCasualHost`), and `casual.join` on a Hub enrolls the player in it, or queues them for the next round, on the same server: no teleport, no reservation, no `CasualStore` or `CasualMatchRegistry` listing. The `HubPortal` refresh on the Hub tick was removed (the module stays for dedicated portals). See [[HUB_HOSTED_CASUAL]].

### 2.1 Locker equip and the active round (2026-10-15)

- **Equip** is `loadout.save` (`Platform/Handlers/LoadoutHandlers`): the server validates the catalog, flags and ownership (an unowned monster answers `MONSTER_NOT_OWNED`), saves the profile and shows the monster at once on the player's Hub social body (`Ports.BodyPort` → `Characters/CharacterService.wearSocial`, which never touches a gameplay actor): no rejoin, reset, match or teleport. The Locker book keeps OWNED, PREVIEWED (hover, focus or a tap; never saved), EQUIPPED (stamp) and LOCKED (veiled, "Unlocks at Level N") apart; EQUIP saves the previewed owned monster.
- **Active round decision: the Locker is read-only while the player is enrolled in their Hub round** (Current Game state `loadout`, `ready`, `playing` or `postmatch`). Monster Select owns the pick until the lock and its READY saves the preferred monster; `loadout.save` answers `MATCH_IN_PROGRESS` (`Platform/RoundGate.lockerBlock`; `actions["loadout.save"]` carries it) and the book says the monster is set for this game. Back in the plaza (social, or queued for the next round) it opens again. On Beginner the Locker intent is refused only while the server's match is in play (Locked → Live); a save before the lock is what that lock uses. No competitive hot-swap is possible.
- Specs: `tests/Locker.spec.luau`.

**Graduation** (`graduation.complete`, Hub only): the client calls it when the graduation sequence finishes or is dismissed. It sets `Beginner.Graduated` through `PlayerRouting.completeGraduation`, emits `beginner_graduated` once, and answers `GRADUATION_NOT_PENDING` below Level 5 or on a repeat. Until then graduation is *pending* (derived from the profile), so a disconnect simply replays the sequence on the next Hub arrival.

## 3. Beginner place (`Platform/BeginnerRuntime`)

| Concern | Rule | Where |
|---|---|---|
| Eligibility | Levels 1–4, not graduated, and The First Knock completed (or grandfathered); a first-time player is sent to the Tutorial place first | `PlayerRouting.admitToBeginner` |
| Re-entry prevention | A level 5+ or graduated player arriving (even by teleporting themselves) is sent to the Hub at once | `ArrivalRouter` on the Beginner role |
| Protected matchmaking | Beginner servers are public servers of the Beginner place; only levels 1–4 are ever admitted, and `beginner.next` moves only the party's Beginner-level members | arrival + `BeginnerRuntime.next` |
| The match | **BEGINNER IS INTERNAL TERMINOLOGY ONLY: players see THE YARD.** The Yard is a same-server SOCIAL space like the Hub: its rounds run on the Hub's host (`Casual/HubCasualHost`, `beginner = true` on the result, official Casual rules) and only players who press PLAY take part (SOCIAL → PLAY → QUEUED → LOADOUT → READY → PLAYING → POSTMATCH → SOCIAL). No auto-queue, no auto-start, no auto-requeue. The platform only **observes** each player's own state (`BeginnerRuntime.playerInRound`; the published `MatchState.Phase` in `server.localPhase` only without a host); it never touches gameplay. See [THE_YARD](THE_YARD.md) §2. | `YardService`, `PlatformSystem` loop |
| Level 5 mid-match | Never moved while a match runs (any phase except `Waiting` / `Closed`), whether match XP or a claim (Daily, challenge: claims level the account at once since 2026-10-13) took them there. Results and rewards finish; the profile is graduation pending. | `BeginnerRuntime.tick` → `PlayerRouting.duringBeginnerMatch` |
| Graduation hand-off | Once the match is `Closed` (or none is running), pending players get their own Yard gate beat (walk through the Graduation Gate, or 14 s), then are teleported to the Hub with purpose `graduation` and a `graduation` push (`leaving = true`) | `BeginnerRuntime.tick` + `Ports.BeginnerYard` ([THE_YARD](THE_YARD.md) §5) |
| Next match | In the Yard the next round is **PLAY again on the same server** (`casual.join` / `casual.playAgain`, the player's choice); a round that earned a Level 2/3/4 moment offers only BACK TO THE YARD. Level 5 refuses PLAY (`GRADUATION_IN_PROGRESS`) and routes to the Hub. `beginner.next` (a fresh Beginner server for the caller and their party) stays for parties and tools; nothing sends it by itself. | `MatchHandlers`, `HubHandlers` |
| Tutorial | Stages advance only on server-observed events and live in the profile, so any reconnect resumes at the first unfinished stage. Completing The First Knock also sets `Tutorial.Completed` (`Onboarding.completeAndReward`), so a first-time player is not taught the same basics twice | `Tutorial/TutorialFlow` |
| HUD | `query.beginner`: status, levels to go, tutorial stage/progress, whether a match runs, and `next` (`tutorial` / `play` / `wait` / `graduate`) | `BeginnerRuntime.view` |
| Launch roster choices | Level 2 and Level 3 choose the next launch monster (`roster.choose`), Level 4 unlocks the last one, Level 5 owns all four ([[PLAYER_DATA_AND_PROGRESSION]] §2.1). A choice waits while the round is in play and is offered between rounds | `Systems/RosterSystem`, [§3.1](#31-the-unlock-choice-interim-screen) |

```
Beginner match: … Live → Ending → … → Rewards (settled + saved) → Closed
                                                              │
     level ≥ 5, not graduated ────────────────────────────────┴→ teleport Hub (purpose graduation)
                                                                   → Hub arrival: push graduation
                                                                   → client sequence → graduation.complete
```

### 3.1 The unlock choice (sheet and doors)

The Yard's Monster Hall doors present the Level 2 and Level 3 choices physically (a CHOOSE ProximityPrompt, [THE_YARD](THE_YARD.md) §3). Alongside them, `src/client/UI/Screens/Beginner/RosterChoice.luau` (mounted by `BeginnerScreens`) does it on Beginner and local test places: it opens between rounds (match phase Waiting or Closed) when the published roster says a choice is open and available; hover or focus describes a monster, a click, A or a tap picks it, and one candle button names the choice ("Unlock Witch"). "Later" puts it off (a "New monster" slip reopens it, and it opens again after the next round). A place without The First Knock offers the starter the same way ("Start with Ghost").

**Client API for the door presentation:** `src/client/Platform/RosterClient.luau`. Read `RosterClient.pending()` (`{ kind, key, level, options, available }`: which doors are open and whether the choice can be made now), listen with `RosterClient.onChanged(fn)`, play the door beat, then call `RosterClient.choose(monsterId)` (yields; returns `{ ok, code?, data? }`; `data.grants` lists what unlocked, including the Level 4 monster when the Level 3 choice completes the roster). The server re-checks everything.

**Verified in Studio (2026-10-15, the Beginner place):** starter sheet → Witch only; a Level 2 sheet that waits for the round to end, LATER, then the Ghost door's CHOOSE prompt; the Level 3 sheet with the last two; the Level 4 auto-unlock to roster 4/4. Details: [THE_YARD](THE_YARD.md) §7. Level 5 graduation is not yet verified.

## 4. Not built here (other lanes or later)

- Hub environment art and the Figma screens (the Beginner world is [THE_YARD](THE_YARD.md); its Blender doors and props are imported).
- The tutorial gameplay hooks that call `TutorialFlow.record` (gameplay lane, [[PLATFORM_AND_META_SERVICES]] §16).
- Cross-server party invites (MessagingService, FUTURE).
- A solo tutorial replay from the Hub (FUTURE, [[PLACE_AND_MATCH_ARCHITECTURE]] §2).

## 5. Studio-only checks

With PlaceConfig set on the dev experience: Router → Tutorial → Beginner for a fresh account (since 2026-10-14; not yet verified live), Router → Beginner for a returning level 1–4 account; a Level 5 test profile finishing a Beginner match lands in the Hub with the graduation push; a self-teleport of a Level 6 account into the Beginner place bounces to the Hub; `query.hub` answers within one frame on a 16-player Hub. (The old portal-refresh check is gone: the Hub no longer lists Casual matches.)
