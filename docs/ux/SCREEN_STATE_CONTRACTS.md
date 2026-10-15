# Screen state contracts

Data and state contracts for the Figma production screens. Figma decides every visual; this page tells design which states exist and tells code what each screen receives and sends. Screen inventory and design order: [[FIGMA_UX_MAP]]. Services behind the data: [[PLATFORM_AND_META_SERVICES]]. Platform rules: [[CROSS_PLATFORM_REQUIREMENTS]].

**No final UI is built from this page.** It is input to Figma, not a replacement for it.

## Rules for every screen

- **Data is a server view model.** Screens never compute eligibility, rewards, rank, membership or progress; they render what the server sent and send intents (`ClaimDaily`, `JoinByCode(text)`), then render the server's answer.
- **Every intent can be refused.** Design a refusal state for each action, with the server's reason in plain words (reason codes are listed per screen).
- **Loading**: skeleton of the final layout, never a blank screen; actions disabled while a request is in flight (one request per tap).
- **Platforms**: Desktop, Mobile and Console/TV frames for every screen. Nothing depends on hover, right-click, cursor precision or keyboard-only shortcuts. Every action is reachable by touch and by gamepad focus; hover may only *add* polish.
- **Mobile**: touch targets ≥ 44 pt, primary action in the thumb zone, safe areas respected, no text below the mobile minimum, long lists virtualized.
- **Console**: visible focus ring, a defined initial focus, B/Back always closes or goes up one level, shoulder buttons switch tabs, TV-safe margins, text at the TV minimum size.
- **Desktop**: the console layout with pointer support; keyboard shortcuts are optional extras.

Reason codes in the tables below are the domain reasons; the client actually receives the stable `ErrorCodes` in the wire contract at the end of this page (`src/shared/Platform/ErrorCodes.luau` maps one to the other).

## Hub and flow

| Screen | Required data | Actions (intents) | Empty / error states | Platform notes |
|---|---|---|---|---|
| **Main Hub HUD** | level, XP %, coins, party summary, unclaimed counts (daily, playtime, pass, quests), Ranked unlock progress | open menus, open party | error: profile read-only (`readOnlyProfile`) banner | Mobile: menus behind one Hub button; Console: radial or bumper-cycled menu |
| **Current Game** | mode, map, players/capacity, phase, phase deadline, in-progress flag | `JoinCurrentGame` | empty: "starting a new game" (`create`); errors `full`, `noRoomForParty`, `ending`, `joinCutoff`, `notJoinable`, `unavailable`. **Updated 2026-10-14:** the Current Game is this Hub server's own round (`CurrentGame.View`: `admission`, `state`, `action`, `reason`); a full, closing or ending round queues the player for the next one with a reason, never another server ([[HUB_HOSTED_CASUAL]] §5–6) | Phase deadline is a server timestamp; client renders the countdown |
| **Level Up** | old/new level, unlocks | dismiss | none | Must not block results input on console; auto-advance timer |
| **Tutorial / Graduation** | tutorial steps, graduation pending flag | continue, skip step (FUTURE) | none | Graduation plays only after a match closes, never mid-match |
| **Loading transition** | type: fresh match, join-in-progress, teleport, reconnect (public Casual: a same-server "Through the Gate…" / "Back to the Hub…" card, never a teleport, since 2026-10-14) | none | error: teleport failed → returning to Hub | Same on all platforms; no input required |

## Loadout

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Monster Select** | MonsterCatalog entries with `status` (live, comingSoon "???"), disabled flags, current pick, lock deadline | `RequestLoadout{monster, attack, skin}` | refusals `monsterUnavailable`; timer expiry locks last valid or safe default | "???" slots are focusable but not selectable |
| **Attack Select** | attacks for the monster, owned/locked/trial/equipped, unlock requirement text | equip attack | `attackNotOwned`, `attackUnavailable` | One attack equipped; no stat comparison that implies a paid upgrade |
| **Locker** | inventory sets, current loadout, cosmetics by slot | equip skin/cosmetic | empty slot category: "earn these from rewards" | Preview rotation by stick/drag, never mouse-only |

## Ranked

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Ranked Portal** | eligibility (`failed[]`, level and Casual progress, tutorial), rank, RP, season | `QueueRanked`, `CancelQueue` | locked: show each unmet requirement; errors `ineligible`, `partyNotAllowed`, `alreadyQueued`, `rankedDisabled` | Queue timer counts up from the server enqueue time |
| **Match Found** | players expected/arrived, countdown deadline | none (no decline in v1) | abort: "not enough players loaded" → requeue offer | Must read at TV distance |
| **Ranked Results** | RP lines (placement, objective, impact, lobby, Night Fare, total), old/new rank | `PlayAgain`, `ReturnToHub` | Play Again refused: `ineligible` | Never show coefficients; promotion/demotion get their own beat |
| **Rank Promotion** | old/new rank, season | continue | none | Skippable after a minimum beat |

## Customs and party

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Customs** | your active Custom (public view), party follow target | create, join by code, follow party | empty: no Custom yet | Code shown large; no access code ever exists on the client |
| **Create Custom** | allowed modes, maps per mode, ranges (players 2–16, round time, score target; Keep is timer-based, so a Keep score target is not applied), toggles (Lit Fuse, abilities, spectators, join-in-progress, privacy, teams) | `CreateCustom(config)` | refusals: field problems from validation, `hostLimit`, `customsDisabled` | Steppers and toggles, not free-text numbers, so console works |
| **Join Code** | none (text entry) | `JoinByCode(text)` | `invalidCode`, `notFound`, `expired`, `closed`, `friendsOnly`, `full`, `inProgress` | Unambiguous alphabet; on-screen keyboard friendly; dash optional |
| **Party** | members, leader, pending invites with expiry, queue state | invite, accept, decline, leave, transfer, disband | errors `duplicateInvite`, `partyFull`, `partyBusy`, `inviteExpired`, `alreadyInParty`, `notLeader` | Invite list uses the Roblox friend picker where possible |

## Rewards and economy

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Shop** | catalog items, prices, owned | buy (FUTURE) | empty category | Cosmetic only; no gameplay power for Robux |
| **Battle Pass** | season, tier, XP, next-tier XP, both tracks with claimed flags, premium owned | claim tier/track, buy premium (FUTURE) | `tierLocked`, `premiumRequired`, `alreadyClaimed`, `wrongSeason`, `disabled` | Horizontal track scrolls by bumpers/swipe; claim-all is optional |
| **Daily Rewards** | sequence, next index, claimable, next claim time | `ClaimDaily` | `alreadyClaimed` (show next time), `disabled` | Claim-next: never show a "streak lost" state |
| **Playtime Rewards** | active match seconds today, milestones, claimed set | claim milestone | `notReached`, `alreadyClaimed`; resets at UTC midnight; time grows after each official match, not while idling | Progress shown as time, not a raw counter; copy says "time played in matches" |
| **Premium Rewards** | membership (fresh), monthly claimed, welcome claimed | claim | non-member upsell with no gameplay benefit; `reverify` → "checking membership" | Upsell copy never mentions Ranked or power |
| **Group Rewards** | verified member, rank, claimable rewards | claim, open group page | `notMember`, `groupNotConfigured` (hide the screen), `alreadyClaimed` | Opening the group page uses the platform's own prompt |
| **Reward Breakdown** | committed XP, Coins, Mastery, Pass XP, challenge completions | continue | Custom match: "Custom games don't award progress" | Values are already granted; the screen only reveals them |

## Progress and boards

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Quests** | challenge views (progress, target, rewards, expiry, claimed) | claim | `incomplete`, `alreadyClaimed`, `notActive`; Custom note | Expiry from the server time |
| **Profile** | level, titles/banner, Career/Casual/Ranked tabs | switch tab | new player: zero states | Tabs by bumpers |
| **Monster Mastery** | per monster XP, level, next level XP, milestones claimed | claim milestone | `levelLocked` | |
| **Career Stats** | Career StatBlock, per monster, per mode | none | zero state | Large numbers abbreviated; pumpkin time as hours |
| **Casual / Ranked Leaderboards** | board, window (daily/weekly/all-time or season), scope (global/friends), rows, own row | change board/window/scope | empty board; season with no data; historical seasons read-only | Own row pinned; list virtualized |

## Match results

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Top 3** | frozen MatchResult top three, monsters, cosmetics | skip (after minimum) | fewer than 3 players | Presentation-paced; no input needed |
| **Full Scoreboard** | up to 16 rows: placement, name, monster, score, possession | continue | — | 16 rows must fit a phone in landscape without horizontal scroll |

## Settings

Gameplay, camera (sensitivity, invert, reduced motion, shake), accessibility (flash, UI scale, colorblind-safe team indicators), audio categories, controls (per input method), graphics tier. Data: `Settings` domain; action: `UpdateSettings` (server sanitizes). Console: every option reachable by D-pad; sliders step with the stick.

## Wire contract (client ↔ server, 2026-10-13)

One RemoteFunction `PlatformRequest(intent, payload)` answers `{ ok, code?, data? }`; one RemoteEvent `PlatformPush(topic, data)` notifies. Payload schemas: `src/shared/Platform/Intents.luau` (unknown keys are rejected). Every screen designs a state for each code it can receive, plus `RATE_LIMITED`, `SERVICE_UNAVAILABLE`, `PROFILE_NOT_READY`, `MAINTENANCE`, `FEATURE_DISABLED` and `INTERNAL` (generic retry).

| Screen | Intents | Codes to design for |
|---|---|---|
| Hub HUD / Profile | `query.state`, `query.profile`, `query.stats` | `PROFILE_NOT_READY` |
| Main Hub (all panels) | `query.hub`: one versioned view model with every Hub section and `actions[intent] = { enabled, code }` ([[HUB_AND_BEGINNER]] §2) | `PROFILE_NOT_READY`, `NOT_AVAILABLE_HERE` (not a Hub) |
| Graduation | `graduation.complete` when the sequence ends or is dismissed | `GRADUATION_NOT_PENDING` |
| Beginner HUD | `query.beginner` (`next`: `tutorial` / `play` / `wait` / `graduate`), `beginner.next` after the match closes | `MATCH_IN_PROGRESS`, `PARTY_NOT_LEADER`, `NOT_AVAILABLE_HERE` |
| Current Game | `casual.join` | `MATCH_FULL`, `MATCH_ENDING`, `MATCH_NOT_JOINABLE`, `MATCH_UNAVAILABLE`, `PARTY_NOT_LEADER`, `PARTY_BUSY`, `TELEPORT_IN_PROGRESS`, `TELEPORT_FAILED`. On a Hub since 2026-10-14 PLAY never teleports: `TELEPORT_IN_PROGRESS` only means a pending Ranked or Custom teleport; queued reasons and `QUEUE_MODE_UNAVAILABLE` are in [[HUB_HOSTED_CASUAL]] §5 |
| Ranked Portal / Queue | `ranked.queue`, `ranked.cancel` | `QUEUE_NOT_ELIGIBLE` (with `data.failed`), `QUEUE_ALREADY_JOINED`, `QUEUE_NOT_JOINED`, `QUEUE_PARTY_NOT_ALLOWED`, `QUEUE_PARTY_TOO_LARGE`, `QUEUE_MODE_UNAVAILABLE`, `BUSY` (already matched) |
| Match Found | push `queue` (`searching`, `matchFound`, `idle`) | push `teleportFailed` |
| Loading / Loadout / Transition / Results / Post-match | push `staging` (`{ version, flow, stage, ... }`, [[MATCH_STAGING]] §1); post-match choices `ranked.playAgain`, `hub.return` | push `teleportFailed` (staging resets) |
| Ranked Results | `ranked.playAgain`, `hub.return` | `QUEUE_NOT_ELIGIBLE`, `NOT_AVAILABLE_HERE` |
| Create Custom | `custom.create` | `CUSTOM_CONFIG_INVALID`, `CUSTOM_HOST_LIMIT` |
| Join Code | `custom.join` (optional `spectate = true`); push `partyFollow` (`code`) when your party leader joins a Custom | `CUSTOM_CODE_INVALID`, `CUSTOM_NOT_FOUND`, `CUSTOM_EXPIRED`, `CUSTOM_CLOSED`, `CUSTOM_PRIVATE`, `CUSTOM_FULL` (offer Spectate when the Custom allows it), `CUSTOM_IN_PROGRESS`, `CUSTOM_NO_SPECTATORS` |
| Party | `party.invite/accept/decline/leave/kick/transfer`; push `party`, `partyInvite` | `PARTY_*` codes, `PARTY_TARGET_UNAVAILABLE` (not on this server) |
| Daily / Playtime / Premium / Group / Battle Pass / Quests | `reward.daily/playtime/premium/group/battlePass/challenge` | `REWARD_ALREADY_CLAIMED`, `REWARD_NOT_READY`, `REWARD_NOT_ELIGIBLE`, `REWARD_UNKNOWN`, `REWARD_VERIFYING` (membership check in progress or failed: retry), `PREMIUM_REQUIRED`, `GROUP_NOT_CONFIGURED` (hide the screen), `GROUP_NOT_MEMBER`, `SEASON_MISMATCH` |
| Promo code entry | `reward.promo` | `PROMO_CODE_INVALID`, `REWARD_ALREADY_CLAIMED`, `RATE_LIMITED` (strict: 3 tries, then about one per 12 s) |
| Attack Select (locked attack) | `unlock.attack` | `UNLOCK_NOT_ELIGIBLE` (show the Mastery level and Coin price from `query.state`/catalog), `INSUFFICIENT_COINS`, `ALREADY_OWNED` |
| Locker | `locker.equip` (`cosmeticId` omitted clears the slot) | `COSMETIC_NOT_OWNED`, `COSMETIC_INVALID` |
| Leaderboards | `query.leaderboard` (page 1–50, global or friends) | `SERVICE_UNAVAILABLE`, empty rows |
| Report player | `report.submit` (category: cheating, harassment, inappropriate, griefing, teaming, other; note ≤ 200) | `REPORT_INVALID` (same message for every refusal, so it reveals nothing), `RATE_LIMITED` |
| Tutorial / Graduation | push `graduation`; stage from `query.state.onboarding` | none (progress is server-driven) |

**Tutorial prompts** are one line each (`tutorial.*` localization keys) plus the universal action to highlight (`Move`, `Jump`, `Dash`, `GrabThrow`, `MonsterAttack`), rendered with the player's own input glyphs: keyboard, touch button or gamepad.
