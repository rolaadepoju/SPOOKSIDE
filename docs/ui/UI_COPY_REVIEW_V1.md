# UI copy review V1

**WIP, NOT APPROVED.** Audit of player-facing copy against the SPOOKSIDE voice: **short, playful, slightly strange, confident, warm. Not babyish, not fake edgy, not corporate. Clarity beats personality; not every button is a joke.** Sources: runtime strings in `src/client/UI/Screens/*` and the overnight [COPY_DECK](../ux/overnight-player-slice/COPY_DECK.md). Copy-deck keys stay; this page proposes text changes only.

## Where personality goes (and where it doesn't)

| Allowed to be playful | Must be plain |
|---|---|
| loading flavour, results headline, ink notes, empty states, graduation | buttons, errors, settings labels, requirements, prices, anything about money or saving |

## Runtime vs copy deck: fix these

| Where | Runtime today | Proposed | Why |
|---|---|---|---|
| First pick subline | You can change any time in the Locker. | Switch any time between matches. | Matches the copy deck; the Locker isn't open in First Haunt |
| Settings row | Master volume | Master | Section header already says Sound |
| Settings row | Sound effects | Effects | Fits the 14-char budget, matches the deck |
| Settings row | Menu sounds | (remove; fold into Effects) | P0 list has 8 settings |
| Settings rows | Reduced motion + Reduced camera motion + Camera shake | Reduced motion · Reduced camera shake | Two toggles, two meanings; P0 list |
| Settings row | Interface size | UI size | Matches the deck, shorter |
| Toggle control | "Switch" button | On / Off on the toggle itself | A control should show its state |
| Post-match secondary | Back to Spookside | Back to Hub | The player is already in Spookside; Hub is the place |
| Podium title | Top 3 | Top Keepers | Mode-flavoured, still obvious; "Top 3" stays as the a11y label |
| Keep HUD board | Top keepers | Leader (single plaque) | The HUD shows one leader, not a list |
| Carrier line | You've got the pumpkin! Keep it! | You have it! Keep it! | Deck key `hud.carrying`, shorter |
| Empty rewards | Daily rewards aren't on in this test yet. | Nothing to claim yet. Play a match and check back. | Never say "test" in public builds |
| `SliceViews` `FEATURE_DISABLED` | Not in this test yet. | Resting right now. Back soon. | Same; private builds may keep a DEV-only variant |
| `SliceViews` Ranked line | Ranked isn't open in this test yet. | Ranked opens at Level {level}. (or "Ranked is resting. Casual is open." when flagged off) | Says what to do, not what the build is |

## New strings in the V1 mockups (proposed)

| Key (proposed) | Text | Type |
|---|---|---|
| `ld.step.town` / `.save` / `.monsters` | Town loaded · Opening your save · Your monsters | loading steps |
| `ld.saveOpened` | Save opened | stamp |
| `ld.enter` | Enter Spookside | button (slow-load only) |
| `cg.k.next` / `inProgress` / `closing` / `results` / `resting` / `joining` | Next game · In progress · Closing · Results · Resting · Joining | slip state word |
| `cg.closing` | Last minute · {time} left | slip line |
| `cg.nextRight` | Next game right after | slip line |
| `cg.resultsUp` | Results are up | slip line |
| `hub.nextGame` | NEXT GAME | ticket label (JIP closed / postmatch) |
| `hub.admit` · `hub.closed` | Admit one · Closed | ticket stub |
| `ls.desc.werewolf` | A big, low hunter. Waits, then springs. Best at knocking the pumpkin out of someone's arms. | flavour (one per monster, needs writing for the other three) |
| `ls.mastery.next` | Next: {reward} at {level} | caption |
| `ls.skin` | Change in Locker | caption |
| `ls.readyHint` | Your pick is in. Ready starts it sooner. | caption |
| `ls.lockedIn` | Locked in as {monster}. Starts when everyone's ready or at 0:00. | caption |
| `pm.top3.title` | Top Keepers | title |
| `pm.skipRewards` | Skip to rewards | glyph hint |
| `pm.haul` | Here's your haul. | ink note |
| `pm.nextGameHub` | Next game starts in {time} in the Hub. | caption |
| `lk.earned` | Earned through Mastery. Not for sale. | caption |
| `lk.masteryLooks` | Two more {monster} looks are earned, not bought | banner |
| `rw.claimAll` | Claim all | button |
| `rw.noExpireInMatch` | Nothing expires while you're in a match. | caption |
| `rk.title.locked` | Ranked opens at Level {level} | title |
| `rk.sub.locked` | Learn the town first. Everyone starts Ranked on equal footing. | body |
| `rk.notYet` | Not yet | disabled button |
| `err.conn.title` / `.body` | Connection lost · Trying to reconnect. Your Coins, XP and Mastery from finished matches are safe. | modal |
| `err.conn.try` · `err.conn.attempt` | Try now · Attempt {n} of {max} · next try in {s}s | button, caption |
| `err.save.title` / `.body` | We couldn't open your save · Roblox's save service didn't answer. Nothing is lost; your progress is still there, we just can't reach it right now. | full screen |
| `err.save.retry` · `err.save.play` | Try again · Play without saving | buttons (second is a product decision) |
| `st.shakeReduced` / `.desc` | Reduced camera shake · Hits barely shake the camera. | setting |
| `st.resetAll` | Reset all | quiet button |
| `cf.leaveMatch` | Leave this match? · You'll keep what you've earned so far. · Leave / Stay | confirmation |
| `cf.resetSettings` | Reset all settings? · Sound, comfort and display go back to default. · Reset / Cancel | confirmation |
| `cf.leaveQueue` | Leave the Ranked queue? · You'll lose your place in line. · Leave queue / Keep waiting | confirmation |
| `toast.purchaseFail` | Purchase didn't go through · No Coins were spent. | toast |

"Leave this match? You'll keep what you've earned so far" must be checked against the settlement rules before it ships: if leaving forfeits match rewards, the line must say so.

## Banned in player-facing copy

"Early Access", "Beta", "test" (in public builds), "error code" as a message, "failed to" (use what happened + what's safe), "Oops", "Uh-oh", loot-box words ("roll", "pull", "crate", "mystery"), urgency ("Hurry!", "Only today!"), "Step n of m" in lessons, raw seconds ("84s left" → "1:24").
