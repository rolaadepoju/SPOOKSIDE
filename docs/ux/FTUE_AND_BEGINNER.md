# FTUE, Beginner and graduation

The first-session experience, the Beginner loop for Levels 1–4 and the Level 5 graduation into the Main Hub. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Tags and state-table columns: [UX_SPEC_INDEX](UX_SPEC_INDEX.md) §3. Copy keys: [COPY_DECK](COPY_DECK.md). Visuals: Figma pages 06–07 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

## 1. Goals and targets

The new player should be **moving within seconds, holding a pumpkin within a minute, and in a real multiplayer match within a few minutes**, having learned every universal action by doing it once, with no paragraph of text anywhere.

| Measure | Target (TELEMETRY) |
|---|---|
| Character control → first movement | median ≤ 5 s |
| Character control → first grab | median ≤ 60 s |
| Yard complete (monster pick + all lessons) | median ≤ 2:30, P90 ≤ 5:00 |
| Join → first official match `Live` | median ≤ 5 min |
| Yard abandonment (leave before `practice`) | ≤ 10% of first sessions |
| Longest prompt | ≤ 5 words plus an input glyph |
| Hint escalation to the demo level (L2) | ≤ 25% of players on any one lesson |

Event definitions: [UX_ANALYTICS_PLAN](UX_ANALYTICS_PLAN.md) §3.

## 2. Canonical rules this design obeys

| Rule | Source |
|---|---|
| Levels 1–4 play in the Beginner place, a real SPOOKSIDE neighbourhood ("First Haunt"), never a sterile box. | LOCKED, [MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) §9 |
| Teach through play, not text walls. | LOCKED, same |
| Beginner matches are official Casual matches for rewards (XP, Coins, Mastery; as official Casual matches they also feed the rest of the Casual reward matrix), with beginner-friendly tuning. | LOCKED, same; [PLAYER_DATA_AND_PROGRESSION](../architecture/PLAYER_DATA_AND_PROGRESSION.md) §7; [[HUB_AND_BEGINNER]] |
| Level 5 never moves a player mid-match: finish → results → rewards → graduation → Hub. | LOCKED, [PLACE_AND_MATCH_ARCHITECTURE](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) §2 |
| Graduated or Level 5+ players are never admitted to Beginner. | LOCKED, [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §3 |
| Tutorial stages advance only on server-observed events, persist in `Tutorial.Steps`, resume at the first unfinished stage. | LOCKED, `Tutorial/TutorialFlow` |
| First-time players cannot skip the tutorial; returning players (graduated or Level 5+) can. | LOCKED, `TutorialFlow.canSkip` |
| Prompts are one line plus the action glyph for the player's own input. | LOCKED, [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md) "Tutorial prompts" |
| Lit Fuse has strong visual/audio feedback and **no numeric heat UI**. | LOCKED, [MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) §3 |
| Up to 16 players per Beginner server. | LOCKED, [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §3 |

## 3. Prompt system (SPEC)

Every lesson uses the same prompt machinery, so players learn one pattern.

### 3.1 Anatomy

- **Prompt note** (`Note/Ink`, [MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §7.10): one line of ≤ 5 words with the input glyph first: `[Space] Hop the fence`.
  - Desktop/console: bottom-centre, above the action-button area, inside safe margins.
  - Phone: anchored beside the on-screen button for the action, and **that button itself** gets a carved-light ring. Movement prompts point at the thumbstick zone.
- **World cue**: the target lights up in candle-yellow (the fence top, the leaf pile, the pumpkin's stump) and a short trail of ink footprints leads to it. The cue is diegetic: no floating 3D arrows unless the fallback reaches L3.
- **Lesson lanterns**: a string of small lanterns at top-centre, one per Yard lesson, lit as lessons complete. No numbers, no "Step 3 of 10" text.

### 3.2 Lifecycle

1. **Trigger**: the server's tutorial status reaches the stage (`query.beginner` / `query.state.onboarding`) and the player is at the lesson's station (or the lesson has no station).
2. **Show**: note slides up (`motion/standard`), world cue lights.
3. **Success**: the stage completes on its server event. The client may hide the note optimistically on the matching local input and re-show it if the server has not confirmed within 2 s.
4. **Celebrate**: a check stamps on the note, a lantern lights, a short "pop" sound, then the note leaves. The next prompt waits **0.6 s** so success registers.
5. Prompts never stack, never persist after success, and hide while any menu is open.

### 3.3 Fallback ladder (SPEC, timers TUNABLE)

Timers count only while the lesson is active and no menu is open.

| Level | When | What happens |
|---|---|---|
| L0 | Lesson starts | Prompt note + world cue |
| L1 | 8 s without success (4 s if the player is pressing *other* actions) | The glyph enlarges and the note bobs once; on phone an ink arrow bounces toward the button |
| L2 | 16 s | **Ink demo**: a translucent ink-sketch monster performs the action at the target in a 2 s loop. Show, never tell |
| L3 | 30 s | **Environment assist**, specific to the lesson (the fence sinks, the scarecrow shuffles closer, the target grows, the pumpkin rolls to the player) |
| L4 | 60 s of **no input at all** | A small "Need a hand?" note with a Help button that opens the controls card for the active input (`HLP-01`). No auto-skip, no penalty, no timeout kick from our side |

If the player walks away from the station, footprints re-route them back; after 20 s off-route a lantern ahead flares. The Yard is a short linear loop, so getting lost is hard.

### 3.4 Acceleration for experienced players (SPEC + FOLLOW-UP)

- Nothing waits on reading: each lesson completes the instant its action happens.
- The camera reveal is skippable by any input after 1 s.
- **Pre-credit (FOLLOW-UP F-02):** an action already performed before its lesson starts (a player who dashes on the path) should complete that lesson on arrival, shown as a quick "✓ Already done" stamp. Today `TutorialFlow.record` only advances the current stage ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-07); without F-02 the lesson simply completes the moment the action is repeated, which still costs a competent player about one second per lesson.
- Target for a player who knows Roblox action games: Yard in under 75 s.

## 4. The Yard (first session)

**Where.** First Haunt is the Beginner place: a compact Crooked Suburb street where Beginner matches run. **The Yard** is a fenced garden behind the corner house at the edge of the woods, outside the match bounds, laid out as one short loop:

```
Porch (spawn) → lantern path → crooked fence → leaf pile → pumpkin stump → wheelbarrow
   → scarecrow row → the Ring (practice pumpkin) → snatch scarecrow → Match Gate → First Haunt street
```

From the porch the player can see the lit Main Hub across the river, past a closed lantern bridge. It is the promise of graduation (§7) and costs nothing to show.

**Shared but safe (SPEC, FOLLOW-UP F-11):** up to 16 players can be in First Haunt; several may be in the Yard at once. Players see each other (it feels alive), but Yard objects are **personal** (each learner's practice pumpkin and scarecrows only react to them; other learners' objects render translucent) and players cannot knock each other around inside the Yard. Players still in the Yard are not rostered into the Beginner match until their `practice` stage completes.

### 4.0 Arrival (before control)

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `LD-01` Router loading | Experience join | Loading card: SPOOKSIDE logo, slowly blinking carved eyes, one rotating line of flavour ("Lighting the lanterns…"). No tips text wall | None | Router sends the player to Beginner | Profile can't load → [ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-01`/`ERR-02` | Same everywhere; TV-safe logo |
| `FTUE-01` Camera reveal | First arrival, stage `intro` not done | ≤ 6 s: the moon over the woods → First Haunt's lanterns ignite street by street → down to the Yard porch where four tarot cards stand on easels | Any input skips after 1 s ("Skip" glyph appears bottom-right at 1 s) | Reveal ends or is skipped → `FTUE-02`; `IntroSeen` recorded (FOLLOW-UP F-10: the server needs a signal for a client-only beat) | Late assets: the reveal starts from whatever has streamed in; if the map is not ready within 8 s, cut to `FTUE-02` | Reduced Camera Motion: 2 s still of the street with lanterns lighting, then a cut |
| `FTUE-02` First monster pick | After `FTUE-01`, no saved monster | The four live monsters as tarot cards (`Card/Monster`, "first pick" variant: no "???" teasers, no attacks row). Focusing a card turns it and plays the monster's 3D pose and a one-second attack loop; name, title and one-line role ("Hunts down carriers") | Focus a card, confirm with **Pick** | Confirm → the monster steps out of the card onto the porch; camera settles behind it → control | No timer. After 20 s idle the focused card pulses; after 60 s idle the focused card is picked so a player who walked away is not stuck in a menu | Phone: horizontal fan, tap to focus, big **Pick** in the right thumb zone. Console: D-pad left/right, A picks. Desktop: click or arrows + Enter |

Copy: `ftue.pick.title` "Pick your monster", `ftue.pick.sub` "Switch any time between matches."

Persistence: the pick is saved as the player's loadout (FOLLOW-UP F-07: no intent saves a loadout outside a match today). Reconnect before picking replays `FTUE-02` without `FTUE-01`.

### 4.1 Lessons overview

The Yard follows the **existing `TutorialFlow` stage order exactly**, so no runtime reordering is needed:

| # | Stage id (event) | Station | Prompt (`tutorial.*`) | Success (server-observed) |
|---|---|---|---|---|
| 1 | `intro` (`IntroSeen`) | Porch | None (the reveal and pick) | Reveal ended or skipped |
| 2 | `movement` (`Moved`) | Lantern path | `[Stick] Follow the lanterns` | Walked a short distance (RECOMMENDATION: ≥ 8 studs) |
| 3 | `jump` (`Jumped`) | Crooked fence | `[Jump] Hop the fence` | A jump |
| 4 | `dash` (`Dashed`) | Leaf pile | `[Dash] Dash through the leaves` | A dash |
| 5 | `grab` (`Grabbed`) | Pumpkin stump | `[Grab] Grab the pumpkin` | Grabbed the practice pumpkin |
| 6 | `throw` (`Thrown`) | Wheelbarrow | `[Grab] Throw it! Hold for power` | A throw (quick or charged) |
| 7 | `attack` (`AttackHit`, see §4.7) | Scarecrow row | per monster | per monster (F-01) |
| 8 | `possession` (`PossessionSeconds` × 5) | The Ring | `Hold it to score` | 5 s of possession |
| 9 | `litFuse` (`LitFuseSeen`) | The Ring (same pumpkin) | `Keep holding…` | The fuse reaches burst on the player's pumpkin |
| 10 | `practice` (`PracticeFinished`) | Snatch scarecrow | `It's about to pop. Get close!` → `Snatch it!` | Grabbed the pumpkin the scarecrow lost |

`Tutorial.Completed` becomes true at the end of row 10. Ranked's tutorial requirement ([RANKED_SYSTEM](../architecture/RANKED_SYSTEM.md) §1) is then met.

Common to every lesson unless stated: fallback ladder §3.3; **persistence** = the stage id in `Tutorial.Steps` (partial progress `<stage>#n` for stage 8); **repeats** = never once complete. A player who disconnects resumes at the first unfinished stage, at its station (the porch → path → … layout makes respawning at a station natural).

### 4.2 Movement

| Field | Spec |
|---|---|
| Trigger | Control given after `FTUE-02` |
| Player action | Walk along the lantern path |
| Success | `Moved` |
| Visual cue | Lanterns along the path light one by one *ahead* of the player as they approach; ink footprints |
| Audio concept | Soft wooden creak per lantern, rising pitch |
| Fallback L3 | The next lantern hops toward the player |
| Notes | Camera control is not a lesson (it is discoverable and the camera follows by default). If the player has not moved the camera by the end of the Yard, a single tip shows in match 1 (`TIP-10`) |

### 4.3 Jump

| Field | Spec |
|---|---|
| Trigger | Player reaches the crooked fence (about 1.5× normal step height, cannot be walked over) |
| Success | `Jumped` (any jump counts; clearing the fence is not required) |
| Visual cue | Fence top glints candle; a crow on the post flaps away on success |
| Audio concept | Crow caw on success (cute, not scary) |
| Fallback L3 | The fence sags lower with a creak (comedy) |

### 4.4 Dash

| Field | Spec |
|---|---|
| Trigger | Past the fence; a leaf pile on the path |
| Success | `Dashed` |
| Visual cue | The leaf pile bursts into a swirl of leaves (Curl shapes) when dashed through |
| Audio concept | Whoosh + leaf crunch |
| Fallback L3 | A second leaf pile appears right in front of the player |
| Note | Dash has a cooldown (`DASH_COOLDOWN`, TUNABLE); the glyph shows a cooldown ring so a double-press doesn't feel broken |

### 4.5 Grab

| Field | Spec |
|---|---|
| Trigger | Reaching the stump with the practice pumpkin |
| Success | `Grabbed` |
| Visual cue | The pumpkin's carved face lights when the player is inside grab range (a "you can grab now" state that also exists in matches); carry beacon appears on success |
| Audio concept | A hollow "thunk" and a happy pumpkin hum |
| Fallback L3 | The pumpkin rolls off the stump to the player's feet |
| Teaches | Grab is contextual (it never happens by touch), using the same button as throw |

### 4.6 Throw

| Field | Spec |
|---|---|
| Trigger | Holding the practice pumpkin after `grab` |
| Success | `Thrown` |
| Visual cue | A wheelbarrow target 12–15 studs away with a candle ring; the charge shows on the glyph as a filling ring (and on the throw arc preview if the gameplay lane adds one) |
| Audio concept | Charge creak rising; a satisfying "clonk" if it lands in the barrow |
| Fallback L3 | The wheelbarrow rolls closer and the ring widens |
| Notes | Landing in the barrow is a bonus flourish, not the success condition. After the throw the pumpkin respawns on the stump for the next lessons |

### 4.7 Monster Attack (per monster)

`TutorialFlow` completes this stage on `AttackHit`. Ghost's Phase Glide never hits anyone ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-05), so the success condition must be per attack behaviour: **FOLLOW-UP F-01** (a semantic "attack landed its purpose" event, or per-behaviour stage events).

| Monster / attack | Station setup | Prompt | Success (proposed for F-01) | Visual cue |
|---|---|---|---|---|
| Werewolf / Pounce | Three scarecrows 10–20 studs away | `[Attack] Pounce a scarecrow` | Pounce hits a scarecrow | Red wind-up telegraph; Ink Snap impact; scarecrow tumbles comically |
| Witch / Hex Gust | Three scarecrows in a loose cluster | `[Attack] Gust the scarecrows` | Gust shoves at least one scarecrow | Magenta cone; scarecrows' hats fly |
| Ghost / Phase Glide | A scarecrow swinging a broom across a narrow path | `[Attack] Glide through the swing` | A glide completes (if the broom touches the Ghost while phased, the hit is visibly ignored: "whiff") | Cyan phase; broom passes through with a "whiff" puff |
| Skeleton / Rattle Apart | Two scarecrows close together | `[Attack] Rattle apart near them` | The reassembly shove hits a scarecrow (fallback after two uses without a hit: success on use) | Yellow collapse; bones scatter and snap back; scarecrows wobble |

Fallback L3: scarecrows shuffle toward the player (Ghost: the broom swings slower). Audio concept: each attack's own signature sound (from the attack's presentation), plus a scarecrow "oof".

### 4.8 Possession (score)

| Field | Spec |
|---|---|
| Trigger | Entering the Ring; the practice pumpkin sits in its centre |
| Player action | Grab it and hold it |
| Success | `PossessionSeconds` reaches 5 |
| Visual cue | The **real** match score element appears top-centre (a practice variant) and ticks while held; it is the same component players will see in matches |
| Audio concept | A soft tick per second of score |
| Fallback L3 | The pumpkin rolls to the player |

### 4.9 Lit Fuse

| Field | Spec |
|---|---|
| Trigger | Continues straight from §4.8 while still holding |
| Player action | Keep holding until it bursts |
| Prompt | `Keep holding…`, then at about half heat `It's heating up!` |
| Success | `LitFuseSeen`: the practice pumpkin bursts while the player holds it |
| Visual cue | Heat shown only through the pumpkin itself (glow growing orange → red, fuse sparks, smoke curls), never a number or bar (LOCKED). Pulse rate ≤ 3 Hz at max heat (the greybox fix) |
| Audio concept | Crackle and hiss rising; a big pop and the carrier's yelp |
| After the burst | Note: `Too hot! It bursts. Your score stays.` (one line, 3 s) |
| Fallback | If the player throws early, the pumpkin returns and the prompt becomes `Hold it until it pops`. Re-grabbing within the fuse-persistence window keeps the heat (existing rule), so retries are short |
| Note | The burst launches the carrier; the Ring is enclosed so the burst cannot send anyone out of bounds (greybox finding 1) |

### 4.10 Snatch drill (`practice`)

This is the "forced drop / stealing" lesson, taught in the form that is true for **every** monster today: the pumpkin comes loose, and whoever is closest snatches it. Only Werewolf's Pounce can force a carrier to drop ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-06), so the drill never tells a Witch, Ghost or Skeleton to "knock it loose".

| Field | Spec |
|---|---|
| Trigger | Leaving the Ring; a scarecrow "carrier" waddles in a small circle holding a pumpkin that is visibly hot |
| Prompt | `It's about to pop. Get close!` (Werewolf adds a second line on L1: `[Attack] Or Pounce it!`) |
| Player action | Get close; when the scarecrow's pumpkin bursts (or is Pounced loose), grab it |
| Success | `PracticeFinished`: the player grabs the pumpkin within the steal window after the scarecrow lost it |
| Visual cue | When it pops, the loose pumpkin gets the "loose!" ring (the same marker matches use) and a brief slow-motion of 0.2 s presentation (off under Reduced Camera Motion) |
| Audio concept | Pop, then a "grab it!" sting |
| Fallback | Missed it → the scarecrow picks it up again and the cycle repeats faster (shorter fuse on the practice scarecrow, a Yard-only tuning). After two misses the loose pumpkin rolls toward the player |
| On success | Stamp `Snatched!`; all lesson lanterns flare; the Match Gate swings open (`FTUE-20`) |

### 4.11 The Match Gate

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `FTUE-20` Ready for a real match | `practice` complete | The gate opens onto the First Haunt street; HUD **PLAY** appears for the first time with the gate status: "Match starting" / "Match in progress · 2:10 left" / "Next match in 0:40" | Walk through the gate or press PLAY | Joins the Beginner match: fresh → match loadout (`LS-*`); in progress → join-in-progress (if allowed, §6.3) | Match unavailable → stay in the Yard with free play (`BEG-03`) and a countdown | PLAY is in the right thumb zone on phone; A on console |

## 5. First-time tips during matches (`TIP-*`)

Lessons that only make sense with other players are taught **when they first become relevant**, inside real matches.

### 5.1 Rules (SPEC)

- Tips appear only in Beginner matches by default and in the player's first 3 official Casual matches after graduation (for lessons never triggered).
- One-line ink note at top-centre under the score bar, 3 s, never covering the objective marker or score; never during the countdown or the first 3 s of `Live`.
- At most 1 tip per 20 s and 4 per match. Each tip is shown **at most twice per account**, ever (FOLLOW-UP F-03: persisted seen counts).
- Settings → Gameplay → **Tips** (On by default; FOLLOW-UP F-04 adds the key).
- Tips never pause the game, never ask for input, never block gameplay buttons.

### 5.2 Tip list

| ID | Trigger (server-observed or HUD-local) | Copy (`tip.*`) | Visual cue |
|---|---|---|---|
| `TIP-01` | Map intro objective card in a Beginner match | `Hold the pumpkin to earn points. When time runs out, the highest score wins.` (Keep is timer-based since 2026-10-14; no score target) | The intro's objective card, Beginner variant |
| `TIP-02` | First time the player gains the pumpkin in a match | `You're scoring! Keep away from them.` | Score element glows |
| `TIP-03` | First light hit taken while carrying (kept it) | `Light hits can't knock it loose.` | n/a |
| `TIP-04` | First forced drop suffered (heavy hit) | `Heavy hits knock it loose!` | n/a |
| `TIP-05` | Player's own carried pumpkin passes ~70% heat for the first time in a match | `Too hot! Throw it or it pops.` | The pumpkin's own heat visuals only |
| `TIP-06` | A pumpkin becomes loose within ~20 studs and the player is not the one who lost it | `Loose pumpkin! Grab it!` | Loose marker pulses once |
| `TIP-07` | First out-of-bounds reset | `Fell off! You'll be right back.` | n/a |
| `TIP-08` | Monster Attack unused for 60 s of `Live` in the first 2 matches | `[Attack] Try your Pounce!` (attack name from catalog) | Attack button ring on phone |
| `TIP-09` | Werewolf only, first time a carrier is within Pounce range | `[Attack] Pounce the carrier!` | Carrier outline flashes once (no strobe) |
| `TIP-10` | Camera never rotated by the end of match 1's first minute | `[Look] Look around` (drag on phone) | n/a |

## 6. Beginner session structure (Levels 1–4)

### 6.1 Where each lesson lives

| When | What is taught | Why there |
|---|---|---|
| Before the first match (the Yard) | Move, Jump, Dash, Grab, Throw, Monster Attack, holding to score, Lit Fuse, snatching a loose pumpkin | Every universal action plus the signature mechanic, practised safely once |
| During the first match | The objective and win condition (`TIP-01`), being hit while carrying (`TIP-03`/`TIP-04`), heat management (`TIP-05`), loose pumpkins in a crowd (`TIP-06`) | These need other players to make sense |
| Between matches (results and the Yard) | XP and levels, Coins, Monster Mastery, challenges, playtime, switching monsters | One new system per results screen (§6.4) |
| Only when first relevant | Out of bounds, Pounce on carriers, camera, level up, first Mastery level, first challenge complete, first playtime milestone | Shown the first time it happens, never pre-emptively |
| After graduation (Hub) | Locker, Battle Pass, Shop, Customs, Ranked progress, Premium and group rewards | Not needed to play; would crowd the first hour |

### 6.2 The Beginner loop

```
Yard (lessons, once) ─▶ Beginner match ─▶ results + rewards ─▶ "Play again" ─▶ Beginner match …
        ▲                                                         │
        └──── Yard free play while waiting ◀──────────────────────┘
                                         Level 5 reached ─▶ graduation (§7)
```

It is a real multiplayer game from the first match: official rewards, real opponents, beginner-friendly lobbies. Nothing is mandatory after the Yard.

### 6.3 Beginner screens

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `BEG-01` Beginner HUD (between matches, in First Haunt) | Tutorial complete, no match running for the player | Profile chip (level ring), **Road to Spookside** chip ("Level 3 · 2 to go"), gate status card, PLAY, Monster, Party, Rewards (after match 1), Settings | PLAY / walk to the gate; open Monster to switch; Rewards | Joins the next match | `query.beginner` fails → skeleton then `ERR-01` banner | Phone: one Menu button holds Monster/Party/Rewards/Settings; PLAY + Jump in the right thumb zone |
| `BEG-02` Road to Spookside | Open from the chip or the signboard in the Yard | A painted path from First Haunt to the lantern bridge: one lantern per level up to the graduation level (read from `graduationLevel`, never hardcoded to 4 posts), the current XP bar, the bridge closed. Copy: `Spookside opens at Level 5` | Close | Back | Zero-state is fine (Level 1, empty bar) | TV: full-screen panel; phone: full-screen |
| `BEG-03` Yard free play | Tutorial complete and the player is waiting (match in progress, not joinable, or between matches) | All stations stay usable; a practice pumpkin in the Ring; gate countdown ("Next match in 0:40") | Play freely; PLAY joins as soon as possible | Match enters `Waiting`/`Loadout`: note `Match starting! Head to the gate` and the player is pulled in at loadout lock | n/a | n/a |
| `BEG-04` Beginner post-match choice | Beginner match `Closed` | Results and rewards (§6.4 cadence), then **Play again** (primary) and **Back to the Yard** (secondary) | Play again | **Implemented 2026-10-14 as "stay":** the server runs its next round 20 s after results (`Match/MatchCycle`), and the slice screen shows "Nice haunting! Next match in…" with no button. Original design: the server picks: stay for this server's next match, or `beginner.next` to a fresh server ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) D-10; FOLLOW-UP F-19). The player sees only "Finding your next match…" | `beginner.next` refused `MATCH_IN_PROGRESS` → retry silently after `Closed`; `PARTY_NOT_LEADER` → "Your party leader picks the next match" | Same layout as [POST_MATCH_UX](POST_MATCH_UX.md) §5 |
| `BEG-05` Returning Beginner player | Arrival with tutorial complete, Level < 5 | No reveal, no lessons. Spawn on the porch facing the open gate, note `Welcome back!` for 2 s, PLAY visible | PLAY | Match | n/a | n/a |

**Join-in-progress in Beginner (RECOMMENDATION, [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-06):** allow it with the Casual join-in-progress flow ([HUB_UX](HUB_UX.md) §7.3) and cut-off. A new player who finishes the Yard should not wait up to four minutes for the next match.

### 6.4 One new system per results screen (SPEC)

Each "first-time intro" is keyed by a seen-flag (FOLLOW-UP F-03), not by a match count, so a beat that has not happened by graduation moves to the Hub's first visit instead of being lost or repeated.

| Order | Beat | Shown when | Where | Content |
|---|---|---|---|---|
| 1 | XP and Level | First results screen | Rewards step | XP bar fills; `Level up!` if earned; caption `Level 5 opens Spookside` |
| 2 | Coins | First results screen (no explanation needed) | Rewards step | Coins stamp into the wallet chip; a small `?` note: `Coins unlock attacks and style.` |
| 3 | Daily gift | Back in First Haunt after match 1, if claimable | Rewards chip dot (no modal) | `DR-*` claim in place ([REWARDS_UX](REWARDS_UX.md) §2) |
| 4 | Challenges | Second results screen with challenge progress | Rewards step | Challenge card with progress: `Challenges give bonus Coins.` |
| 5 | Monster Mastery | Third results screen, or first Mastery level-up if earlier | Rewards step | Candle row for the monster: `Each monster has its own Mastery.` |
| 6 | Try another monster | After the third match, once | A note by the Monster button in `BEG-01` | `Try another monster?` (dismissible, never repeated) |
| 7 | Playtime | First results screen after the first playtime milestone | Rewards step | Moon phase fills: `Match time earns gifts. Up to 90 min a day.` |

### 6.5 Pacing and balance independence

- **Current estimate (BASELINE CANDIDATE, [[BALANCE_REPORT]]):** a new player reaches Level 5 in about **12 matches / 56 minutes** (P10–P90: 10–14 matches, 47–69 minutes); playtest range 8–16 matches / 40–80 minutes ([[ECONOMY]] §4). This is an **Early Access telemetry target**, not a design anchor ([UX_ANALYTICS_PLAN](UX_ANALYTICS_PLAN.md) §4, [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-01).
- **If graduation gets faster** (e.g. 6 matches): nothing breaks. The Road shows fewer lanterns because it reads the graduation level and XP from the server; unshown intro beats (§6.4) move to the Hub's first visit.
- **If graduation gets slower** (e.g. 20 matches): every match still ends with visible progress (XP bar, Mastery candles, challenge progress), and §6.4's beats spread out. If telemetry shows matches 6+ with no new beat, add Beginner-only micro-goals (first Top 3, first snatch in a match) as Milestones (content, no new system).
- The UI never shows "N matches to go": match counts vary with performance. It shows levels and XP.

### 6.6 Edge cases

| Case | Behaviour |
|---|---|
| Disconnect mid-Yard | Resume at the first unfinished stage at its station; the reveal is not replayed (`intro` done) |
| Disconnect mid-match | Normal Casual rules ([PLACE_AND_MATCH_ARCHITECTURE](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) §9); on return the player arrives in a Beginner server at the porch (`BEG-05`) |
| Party with a friend at a different level | Both in Beginner while both are Level 1–4. When one graduates, the other stays; the graduate sees `Your party is still in First Haunt` on Hub arrival. Cross-server parties are FUTURE |
| Friend who is already graduated tries to join | Cannot enter Beginner (LOCKED). Party invite UI explains: `They're still learning in First Haunt. Play together at Level 5!` |
| Profile not ready | No Yard progress is shown or recorded; loading card holds (`ERR-01`) |
| Read-only profile (newer data version) | Play is allowed; progress does not save; a quiet banner `Progress can't save right now` ([ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-03`) |
| Player idles in the Yard for a long time | Fallback ladder only; Roblox's own idle disconnect is the only removal |

## 7. Graduation (Level 5)

**The feeling:** "You've entered the real SPOOKSIDE." Not "you unlocked menu access."

### 7.1 Rules

- Settlement reports `reachedGraduation`; it never sets `Beginner.Graduated`. The profile is **graduation pending** (Level ≥ 5 and not graduated) until the Hub runs the sequence and the client calls `graduation.complete` ([[HUB_AND_BEGINNER]] §2). LOCKED.
- A Beginner match never moves the player while any phase other than `Waiting`/`Closed` runs. After `Closed`, pending players are teleported to the Hub with purpose `graduation`. LOCKED.
- The sequence is short (≤ 12 s first-time), skippable after 2 s, and never repeats once complete. SPEC.

### 7.2 The flow

```
Beginner match Live (Level 5 earned at settlement on entering Ending; nothing visible yet)
 → Outro → Top 3 → Scoreboard
 → Rewards: the Level 5 beat (PM-30 variant "graduation")
 → Closed: no Play again; "Spookside is calling…" (GRAD-00)
 → travel (LD-GRAD)
 → Hub arrival: graduation sequence GRAD-01 … GRAD-05
 → graduation.complete
 → first Current Game call-to-action (GRAD-06)
```

### 7.3 States

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `PM-30g` Level 5 beat (results) | Rewards step, the level crosses 5 | The XP bar fills; the level stamp becomes a **bridge lantern** that ignites; `Level 5!` then `Spookside is open.` | None required (presentation-paced) | Rewards step ends | Rewards step cut short by the server phase: the beat jumps to its end state; nothing is lost (rewards are already committed) | Reduced Motion: static stamp + lantern lit |
| `GRAD-00` Leaving First Haunt | Match `Closed`, graduation pending | Post-match choices replaced by one card: `Spookside is calling…` with the lantern bridge art and a 5 s progress ink line | None | Server teleports with purpose `graduation` | Teleport fails → `ERR-12` then retry; after the retry policy is exhausted the player stays in First Haunt with **Go to Spookside** (retries) and the graduation still pending | n/a |
| `LD-GRAD` Graduation travel | Teleport started | Special loading card: the lantern bridge at night, lanterns lighting one by one as loading progresses; no tips | None | Hub arrival | Long load: the art keeps animating slowly; no timeout text before 20 s, then `Still on the way…` | Same everywhere |
| `GRAD-01` Crossing | Hub arrival with purpose `graduation` and pending | 4 s: from the bridge, lanterns ignite along the Hub's main path (outside-in, like a map intro), the Hub's big moon rises; the player's monster walks through the gate | Skip after 2 s (glyph appears) | → `GRAD-02` | Hub geometry still streaming: start from `GRAD-02` | Reduced Camera Motion: a held wide still with lanterns lighting, then cut |
| `GRAD-02` Welcome stamp | After `GRAD-01` | `WELCOME TO SPOOKSIDE` stamped (display-xl), then `You're one of us now.` | Skip | → `GRAD-03` | n/a | TV: centred inside title-safe |
| `GRAD-03` Graduation reward | A graduation reward is configured | One reward tile flips and stamps (e.g. a title or banner; content PLACEHOLDER, [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-07, FOLLOW-UP F-13). Caption: `Graduate's gift` | Skip; **Equip** shortcut if it is equippable | → `GRAD-04` | No reward configured: the beat is skipped entirely (never an empty reveal) | n/a |
| `GRAD-04` Hub reveal | After `GRAD-03` | Camera settles behind the player in the plaza, facing the Current Game gate; the gate's live board lights; the HUD deals in once, left to right (Locker, Challenges, Pass, Rewards glint briefly). No modal per system | n/a | → `graduation.complete` sent, → `GRAD-05` | `graduation.complete` refused `GRADUATION_NOT_PENDING` (already done elsewhere): ignore silently | n/a |
| `GRAD-05` First call to action | Sequence finished or skipped | A lantern trail on the ground to the gate; PLAY pulses (≤ 1 Hz) with `Play your first Spookside match`; the **Next Up** card shows the same ([HUB_UX](HUB_UX.md) §5) | PLAY or walk into the gate | Current Game flow | Current Game unavailable → Next Up shows the reason ([HUB_UX](HUB_UX.md) §7.1) | Phone: PLAY in the right thumb zone; console: Y shortcut glyph on the PLAY button |
| `GRAD-06` Calm down | 20 s without acting on `GRAD-05` | The trail fades, the pulse stops; PLAY stays the primary button | n/a | n/a | n/a | n/a |

Skip behaviour (SPEC): skipping anywhere jumps to the `GRAD-04` end state, still shows the reward (if any) as a 3 s toast, and still sends `graduation.complete`. Total first-time length ≤ 12 s; skipped ≤ 3 s.

### 7.4 Variants

| Variant | When | What plays |
|---|---|---|
| **First-time** | Hub arrival with purpose `graduation` (straight from the Beginner match) | Full `GRAD-01` … `GRAD-05` |
| **Interrupted / reconnect** | Graduation pending on any other Hub arrival: the player left during results, crashed during travel, or quit before `graduation.complete` | Short version ≤ 5 s: `GRAD-02` → `GRAD-03` → `GRAD-05` (no crossing). The client needs the arrival purpose to choose (FOLLOW-UP F-18: the Hub's `graduation` push should carry whether this arrival is the graduation teleport) |
| **Already completed** | `Beginner.Graduated` true | Nothing. Normal Hub arrival ([HUB_UX](HUB_UX.md) §6). `graduation.complete` is never sent |
| **Level 5 between matches** | A Daily or challenge claim in First Haunt pushes XP over Level 5 while no match runs | The claim reveal shows `Level 5!` and `Spookside is open.`; then `GRAD-00`. RECOMMENDATION: the server waits ~5 s after such a claim before teleporting so the reveal can finish (FOLLOW-UP F-12) |
| **Graduated during a match that the player then left** | Settlement still applied (match rewards are committed at `Ending`) | Next login routes to the Hub (Level ≥ 5) → interrupted variant |
| **Party** | Graduate in a party of Beginner players | Graduate travels alone (LOCKED: Level 5+ cannot stay in Beginner). Hub arrival adds one line after `GRAD-05`: `Your party is still in First Haunt.` |

### 7.5 Copy

`grad.leaving` "Spookside is calling…" · `grad.welcome` "WELCOME TO SPOOKSIDE" · `grad.welcome.sub` "You're one of us now." · `grad.gift` "Graduate's gift" · `grad.cta` "Play your first Spookside match" · `grad.party` "Your party is still in First Haunt." Full list: [COPY_DECK](COPY_DECK.md) §3.

## 8. Persistence summary

| State | Stored? | Where | Status |
|---|---|---|---|
| Tutorial stage progress and completion | Yes | `Tutorial.Steps`, `Tutorial.Completed` | Exists |
| Camera reveal seen | Yes | `Tutorial.Steps.intro` | Exists (signal: F-10) |
| First monster pick | Yes | `Loadout.Monster` (+ starter attack, default skin) | Needs F-07 |
| Tip seen counts, intro beats seen, one-time ceremonies | Yes | Proposed: prefixed keys in `Tutorial.Steps` (`tip:<id>#n`, `beat:<id>`), the same convention `TutorialFlow` already uses for partial progress | F-03 |
| Tips on/off | Yes | Proposed `Settings` key via `ControlSettings` | F-04 |
| Graduation | Yes | `Beginner.Graduated`, set only by `graduation.complete` | Exists |
| Beginner matches played | Yes | `Beginner.MatchesPlayed` | Exists |

## 9. Platform notes

- **Glyphs:** every prompt shows the binding for the last-used input type (`Input/InputBindings`); switching from touch to a gamepad mid-Yard swaps glyphs immediately.
- **Phone:** the lesson highlights the actual on-screen button. Buttons appear progressively as they are taught (Jump at lesson 3, Dash at 4, Grab at 5, Attack at 7) so the first screen is not a wall of buttons; after the Yard every button is always present. Prompt notes never sit under the player's thumbs.
- **Console:** prompts and notes inside TV-safe margins at TV text sizes. The reveal's Skip hint shows the B glyph, but any button skips.
- **Reduced Camera Motion:** reveal and graduation use stills and cuts; the snatch slow-motion is off.
- **Reduced Flash:** the burst's presentation follows Ink Snap rules (no white), already LOCKED.

## 10. Follow-ups raised here

F-01, F-02, F-03, F-04, F-07, F-10, F-11, F-12, F-13, F-18, F-19: definitions, owners and acceptance in [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3.
