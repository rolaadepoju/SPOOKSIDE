# Copy deck

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md).


Production copy for the UX set, with localization keys and length budgets. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Strings here are **SPEC** for English; translators work from the keys. Error copy lives in [ERROR_STATES_UX](ERROR_STATES_UX.md) (keys `err.*`).

## 1. Voice

**Short, playful, slightly spooky, clear.** A friendly monster neighbour talking, not a narrator and not a corporation.

| Do | Don't |
|---|---|
| `Hop the fence` | `Press SPACE to perform a jump action` |
| `Too hot! Throw it or it pops.` | `WARNING: Fuse heat critical` |
| `Spookside is open.` | `Congratulations! You have unlocked the Main Hub feature!` |
| `Next gift in 6h` | `Don't lose your streak! Come back tomorrow!` |
| `Something went bump. Try again.` | `Error 0x52: request failed` |
| `You'll climb back.` | `You got demoted. Try harder.` |
| `Thanks for being Premium!` | `Upgrade to Premium to dominate!` |

Rules: second person, present tense; one idea per line; spooky flavour in **nouns and verbs** (lantern, moon, haunt, pop, rattle), never in instructions that must be understood instantly; no baby talk; no lore paragraphs; no sarcasm about the player; numbers as digits; no exclamation mark on errors.

## 2. Localization rules

- Every string has a key: `<area>.<screen>.<item>`. Placeholders use `{name}` and never sit at the very start of a sentence (word order varies).
- **Length budgets (English characters; translations may run +35%):** prompt ≤ 32 · stamp ≤ 22 · button ≤ 14 · tip/toast ≤ 48 · banner ≤ 80 · card body ≤ 90.
- Input glyphs are images inserted before the prompt text, never words ("Press E").
- Plurals and numbers go through the localization system's formatting, not string concatenation.
- Monster, attack, map and mode names come from catalogs (`displayName`, `title`) and are localized there.

## 3. Strings

### 3.1 Tutorial prompts (`tutorial.*`, keys match `Tutorial/TutorialFlow`)

| Key | String | Notes |
|---|---|---|
| `tutorial.intro` | n/a | The reveal has no text |
| `ftue.pick.title` | Pick your monster | |
| `ftue.pick.sub` | Switch any time between matches. | |
| `ftue.pick.confirm` | Pick | Button |
| `tutorial.move` | Follow the lanterns | + Move glyph |
| `tutorial.jump` | Hop the fence | + Jump glyph |
| `tutorial.dash` | Dash through the leaves | + Dash glyph |
| `tutorial.grab` | Grab the pumpkin | + Grab glyph |
| `tutorial.throw` | Throw it! Hold for power | + Grab glyph |
| `tutorial.attack.pounce` | Pounce a scarecrow | + Attack glyph |
| `tutorial.attack.hexGust` | Gust the scarecrows | |
| `tutorial.attack.phaseGlide` | Glide through the swing | |
| `tutorial.attack.rattleApart` | Rattle apart near them | |
| `tutorial.possession` | Hold it to score | |
| `tutorial.litFuse.hold` | Keep holding… | |
| `tutorial.litFuse.hot` | It's heating up! | |
| `tutorial.litFuse.retry` | Hold it until it pops | |
| `tutorial.litFuse.after` | Too hot! It bursts. Your score stays. | Note, 3 s |
| `tutorial.practice.near` | It's about to pop. Get close! | |
| `tutorial.practice.pounce` | Or Pounce it! | Werewolf only |
| `tutorial.practice.snatch` | Snatch it! | |
| `tutorial.practice.done` | Snatched! | Stamp |
| `tutorial.alreadyDone` | Already done | Pre-credit stamp (F-02) |
| `tutorial.help` | Need a hand? | Fallback L4 |
| `tutorial.gate` | Your first match is this way | |

### 3.2 In-match tips (`tip.*`)

| Key | String |
|---|---|
| `tip.objective` | Hold the pumpkin to earn points. When time runs out, the highest score wins. |
| `tip.scoring` | You're scoring! Keep away from them. |
| `tip.lightHit` | Light hits can't knock it loose. |
| `tip.heavyHit` | Heavy hits knock it loose! |
| `tip.tooHot` | Too hot! Throw it or it pops. |
| `tip.loose` | Loose pumpkin! Grab it! |
| `tip.fell` | Fell off! You'll be right back. |
| `tip.useAttack` | Try your {attack}! |
| `tip.pounceCarrier` | Pounce the carrier! |
| `tip.look` | Look around |

### 3.3 Beginner (`beg.*`)

| Key | String |
|---|---|
| `beg.road.chip` | Level {level} · {n} to go |
| `beg.road.title` | Road to Spookside |
| `beg.road.goal` | Spookside opens at Level {level} |
| `beg.gate.starting` | Match starting |
| `beg.gate.inProgress` | Match in progress · {time} left |
| `beg.gate.next` | Next match in {time} |
| `beg.gate.headOver` | Match starting! Head to the gate |
| `beg.welcomeBack` | Welcome back! |
| `beg.playAgain` | Play again |
| `beg.backToYard` | Back to the Yard |
| `beg.finding` | Finding your next match… |
| `beg.partyLeader` | Your party leader picks the next match |
| `beg.tryMonster` | Try another monster? |
| `beg.intro.coins` | Coins unlock attacks and style. |
| `beg.intro.challenges` | Challenges give bonus Coins. |
| `beg.intro.mastery` | Each monster has its own Mastery. |
| `beg.intro.playtime` | Match time earns gifts. Up to 90 min a day. |
| `beg.friendGraduated` | They're still learning in First Haunt. Play together at Level 5! |

### 3.4 Level 5 graduation (`grad.*`)

| Key | String |
|---|---|
| `grad.results.level` | Level 5! |
| `grad.results.open` | Spookside is open. |
| `grad.leaving` | Spookside is calling… |
| `grad.welcome` | WELCOME TO SPOOKSIDE |
| `grad.welcome.sub` | You're one of us now. |
| `grad.gift` | Graduate's gift |
| `grad.cta` | Play your first Spookside match |
| `grad.party` | Your party is still in First Haunt. |
| `grad.retry` | Go to Spookside |

### 3.5 Hub and Current Game (`hub.*`, `cg.*`)

| Key | String |
|---|---|
| `hub.play` | PLAY |
| `hub.moreWays` | More ways to play |
| `cg.gathering` | Starting soon · {n}/{max} |
| `cg.loadout` | Starting in {time} · {n}/{max} |
| `cg.inProgress` | In progress · {time} left |
| `cg.joinNow` | Join now |
| `cg.endingSoon` | Ending soon · next game next |
| `cg.full` | Full · PLAY finds another |
| `cg.newGame` | New game · be first in |
| `cg.resting` | Matches are resting. Back soon. |
| `cg.updating` | Updating… |
| `cg.partyNoRoom` | Not enough room for your party · PLAY finds another |
| `cg.joining` | Joining… |
| `cg.heading` | Heading to {map} |
| `cg.partyHeading` | Your party is heading into a game |
| `cg.leaderStarts` | Your party leader starts games. |
| `jip.jumpIn` | Jump in as {monster} |
| `jip.change` | Change |
| `jip.overlay` | Match in progress · {time} left |
| `jip.leader` | Leader {score} |
| `ls.title` | Choose your monster |
| `ls.ready` | READY |
| `ls.change` | Change |
| `ls.readyCount` | {n}/{max} ready |
| `ls.allReady` | Everyone's ready! |
| `ls.locked` | Locked in! |
| `ls.pickedForYou` | We picked for you: {monster} |
| `ls.unlockInHub` | Unlock it in the Hub Locker |
| `ls.comingSoon` | New attacks are on the way. |
| `ls.resting` | Resting for now |
| `next.firstMatch` | Play your first Spookside match |
| `next.rejoin` | Rejoin your game · {time} left |
| `next.rankedOpen` | Ranked is open |
| `next.rewards` | {n} rewards ready |
| `next.challengeClose` | 1 more {objective} for a challenge |
| `next.attackReady` | New attack ready for your {monster} |

### 3.6 Ranked (`rk.*`)

| Key | String |
|---|---|
| `rk.locked.title` | Ranked opens soon |
| `rk.locked.level` | Reach Level {target} · {current} / {target} |
| `rk.locked.tutorial` | Finish the tutorial |
| `rk.locked.casual` | Play Casual matches · {current} / {target} |
| `rk.locked.skipTutorial` | I know how to play |
| `rk.open` | RANKED IS OPEN |
| `rk.find` | Find match |
| `rk.searching` | Searching… |
| `rk.searchingLong` | Still looking. Fewer monsters are out right now. |
| `rk.cancel` | Cancel |
| `rk.cancelling` | Leaving the queue… |
| `rk.tooLate` | Too late, match found! |
| `rk.found` | MATCH FOUND |
| `rk.getReady` | Get ready… |
| `rk.arrived` | {n} / {max} here |
| `rk.aborted` | Not enough players arrived. No RP lost. |
| `rk.searchAgain` | Search again |
| `rk.rejoining` | Rejoining your Ranked match… |
| `rk.windowExpired` | Your Ranked match moved on. Leaving a match counts as a loss. |
| `rk.resting` | Ranked is resting. Back soon. |
| `rk.excused` | Couldn't reach the match. You weren't penalized. |
| `rk.solo` | Ranked is solo. Leave your party to queue. |
| `rk.fare.help` | Each Ranked match costs a fare that grows with rank. Placing high pays it back. |
| `rk.promoted` | {rank} |
| `rk.demoted` | {rank}. You'll climb back. |
| `rk.protection` | Floor protection |
| `rk.noRp` | Not enough action this match. No RP gained. |
| `rk.leftEarly` | Left early: counted as last place. |
| `rk.placement` | Placement {n} / {total} |

### 3.7 Rewards (`daily.*`, `playtime.*`, `ch.*`, `bp.*`, `prm.*`, `grp.*`)

| Key | String |
|---|---|
| `daily.title` | Daily gift |
| `daily.claim` | Claim |
| `daily.next` | Next gift in {time} |
| `daily.big` | Big gift today! |
| `daily.round` | Round {n} |
| `reward.added` | +{amount} {currency} added |
| `reward.already` | Already collected. |
| `playtime.today` | Match time today: {time} |
| `playtime.next` | Next: {time} · {reward} |
| `playtime.paused` | Counts during official matches |
| `playtime.done` | All playtime gifts collected today. |
| `playtime.reset` | New moon in {time} |
| `playtime.newDay` | New day, new moon. |
| `playtime.help` | Time counts after each official match you play. Hub time, Custom games and idle time don't count. Gifts stop at 90 minutes. New moon every day. |
| `playtime.credit` | +{time} match time |
| `ch.done` | Done! |
| `ch.reset.daily` | New challenges in {time} |
| `ch.reset.weekly` | Resets {day} {time} |
| `ch.customNote` | Custom games don't count for challenges. |
| `ch.swap` | Swap |
| `bp.daysLeft` | {n} days left |
| `bp.tierUp` | Pass tier {n}! |
| `bp.claimAll` | Claim all ({n}) |
| `bp.bonusWeek` | Bonus Pass XP week · ×{mult} |
| `bp.ended` | Season {n} has ended. |
| `bp.premiumTrack` | This one is on the Premium track. |
| `prm.member` | Premium perk: a monthly gift of Coins. |
| `prm.claimed` | Thanks for being Premium! Next gift {month}. |
| `prm.info` | Roblox Premium members get a small monthly Coin gift here. |
| `prm.learn` | Learn about Premium |
| `prm.checking` | Checking your membership… |
| `grp.invite` | Join the RolaWorks community for a founding banner and 250 Coins. |
| `grp.open` | Open group |
| `grp.check` | I joined, check again |
| `grp.welcome` | Welcome, founder! |
| `grp.claimed` | Founding member |
| `grp.notYet` | Not seeing you in the group yet. It can take a minute. |
| `grp.unavailable` | Can't check right now. Try again in a bit. |

Reward amounts in `grp.invite` and `prm.*` come from data; the English example uses the PLACEHOLDER values.

### 3.8 Mastery and attacks (`ma.*`, `lk.*`)

| Key | String |
|---|---|
| `ma.level` | {monster} Mastery {level} |
| `ma.progress` | Mastery {level} · {xp} / {next} |
| `ma.slot` | New attack slot |
| `ma.zero` | Play as {monster} to light the first candle. |
| `ma.mastered` | Mastered |
| `ma.newShrines` | New monsters bring new shrines. |
| `lk.unlock` | Unlock · {price} Coins |
| `lk.unlockConfirm` | Unlock {attack} for {price} Coins? |
| `lk.unlocked` | Unlocked! Equip it now? |
| `lk.needMastery` | Reach Mastery {n} with {monster} first. |
| `lk.needCoins` | You need {n} more Coins. |
| `lk.trial` | Try it · {n} matches |
| `lk.trialLeft` | Trial · {n} matches left |
| `lk.trialOver` | Trial over. Unlock it any time in the Locker. |
| `lk.empty` | Earn these from rewards and challenges. |

### 3.9 Post-match (`pm.*`)

| Key | String |
|---|---|
| `pm.time` | TIME! |
| `pm.wins` | {name} WINS! |
| `pm.placed` | You placed {n} of {total} |
| `pm.levelUp` | LEVEL {n} |
| `pm.rankedGoal` | Level 10 opens Ranked |
| `pm.custom` | Custom games don't award progress. |
| `pm.aborted` | Match cancelled. Nothing was lost. |
| `pm.withheld.left` | You left early, so this match didn't count. |
| `pm.withheld.passive` | Not enough action this match. Join in to earn rewards. |
| `pm.nextIn` | Next game options in {time} |
| `pm.playAgain` | Play again |
| `pm.backHub` | Back to Hub |
| `pm.backLobby` | Back to lobby |
| `pm.returning` | Back to the Hub in {time} |
| `pm.waitLeader` | Waiting for your party leader… |
| `pm.findingNext` | Finding your next game… |

### 3.10 Loading flavour lines (`ld.*`, one at a time)

`Lighting the lanterns…` · `Waking the pumpkins…` · `Straightening the crooked houses…` · `Counting the bats…` · `Polishing carved eyes…`

Max 40 characters; never instructions; rotate at most every 4 s.
