# Copy deck (player slice)

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


Every player-facing string the slice's screens use, with its key, its length budget and whether it is **KEPT** from [the full copy deck](../COPY_DECK.md), **CHANGED** here, or **NEW**. Voice, localization rules and budgets are unchanged from the full deck §1–2: short, playful, slightly spooky, clear; second person; numbers as digits; glyphs are images, never "Press E"; placeholders never start a sentence.

Budgets (English characters; translations may run +35%): prompt ≤ 32 · stamp ≤ 22 · button ≤ 14 · tip/toast/inline ≤ 48 · banner ≤ 80 · card body ≤ 90. Every string below was counted against its budget.

Names of monsters, attacks, maps and modes come from catalogs (`displayName`, `title`, `role`, `description`). Today they are English literals in the catalogs; localization keys still need adding there (OPS-39).

## 1. Loading (`ld.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `ld.flavour.1…5` | Lighting the lanterns… · Waking the pumpkins… · Straightening the crooked houses… · Counting the bats… · Polishing carved eyes… | ≤ 40 | KEPT |
| `ld.still` | Still lighting the lanterns… | toast | NEW (replaces "Still on the way…" on the Router card) |
| `ld.stillLong` | Taking longer than usual. Your progress is safe. | toast | NEW |
| `ld.tip.keep.1` | Hold the pumpkin to score. | toast | NEW |
| `ld.tip.keep.2` | Too hot? Throw it before it pops. | toast | NEW |
| `ld.tip.keep.3` | Loose pumpkin? Grab it! | toast | NEW |
| `ld.toHub` | Heading back to the Hub… | toast | KEPT (`LD-04`) |

## 2. First pick and lessons (`ftue.*`, `tutorial.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `ftue.pick.title` | Pick your monster | stamp | KEPT |
| `ftue.pick.sub` | Switch any time between matches. | toast | KEPT |
| `ftue.pick.confirm` | PICK | button | KEPT (caps) |
| `ls.pickedForYou` | We picked for you: {monster} | toast | KEPT |
| `tutorial.move` | Follow the lanterns | prompt | KEPT |
| `tutorial.jump` | Hop the fence | prompt | KEPT |
| `tutorial.dash` | Dash through the leaves | prompt | KEPT |
| `tutorial.grab` | Grab the pumpkin | prompt | KEPT |
| `tutorial.throw` | Throw it! Hold for power | prompt | KEPT |
| **`tutorial.attack`** | **Use your monster attack** | prompt | **CHANGED** (one objective for all four monsters; replaces `tutorial.attack.pounce/hexGust/phaseGlide/rattleApart` as the prompt) |
| `tutorial.attack.name` | {attack} | caption | NEW (catalog name under the prompt) |
| `tutorial.attack.hint.pounce` | Pounce toward the scarecrows | prompt | NEW (L1 station hint) |
| `tutorial.attack.hint.hexGust` | Gust toward the scarecrows | prompt | NEW (L1) |
| `tutorial.attack.hint.phaseGlide` | Glide through the broom | prompt | NEW (L1) |
| `tutorial.attack.hint.rattleApart` | Rattle apart by the scarecrows | prompt | NEW (L1) |
| `tutorial.attack.done` | {attack}! | stamp | NEW (success stamp, e.g. "Phase Glide!") |
| `tutorial.possession` | Hold it to score | prompt | KEPT |
| `tutorial.litFuse.hold` | Keep holding… | prompt | KEPT |
| `tutorial.litFuse.hot` | It's heating up! | prompt | KEPT |
| `tutorial.litFuse.retry` | Hold it until it pops | prompt | KEPT |
| `tutorial.litFuse.after` | Too hot! It bursts. Your score stays. | toast | KEPT |
| `tutorial.practice.near` | It's about to pop. Get close! | prompt | KEPT |
| `tutorial.practice.pounce` | Or Pounce it! | prompt | KEPT (Werewolf only) |
| `tutorial.practice.snatch` | Snatch it! | prompt | KEPT |
| `tutorial.practice.done` | Snatched! | stamp | KEPT |
| `tutorial.help` | Need a hand? | prompt | KEPT |
| `tutorial.help.button` | Help | button | NEW |

Banned in every lesson string: "hit", "knock", "attack a scarecrow", "defeat", any number of steps ("Step 3 of 10").

## 3. Beginner (`beg.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `beg.road.chip` | Level {level} · {n} to go | toast | KEPT |
| `beg.road.title` | Road to Spookside | stamp | KEPT |
| `beg.road.goal` | Spookside opens at Level {level} | toast | KEPT |
| `beg.gate.starting` | Match starting | toast | KEPT |
| `beg.gate.inProgress` | Match in progress · {time} left | toast | KEPT |
| `beg.gate.next` | Next match in {time} | toast | KEPT |
| `beg.welcomeBack` | Welcome back! | stamp | KEPT |
| `beg.playAgain` | Play again | button | KEPT |
| `beg.backToYard` | Back to Yard | button | **CHANGED** ("Back to the Yard" is 16 characters, over the 14 button budget) |
| `beg.finding` | Finding your next match… | toast | KEPT |
| `beg.partyLeader` | Your party leader picks the next match | toast | KEPT |

## 4. Graduation (`grad.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `grad.results.level` | Level 5! | stamp | KEPT (the number comes from `graduationLevel`) |
| `grad.results.open` | Spookside is open. | toast | KEPT |
| `grad.leaving` | Spookside is calling… | stamp | KEPT |
| `grad.travelFailed`, `grad.retry`, `grad.retryLine` | n/a | n/a | RETIRED (the server re-sends the graduation teleport every 2 s, so the card needs no retry, OPS-41) |
| `grad.welcome` | WELCOME TO SPOOKSIDE | stamp | KEPT (20) |
| `grad.welcome.sub` | You're one of us now. | toast | KEPT |
| `grad.cta` | Play your first Spookside match | toast | KEPT |
| `grad.skip` | Skip | button | NEW |
| `grad.party` | Your party is still in First Haunt. | toast | KEPT |
| `grad.gift` | Graduate's gift |: | RETIRED for the slice (no graduation reward exists, D-14) |

## 5. Hub and Current Game (`hub.*`, `cg.*`, `next.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `hub.play` | PLAY | button | KEPT |
| `hub.levelChip` | Level {level} | caption | NEW |
| `hub.coins.note` | Save Coins for attacks and style, coming soon. | toast | **CHANGED** (replaces `beg.intro.coins` "Coins unlock attacks and style.", untrue while nothing is spendable, C-42) |
| `hub.menu.settings` | Settings | button | NEW |
| `hub.menu.help` | Help | button | NEW |
| `hub.stuckBeginner` | Let's get you to First Haunt | toast | NEW (`HUB-01` OPS-14 card) |
| `hub.go` | Go | button | NEW |
| `cg.gathering` | Starting soon · {n}/{max} | toast | KEPT |
| `cg.picking` | Picking monsters · {n}/{max} | toast | **CHANGED** (replaces `cg.loadout` "Starting in {time}": the portal has no loadout deadline) |
| `cg.inProgress` | In progress · {time} left | toast | KEPT |
| `cg.newGame` | New game · be first in | toast | KEPT |
| `cg.resting` | Matches are resting. Back soon. | toast | KEPT |
| `cg.updating` | Updating… | caption | KEPT |
| `cg.joining` | Joining… | button | KEPT |
| `cg.heading` | Heading to {map} | toast | KEPT |
| `cg.cancel` | Cancel | button | NEW (`HUB-11P`) |
| `cg.joiningIn` | Joining in {n}… | toast | NEW (`HUB-11P` 3 s window) |
| `cg.missedStart` | That game started without you. Finding another… | banner | NEW (`HUB-11P` bounced-arrival variant, OPS-36) |
| `next.firstMatch` | Play your first Spookside match | toast | KEPT |
| `next.rewards` | {n} rewards ready | toast | KEPT (only when a reward flag is on) |
| `cg.endingSoon`, `cg.full`, `cg.partyNoRoom` |: |: | RETIRED for the slice (unreachable, OPS-18) |

## 6. Select, Ready, loading into the match (`ls.*`, `mt.*`, `jip.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `ls.title` | Choose your monster | stamp | KEPT |
| `ls.waiting` | Waiting for more monsters… | toast | NEW |
| `ls.here` | {n} here | caption | NEW |
| `ls.startsIn` | Starts in {time} | toast | NEW |
| `ls.ready` | READY | button | KEPT |
| `ls.readyDone` | Ready! | stamp | NEW |
| `ls.change` | Change | button | KEPT |
| `ls.readyCount` | {n}/{max} ready | toast | KEPT (only once the ready signal exists, F-06) |
| `ls.locked` | Locked in! | stamp | KEPT |
| `ls.equipped` | Equipped | caption | NEW |
| `ls.tag.keeps` | Works while carrying | caption | NEW (carrier rule `normal`) |
| `ls.tag.variant` | Softer while carrying | caption | NEW (carrier rule `variant`) |
| `ls.tag.drops` | Drops the pumpkin | caption | NEW (carrier rule `dropsPumpkin`) |
| `ls.comingSoon` | New attacks are on the way. | toast | KEPT |
| `ls.comingSoon.monster` | More monsters are on the way. | toast | NEW |
| `ls.resting` | That one's resting right now. | toast | **CHANGED** (was the ribbon "Resting for now"; now also the refusal line) |
| `ls.notLocked` | Couldn't lock that in. Your last pick counts. | toast | NEW |
| `mt.countdown.3/2/1` | 3 · 2 · 1 | stamp | NEW (numerals) |
| `mt.go` | GO! | stamp | NEW (replaces the TEMP card text) |
| `jip.jumpIn` | Jump in as {monster} | button | KEPT (exception: names can push it past 14; the button grows, the type never shrinks) |
| `jip.change` | Change | button | KEPT |
| `jip.overlay` | Match in progress · {time} left | toast | KEPT |

## 7. Settings (`st.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `st.title` | Settings | stamp | NEW |
| `st.tab.sound` · `st.tab.comfort` · `st.tab.display` | Sound · Comfort · Display & controls | button | NEW (the last may wrap to 2 lines) |
| `st.master` / `.desc` | Master · Everything at once. | body | NEW |
| `st.music` / `.desc` | Music · Songs and stings. | body | NEW |
| `st.sfx` / `.desc` | Effects · Hits, pops, footsteps and buttons. | body | NEW |
| `st.ambience` / `.desc` | Ambience · Wind, crickets and the creaky town. | body | NEW |
| `st.reducedMotion` / `.desc` | Reduced motion · Fewer camera moves and calmer menus. | body | NEW |
| `st.shake` / `.desc` | Camera shake · How much hits shake the camera. | body | NEW |
| `st.reducedFlash` / `.desc` | Reduced flash · Softer impact flashes and glows. | body | NEW |
| `st.subtitles` / `.desc` | Subtitles · Text for important sounds. | body | NEW |
| `st.uiSize` / `.desc` | UI size · Make menus and the HUD bigger or smaller. | body | NEW |
| `st.buttonSize` / `.desc` | Button size · Size of the touch buttons. | body | NEW (touch devices only) |
| `st.buttonSize.small/default/large` | Small · Default · Large | button | NEW |
| `st.controls` / `.desc` | Controls · The buttons for how you're playing. | body | NEW |
| `st.on` / `st.off` | On · Off | caption | NEW |
| `st.reset` | Reset this tab | button | NEW (14) |
| `st.resetConfirm` | Reset? · Yes · No | button | NEW |
| `st.saved` | Saved | caption | NEW |
| `st.notSaved` | Applies now. Can't save here yet. | toast | NEW |
| `st.readOnly` | Your settings can't save right now. | toast | NEW |

## 8. Keep HUD and tips (`hud.*`, `tip.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `hud.target` | n/a | n/a | RETIRED (2026-10-14: Keep is timer-based; the HUD shows the score alone, no denominator) |
| `hud.you` | You | caption | NEW |
| `hud.final` | Last 30 seconds! | stamp | NEW |
| `hud.loose` | Loose! | stamp | NEW (world marker) |
| `hud.carrying` | You have it! | stamp | NEW (first carry of a match) |
| `tip.objective` | Hold the pumpkin to earn points. When time runs out, the highest score wins. | banner | **CHANGED** (2026-10-14: Keep is timer-based, no score target) |
| `tip.scoring` | You're scoring! Keep away from them. | toast | KEPT |
| `tip.lightHit` | Light hits can't knock it loose. | toast | KEPT |
| `tip.heavyHit` | Heavy hits knock it loose! | toast | KEPT |
| `tip.tooHot` | Too hot! Throw it or it pops. | toast | KEPT |
| `tip.loose` | Loose pumpkin! Grab it! | toast | KEPT |
| `tip.fell` | Fell off! You'll be right back. | toast | KEPT |
| `tip.useAttack` | Try your {attack}! | toast | KEPT |
| `tip.pounceCarrier` | Pounce the carrier! | toast | KEPT (Werewolf only) |
| `tip.look` | Look around | toast | KEPT |

## 9. Results and the decision (`pm.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `pm.time` | TIME! | stamp | KEPT |
| `pm.winner` | WINNER! | stamp | **CHANGED** (replaces `pm.wins` "{name} WINS!", OPS-21) |
| `pm.winnerName` | {name} | heading | NEW (second line) |
| `pm.over` | MATCH OVER! | stamp | NEW (winner unknown) |
| `pm.placed` | You placed {placement} of {total} | toast | KEPT |
| `pm.place.1/2/3` | 1st · 2nd · 3rd | stamp | NEW (ordinals via localization) |
| `pm.stat.longestHold` | Longest hold {seconds}s | caption | NEW |
| `pm.stat.steals` | {n} steals | caption | NEW (plural via localization) |
| `pm.sb.header` | {mode} · {map} | heading | NEW |
| `pm.sb.left` | Left | caption | NEW |
| `pm.sb.details` | Details | button | NEW |
| `pm.continue` | Continue | button | NEW |
| `pm.xp` | +{n} XP | stamp | NEW |
| `pm.coins` | +{n} Coins | stamp | NEW |
| `pm.mastery` | +{n} {monster} Mastery | toast | NEW |
| `pm.levelUp` | LEVEL {n} | stamp | KEPT |
| `pm.rankedGoal` | Level 10 opens Ranked | toast | KEPT (Hub players below 10 only) |
| `pm.coinsNote` | Save Coins for attacks and style, coming soon. | toast | NEW (first results only) |
| `pm.withheld.left` | You left early, so this match didn't count. | toast | KEPT |
| `pm.withheld.passive` | Not enough action this match. Join in to earn rewards. | banner | KEPT |
| `pm.saving` | Saving your rewards… | toast | NEW |
| `pm.onTheWay` | Results are on their way. | toast | NEW |
| `pm.added` | Rewards added | toast | NEW |
| `pm.aborted` | Match cancelled. Nothing was lost. | toast | KEPT |
| `pm.nextIn` | Next game options in {time} | toast | KEPT |
| `pm.playAgain` | Play again | button | KEPT |
| `pm.backHub` | Back to Hub | button | KEPT |
| `pm.returning` | Back to the Hub in {time} | toast | KEPT |
| `pm.findingNext` | Finding your next game… | toast | KEPT |
| `pm.waitLeader` | Waiting for your party leader… | toast | KEPT |
| `pa.leave` | Leave party | button | NEW key; hidden on Match servers until parties travel into matches (OPS-40) |
| `pm.hubFailed` | Couldn't get you to the Hub. Trying again… | toast | NEW |

## 10. Errors (`err.*`)

| Key | String | Budget | Status |
|---|---|---|---|
| `err.loading` | Loading your stuff… | toast | KEPT (`ERR-01`) |
| `err.loadingLong` | Still loading. Your progress is safe. | toast | NEW (`ERR-01b`) |
| `err.profileUnavailable` | We couldn't load your SPOOKSIDE save. Your progress is safe. Please rejoin in a minute. (Ref {ref}) | kick | KEPT + ref (F-23) |
| `err.sessionMoved` | You joined SPOOKSIDE somewhere else, so this session closed. Your progress is safe. (Ref {ref}) | kick | KEPT + ref (F-23) |
| `err.readOnly.hub` | Your progress can't save right now. Try rejoining soon. | banner | NEW (Hub: the view model disables PLAY for read-only, OPS-37) |
| `err.readOnly.play` | Your progress can't save right now. You can still play. | banner | KEPT (First Haunt and matches) |
| `err.travelFailed` | Couldn't reach that game. Try again? | toast | KEPT |
| `err.partyLeader` | Your party leader starts games. | toast | KEPT |
| `err.partyBusy` | Someone in your party is busy. Try again soon. | toast | **CHANGED** (the old string is 52, over the 48 toast budget) |
| `err.partyNoRoom` | n/a | n/a | RETIRED (`MATCH_FULL` does not reach `casual.join` callers in practice, OPS-18) |
| `err.tooFast` | One sec… | button | KEPT |
| `err.maintenance` | Spookside is getting a tune-up. Back soon. | toast | KEPT |
| `err.generic` | Something went bump. Try again. | toast | KEPT |
| `err.notHere` | You can do that in the Hub. | toast | KEPT |
| `err.tryAgain` | Try again | button | KEPT |
