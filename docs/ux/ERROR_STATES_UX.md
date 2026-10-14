# Error, offline and failure states

Every failure a player can meet, in player language, with its presentation, actions and recovery. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Wire codes: `src/shared/Platform/ErrorCodes.luau` and [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md) "Wire contract". Storage behaviour behind the profile states: [[PERSISTENCE]]. Figma page 28 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

## 1. Language rules (SPEC)

- **Never show backend vocabulary.** Banned in player UI: lease, session lock, profile owner, DataStore, MemoryStore, SettlementRelay, ledger, entitlement, reserved server, access code, private server, MMR, feature flag, rate limit, request, payload, timeout, internal, error code names (`MATCH_FULL`), stack traces, UserIds.
- Say **what happened**, **whether anything was lost** (almost always: "nothing was lost"), and **what to do**. One line each, at most two lines total.
- Never blame the player. Never use all-caps alarm words ("ERROR", "FAILED"). Use the friendly spooky voice sparingly ("Something went bump.") and plain words for anything about progress or money.
- Progress and purchases are always reassured explicitly when they are safe ("Your progress is safe.", "Your Coins are safe.").
- No raw codes in copy. A short support reference may appear in small text only on full-screen disconnect/kick states (e.g. `Ref P-2`), mapped from internal reasons, never the internal reason itself.

## 2. Presentation types

| Type | Use | Blocks input? |
|---|---|---|
| **Inline** | At the control that failed (claim button, code entry, unlock) | No |
| **Banner** | Top of the HUD or panel for a lasting condition (read-only, maintenance soon) | No |
| **Toast** | A failed action whose screen has closed; social events | No |
| **Modal card** | A required decision after a failure (rare) | Yes, one at a time |
| **Full-screen** | Loading cover, travel failure with no Hub to show, Roblox disconnect/kick | Yes |

During `Live` gameplay only connection loss may interrupt the screen.

## 3. Catalogue

| ID | Situation | Trigger | Type | Copy (`err.*`) | Actions | Recovery |
|---|---|---|---|---|---|---|
| `ERR-01` | Profile still loading | `PROFILE_NOT_READY`; Router `wait` | Loading cover (Router) or HUD skeleton + disabled actions with reason (Hub, First Haunt) | `Loading your stuff…` | n/a | Auto: actions enable when the profile arrives. After 30 s → `ERR-02` |
| `ERR-02` | Profile temporarily unavailable | Load failed after retries; the server removes the player | Full-screen (Roblox kick message) | `We couldn't load your SPOOKSIDE save. Your progress is safe. Please rejoin in a minute.` | Rejoin (Roblox) | Current kick text appends a raw reason (`(%s)`); replace with a short ref (FOLLOW-UP F-23) |
| `ERR-03` | Read-only profile (newer data version, staged rollout) | Profile loaded read-only | Banner; claims, unlocks, equips and Ranked disabled with the same reason | `Your progress can't save right now. You can still play.` | Play Casual | Clears on a later join |
| `ERR-04` | Reward claim failed | `INTERNAL`, `SERVICE_UNAVAILABLE`, claim timeout | Inline on the claim | `Couldn't collect. Try again.` | **Try again** | One silent retry first (claims are idempotent server-side) |
| `ERR-05` | Already claimed | `REWARD_ALREADY_CLAIMED`, `ALREADY_OWNED` | Inline → claimed state | `Already collected.` | n/a | Refresh the view |
| `ERR-06` | Membership being checked | `REWARD_VERIFYING` | Inline | `Checking your membership…` → `Couldn't check right now. Try again in a bit.` | **Try again** | One automatic retry |
| `ERR-07` | Queue unavailable | `QUEUE_MODE_UNAVAILABLE`, Ranked `FEATURE_DISABLED`, `rankedDisabled` | Panel state (`RK-15`) | `Ranked is resting. Back soon.` | n/a | Re-enabled by live config |
| `ERR-08` | Current Game can't take you | `MATCH_FULL`, `MATCH_ENDING`, `MATCH_NOT_JOINABLE` | PLAY status line / toast | `That game just filled up. Finding another…` / `That game is wrapping up. Finding another…` | n/a | Auto re-select once, then toast + PLAY re-enabled ([HUB_UX](HUB_UX.md) §7.5). **Stale for public Casual (2026-10-14):** there is no other server to find; PLAY queues for the next round on the same Hub with a reason (`ROUND_FULL`, `ROUND_ENDING`, `ROUND_CLOSING`, `JOIN_CLOSED`) and copy from `SliceViews.queuedText`, never "Finding…" ([[HUB_HOSTED_CASUAL]] §5) |
| `ERR-09` | No matches available | `MATCH_UNAVAILABLE` | PLAY disabled with reason (`CG-07`) | `Matches are resting. Back soon.` | n/a | Current Game state update (the Hub's own round since 2026-10-14; no portal refresh) |
| `ERR-10` | Party problem | `PARTY_*` codes | Inline in Party panel / toast | See §4 | Context actions (Leave party, Re-invite) | n/a |
| `ERR-11` | Already travelling (Ranked, Custom; public Casual never teleports) | `TELEPORT_IN_PROGRESS` | None (PLAY already shows `Joining…`) | n/a | n/a | n/a |
| `ERR-12` | Travel failed (Ranked, Custom, graduation; public Casual never teleports) | `TELEPORT_FAILED`, push `teleportFailed` | Back in the Hub with a banner; on a Match server, an inline line on the decision screen | `Couldn't reach that game. Try again?` (Ranked adds `You weren't penalized.`) | **Try again** | Retry policy is server-side (`TeleportPolicy`) |
| `ERR-13` | Disconnected | Roblox connection lost | Roblox's own disconnect screen (we cannot draw over it) | n/a | Reconnect (Roblox) | Ranked: next join routes back (`ERR-14`); Casual: Next Up offers rejoin (F-21) |
| `ERR-14` | Ranked reconnect available | Router finds a live Ranked slot | Travel card `RK-12` | `Rejoining your Ranked match…` + time left | n/a | Automatic |
| `ERR-15` | Reconnect no longer possible | `RECONNECT_EXPIRED`, `RECONNECT_NOT_FOUND`, `RECONNECT_DENIED` | Hub banner | Ranked: `Your Ranked match moved on. Leaving a match counts as a loss.` Casual/Custom: `That game has ended.` | n/a | n/a |
| `ERR-16` | Purchase still processing | Receipt not yet confirmed by the server | Inline on the item + toast | `Finishing your purchase…` → on success `Added to your Locker!` → after 30 s `Still finishing your purchase. It'll appear as soon as it's done. You won't be charged twice.` | n/a | Ownership is granted only after the save succeeds ([PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §13) |
| `ERR-17` | Server full | Hub or match full on arrival (Roblox matchmaking or our capacity check) | Travel card line | `That place is packed. Finding another…` | n/a | Server-side retry to another server |
| `ERR-18` | Content unavailable | A monster, attack, map or mode flagged off; `FEATURE_DISABLED` on a feature | Card/feature state | `Resting for now.` (card ribbon) / `{Feature} is resting. Back soon.` | n/a | Loadout falls back to defaults (LOCKED) |
| `ERR-19` | Too fast | `RATE_LIMITED` | Button locks briefly | `One sec…` | n/a | Re-enable after 2 s (promo codes: after the server's cooldown) |
| `ERR-20` | Maintenance | `MAINTENANCE` | Banner (soon) / panel state (now) | `Spookside is getting a tune-up. Back soon.` | n/a | n/a |
| `ERR-21` | Generic failure | `INTERNAL`, unknown codes | Inline or toast | `Something went bump. Try again.` | **Try again** | n/a |
| `ERR-22` | Not available here | `NOT_AVAILABLE_HERE` | Hide the action in that place; if reached anyway, toast | `You can do that in the Hub.` | n/a | n/a |
| `ERR-23` | Session moved | Profile opened on another server; the server removes this session | Full-screen (Roblox kick message) | `You joined SPOOKSIDE somewhere else, so this session closed. Your progress is safe.` | Rejoin | Current kick text says "opened on another server" with a raw reason (FOLLOW-UP F-23) |
| `ERR-24` | Custom code problems | `CUSTOM_*` | Inline under the code boxes | §4 | Retry, Spectate (if allowed) | n/a |
| `ERR-25` | Can't unlock an attack | `UNLOCK_NOT_ELIGIBLE`, `INSUFFICIENT_COINS` | Inline in the unlock card | `Reach Mastery {n} with {monster} first.` / `You need {n} more Coins.` | n/a | n/a |
| `ERR-26` | Cosmetic problem | `COSMETIC_NOT_OWNED`, `COSMETIC_INVALID` | Inline | `You don't own that yet.` / `That doesn't fit here.` | n/a | Refresh the Locker |
| `ERR-27` | Season changed | `SEASON_MISMATCH` | Inline on the Pass | `A new season started. Here's the new Pass.` | n/a | Refresh to the new season |
| `ERR-28` | Graduation already done | `GRADUATION_NOT_PENDING` | None (silent) | n/a | n/a | Normal Hub |
| `ERR-29` | Match still running | `MATCH_IN_PROGRESS` (`beginner.next`) | None; retry after `Closed` | n/a | n/a | Automatic |
| `ERR-30` | Stale party | A member left or went stale; leader changed; the party dissolved | Toast | `Sam left the party.` / `You're the leader now.` / `Your party broke up.` | Re-invite | n/a |
| `ERR-31` | Invalid request | `REQUEST_INVALID` (a client bug, not the player's fault) | Inline | `Something went bump. Try again.` | n/a | Log it (UX analytics) |

## 4. Context copy for code families

| Code | Copy |
|---|---|
| `PARTY_NOT_LEADER` | `Your party leader decides that.` |
| `PARTY_NOT_MEMBER` | `You're not in that party anymore.` |
| `PARTY_FULL` | `That party is full.` |
| `PARTY_BUSY` | `Someone in your party is busy. Try again in a moment.` |
| `PARTY_INVITE_DUPLICATE` | `Already invited.` |
| `PARTY_INVITE_MISSING` / `PARTY_INVITE_EXPIRED` | `That invite expired.` |
| `PARTY_ALREADY_IN_PARTY` | `They're already in a party.` |
| `PARTY_SELF` | (never reachable from UI; hide self from the picker) |
| `PARTY_TARGET_UNAVAILABLE` | `They're not in this Hub.` |
| `CUSTOM_CODE_INVALID` | `That code doesn't look right. Check the letters.` |
| `CUSTOM_NOT_FOUND` | `No game with that code.` |
| `CUSTOM_EXPIRED` | `That code has expired.` |
| `CUSTOM_CLOSED` | `That game has closed.` |
| `CUSTOM_PRIVATE` | `That game is friends only.` |
| `CUSTOM_FULL` | `That game is full.` (+ **Spectate** when allowed) |
| `CUSTOM_IN_PROGRESS` | `That game already started.` |
| `CUSTOM_NO_SPECTATORS` | `That game doesn't allow spectators.` |
| `CUSTOM_CONFIG_INVALID` | The server's field reason, inline on the field |
| `CUSTOM_HOST_LIMIT` | `You're already hosting a game.` (+ **Go to it**) |
| `QUEUE_*` | [RANKED_UX](RANKED_UX.md) §3.2 |
| `REWARD_NOT_READY` | `Not ready yet.` (then refresh the view) |
| `REWARD_NOT_ELIGIBLE` | `This one isn't available to you right now.` |
| `REWARD_UNKNOWN` | `That reward isn't around anymore.` |
| `PREMIUM_REQUIRED` | `This one is on the Premium track.` |
| `GROUP_NOT_CONFIGURED` | (hide the group reward entirely) |
| `GROUP_NOT_MEMBER` | `Not seeing you in the group yet. It can take a minute.` |
| `PROMO_CODE_INVALID` | `That code didn't work.` |
| `REPORT_INVALID` | (never shown: every report gets `Thanks. We'll take a look.`) |

## 5. Every ErrorCode has a home

| Code | ID | Code | ID |
|---|---|---|---|
| `REQUEST_INVALID` | `ERR-31` | `PARTY_*` (10 codes) | `ERR-10`, §4 |
| `RATE_LIMITED` | `ERR-19` | `TELEPORT_FAILED` | `ERR-12` |
| `FEATURE_DISABLED` | `ERR-18` / `ERR-07` | `TELEPORT_IN_PROGRESS` | `ERR-11` |
| `SERVICE_UNAVAILABLE` | `ERR-04` / `ERR-21` | `RECONNECT_EXPIRED`, `_NOT_FOUND`, `_DENIED` | `ERR-15` |
| `NOT_AVAILABLE_HERE` | `ERR-22` | `REWARD_ALREADY_CLAIMED` | `ERR-05` |
| `PROFILE_NOT_READY` | `ERR-01` | `REWARD_NOT_ELIGIBLE`, `_NOT_READY`, `_UNKNOWN` | §4 |
| `BUSY` | [RANKED_UX](RANKED_UX.md) §3.2 | `REWARD_VERIFYING` | `ERR-06` |
| `MAINTENANCE` | `ERR-20` | `PREMIUM_REQUIRED`, `GROUP_*`, `PROMO_CODE_INVALID` | §4 |
| `INTERNAL` | `ERR-21` | `SEASON_MISMATCH` | `ERR-27` |
| `QUEUE_*` (6 codes) | `ERR-07`, [RANKED_UX](RANKED_UX.md) §3.2 | `UNLOCK_NOT_ELIGIBLE`, `INSUFFICIENT_COINS` | `ERR-25` |
| `MATCH_FULL`, `_ENDING`, `_NOT_JOINABLE` | `ERR-08` | `ALREADY_OWNED` | `ERR-05` |
| `MATCH_UNAVAILABLE` | `ERR-09` | `COSMETIC_NOT_OWNED`, `COSMETIC_INVALID` | `ERR-26` |
| `CUSTOM_*` (10 codes) | `ERR-24`, §4 | `REPORT_INVALID` | §4 |
| `MATCH_IN_PROGRESS`* | `ERR-29` | `GRADUATION_NOT_PENDING`* | `ERR-28` |

\* Added on `cloud/persistence-and-place-foundations` / `cloud/economy-and-balance`; land with integration.

## 6. Loading and offline (`LD-*`)

| ID | When | Shows |
|---|---|---|
| `LD-01` | Router loading | Logo, blinking carved eyes, one flavour line |
| `LD-02` | Travel to a Custom match (public Casual no longer travels since 2026-10-14: it uses the same-server "Through the Gate…" card, [[HUB_HOSTED_CASUAL]] §14) | Map art, mode, map name, one mode tip |
| `LD-03` | Arriving on a match server | Continues `LD-02`; Ranked shows the roster ring (`RK-08`) |
| `LD-04` | Return to Hub from a Match server (after a Hub-hosted Casual round: the same-server "Back to the Hub…" card instead) | The lantern bridge at night, `Heading back to the Hub…` |
| `LD-GRAD` | Graduation travel | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7.3 |

Rules: no tip walls (one line), no fake progress percentages, after 20 s a calm `Still on the way…`; travel cards never show server names or ids.
