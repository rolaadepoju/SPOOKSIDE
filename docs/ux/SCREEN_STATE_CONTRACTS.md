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

Reason codes below are the exact values the services return.

## Hub and flow

| Screen | Required data | Actions (intents) | Empty / error states | Platform notes |
|---|---|---|---|---|
| **Main Hub HUD** | level, XP %, coins, party summary, unclaimed counts (daily, playtime, pass, quests), Ranked unlock progress | open menus, open party | error: profile read-only (`readOnlyProfile`) banner | Mobile: menus behind one Hub button; Console: radial or bumper-cycled menu |
| **Current Game** | mode, map, players/capacity, phase, phase deadline, in-progress flag | `JoinCurrentGame` | empty: "starting a new game" (`create`); errors `full`, `noRoomForParty`, `ending`, `joinCutoff`, `notJoinable`, `unavailable` | Phase deadline is a server timestamp; client renders the countdown |
| **Level Up** | old/new level, unlocks | dismiss | none | Must not block results input on console; auto-advance timer |
| **Tutorial / Graduation** | tutorial steps, graduation pending flag | continue, skip step (FUTURE) | none | Graduation plays only after a match closes, never mid-match |
| **Loading transition** | type: fresh match, join-in-progress, teleport, reconnect | none | error: teleport failed → returning to Hub | Same on all platforms; no input required |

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
| **Create Custom** | allowed modes, maps per mode, ranges (players 2–16, round time, score target), toggles (Lit Fuse, abilities, spectators, join-in-progress, privacy, teams) | `CreateCustom(config)` | refusals: field problems from validation, `hostLimit`, `customsDisabled` | Steppers and toggles, not free-text numbers, so console works |
| **Join Code** | none (text entry) | `JoinByCode(text)` | `invalidCode`, `notFound`, `expired`, `closed`, `friendsOnly`, `full`, `inProgress` | Unambiguous alphabet; on-screen keyboard friendly; dash optional |
| **Party** | members, leader, pending invites with expiry, queue state | invite, accept, decline, leave, transfer, disband | errors `duplicateInvite`, `partyFull`, `partyBusy`, `inviteExpired`, `alreadyInParty`, `notLeader` | Invite list uses the Roblox friend picker where possible |

## Rewards and economy

| Screen | Required data | Actions | Empty / error | Platform notes |
|---|---|---|---|---|
| **Shop** | catalog items, prices, owned | buy (FUTURE) | empty category | Cosmetic only; no gameplay power for Robux |
| **Battle Pass** | season, tier, XP, next-tier XP, both tracks with claimed flags, premium owned | claim tier/track, buy premium (FUTURE) | `tierLocked`, `premiumRequired`, `alreadyClaimed`, `wrongSeason`, `disabled` | Horizontal track scrolls by bumpers/swipe; claim-all is optional |
| **Daily Rewards** | sequence, next index, claimable, next claim time | `ClaimDaily` | `alreadyClaimed` (show next time), `disabled` | Claim-next: never show a "streak lost" state |
| **Playtime Rewards** | seconds today, milestones, claimed set | claim milestone | `notReached`, `alreadyClaimed`; resets at UTC midnight | Progress shown as time, not a raw counter |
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
