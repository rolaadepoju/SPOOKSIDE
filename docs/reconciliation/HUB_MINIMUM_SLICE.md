# Hub minimum shell for the next slice

> Superseded (2026-10-19): this page is a historical snapshot. the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md. The Hub tabs are PLAY, LOCKER, SHOP, MASTERY, PROFILE with no physical Ranked portal. the Ranked ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend; III is the entry division. The Wick, Haunted and Crowned ladder, RP and Night Fare no longer exist. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches).

The smallest Main Hub that makes the [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) feel like a place and not a menu, without pretending future systems exist. The full Hub stays specified in [HUB_UX](../ux/HUB_UX.md); this page says what ships first. Runtime contract: [HUB_AND_BEGINNER](../architecture/HUB_AND_BEGINNER.md) §2 (`query.hub`). Back to [CANONICAL_STATE](CANONICAL_STATE.md).

## 1. What exists today

- **Runtime:** the Hub *role* exists: arrival routing, `query.hub` (a versioned view model with every section and per-intent `{ enabled, code }`), the Current Game portal snapshot, and the intents `casual.join`, `ranked.queue`/`cancel`, `party.*`, `reward.*`, `locker.equip`, `unlock.attack`, `query.profile`/`stats`/`leaderboard`, `graduation.complete`, `report.submit` (`src/shared/Platform/Intents.luau`).
- **Missing:** a Hub place, any Hub geometry, any client UI, a way to save the loadout or settings from the Hub (no `loadout.save` or settings intent on the gateway; settings save only through the match-server remote), and a non-match "social" mode for characters: `GameplaySystem` starts the Keep simulation **and a match** whenever a place has `workspace.Map` (C-49).
- **Since 2026-10-14 (overnight slice):**
  - the Hub place exists, with a **dev** plaza from kit pieces and a stand-in Gate (`Maps/HubPlaza`);
  - the provisional P0 Hub HUD;
  - `loadout.save` and `settings.update` on the gateway;
  - the place role (not `workspace.Map`) decides whether a match runs, so the plaza runs no simulation, pumpkin or attacks.
  - **Superseded in part (2026-10-14):** the Hub now hosts its own public Casual round by role (`PlaceDirectory.hostsPublicCasual`) in a gameplay region far from the plaza. PLAY enrolls the player on the same server; no teleport, no portal snapshot, no `CasualStore`. Plaza players stay social bodies. See [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md).
  - The hero Gate is modeled in Blender, not yet imported ([hub-gate](../art/hub/hub-gate.md)).

## 2. Environment minimum (3D)

A crooked town square at night across the river from First Haunt, built from the Crooked Suburb kits. Only what the slice uses.

| Piece | Slice | Notes |
|---|---|---|
| **The Gate** (Current Game) | **Required, hero asset** | Centre stage, the warmest and brightest light in the Hub; a live board (mode, map, players, state) as an in-world surface; walking in = PLAY after a 1 s step-back window. Blender, new |
| Plaza and lantern steps | Required | Kit ground, lanterns, house facades around the square; no glowing orange (reserved for matches) |
| Spawn crescent | Required | 16 points facing the Gate; Gate ≤ 6 s walk from every spawn |
| Notice Board | Required as **news art only** | Kit notice board showing what is coming (painted, non-interactive); Customs stays off |
| Lantern bridge back to First Haunt | Look-only | Matches the backdrop seen from the Yard |
| Night Fare Stop (Ranked) | Optional | A kit signpost with a plaque showing the Ranked checklist; the panel itself opens from the menu |
| Wardrobe, Practice Pen, Hall of Haunts | **LATER** | Menu-only in the slice; no empty kiosks |

Hub rules (F-17, needs runtime): Move, Jump and Dash everywhere; **no player-to-player knockback**; the Monster Attack button does nothing in the plaza for the slice (the show-off variant and Practice Pen come later); no pumpkin in the Hub.

## 3. MUST WORK

| Entry | Player can | Runtime today | Slice work |
|---|---|---|---|
| **PLAY / Current Game** | One input from anywhere (HUD PLAY, console Y, or walk into the Gate); see `CG-01…09` states; join fresh or in progress | `casual.join` → this Hub's own round (`Casual/HubCasualHost`, 2026-10-14; `HubPortal` and `CasualStore` no longer used by PLAY); `unavailable` until Crooked Suburb is `live` | HUD, Gate board, "Through the Gate" transition card (no travel cards for Casual); Crooked Suburb `live` |
| **Ranked portal** | See the Ranked card in "More ways to play": locked checklist with progress (`RK-01`: Level 10, tutorial, 10 Casual matches); when eligible, an honest not-in-this-test state | `query.hub.ranked` eligibility and unmet requirements (I); eligibility impossible until tutorial hooks exist (C-12) | `RK-01` and a CT-1 variant of `RK-15` with the copy `Ranked isn't open in this test yet.` (not "resting", which reads as an outage); queue behind a flag for internal QA accounts only |
| **Locker entry** | Pick the saved monster (four monsters, one starter attack each, default skins); see each monster's Mastery level and its 1–10 track | `query.hub.locker`, `mastery` (I); **no intent saves a loadout outside a match** | `loadout.save` intent validated by `Loadout` (F-07); Locker variant of Monster + Attack Select; Mastery track view (P1 screen, but the level number shows from day one) |
| **Rewards and Challenges** | Claim Daily; see Playtime credit and claim milestones; see and claim daily/weekly challenges | `reward.daily`, `reward.playtime`, `reward.challenge` (I); flags off | Rewards panel (Figma P0-13); flags on per [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §4; no Pass XP chips while no pass runs |
| **Settings** | Change camera, accessibility, audio and controls display, with live preview | Hub only reads settings | Settings intent on the gateway (F-16), new keys (F-04), the settings screen |
| **Profile summary** | Profile chip (portrait, name, level ring); open a card with level, XP to next, Coins, favourite monster, Career/Casual matches, wins, Top 3, pumpkin time | `query.profile`, `query.stats` (I) | Profile card (Figma P1, but the chip is P0) |

## 4. Present but limited, and how placeholders must behave

**Placeholder rules (SPEC for the slice):**

1. **No dead buttons.** A menu entry that would open an empty or fake screen is not shown.
2. **No fake data.** No sample prices, no mock pass tiers, no "Coming soon" lists with invented items or dates.
3. **Honest locks only.** A locked state shows a real requirement the player can meet (Ranked's checklist) or a plain "not in this test yet". "Arrives in update" is used only for content with an approved plan (the Mastery reward track).
4. **One diegetic "what's coming" surface.** The Notice Board carries painted news art for what the developer wants to tease. It is art, not a button.

| System | Slice behaviour |
|---|---|
| Shop | **Hidden** from the menu. Coins chip still shows the balance; its `?` note says `Save Coins for attacks and style, coming soon.` |
| Battle Pass | **Hidden.** No Pass entry, no Pass XP chips, no season card (`HUB-12`). The `GRAD-04` HUD deal-in glints only the entries that exist |
| Customs | **Hidden** ("More ways to play" shows Current Game and Ranked only) |
| Party | **Present** (runtime exists; testers will play together): party chip, invite picker for players in this Hub, invite toast, leader-starts-travel toast. Cross-server invites stay FUTURE |
| Leaderboards, Hall of Haunts | Hidden (test places do not write boards and the population is tiny) |
| Premium, group, promo | Hidden |
| Emotes, social extras | Not present |

## 5. Hub runtime needs (not built)

| Need | Why | Owner |
|---|---|---|
| A Hub place on the dev experience with the Hub geometry | The role has no place | Local lane creates the place; this slice fills it |
| A **social mode** for the Hub: characters spawn from the saved loadout with their skins; movement only; no objective, no match, no hits | `GameplaySystem` would start a Keep match on any place with a map | Runtime / gameplay |
| `loadout.save` and `settings.update` intents through the gateway | F-07, F-16 | Runtime |
| Arrival purpose on the `graduation` push (first-time vs interrupted) | Full vs short graduation sequence (F-18) | Runtime |
| ~~**Auto-join on arrival** for Play again~~ Not needed since 2026-10-14: PLAY NEXT queues the next round on the same Hub server ([HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §7) | [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §6.1 | Runtime |
| `query.hub` additions for Next Up priority 2 (Casual rejoin target and time left) | F-21 | Runtime |

## 6. HUD for the slice

| Element | Slice |
|---|---|
| Profile chip (portrait, name, level ring) | Yes |
| Coins chip | Yes, with the honest `?` note |
| PLAY with status line | Yes |
| "More ways to play" chip | Yes (Current Game, Ranked) |
| Next Up card | Priorities 1 (first visit after graduation), 2 (rejoin), 4 (rewards ready), 5 (challenge nearly done), 7 (hidden). Not 3 (Ranked open) or 6 (attack ready): neither can happen in CT-1 |
| Menu entries | Locker, Rewards, Challenges, Profile, Settings, Help (controls card only) |
| Party chip | Yes |
| Notification dots, one toast slot | Yes |

## 7. Arrivals for the slice

`HUB-10` normal, `HUB-11` back from a match (after a Hub-hosted Casual round this is a same-server return to the plaza, not an arrival), `HUB-13` graduation, `HUB-14` failed teleport, `HUB-15` profile still loading, `HUB-16` read-only profile, `HUB-17` followed a party. No season card. No other modal.

## 8. Acceptance

- From any spawn, PLAY is reachable in one input on keyboard, touch and gamepad, and the Gate is ≤ 6 s away on foot.
- Every visible menu entry opens a working screen; nothing on screen is a fake or dead system.
- A graduated player who arrives for the first time sees the graduation sequence once and then the Gate; a reconnect during the sequence replays the short variant.
- Changing a setting in the Hub persists across a rejoin and applies in the next match.
- 16 clients in the Hub: no knockback between players, the Gate board matches `query.hub.currentGame` (this Hub's own round; the Hub no longer refreshes a Casual portal listing since 2026-10-14, [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md)).
