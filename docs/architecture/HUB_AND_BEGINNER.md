# Hub and Beginner place foundations

The non-art runtime for the Main Hub and the Beginner place (levels 1–4): boot, arrival, the state/action layer the Figma screens consume, and the graduation hand-off. Back to [[00_HOME]]. Place rules: [[PLACE_AND_MATCH_ARCHITECTURE]]. Screen contracts: [[SCREEN_STATE_CONTRACTS]]. Persistence: [[PERSISTENCE]].

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [[HUB_HOSTED_CASUAL]].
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
| `locker` | saved loadout, owned counts, owned cosmetics by category | Locker |
| `shop` | `open` and configured product ids/kinds (empty until real products exist) | Shop |
| `battlePass` | season, tier, XP, next tier XP, premium owned (only with a running pass and the flag) | Battle Pass |
| `rewards` | daily status, playtime (today's seconds, milestones reached/claimed, reset time), Premium claimed flags, group configured + rewards claimed | Rewards |
| `quests` | challenge views (empty while the `challenges` flag is off) | Quests |
| `mastery` | per playable monster: level, XP, next level XP, claimed milestones | Monster Mastery |
| `settings` | the saved settings table | Settings |
| `actions` | per intent: `{ enabled, code }`; `code` is the `ErrorCodes` value the request would get now | every button |

Never included: MMR, ledger keys, access codes, private server ids, other players' data (asserted by a spec). Membership (Premium, group) is not shown as a fact because it is only ever verified at claim time.

**Current Game** (2026-10-14): the Hub hosts its own public Casual round (`Casual/HubCasualHost`), and `casual.join` on a Hub enrolls the player in it, or queues them for the next round, on the same server: no teleport, no reservation, no `CasualStore` or `CasualMatchRegistry` listing. The `HubPortal` refresh on the Hub tick was removed (the module stays for dedicated portals). See [[HUB_HOSTED_CASUAL]].

**Graduation** (`graduation.complete`, Hub only): the client calls it when the graduation sequence finishes or is dismissed. It sets `Beginner.Graduated` through `PlayerRouting.completeGraduation`, emits `beginner_graduated` once, and answers `GRADUATION_NOT_PENDING` below Level 5 or on a repeat. Until then graduation is *pending* (derived from the profile), so a disconnect simply replays the sequence on the next Hub arrival.

## 3. Beginner place (`Platform/BeginnerRuntime`)

| Concern | Rule | Where |
|---|---|---|
| Eligibility | Levels 1–4, not graduated, and The First Knock completed (or grandfathered); a first-time player is sent to the Tutorial place first | `PlayerRouting.admitToBeginner` |
| Re-entry prevention | A level 5+ or graduated player arriving (even by teleporting themselves) is sent to the Hub at once | `ArrivalRouter` on the Beginner role |
| Protected matchmaking | Beginner servers are public servers of the Beginner place; only levels 1–4 are ever admitted, and `beginner.next` moves only the party's Beginner-level members | arrival + `BeginnerRuntime.next` |
| The match | The local match service runs one Beginner match per server (`beginner = true` on the result, official Casual rules). The platform only **observes** the published `ReplicatedStorage.MatchState.Phase` into `server.localPhase`; it never touches gameplay. | `PlatformSystem` loop |
| Level 5 mid-match | Never moved while a match runs (any phase except `Waiting` / `Closed`), whether match XP or a claim (Daily, challenge: claims level the account at once since 2026-10-13) took them there. Results and rewards finish; the profile is graduation pending. | `BeginnerRuntime.tick` → `PlayerRouting.duringBeginnerMatch` |
| Graduation hand-off | Once the match is `Closed` (or none is running), pending players are teleported to the Hub with purpose `graduation` and a `graduation` push (`leaving = true`) | `BeginnerRuntime.tick` |
| Next match | After `Closed`, `beginner.next` sends the caller (and, if they lead a party, its Beginner members) to a fresh public Beginner server. Refused mid-match (`MATCH_IN_PROGRESS`). | `HubHandlers` |
| Tutorial | Stages advance only on server-observed events and live in the profile, so any reconnect resumes at the first unfinished stage. Completing The First Knock also sets `Tutorial.Completed` (`Onboarding.completeAndReward`), so a first-time player is not taught the same basics twice | `Tutorial/TutorialFlow` |
| HUD | `query.beginner`: status, levels to go, tutorial stage/progress, whether a match runs, and `next` (`tutorial` / `play` / `wait` / `graduate`) | `BeginnerRuntime.view` |

```
Beginner match: … Live → Ending → … → Rewards (settled + saved) → Closed
                                                              │
     level ≥ 5, not graduated ────────────────────────────────┴→ teleport Hub (purpose graduation)
                                                                   → Hub arrival: push graduation
                                                                   → client sequence → graduation.complete
```

## 4. Not built here (other lanes or later)

- Hub and Beginner environment art, lighting, collision and the Figma screens.
- The tutorial gameplay hooks that call `TutorialFlow.record` (gameplay lane, [[PLATFORM_AND_META_SERVICES]] §16).
- Cross-server party invites (MessagingService, FUTURE).
- A solo tutorial replay from the Hub (FUTURE, [[PLACE_AND_MATCH_ARCHITECTURE]] §2).

## 5. Studio-only checks

With PlaceConfig set on the dev experience: Router → Tutorial → Beginner for a fresh account (since 2026-10-14; not yet verified live), Router → Beginner for a returning level 1–4 account; a Level 5 test profile finishing a Beginner match lands in the Hub with the graduation push; a self-teleport of a Level 6 account into the Beginner place bounces to the Hub; `query.hub` answers within one frame on a 16-player Hub. (The old portal-refresh check is gone: the Hub no longer lists Casual matches.)
