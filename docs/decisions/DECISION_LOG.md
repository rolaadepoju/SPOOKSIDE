# Decision log

Already-established decisions only, each with its canonical source. Back to [[00_HOME]].

| Decision | Summary | Source |
|---|---|---|
| **Server Authority** | `Workspace.AuthorityMode = Server` for greybox and production; the client supplies inputs, the server decides hits, knockback and objective ownership | [physics-authority.md](../spikes/physics-authority.md) §4 |
| **Standardized hidden R15 gameplay body** | The frozen R15 template, invisible and authoritative, shared by every monster; skins never change hull, hitbox or carry point | [rig-contract.md](../art/rig-contract.md) §1–3, "Chosen implementation" |
| **Client visual skins** | Each client clones the imported skin outside the character and drives it from gameplay joints; sanitized, never part of physics | [character-framework.md](../spikes/character-framework.md) §2 |
| **FBX production format** | FBX through the Studio 3D Importer (glTF splits meshes per material) | [character-framework.md](../spikes/character-framework.md) §4 |
| **Studio KeyframeSequence animation workflow** | Clips sampled from Blender, rebuilt as Studio KeyframeSequences, uploaded under RolaWorks; raw FBX animation import is not used | [witch-production.md](../art/witch/witch-production.md), [ghost-production.md](../art/ghost/ghost-production.md) |
| **Gameplay never waits on markers** | Markers only sync VFX, sound, camera and UI around authoritative events | [character-framework.md](../spikes/character-framework.md) §7 |
| **Universal carry transform** | Carry point `(0, 5.5, −1.5)` in HRP space with a 1.75-stud reserved volume, enforced by the Blender validator (provisional starting value) | [rig-contract.md](../art/rig-contract.md), "Carry" |
| **Crooked & Candlelit** | The locked art identity, approved 2026-10-08 | [art-bible.md](../art/art-bible.md) §1 |
| **No external human playtesting until substantial EA assembly** | Testing policy locked 2026-10-07; internal verification continues | [PROJECT_STATE.md](../../PROJECT_STATE.md), "Testing policy" |

| **Authored-mesh rule (2026-10-13)** | Final production-visible assets are Blender-authored meshes; code-built Parts/procedural geometry only for greybox, collision, invisible bodies, markers, tests and placeholders | [art-bible.md](../art/art-bible.md) §17 |

| **Product blueprint (2026-10-12)** | Year-round spooky-cute monster party game; full-game direction for places, modes, Ranked, progression and presentation; supersedes 6–8 player, no-Hub, one-ability, Keep-only and PC-centric assumptions | [[PRODUCT_BLUEPRINT]] |
| **16-player ceiling** | Hub, Beginner, every standard mode, Ranked and Customs are designed for up to 16; matches may start below 16 | [[PRODUCT_BLUEPRINT]] §3 |
| **PC, mobile and console first-class** | A system is not done until it works on all three; gameplay reads actions, never devices | [[CROSS_PLATFORM_REQUIREMENTS]] |
| **Third person only** | No first-person gameplay; bounded zoom; camera-based aim | [[PRODUCT_BLUEPRINT]] §4 |
| **Data-driven roster** | MonsterCatalog and AttackCatalog; one equipped attack from a growing per-monster set; attacks are sidegrades, never sold for Robux | [[MONSTER_AND_ATTACK_EXPANSION]] |
| **Mode framework** | Keep the Pumpkin (16 FFA), Capture the Pumpkin (8v8), Pumpkin Hoard (16) share one mechanics layer and one match lifecycle | [[MODES_AND_MATCH_FLOW]] |
| **Places** | Router, Tutorial (The First Knock, once, first-time players; 2026-10-14), Beginner (levels 1–4), 16-player Main Hub (also hosts public Casual), reserved Match servers for Ranked, Custom, events and tests; graduation never mid-match | [[PLACE_AND_MATCH_ARCHITECTURE]] |
| **Public Casual runs in the Hub server (2026-10-14)** | PLAY joins the Hub server's own rotating round in a far gameplay region; no teleport, reservation or external discovery; Play next / Return to Hub stay on the server; the Hub keeps the profile and settles locally once; Keep unchanged | [[HUB_HOSTED_CASUAL]] |
| **Keep the Pumpkin is timer-based (2026-10-14)** | "Hold the pumpkin to earn points. When time runs out, the player with the highest score wins." No score cap or first-to target; equal final scores share a rank on screen ("=1"); the server's deterministic order is for settlement and Ranked only. Removed the 45-point `SCORE_TARGET` (added 2026-10-12, `a0d4213`) and the HUD "/45" | [[MODES_AND_MATCH_FLOW]] §3 |
| **Player feedback through an authenticated relay (2026-10-14)** | Client sends category + message (+ two enum hints); the server attaches context; 45 s cooldown, 12 per session; the relay alone holds the Discord webhook; no rewards for reports | [PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md) |
| **The First Knock: a one-time Tutorial place before Beginner (2026-10-14)** | First-ever players play The First Knock once, in its own private `Tutorial` place (a reserved server per player, so solo), then go on to Beginner; returning players route by level as before. Profile v2 `Onboarding`; migration 2 grandfathers every existing profile as complete with no reward. The welcome reward is paid exactly once (`tutorial:v1`; PLACEHOLDER amounts, no Pass XP or season currency) | [THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md), [[PLACE_AND_MATCH_ARCHITECTURE]] §2 |
| **One shared pumpkin presenter over a standardized body (2026-10-14)** | The Keep pumpkin's look is one client presenter (`PumpkinPresenter`, contract `Pumpkin/PumpkinVisual`) for Hub Casual, Match servers and The First Knock; the server body stays the standardized 2.5-stud ball with no visual attached. The v2 Blender hero model is pending upload approval; until then the TEMP ball shows | [hero-pumpkin](../art/objective/hero-pumpkin.md), [[PRESENTATION_ARCHITECTURE]] §10b |
| **Ranked RP structure** | Placement + objective + impact + lobby − Night Fare − penalties; solo queue for FFA; high ranks never break-even for winners | [[RANKED_SYSTEM]] |
| **Reward matrix** | Casual and Ranked progress everything (RP Ranked only); Custom grants nothing; Career/Casual/Ranked stats separate; idempotent ledger with provenance | [[PLAYER_DATA_AND_PROGRESSION]] |
| **Presentation pillar** | Unique map intros/outros, Top 3 then full scoreboard, no cinematic for mid-game joiners | [[PRESENTATION_ARCHITECTURE]] |
| **Platform services are pure policy plus thin adapters** | Routing, matchmaking, parties, Customs, reconnect and rewards decide in pure `src/shared` modules from server facts; Roblox adapters only gather facts and execute | [[PLATFORM_AND_META_SERVICES]] §1 |
| **Daily rewards are claim-next** | One claim per UTC day pays the next reward in the sequence; missing days never reset progress | [[PLATFORM_AND_META_SERVICES]] §8 |
| **One progression gate** | `Meta/ProgressionPolicy` answers every "may this feed progression?" question; Custom is refused first for every channel | [[PLATFORM_AND_META_SERVICES]] §7 |
| **Membership is never stored** | Premium and group membership are fresh server facts with a max age; only claims are saved | [[PLATFORM_AND_META_SERVICES]] §8 |
| **Platform adapters inert until configured** | The platform system creates no remotes, MemoryStore traffic or receipt handler until `Platform/Roblox/PlaceConfig` lists the place | [[PLATFORM_AND_META_SERVICES]] §13 |
| **Ranked teleport failures are excused** | A player whose teleport to a Ranked match fails before arrival is excused (no abandon, no result) and may requeue at once | [[PLATFORM_AND_META_SERVICES]] §13 |
| **Only Ranked auto-reconnects** | Ranked publishes reconnect pointers the Router follows; Casual and Custom keep the slot in the match but never pull a rejoining player back | [[PLATFORM_AND_META_SERVICES]] §6 |
| **Attack unlocks are Mastery plus Coins** | No Robux, Premium, group or promo path to an attack; earned attacks need the Mastery level and the Coin price | [[PLATFORM_AND_META_SERVICES]] §14 |
| **Playtime counts active official match time (2026-10-13)** | Playtime milestones count only the played seconds of official match entries that earned rewards, credited once per match at settlement and scaled by engagement; Hub presence, AFK (even with an anti-AFK jiggler), passive play and Customs add nothing. Supersedes "Playtime needs server-observed activity" (presence ticks), keeping its rule that clients never report playtime | [[ECONOMY]] §9.2 |
| **One production economy, tagged (2026-10-13)** | Every earning/spending number lives in `src/shared/Economy` with a status (LOCKED / BASELINE CANDIDATE / TUNABLE / PLACEHOLDER / EXPERIMENTAL) and a versioned `EconomyConfig`; simulations swap values only inside their own bundle | [[ECONOMY]] §2 |
| **Match rewards scale with time played and engagement (2026-10-13)** | Participation pay = base × share of the match played × engagement from distinct, capped actions; hits count once; placement on a 16-slot relative curve | [[ECONOMY]] §5 |
| **Coin spending is one transaction (2026-10-13)** | `Meta/CoinSpend`: validate everything, grant, then debit; one ledger key per purchase; no Coin products while Robux-for-Coins is unresolved | [[ECONOMY]] §11.2 |
| **Live economy levers are bounded scales (2026-10-13)** | Only `economy.xpScale` / `coinScale` (0.5–1.5) and `passXpScale` (0.5–2), combined with event bonuses and clamped to 0.5–2, on official match rewards; never RP, never per player | [[ECONOMY]] §15 |
| **Slow Ranked loaders keep their slot** | A player still loading when a Ranked match starts has the reconnect window to arrive before counting as a no-show | [[PLATFORM_AND_META_SERVICES]] §6 |
| **In-house session-locked persistence (2026-10-13)** | ProfileStore semantics (lease, release request, hand-over, stale takeover, inbox) built in-house behind `ProfileService`; no external dependency; only `UpdateAsync`; Studio and unconfigured places use memory | [[PERSISTENCE]] §1 |
| **TextChatService everywhere (2026-10-14)** | Every place sets `TextChatService.ChatVersion = TextChatService` in its Rojo project; no legacy chat. Developer commands are server-side TextChatCommands answered only to allow-listed developers | [[PLACE_AND_MATCH_ARCHITECTURE]] §1 |
| **Figma before production UI** | No final GUI in Studio before the Figma screen is approved | [[FIGMA_UX_MAP]] |

New decisions are recorded in their canonical doc first, then indexed here.
