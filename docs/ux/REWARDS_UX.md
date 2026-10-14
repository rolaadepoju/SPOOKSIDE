# Rewards UX: Daily, Playtime, Challenges, Battle Pass, Premium, community group

Presentation and interaction for every non-match reward. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Rules and keys: [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §8; values: [[ECONOMY]] §8–10 (on this base the older values live in `src/shared/Meta/*`, see [UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-02). Figma pages 09–15 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

**Every amount on this page is server data.** The UI never hardcodes a reward, a threshold or a sequence length. Numbers quoted below are context (BASELINE CANDIDATE or PLACEHOLDER), not UI constants.

## 1. Principles (SPEC)

1. **Open rewards.** What you get is visible before you get it. No mystery boxes, no randomized payouts.
2. **No loss language.** Never "streak lost", "don't miss out", "last chance", "you'll lose". Resets are stated as facts ("New challenges in 6h").
3. **Satisfying, not dominant.** A claim is a 1–2 s moment, then out of the way. Match play stays the main source of progress and the main thing the Hub points at.
4. **Healthy play.** Nothing invites endless sessions: Playtime stops at its last milestone and says so; there is no "play X more minutes for…" nag.
5. **Server-verified, honest states.** Every claim waits for the server's answer; the animation plays on success only; every refusal has a plain-language state ([ERROR_STATES_UX](ERROR_STATES_UX.md)).
6. **Never pay-to-win.** No reward surface offers attacks for money, RP multipliers or anything competitive (LOCKED, [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §11).

### 1.1 The claim pattern (shared by every reward)

| State | Look | Exit |
|---|---|---|
| Claimable | Tile/card with carved glow (≤ 1 Hz), **Claim** | Press |
| Pending | Button shows blinking eyes; tile locked; one request only | Server answer, or 10 s timeout → Failed |
| Success | Tile flips/stamps (`motion/emphasis` → `motion/stamp`); amounts fly to their chips (Coins chip, XP ring, Pass XP); **receipt line** under the tile: `+50 Coins added` | 1.5 s, then the claimed state |
| Already claimed | (`REWARD_ALREADY_CLAIMED`) silently switch to claimed + toast `Already collected.` | n/a |
| Failed | Inline `Couldn't collect. Try again.` and **Try again**; nothing is shown as granted | Retry |

Multiple claimables in one screen get **Claim all** (one request per item behind the scenes, revealed together; a partial failure leaves the failed items claimable).

### 1.2 Where rewards live

| Menu section | Tabs |
|---|---|
| **Rewards** | Daily · Playtime · Perks (Premium, community group) |
| **Challenges** | Daily · Weekly |
| **Pass** | The Battle Pass |

Beginner players (Levels 1–4) see only Daily and Playtime (after their first match) and Challenges (after their second); the rest appears after graduation ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §6.4). The systems themselves run for everyone; only presentation is staged.

## 2. Daily Rewards (`DR-*`): claim-next

**Rule (LOCKED, [DECISION_LOG](../decisions/DECISION_LOG.md)):** one claim per UTC day pays the **next** reward in a repeating sequence. Missing a day never resets anything; the player simply gets the next reward next time. Current sequence (BASELINE CANDIDATE): 50, 60 Coins · 100 XP · 80, 90 Coins · 150 XP · 150 Coins, about 430 Coins/week for a daily visitor ([[BALANCE_REPORT]]). Not shown as a weekly total anywhere.

### 2.1 Visual: the lantern path

A short path of lanterns, one per entry in the sequence (length from data), each with its reward tile underneath. Lit lanterns are claimed entries in the current round; the next lantern is the claimable one. The last lantern of the sequence is larger (the **major milestone**, e.g. 150 Coins). When the round completes, the path re-lights from the start with a small `Round 3` caption (claim count ÷ length; flavour only).

**No calendar, no weekdays, no dates, no missed-day marks.** The word "streak" never appears ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-03).

### 2.2 States

| ID | Entry (`rewards.daily` status) | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `DR-01` Claimable | `claimable` | The next lantern unlit but glowing; its tile in claimable state; `Today's gift` | **Claim** | Success → `DR-03` | §1.1 | Phone: Claim in the right thumb zone; console: initial focus on Claim |
| `DR-02` Pending | Claim sent | Claim pattern pending | n/a | n/a | Timeout → Failed | n/a |
| `DR-03` Claimed today | `claimable` false after a claim today | All lanterns up to today lit; the next tile visible, dimmed: `Next gift in 6h 12m` (from `nextClaimAt`, local countdown) | None | Day rolls over → `DR-01` | n/a | n/a |
| `DR-04` Major milestone | The claimable entry is the sequence's last | Bigger lantern, `Big gift today!`; claim reveal adds a short candle burst (off under Reduced Flash) | Claim | `DR-03` | n/a | n/a |
| `DR-05` Disabled | `enabled` false (`FEATURE_DISABLED`) | Tab hidden. If the player had the panel open: `Daily gifts are resting. Back soon.` | n/a | n/a | n/a | n/a |
| `DR-06` Profile not ready | `PROFILE_NOT_READY` | Skeleton path, Claim disabled with `Loading your stuff…` | n/a | Ready → `DR-01`/`DR-03` | n/a | n/a |
| `DR-07` Read-only profile | Read-only | Claim disabled: `Your progress can't save right now.` | n/a | n/a | n/a | n/a |

Copy: `daily.title` "Daily gift", `daily.claim` "Claim", `daily.next` "Next gift in {time}", `daily.big` "Big gift today!", `daily.round` "Round {n}". Never: "Day 3 of 7", "Come back tomorrow or lose…".

## 3. Playtime Rewards (`PT-*`)

### 3.1 Rule

**Only active official match time counts** (the brief; [[ECONOMY]] §9.2; decision D-02). Time is credited after each official match the player actually played, scaled by engagement and capped per match. **Does not count:** Hub time, First Haunt waiting time, Custom games, AFK, anti-AFK jiggling, passive matches. Milestones per UTC day (BASELINE CANDIDATE): **10 min → 45 Coins, 25 → 40, 45 → 40, 90 → 50**, then nothing until reset. Value per minute falls as the session gets longer and stops at 90.

### 3.2 Visual: the moon

Four moon phases in a row (one per milestone, count from data): crescent, half, gibbous, **full moon** at the last milestone. Under them a segmented ink bar of today's credited match time with the milestone notches. Text: `Match time today: 32 min`.

### 3.3 States

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `PT-01` In progress | Credited seconds below the next milestone | Moons up to the last reached are full; `Next: 45 min · 40 Coins` | Info (`?`) | n/a | n/a | n/a |
| `PT-02` Milestone ready | Credited ≥ a milestone not yet claimed | That moon glows; **Claim** (and in post-match results, [POST_MATCH_UX](POST_MATCH_UX.md) §4) | Claim | Claimed → `PT-01`/`PT-04` | §1.1; `REWARD_NOT_READY` → refresh | n/a |
| `PT-03` Paused (inactive) | The player is in the Hub, First Haunt between matches, or a Custom | A small "paused" moon icon beside the progress: `Counts during official matches` | n/a | Next official match | n/a | n/a |
| `PT-04` Done for today | All milestones claimed | Full moon lit; `All playtime gifts collected today.` and `New moon in 5h 20m` (local time to the UTC reset). **No further prompt to keep playing.** The Playtime dot never appears again until reset | n/a | Reset → `PT-01` | n/a | n/a |
| `PT-05` Reset | UTC day changed | Moons empty, `New day, new moon.` (only if the panel is open at reset) | n/a | `PT-01` | n/a | n/a |
| `PT-06` Disabled | Flag off | Tab hidden | n/a | n/a | n/a | n/a |

**Explanation tooltip** (`?`, `Note/Ink`): `Time counts after each official match you play. Hub time, Custom games and idle time don't count. Gifts stop at 90 minutes. New moon every day.`

**Credit feedback:** post-match rewards include a line `+4 min match time` with the moon bar ticking. In the Hub, no live counter (nothing accrues there, so a ticking timer would mislead).

**Unclaimed milestones at reset:** today they are lost when the day rolls (`PlaytimeRewards.roll`, D-11). Until the auto-grant decision (Q-09), the post-match flow offers the claim the moment a milestone is reached, so a player who plays never has to remember.

Copy rules: never "Keep playing to…", "Only X more minutes!", "Don't stop now". Allowed: factual next milestone, "done for today".

## 4. Challenges (`CH-*`)

### 4.1 Rules

- Daily and weekly challenges count semantic events from **official** matches (Casual, Ranked, Beginner). **Custom games never count** (LOCKED); the Challenges screen footer and the Customs create screen both say so.
- No challenge can require Robux, a paid cosmetic or Premium (LOCKED, `ChallengeCatalog.validate`).
- No challenge rewards losing, feeding or attack spam; win-only challenges are excluded ([[ECONOMY]] §10).
- **Monster fairness:** forced drops are Werewolf-only today ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-06). In Keep the Pumpkin forced-drop challenges are Werewolf-tagged (easy slot, quarter weight; `d_e_werewolf_drop_2`); universal slots use steal, recovery and possession goals; team modes may use carrier-stop goals (decision D-07, `ChallengeCatalog.validate` rejects an untagged one). The card shows the Werewolf face icon like every monster-tagged challenge, so nobody grinds a Witch at an impossible goal.
- Assignment (economy branch, BASELINE CANDIDATE): each day one **easy**, one **normal**, one **hard** daily; each week three **weeklies**. Rewards come from the class (e.g. easy 25 Coins + 300 Pass XP; weekly 150 Coins + 1,500 Pass XP).

### 4.2 Layout

Daily tab: three cards stacked (easy → hard), then the reset line `New challenges in 6h`. Weekly tab: three cards, `Resets Monday 00:00 UTC` shown as local time. Each card: `Card/Challenge` ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §7.7) with its difficulty seal (one, two, three flames; weekly = moon), objective line, monster or mode icon when filtered, progress, reward chips (**Coins**, **Pass XP**).

### 4.3 States

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `CH-01` In progress | `progress < target` | Progress bar `35 / 60`; reward chips | Info | n/a | n/a | n/a |
| `CH-02` Complete, claimable | `progress ≥ target`, not claimed | Card glows; **Claim** | Claim | `CH-03` | §1.1 (`REWARD_NOT_READY` → refresh) | n/a |
| `CH-03` Claimed | Claimed | Seal stamp `Done`; card dims; Pass XP flies to the Pass entry | n/a | Period ends | n/a | n/a |
| `CH-04` Expired unclaimed | Period ended while complete | Not shown after reset (today the claim is lost, D-11). Mitigation: completion is announced in results with a one-tap claim | n/a | n/a | n/a | n/a |
| `CH-05` Not active / Custom | Viewing from a Custom lobby | Footer: `Custom games don't count for challenges.` | n/a | n/a | n/a | n/a |
| `CH-06` Disabled | `challenges` flag off | Section hidden from the menu | n/a | n/a | n/a | n/a |
| `CH-07` Reroll (concept, FUTURE) | Once per day per player | **Swap** on one unclaimed, unstarted daily: the card flips to another challenge of the same difficulty | Swap | n/a | Needs a profile field and a product decision (Q-12) | n/a |

**In matches:** no challenge pop-ups during `Live`. Progress is counted from the frozen result, so it appears in the post-match Rewards step as lines (`Steal a pumpkin 3 times · 2 / 3`) and as a completion stamp with a one-tap **Claim** ([POST_MATCH_UX](POST_MATCH_UX.md) §4).

**Battle Pass integration:** each card shows its Pass XP chip; claiming plays the Pass XP fly-to animation and, if a tier is crossed, the Pass entry gets its dot.

## 5. Battle Pass (`BP-*`)

### 5.1 Facts the UX is built around

- Free + Premium tracks; **no competitive power on either** (LOCKED; `BattlePass.validate` refuses attacks).
- Baseline 50 tiers × flat Pass XP per tier; Free track pays Coins every 5th tier plus season cosmetics; Premium track pays cosmetics only, no Coins (BASELINE CANDIDATE/PLACEHOLDER, [[ECONOMY]] §8).
- Simulated completion (an 8-week season): regular ~day 47, engaged ~day 29, grinder ~day 19, casual reaches ~tier 18 ([[BALANCE_REPORT]]). **UX consequence:** a casual player sees about the first 18 tiers. Those tiers must hold rewards that feel worth having on the Free track (content RECOMMENDATION: front-load at least three Free cosmetics in tiers 1–15).

### 5.2 Layout (`BP-01`)

```
┌ Season 1 · {season name} ────────── 23 days left ── Tier 14 ▮▮▮▮▯ 1,120 / 1,800 ┐
│  [Premium Pass] (header only)                                    [Claim all (3)] │
│  FREE     ▢ ▢ ▢ ▣ ▢ ▢ ▢ ▣ ▢ …  (tiles under lantern posts 1 … 50)                │
│  PREMIUM  ◈ ◈ ◈ ◈ ◈ ◈ ◈ ◈ ◈ …  (wax-seal tiles, contents visible)              │
│  ◂ LB          tier posts          RB ▸         focus: current tier on open      │
└──────────────────────────────────────────────────────────────────────────────────┘
```

- Opens scrolled to the current tier. Horizontal scroll by drag/swipe, mouse wheel, LB/RB (5 tiers), LT/RT (page).
- Tier posts are lanterns; reached posts lit. Free tiles above, Premium tiles below, aligned per tier.
- Tile states as `Tile/Reward` ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §7.4). Premium tiles carry a wax seal for non-owners, contents always visible.

### 5.3 States

| ID | Entry | Player sees | Interaction | Exit | Failure |
|---|---|---|---|---|---|
| `BP-01` Track | Pass open, season running, flag on | §5.2 | Browse, claim | n/a | `query.hub.battlePass` absent → `BP-06` |
| `BP-02` Tier claimable | Tier reached, track claimable (Free; Premium if owned) | Tile glows; **Claim** on the tile; Claim all counter | Claim | Claimed | `REWARD_NOT_READY` (`tierLocked`), `PREMIUM_REQUIRED`, `REWARD_ALREADY_CLAIMED`, `SEASON_MISMATCH` ([ERROR_STATES_UX](ERROR_STATES_UX.md)) |
| `BP-03` Tier up (post-match) | Pass XP crossed a tier | Results line `Pass tier 15!` with the tier's Free tile preview ([POST_MATCH_UX](POST_MATCH_UX.md) §4) | n/a | n/a | n/a |
| `BP-04` Last week | ≤ 7 days left | Header turns amber: `7 days left`. One toast on the first Hub arrival in the last week (seen-flag F-03), never again | n/a | n/a | n/a |
| `BP-05` Season ended | Season rolled | `Season 1 has ended.` with the player's final tier; then the new season intro (`HUB-12`) | See the new Pass | n/a | Unclaimed tiers: policy Q-09 |
| `BP-06` No season / disabled | No running pass or `battlePass` flag off | Pass hidden from the menu | n/a | n/a | n/a |
| `BP-07` Premium Pass offer (FUTURE) | Purchase entry exists | **Premium Pass** button in the header only; its page lists the Premium cosmetics. No pop-ups after claims, no "you missed X Premium rewards" counters | Purchase via Roblox's prompt | Ownership granted after the receipt is saved | `ERR-16` purchase processing |

### 5.4 Catch-up, bonus weeks and late-season missions (UX hooks only)

No catch-up formula is designed or committed here ([[ECONOMY]] §8 lists catch-up as UNRESOLVED). The UI reserves these slots so any later decision fits without a redesign:

| Hook | Slot | Data it would need | Status |
|---|---|---|---|
| **Bonus week** | Header ribbon `Bonus Pass XP week · ×1.5` and a ×1.5 chip on match and challenge Pass XP lines | The live economy already has `passXpScale` (0.5–2) and event modifiers ([[ECONOMY]] §15): a bonus week can be run with **existing levers**, only the ribbon needs the active modifier in the view model | RECOMMENDATION (cheapest catch-up) |
| **Catch-up boost** | A small indicator under the XP bar: `Catch-up active: extra Pass XP until tier 20` | A per-player rule (e.g. extra XP while below the season's expected tier) and profile fields | FUTURE, product decision Q-03 |
| **Late-season missions** | A third Challenges tab **Season** appearing in the last 2–3 weeks with a few high-Pass-XP missions | Challenge pool entries with a season period | FUTURE, product decision Q-03 |

Rules for any catch-up UX: framed as a gift ("Bonus week!"), never as guilt ("You're behind"); never visible as a comparison with other players' tiers.

## 6. Premium reward (`PRM-*`)

**Rule (LOCKED):** Roblox Premium membership gives cosmetics or modest Coins only. Never an RP multiplier, stronger attack, stat or Ranked advantage. Current values PLACEHOLDER: 150 Coins monthly + 100 Coins welcome ([[ECONOMY]] §9.3), about 1% of a regular player's monthly Coins.

**Tone:** a thank-you, not a requirement. It lives in Rewards → Perks only. It never appears on match results, in Ranked, in the Next Up card, or in any pop-up.

| ID | Entry | Player sees | Interaction | Exit | Failure |
|---|---|---|---|---|---|
| `PRM-01` Member, claimable | Server verifies membership at claim time; monthly or welcome unclaimed | Card: `Premium perk: a monthly gift of Coins.` (+ cosmetic once content exists) **Claim** | Claim | `PRM-02` | `REWARD_VERIFYING` → `PRM-04` |
| `PRM-02` Member, claimed | Claimed this month | `Thanks for being Premium! Next gift {month}.` | n/a | Month rolls | n/a |
| `PRM-03` Not a member | Not Premium | Neutral info card: `Roblox Premium members get a small monthly Coin gift here.` **Learn about Premium** opens Roblox's own Premium prompt (no custom upsell art, no countdowns). The card never says "power", "Ranked", "faster" or "better" | Optional | n/a | n/a |
| `PRM-04` Checking | `REWARD_VERIFYING` | `Checking your membership…` then auto-retry once; then `Couldn't check right now. Try again in a bit.` | Try again | n/a | n/a |

Membership is never displayed as a stored fact (it is verified at claim time, [[HUB_AND_BEGINNER]] §2), so the card is phrased around the claim, not "You are Premium".

## 7. RolaWorks community group reward (`GRP-*`)

**Design (RECOMMENDATION matching [[ECONOMY]] §9.3):** a **one-time founding reward** for joining the RolaWorks group: a community cosmetic (banner or title, content PLACEHOLDER) plus 250 Coins once. Not a daily chest.

Never interrupts gameplay: the card lives in Rewards → Perks and Help → Community only; no prompt during matches, no pop-up on arrival.

| ID | Entry | Player sees | Interaction | Exit | Failure |
|---|---|---|---|---|---|
| `GRP-01` Not joined | Server check: not a member | Card with the community banner art: `Join the RolaWorks community for a founding banner and 250 Coins.` **Open group** (the platform's own group prompt; confirm the API in Studio) and **I joined, check again** | Either | Check → `GRP-02` or stays | `GROUP_NOT_MEMBER` → `Not seeing you in the group yet. It can take a minute.` |
| `GRP-02` Joined, not claimed | Member, unclaimed | `Welcome, founder!` **Claim** | Claim | `GRP-03` | §1.1 |
| `GRP-03` Claimed | Claimed | `Founding member` badge shown on the card; tile stamped | n/a | n/a | n/a |
| `GRP-04` Verification unavailable | `REWARD_VERIFYING` / `SERVICE_UNAVAILABLE` | `Can't check right now. Try again in a bit.` | Try again | n/a | n/a |
| `GRP-05` Not configured | `GROUP_NOT_CONFIGURED` (group id still 0) | The card and the Perks entry are **hidden** | n/a | n/a | n/a |

## 8. Reward receipt (shared, SPEC)

After any claim or post-match grant, the receipt is the honest record: `+50 Coins added` / `+300 Pass XP` / `Founding Banner added to your Locker`. Receipts are shown only after the server confirms. Items that land in the Locker get a "New" ribbon there. There is no separate inbox screen at launch.

## 9. Follow-ups and decisions raised here

F-03 (seen-flags), F-08 (Mastery claims), F-14 (auto-grant time-limited rewards), F-21 (view-model additions such as the active Pass XP modifier). Decisions: Q-03 (catch-up), Q-04 (Premium contents), Q-05 (group contents), Q-09 (auto-grant), Q-12 (reroll), Q-15 (forced-drop challenges). See [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3 and [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md).
