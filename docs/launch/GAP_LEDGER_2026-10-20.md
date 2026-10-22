# Gap ledger, 2026-10-20

## Current correction — 2026-10-22 final blockers

Both final release blockers are fixed in prepared candidate `.5` = `d260b035` (12 focused cases,
2,112 total specs PASS). **Not deployed:** owner elected manual Studio publish and Player smoke.
The live .4 build therefore still needs replacement before release. VR is **OFF for launch in DEV
and production**, rechecked; both experiences Private. Custom spectator abilities, Closed-phase
Custom reconnect and the Game Pass preset race remain medium findings for later. Pass cutoff and
failed-config-reload findings were corrected with the expiry work. Existing accepted live QA risks
remain unverified. [Exact remaining steps](PRIVATE_CANDIDATE_2026-10-22_5.md).

Reconciliation of the vision against code and evidence on `integration/full-production` @ `0a86a379`. Newest owner rulings win (IMPLEMENTATION_LEDGER 2026-10-20 sections, DECISION_LOG 2026-10-19/20 rows). Companion to [[IMPLEMENTATION_LEDGER]] and [[LAUNCH_DASHBOARD]]. Not a full audit: it is a targeted pass over the retention, Hub, shop, pass, per-monster and Roblox-native surfaces.

Rules used: VERIFIED COMPLETE = docs/evidence show it working for a player (Studio or live). Code plus specs only = PARTIAL. Docs or catalog row only = MISSING. Effort: S under half a day, M about a day, L multi-day or needs an owner/hardware loop. Every row was checked against a module; where a module exists but nothing shows it running, it is PARTIAL.

The LAUNCH_DASHBOARD "Last updated 2026-10-19" header is stale against the 2026-10-20 ledger (Capture and Last Train are live, Game Passes and 5 badges exist). Fix at the next dashboard touch.

## 2026-10-21 corrections (current state wins over the rows below)

Deployed privately (2026-10-22, final polish): `lc-2026-10-22.4` = `894b982b` on all ten places (both universes Private): launch promo code `MIDNIGHTMAIL` (production "Not active yet" until `firstNight.launchAt` is set; DEV redeems), Rewards → Codes, crate odds clip, chat no longer takes clicks under the shop, books and centred sheets; Creator Hub audited, nothing changed ([audit](CREATOR_HUB_AUDIT_2026-10-22.md)). New gap: a production `MIDNIGHTMAIL` redemption after the public launch NOT VERIFIED. Before that (2026-10-22): `lc-2026-10-22.3` = `2f8861f1` on all ten places (both universes Private): Season 1 Midnight Mail live until 2026-12-01T16:00:00Z, Discord feedback verified in both universes, What's New on the Yard and the Hub. New gaps: What's New on the Yard and its phone/controller layout NOT VERIFIED live (specs only; the owner account is a Hub player); a real premium-pass purchase NOT VERIFIED (owner-accepted, no purchase). Before that: release candidate `lc-2026-10-21.13` = `b0060152` on all ten places (production Player smoke PASS). Still NOT VERIFIED / OWNER-ACCEPTED LAUNCH RISK (accepted by the owner 2026-10-21, not to be called verified): four-account Ranked, four-account Capture, two-account Custom, parties, Join Friend with two accounts, live multiplayer spectating, overhead title seen by another player, Hub rotation with four players, real phone hardware, physical controller, a live Robux purchase, Group/Premium bonus on a suitable account. Earlier production `lc-2026-10-21.11` = `6edc2e6b` ( .1 = `1dac7c10`; [deploy record](../testing/evidence/deploy/DEPLOY_2026-10-21.md)). Rows below that this supersedes:

| Row below | Current state | Evidence |
|---|---|---|
| Midnight Mail: "16 premium rows PLANNED, not uploaded or wired" | all 30 premium and 15 free rewards FINAL and wired; premium sellable once a window is set | `PASS_REWARD_PROOF.md`, `tests/PassProof.spec` |
| Monster Mastery: "candles 2, 5, 6, 9, 10 without art" | all 110 rewards (ten monsters, eleven each) FINAL, granted once, equippable | `MASTERY_REWARD_PROOF.md`, `tests/MasteryProof.spec`; runtime playback still unseen |
| Custom: create + join only | mode/map selection and persistent session live on DEV (three rounds on one code, map and mode changes, zero progression) | DEPLOY_2026-10-21.md |
| Profile: no Ranked line | placements/rank/season peak/history on the Keeper and Record pages | DEV Player (Unranked), `ProfileBook.spec` |
| Rewards cue / Next goal / postmatch NEXT | built: Rewards dot, Next Goal strip, postmatch NEXT line (lc-2026-10-20.4/.5) | DEPLOY_2026-10-20.md |
| Badges: 5/8 live, real `AwardBadge` never observed | 8/8 in both universes; real awards observed (production Welcome + Yard Graduate, DEV Welcome + Yard Graduate + Night Regular) | `docs/architecture/BADGES.md` |
| Analytics: Creator Hub receipt NOT VERIFIED | production custom events (Env - PRODUCTION) and DEV economy events seen in View Events | `docs/testing/ANALYTICS_DELIVERY.md` |
| Game Passes: supporter marks and 8/6/6 expansions NOT VERIFIED; Showcase 6 slots not seen | all four benefits seen live on production (owner-created passes, no purchase): eight outfit saves, six wheel places, showcase 4 of 6 on the Profile | DEPLOY_2026-10-21.md .6 |
| Premium skins x9, Coin finish skins x9 not seen | all twenty templates render in Studio; the Werewolf Coin finish worn after a DEV trunk open | `testing/evidence/skins/2026-10-21/` |
| Starter clips (16) and personality emotes (9) not seen playing | all 25 load at authored length and drive their own rigs in Studio | same |
| Featured Shop surfaces / Bundles not seen | every top shelf walked in the production Player; the Vampire Spotlight place cards sat under the bar and are fixed (.7) | DEPLOY_2026-10-21.md .3-.7 |
| Crates: Monster Trunk disabled for every monster | ships with five finished pieces per monster; DEV Player open x3, production view | `docs/design/CRATE_FAMILY.md` |
| Capture explanation: no mode-card or Select hint | mode-card blurb and per-monster Select hint built (`UX/CaptureRoles`) | `Hub/ModePicker.luau`, `UX/MonsterSelectView.luau` |
| Friend invite / notification / Join Group / Premium prompts MISSING | built (Social book invite, notification, group and Premium buttons); live prompts NOT VERIFIED | section 1 table |
| Emote Wheel+ | kept on sale as is (owner decision 2026-10-21); places 5-6 unusable until more emotes ship | finding A below |
| Mastery rewards granted once when lit | they were NEVER granted (no screen sent the claim); fixed in .8: the server claims lit candles in settlement and before the store catalog; DEV Player verified | DEPLOY_2026-10-21.md .8 |
| Intent audit (2026-10-21): every server intent checked for a client caller | besides `store.claimMastery` (fixed), only retired or deferred routes have none: `report.submit` (moderation backend, no in-game form; Roblox's own report covers launch), `reward.promo` (post-launch), `unlock.attack` (Attack Trials off), legacy `locker.equip` / `query.state` / `query.stats` / `query.beginner` / `beginner.next` / `tutorial.*` | this row |

Still open after these: two- and four-account runs (Custom, party, Join Friend, Ranked, Hub rotation with real players), phone and controller hardware, a real purchase prompt, membership bonus proofs, Mastery playback at each UI moment, the overhead identity plate seen live.

| Pumpkin skins MISSING | Tallow, Inkwell and Patchwork shipped (lc-2026-10-20.5/.6) | DEPLOY_2026-10-20.md |
| Friend invite / notifications / Join Group / Premium prompts MISSING | built (Social book invite, notification and group/Premium buttons) | prompt section 4 of the 2026-10-21 assignment; live prompts NOT VERIFIED |
| Spectator for public matches MISSING | Match-server late spectating and the Hub WATCH of the live round shipped (lc-2026-10-20.5) | DEPLOY_2026-10-20.md |
| Crates: Monster Trunk disabled because "no monster has 3 finished items" | still closed: every monster has exactly 2 (Coin skin, emote); deliberate under the 3-item minimum; product decision on adding ~5 items per monster | `tests/CratePools.spec`, CRATE_FAMILY.md |
| Badges 6-8 "wait for the free window" | window open (GMT day 2026-10-21); creation needs the owner signed in to Creator Hub | IMPLEMENTATION_LEDGER 2026-10-21 |
| Mastered skins (candle 10) without art | ten Night-Gold skins FINAL, shown locked in the Shop as goals | 3d50e0bb, aa4d3236 |

## 1. VERIFIED COMPLETE (a player has seen it work)

| Feature | Evidence | Note |
|---|---|---|
| Live Roblox Player loop: join, profile, Hub, move, Shop, leave, rejoin (same Ghost, 210 Coins) | IMPLEMENTATION_LEDGER 2026-10-20 "Live Roblox Player (production)" | Studio is not a substitute; this is the only live-Player pass |
| Phone movement after respawn under a menu; phone starter pick; First Knock on phone; phone screen sweep | LAUNCH_DASHBOARD board, `docs/testing/evidence/launch/` | Emulation, not a physical phone |
| Hub PLAY, mode card, Casual, Select, READY, Keep, results, back to social Hub (twice) | LAUNCH_DASHBOARD PLAYER FLOW | Studio, DEV Hub |
| Locker (ten on one roster), Monster Select V2 | DASHBOARD LOCKER / MONSTER SELECT; `LockerBook.luau`, `MonsterSelect.luau` | |
| Shop monster BUY, confirm, unlock reveal, equip (Vampire 600 Coins; Patchwork live) | DASHBOARD SHOP | Coin-only; Robux paths not run |
| Featured Shop daily rotation over real buyable content | DASHBOARD SHOP (6bd1dc1), `UX/ShopFeatured.luau` | Seen in DEV |
| Ten monster abilities fire, hit, displace | DASHBOARD TEN MONSTERS probe | |
| Ranked, 4 Studio clients (unlock stays Level 10 + 10 Casual matches) | DASHBOARD RANKED | Live four-account run still owner-only |
| Custom create and join by code, two real accounts | DASHBOARD CUSTOM | Full Custom round on a phone still open |
| Capture, 4 real Studio clients: steal, fumble, Candle, capture, overtime, draw, Last Stand, join in progress | `docs/testing/evidence/capture/STUDIO_MULTICLIENT_2026-10-19.md` | Bone win stamp seen; Moon/Draw by spec only |
| Last Train map live in Casual rotation (Keep/CS, Keep/LT, Capture/LT), kit imported, 60 fps | LEDGER 2026-10-20 | Roof/16-player/camera not run |
| Music (16 masters) and 7 ability sounds, playing on the published Hub | DASHBOARD MUSIC | |
| Rewards book layout (level tube, TODAY, dailies, weeklies) on phone | `CurrentPhonePass_Rewards_*.png`, `FinalBuild_LiveRewards_04ca174.jpg`, `FinalBuild_Live_Rewards_LevelUp.jpg` | See section 3 for per-reward visibility; the screenshots predate the first-of-day and weekly rows |
| Postmatch progress band, Level stamp, Top 3 podium | `FinalBuild_LiveTop3_04ca174.jpg`, `FinalLiveRound_Top3_Lit.jpg` | |
| Mastery book and shrine UI | DASHBOARD MASTERY (Studio UI) | Live Mastery gain still NEEDS TEST |
| Profile book and held profile | `FinalBuild_Live_ProfileHeld.jpg`; live Player smoke | |
| Private deploy of all ten places | `docs/testing/evidence/deploy/DEPLOY_2026-10-20.md` | Both universes Private |
| Persistence, receipts exactly once, migrations v1 to v7 | 1,761 specs; DASHBOARD PERSISTENCE | Real DataStore throttling is live-only |

## 2. PARTIAL (code and specs; no player evidence, or art/clips missing)

| Feature | Evidence | What a player is missing | Effort |
|---|---|---|---|
| Midnight Mail Battle Pass (30 tiers) | `Seasons/PassCatalog.luau`, `PassBook.luau`, product 3720171358/3720171610, `PassArt` registry | Pass window unset (`LiveConfig.battlePass.startsAt` = 0), so no pass runs; 16 premium rows are PLANNED because pass skins/clips are authored (`pass_skins_upload.json`, `pass_clips_upload.json`) but not uploaded or wired; never seen in Studio with real art; purchase unsellable | L (owner dates + upload, then M wiring and Studio check) |
| First Night founder window | `Meta/FirstNight.luau`, `firstNight.launchAt` = 0 | Free title; window never opens until the owner sets the date; no on-screen evidence | S (owner date) |
| Account Level, 3 Dailies, 3 Weeklies, First Keep, First Top Finish, 7-day daily reward, playtime rewards | `RetentionStatus.luau`, `UX/RetentionView.luau`, `Hub/RetentionPanel.luau`, `Meta/FirstOfDay.luau`, `DailyRewards.luau`, `PlaytimeRewards.luau`; flags on | All headless-green and the Rewards book is built, but there is no 2026-10-20 evidence of a real claim cycle (first-of-day bonus appearing on Postmatch, a daily claimed, a weekly progressing on a live round). Retention art cards uploaded, not seen with data | M (one scripted Studio pass + screenshots) |
| Rewards-needs-attention cue | `RETENTION_PRESENTATION_AUDIT.md` gap 3 (no Hub nav dot for a claimable reward); not found in `HubScreen.luau` | Claimable daily or playtime reward is easy to miss | S |
| "What should I do next" goal | `RetentionStatus.nextMilestone` + RetentionView "Next:" line (level milestone only); audit gap 1 and 2 (post-match NEXT note, next-candle distance) | No single goal surface that combines Next level reward, next Mastery candle, next unclaimed quest, pass tier. Only the Rewards book shows a level milestone | M |
| Monster Mastery | `MonsterMastery.luau`, `MasteryPanel.luau`, `MasteryMoment.luau`, ladder in `LaunchCatalog.luau` L681 | Candle 1/3/4/7/8 rewards (stamp, title, inkwork, badge, ability VFX) are finished (inkwork and ability VFX 2026-10-20, unseen in Studio); candles 2, 5, 6, 9, 10 (emote, result pose, social idle, ready anim, MASTERED skin/pose) are authored-name rows without art (readiness rule hides them). Live Mastery gain not seen | L |
| Group +10% Coins, Premium +10% XP | `Entitlements/MembershipBonus.luau`, RetentionView tiles (L383/396) | Shown as tiles; no evidence a member got the bonus; no "join the group" action (see section 3); membership flag claims NOT VERIFIED live | M (owner account in group + Premium alt) |
| Ranked | `RankedPanel.luau`, `RankedView.BADGES` (18 badges) | Studio four-client PASS only; no live four-account run; Capture excluded from Ranked (flag off by design); season S1 content (Haunted Harvest reward) not seen | L (owner accounts) |
| Featured Shop surfaces other than Monsters | `ShopV2.luau` (3,724 lines), `CuriosityShop.luau`, ShopKit merch (29 meshes) | Skins, Emotes, Crates, Bundles, Game Pass shelf, identity displays are NOT VERIFIED in Studio after the 2026-10-20 batch (ledger: "NOT seen in Studio"); Coins collection (38 items) not seen | M |
| Crates (Curio Trunk 300, Paper & Ink Parcel 200, Monster Trunk 350) | `Meta/Crate.luau`, `UX/ShopCrateView.luau`, `CrateController`, `CRATE_FAMILY.md`, evidence `Crate_*.jpg` | Per-crate reveal measured in Studio earlier; lineup in Shop merged but not deployed or re-seen; Monster Trunk disabled for every monster (no monster has 3 finished items); Seasonal COMING SOON; PolicyService fails closed | M |
| Game Passes (Night Patron, Wardrobe+, Emote Wheel+, Showcase+) | `GamePassService.luau`, `PassPurchase.luau`, `ProductIds`, `GamePassBookView` | UPDATE 2026-10-21: supporter marks and the 8/6/6 expansions VERIFIED live on production with the owner-created passes (no purchase; `DEPLOY_2026-10-21.md` .6); only the purchase prompt itself stays NOT VERIFIED | owner test purchase (optional) |
| Bundles (Candlelight Collection, Vampire Spotlight) | `BundleCatalog.luau`, products 3720171507 etc. | Not seen in Studio; Creator Hub display name still says Candlelight Patron | S (owner rename) + M check |
| Premium skins x9, Coin finish skins x9 | uploaded, priced, templates in `assets/skins/` | Not seen on a player; Moonlit Inspector seated hat checked once | M |
| Presentation clips: starters Select/READY/Top Keepers/Mastery (16) + nine personality emotes | LEDGER (b): "UPLOADED + WIRED", `EmoteClips.luau`, `Monsters/*.luau` each hold four role entries | "NOT yet seen playing in Studio". Dashboard P2 (four starters hold idle) is outdated but unproven | M |
| Join Friend, Social book (friends, party, players here, leaderboards, profile inspect) | `SocialBook.luau` (joinFriend L379, inspect L678, boards L693), `Platform/Roblox/RobloxLeaderboards.luau` | Needs 2+ real clients; published-client teleport not run; boards privacy fixed headless only | M (needs owner second account) |
| Parties and party invites | `PartyInvites.luau`, `parties` flag on | Capture party grouping NOT VERIFIED; two-account party never run | M |
| Badges (8) | `BadgeAwarder.luau`, `BadgeIds`, `Meta/BadgeRules` | UPDATE 2026-10-21: all 8 created in both universes; real awards observed (production Welcome + Yard Graduate, DEV Welcome + Yard Graduate + Night Regular; `docs/architecture/BADGES.md`). The other five are not yet earned live | none |
| Analytics | `AnalyticsEvents.luau`, delivery docs | UPDATE 2026-10-21: receipt VERIFIED in Creator Hub View Events (production custom events tagged Env - PRODUCTION; DEV economy sinks and sources with balance); onboarding funnel from a fresh account not yet seen (`docs/testing/ANALYTICS_DELIVERY.md`) | none |
| Hub rotation / map switching with Last Train | `MatchMapRules.luau` | Rotation live per ledger; map switching between rounds not shown on screen | S |
| Controller / gamepad | `FocusGraph`, `SliceFocusMaps`, `Hub_Console_PS5_Prompts.jpg` | No pad hardware run | M (hardware) |
| Capture tactical explanation | `CaptureHudView.RULES_LIMIT` (rules card, first 3 rounds), `CAPTURE_DESIGN.md` | Card exists; no evidence it reads well on phone; no pre-queue explanation on the mode card or Select screen for Capture and Keep | S |
| Last Train polish | LEDGER: cream batten bloom, trim re-darkened not re-seen | Visual polish only | S |

## 3. Player-facing visibility checklist (requested)

Legend: SEEN = screenshot/run evidence; BUILT = surface exists in code and is wired, no evidence of this reward in it; GAP = not reachable by a player.

| Item | Where it shows | State |
|---|---|---|
| 3 Dailies / 3 Weeklies | Rewards book slips with progress and CLAIM (`RetentionPanel`) | BUILT (layout SEEN, live claim not) |
| First Keep / First Top Finish | TODAY block in Rewards book + Postmatch bonus line | BUILT |
| 7-day daily reward | Rewards book tile, "Back tomorrow"; claim-next | BUILT |
| Playtime rewards | Rewards book (4 milestones, falls off at 90 min) | BUILT |
| Account Level | Postmatch band, Level stamp, Rewards tube, Profile | SEEN |
| Monster Mastery | Postmatch candle row, Locker shrine, Mastery book, ProfileBook | SEEN (UI), live gain BUILT |
| Battle Pass | Pass door in Rewards book, `PassBook` | BUILT, no dates so a player sees nothing running |
| Ranked | `RankedPanel` | SEEN (Studio) |
| First Night | Rewards/identity | BUILT; hidden until date set |
| Featured Shop | `ShopV2` Featured tab | SEEN |
| Group benefit | Tile only; no join-group prompt | GAP (no call to join the group; `GroupService` prompt is not in code) |
| Premium benefit | Tile only | BUILT; no Premium upsell prompt (`PromptPremiumPurchase` not in code) |
| "What should I do next" | Rewards "Next:" line only | PARTIAL (see section 2) |

Hub surfaces:

| Surface | State | Evidence |
|---|---|---|
| Player inspect / profile | BUILT (SocialBook "View", ProfileBook, ProfileCard); other-player card needs 2 clients | `SocialBook.luau`, `Meta/ProfileCard.luau` |
| Showcase (6 slots with Showcase+) | BUILT | `Meta/ProfileShowcase.luau`, ProfileBook; not seen |
| Emote area (Hub plaza) | BUILT: `EmoteController`, `EmotePanel` (98 lines), wheel slots; plaza emote space is in HUB_UX | nothing shows a 16-player plaza emote run |
| Leaderboards | BUILT in the Social book (Keepers etc.); no physical in-world boards | GAP for in-world; `LeaderboardCatalog.luau` |
| Shop, Locker, Rewards, Mastery, Ranked, Custom | SEEN (phone sweep) | DASHBOARD |
| Battle Pass | BUILT | PassBook |
| Parties / Join Friend | BUILT, unverified | above |
| Current / next mode info | BUILT via ModePicker + GateTicket; rotation "next map" preview not found | `ModePicker.luau`, `GateTicket.luau` |

Per-monster presentation (ten):

| Item | State |
|---|---|
| Select/READY/results/Mastery role clips | All ten `Presentation/Monsters/*.luau` register four role entries. Original four: 16 clips uploaded 2026-10-20, not seen playing. Other six: Mummy/Patchwork/Scarecrow/Gargoyle/Slime/Vampire clips existed before, seen in earlier probes |
| Emotes | Nine personality emotes uploaded, wired in `EmoteClips`, catalog FINAL, not seen playing; no emote exists for Vampire beyond cape flourish in a draft folder (`assets/skins_draft/anims/SS_Vampire_Emote_CapeFlourish.rbxmx`); verify before claiming ten |
| Shop personality (physical identity displays) | First pass renders in Studio/Player; polish: place-card text partly under rope, long names wrap |
| Attack copy | `AttackCatalog.luau` holds 10 entries, all `live`; one attack per monster. No second attacks, no attack-unlock UI; Attack Trials flag off ("not built yet") |
| Capture + Keep tactical explanation | rules card (Capture); no per-monster "good at Capture" hint on Select |

Roblox-native hooks:

| Hook | State |
|---|---|
| Badges | Wired through `BadgeService` port; 5/8 live |
| Game Passes / Developer Products | Wired; prompts unverified |
| PolicyService (paid random) | Wired, fails closed |
| MembershipType (Premium), group membership | Wired server-side |
| Reserved servers / teleport | Wired (Ranked, Custom) |
| Friend invites (`SocialService:PromptGameInvite`) | MISSING: no occurrence in `src` |
| Experience notifications (`ExperienceNotifications`) | MISSING |
| Favorite prompt (`PromptSetFavorite` or AvatarEditor/collectibles) | MISSING |
| Premium purchase prompt, Join Group prompt | MISSING |
| Private servers (paid VIP servers) | MISSING (Custom matches cover the need; no VIP server price/setting) |
| Game thumbnails/icon (owner) | BLOCKED |

## 4. MISSING (docs or catalog row only)

| Feature | Evidence | Effort |
|---|---|---|
| Pumpkin skins (the objective's own cosmetics), podium effects, victory poses outside Mastery, eyelights, trails | `docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md` and `Catalog/CosmeticCatalog.luau` define slots; no `LaunchCatalog` item of those kinds exists | L |
| Seasonal Parcel (crate) and seasonal/live events | `LiveOps/EventCatalog.luau` ships `EVENTS = {}`; Seasonal Parcel COMING SOON | L |
| Pumpkin Hoard mode | `mode_pumpkin_hoard = false`; `HOARD_DESIGN.md`, `Modes/PumpkinHoard.luau` (rules only) | L (post-launch per DECISION_LOG) |
| Map voting | zero occurrences in `src`; map choice is rotation only | M |
| Spectator for public matches | spectating exists for Custom only (`CustomStore.luau`, `MatchService.luau` admission); eliminated or late players get no watch mode | M |
| Attack Trials / second attacks per monster / attack unlock screen | `attackTrials = false`; AttackEconomy "FUTURE" | L |
| In-world Hub leaderboards and a showcase plinth wall | Social book only | M |
| Friend invite, notification and favorite prompts | see Roblox-native hooks | S each |
| Paid private/VIP servers | none | M |
| Lighting/graphics tier gating for phone beyond LOW/MEDIUM/HIGH dressing | `DressingQualityController` exists; not measured on device | M |
| Console-specific verification | PS5 prompt screenshot only | M |
| More maps (a third production map) | only Crooked Suburb, Last Train, Yard | L |

## 5. BLOCKED (owner, hardware, accounts)

| Item | Needs |
|---|---|
| Battle Pass window and product go-live dates; First Night `launchAt` | Owner sets live config |
| Remaining pass art upload (7 pass skins, 9 clips, rows) | Owner-authorized RolaWorks upload |
| Badges 6-8 | Free creation window after 2026-10-21 00:00 GMT |
| Creator Hub: rename "Candlelight Patron" display name; six thumbnails (`art/launch/thumbnails/`) | Owner in Creator Hub |
| Real-Robux purchase proof (pass, bundle, premium skin, Game Pass prompt) | Owner decision; not authorized |
| Physical phone and gamepad runs | Hardware |
| Four-account live Ranked; two-account party / Join Friend / Capture with real people | Accounts |
| 16-player live stress | 16 clients |
| Group-member and Premium bonus proofs | Group member + Premium accounts |
| Making either universe public | Owner only |

## 6. SUPERSEDED (do not resurrect)

| Old idea | Replaced by |
|---|---|
| Paid Founder pack | First Night free title (`FOUNDER_OFFER_DECISION.md`, DECISION_LOG) |
| RP / Night Fare ranked structure; Haunted/Crowned ladder | Hidden rating + Bronze to Spookside Legend ladder (RANKED_SYSTEM 2026-10-18) |
| Score-cap Keep (45 points) | Timer-based Keep |
| Presence-tick playtime | Active official match time |
| Wardrobe Trunk for sale | Crate lineup; wardrobe model kept as reveal fallback |
| "First Haunt" player copy | The First Knock |
| Capture planned and held off for players | Capture live on Last Train |
| 6-8 player tuning, no Hub, one ability, PC-only | PRODUCT_BLUEPRINT 16-player, Hub, three platforms |
| Candlelight "Patron" bundle name | Candlelight Collection (Night Patron is the pass) |
| Dashboard P2 "four starters lack presentation clips" | Clips uploaded 2026-10-20 (unverified in Studio) |

## 7. POST-LAUNCH (decided, not scheduled)

- Pumpkin Hoard (4x4), Capture in Ranked (`ranked_capture_the_pumpkin`), team Ranked.
- Seasonal Parcel and seasonal events, Season 2+ ladder, the live-event catalog.
- Attack Trials and additional attacks per monster; Monster Trunk once monsters have 3 finished cosmetics.
- Pumpkin Option B (carrier's skin) experiment, trails.
- Promo rewards (`promoRewards = false`).
- Further maps, extra roster beyond ten.

## 8. FORGOTTEN BUT VALUABLE (in the vision, absent from recent ledgers)

1. Pumpkin skins and podium effects. The vision calls the pumpkin the best sink and most-watched object; no item exists and no ledger mentions it since 2026-10-15.
2. Friend invite, experience notifications and favorite prompt. These are the cheapest growth hooks on the platform and none exists in `src`.
3. Group and Premium CTAs. Benefits are explained but a player cannot act (no join-group or Premium prompt).
4. Rewards badge/dot on the Hub nav (audit gap 3, still open) and the postmatch "NEXT" note (gap 1).
5. Mastery candle rewards: 1/3/4/7/8 pay out (inkwork and ability VFX finished 2026-10-20); 2/5/6/9 clips authored, waiting for upload; 10 (MASTERED skin + pose) has no art.
6. Spectator for eliminated or late public players and a Hub "watch a friend" path. (Built since: late Match-server spectators and the Hub ticket WATCH of the live Hub round; eliminated-player spectating and a Social-book Watch action remain.)
7. Leaderboards as in-world boards (Hub should look alive); Social book only.
8. Hub first-visit pointer after graduation (audit gap 4). Built: `HUB-18` (docs/ux/HUB_UX.md §6) and profile migration 8; Studio check pending.
9. Next-map / next-mode preview on the Hub (the rotation is population-aware; the player cannot see what is next).
10. Per-monster Capture suitability hint on Select (Vampire/Gargoyle roof access, carriers) given Capture is now live.
11. Dashboard truth: it still says Capture off, Last Train dev; players/owners reading it get the wrong state.
12. Thumbnails and icon (owner), which block any discoverability.

## 9. TOP 12 NEXT ACTIONS (by player impact)

Each is sized as one worker task with owned files. Do not edit files outside ownership.

| # | Task | Size | Owned files |
|---|---|---|---|
| 1 | Scripted Studio pass of the whole retention loop: finish a Casual round, screenshot first-of-day bonus on Postmatch, claim a daily, progress a weekly, claim the 7-day reward; fix whatever breaks | M | `UI/Screens/Hub/RetentionPanel.luau`, `UX/RetentionView.luau`, `Match/Postmatch.luau`, evidence under `docs/testing/evidence/retention/` |
| 2 | Rewards nav dot plus a single "Next goal" strip (next level reward, next candle, open quest, pass tier) on the Hub | M | `UX/HubViews.luau`, `Screens/HubScreen.luau`, new `UX/NextGoalView.luau` + spec |
| 3 | Postmatch NEXT line and next-candle fill (audit gaps 1, 2) | S | `UI/Screens/Match/ProgressBand.luau`, `UX/PostmatchView.luau` |
| 4 | Studio verification sweep of the 2026-10-20 shop batch (Skins, Emotes, Crates, Bundles, Game Pass shelf, identity displays, Coins collection) with P1/P2 fixes | M | `UI/Screens/Hub/ShopV2.luau`, `Presentation/Shop/*`, evidence folder |
| 5 | Verify the 25 presentation clips play (Select, READY, Top Keepers, Mastery, emotes) for all ten monsters; fix wiring | M | `Presentation/Monsters/*.luau`, `Presentation/EmoteClips.luau`, `UX/MonsterSelectView.luau` |
| 6 | Roblox-native growth hooks: `SocialService:PromptGameInvite` button in the Social book, favorite prompt after the first win, Join Group and Premium purchase prompts from the Rewards tiles (all server-gated, no rewards) | M | `UI/Screens/Hub/SocialBook.luau`, `UI/Screens/Hub/RetentionPanel.luau`, new `Controllers/NativePromptController.luau` |
| 7 | Battle Pass go-live prep: upload and wire the 7 pass skins and 9 clips, flip the 16 rows to FINAL, Studio test purchase, then owner sets the window | L | `Catalog/PassArt.luau`, `Seasons/PassCatalog.luau`, `assets/skin_manifests/pass_*_upload.json`, `UI/Screens/Hub/PassBook.luau` |
| 8 | Mastery ladder art for candles 2, 5, 6, 9, 10 (4 Inkwork and 8 Ability VFX done 2026-10-20) (start with emote, result pose, ready anim) | L | `Catalog/LaunchCatalog.luau` ladder, `assets/mastery/**`, `UX/MasteryView.luau` |
| 9 | Capture explanation: mode-card blurb, Select-screen role hint per monster, rules card phone check | S | `UX/CaptureHudView.luau`, `UX/MonsterSelectView.luau`, `UI/Screens/Hub/ModePicker.luau` |
| 10 | Public-match spectator (eliminated/late players watch), reusing the Custom spectator admission | M | `server/Match/MatchService.luau` (spectating path), `Controllers/CameraController.luau`, new `UX/SpectatorView.luau` |
| 11 | Pumpkin skins v1 (3 skins, Blender mesh, podium hoist, Option A viewer-own), Coin-priced | L (skins, rule, catalog and Blender art done 2026-10-20, see `docs/art/objective/pumpkin-skins.md`; upload and the podium hoist remain) | `Catalog/LaunchCatalog.luau`, `Presentation/Objective/*`, `assets/pumpkins/**`, `Economy/LaunchCatalogPricing.luau` |
| 12 | Hub life: next-map/next-mode preview on the gate, in-world leaderboard boards, dashboard refresh to the 2026-10-20 truth | M | `UX/HubGateView.luau`, `Presentation/Cinematic/*Hub*`, `docs/LAUNCH_DASHBOARD.md` |

Owner-only items are in section 5; do not wait on them for 1 to 6 and 9 to 12.

## 2026-10-21 overnight findings (lc-2026-10-21.4)

| # | Finding | State | Owner action |
|---|---|---|---|
| A | **Emote Wheel+ has no usable benefit at launch.** Finished emotes per monster (catalog, FINAL only): Werewolf/Witch/Ghost/Skeleton 3 (Coin, Mastery, one Midnight Mail emote), the six Coin monsters 2 (Coin, Mastery). The base wheel already has four places, so slots 5-6 (the R$99 pass's whole benefit) can never be filled today. The copy ("Two more places … six in all") is literally true but the benefit is hollow. | OWNER DECISION 2026-10-21: **kept on sale as is** | none now; revisit when more emotes ship (each monster needs 5+ for slots 5-6 to be usable) |
| B | Monster Trunk ships with five finished pieces per monster (30 Monster Collection clips added). | DONE, DEV Player verified | none |
| C | Night-Gold sweep: all ten render with readable eyes and faces, intact silhouettes and gold accents in day light; in a no-lamp dark test the darkest finishes (Werewolf, Scarecrow, Patchwork) lose edge definition while the eyes stay readable. The maps are lamp-lit, so no change. | STUDIO VERIFIED (`testing/evidence/mastery/2026-10-21/`) | none |
| D | All 50 Mastery and 9 Midnight Mail clips load and drive their own rigs in engine. Playback at each UI moment (Select READY, Top 3 pose, Hub idle) is covered by specs and the registry readers, not seen live for every monster. | STUDIO VERIFIED (load + rig) | none |
| E | Two-account Custom / social, four-account Ranked, physical phone and controller | NOT VERIFIED (no extra accounts or hardware here) | provide accounts / hardware |
