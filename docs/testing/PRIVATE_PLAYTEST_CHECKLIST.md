# Private closed playtest checklist

This checklist is for a **closed** test only: invited testers on the private dev universe. It is
not public, there is no early access, and nothing is published for public discovery.

This is the run sheet for when a closed test is scheduled. It does not schedule one.

Related:
- UI gate: [PRIVATE_PLAYTEST_UI_GATE_V1](../ui/PRIVATE_PLAYTEST_UI_GATE_V1.md)
- Feedback: [FEEDBACK_RELAY_STATUS](FEEDBACK_RELAY_STATUS.md)
- Funnel events: [ANALYTICS_EVENTS](ANALYTICS_EVENTS.md)
- Live smoke: [MORNING_LIVE_TEST](MORNING_LIVE_TEST.md)

## 0. Before the session (host)

- [ ] The build is on the private dev universe, and every place is published from one commit.
      Record the commit and the place versions here: ________
- [ ] The DEV overlay is on (build id visible), as the UI gate requires.
- [ ] Every placeholder is listed in the session notes (TEMP art, TEMP_FONT, WIP panels), so
      testers don't report them as bugs.
- [ ] Feedback works end to end, or the team knows it doesn't. If the relay is still not set up
      (see [FEEDBACK_RELAY_STATUS](FEEDBACK_RELAY_STATUS.md)), testers report verbally or in the
      survey instead, and the Feedback panel's "Couldn't send" is expected.
- [ ] F9 server log access is ready. `[Analytics] <name>` lines give the funnel.
- [ ] Testers have **fresh** accounts or reset profiles for the first-join section. Note who is
      fresh and who is returning.
- [ ] The device mix is recorded: PC (keyboard and mouse), phone, tablet, console or gamepad.
- [ ] Observers have this sheet. Observers watch and take notes; they do not coach. Only help
      when a tester is stuck for more than about 60 s, and log that as a confusion point.

## 1. Observer sheet

Per tester, write timestamps and what the tester says or does. Score each row:
- ✅ understood unaided
- ⚠️ hesitated or tried something wrong, then recovered
- ❌ needed help or gave up

| # | Area | Watch for | Prompt to ask *after* the moment, never before | Funnel event |
|---|---|---|---|---|
| 1 | **First-join comprehension** | Do they know where they are and what to do in the first 30 s? Do they read the arrival text? | "What do you think this game is about?" | `tutorial_started` |
| 2 | **First Knock lessons** | Knock, Dash through the door, Grab, quick and heavy throw, Lit Fuse. Which step stalls? | "Which step was confusing, if any?" | `tutorial_step` |
| 3 | **Starter choice** | Do they understand that it is permanent for now and the others unlock later? Do they look at all four? Why that one? | "Why did you pick that monster?" | `monster_unlocked` (starter), `tutorial_complete` |
| 4 | **Camera** | Fights with the camera, motion discomfort, lost sight of the pumpkin, walls blocking the view | "Was the camera ever in your way?" | |
| 5 | **Controls** | PC: Shift Dash, E Grab/Throw (hold to charge), Q Monster Attack, Space Jump. Gamepad: B Dash, X Grab/Throw, Y Attack, A Jump. Touch: Dash, Grab and Attack buttons. Note mis-presses and unfound actions | "Was there anything you wanted to do but couldn't find?" | |
| 6 | **Keep understanding** | Do they know they score by holding the pumpkin? That the leader is the target? What the Lit Fuse stages mean? Do they read the timer, their score and the leader? | "How do you win a round?" (compare with the real rule) | `match_completed` |
| 7 | **Monster differentiation** | Can they say what their attack does? Can they tell monsters apart in a crowd? Do they notice others' attacks? | "What does your monster's attack do? What does another one do?" | `player_match_result` |
| 8 | **Mastery visibility** | Do they notice candles lighting on results or in Monster Select? Do they know what candles mean? | "What are the candles for?" | `mastery_level_up` |
| 9 | **Yard progression** | Beginner rounds, levels, the Level 2 and Level 3 choices at the Monster Hall doors. Do they understand why a door is locked? | "What unlocks the next monster?" | `match_rewards.beginner`, `monster_unlocked` (level2, level3), `roster_completed` |
| 10 | **Graduation** | Do they notice the gate, understand they are moving on, and feel rewarded? | "What just happened?" | `beginner_graduated` |
| 11 | **Hub understanding** | Do they understand the plaza is social? Do they find PLAY? Do they understand that PLAY joins *this* server's round with no travel? After a round, do they get Play Next vs Return? | "What would you do next from here?" | `hub_entered`, `hub_play_pressed`, `match_joined` |
| 12 | **Mobile** | Thumb reach, button size, accidental presses, text legible at phone size, safe area or notch overlap, battery and heat after 20 min | "Was anything too small or hard to press?" | |
| 13 | **Controller** | Menu focus is never lost; B is Back in menus and Dash in play; every screen is reachable without a mouse | "Did you ever get stuck in a menu?" | |
| 14 | **Performance** | FPS drops (note the device and the moment: 16-player fights, Lit Fuse burst, results), hitches on join, long loads, rubber-banding | "Did it ever feel laggy or stuttery? When?" | |
| 15 | **Bugs** | Anything broken: note the time, place, build id, what they did and what happened. Use Feedback → Bug when the relay works | n/a | |
| 16 | **Fun** | Laughs, trash talk, "one more", leaning in, versus boredom, phone checking, idling | "Would you play another round right now?" | |
| 17 | **Confusion points** | Every ⚠️ or ❌ above, plus any question a tester asks out loud | n/a | |

Rules for observers:
- Don't explain a mechanic before the tester meets it. A question that needed an answer is data.
- Write down the tester's own words for confusion ("I thought the pumpkin was a bomb"). Don't
  paraphrase.
- Record the platform for every row. Mobile and controller issues are often device-specific.
- Don't promise changes. Say "thanks, noted."

## 2. Session flow (about 45 min)

1. **Fresh join → The First Knock → starter** (5–8 min). Observe rows 1–5.
2. **Yard: Beginner rounds** until the Level 2 choice, or about 15 min (rows 6–9).
3. **Graduation → Hub** (row 10–11). Use the dev shortcut only if time runs out, and note that you
   did.
4. **Hub Casual: 2–3 rounds**, as many testers together as possible, to stress 6–16 players
   (rows 6, 7, 11, 14).
5. **Device swap** if possible: phone testers try PC, and PC testers try gamepad (rows 12–13).
6. **Survey** (5 min), then a short open debrief.

## 3. Tester survey (short)

Answer on a 1–5 scale unless the question says otherwise. Anonymous. Don't include personal
details.

1. How fun was it? (1 = not fun, 5 = very fun)
2. How clear was what you were supposed to do in your first minute? (1–5)
3. How easy were the controls on your device? (1–5) Which device did you use? (PC / phone / tablet
   / console / gamepad on PC)
4. Did you understand how to win a Keep the Pumpkin round? (yes / sort of / no). In your own words:
   ________
5. Which monster did you pick first, and why? ________
6. Could you tell what each monster's attack does? (1–5)
7. Did you notice the Mastery candles? (yes / no). What do you think they're for? ________
8. Did you understand how to unlock new monsters? (yes / sort of / no)
9. Was the camera ever annoying? (never / sometimes / often)
10. Did the game ever feel slow or laggy? (never / sometimes / often). When? ________
11. What was the most confusing moment? ________
12. What was the best moment? ________
13. Would you play again tomorrow? (yes / maybe / no)
14. Anything broken? ________

## 4. After the session (host)

- [ ] Collect: observer sheets, survey answers, F9 server log (the `[Analytics]` names and
      `[Feedback]` lines), Discord feedback reports if the relay is live, and device and FPS notes.
- [ ] Funnel count from the log, per tester: TutorialStart → TutorialComplete → StarterChosen →
      BeginnerRoundComplete ×N → Level2/Level3 chosen → Graduated → HubPlayPressed → CasualJoined →
      RoundComplete. Note where each tester dropped.
- [ ] Group every ⚠️ and ❌ into themes. Fix candidates are ranked by how many testers hit them.
- [ ] File bugs with build id, place, platform and repro.
- [ ] Record the wave's results and decisions in the session journal. A passing wave does not by
      itself move the game toward public release.

## 5. Out of scope for a closed test

- Public listing, public servers, social media or a "coming soon" page.
- Any purchase, product or price ([MONETIZATION_GROUNDWORK](../architecture/MONETIZATION_GROUNDWORK.md)).
- Simulated network latency setups.
- Recruiting outside the invited group.
