# Pumpkin and social cosmetics

Pumpkin skins, emotes, victory poses, titles, banners, stamps and podium effects: rules, catalog direction and concept briefs. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Framework: [[COSMETIC_SYSTEM_PLAN]]. Results presentation: [[PRESENTATION_ARCHITECTURE]] §4–6.

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED. Concepts are BASELINE CANDIDATE; names PLACEHOLDER.

## 1. Pumpkin skins

The pumpkin is the objective, the game's icon and the most-watched object in every match. A pumpkin skin is account-wide and roster-independent, which makes it one of the best sinks SPOOKSIDE has, and the most dangerous cosmetic for readability.

### 1.1 Who sees your pumpkin skin? (DECIDED 2026-10-20: Option A, viewer's own)

Implemented (v1): the server publishes each player's owned, equipped, finished skin and each client shows only its own on the shared objective, falling back to the default pumpkin; see [[pumpkin-skins]] and `Shared/Pumpkin/PumpkinSkins`. Podium and profile-card display are still to do.

Keep the Pumpkin has **one shared objective**. Whose skin does it wear?

| Option | What happens | Readability | Social value | Cost |
|---|---|---|---|---|
| **A. Viewer's own (recommended for EA)** | Each player sees the objective in their own equipped skin, all match | Best: the objective never changes look mid-match for anyone | Low in-match (others don't see it); high on the podium (below) | Client-only swap |
| B. Carrier's skin | The objective wears the current carrier's skin; a loose pumpkin shows the default | The objective's look changes on every steal, the most important read in the game | High | Needs a fast, clean swap on every possession change |
| C. Match-wide pick (host, leader) | One skin per match | Stable | Arbitrary; most players never see theirs | Low |

**Recommendation:** Option A at EA, plus two places where everyone sees your choice:

1. **Top 3 podium:** each podium player's own pumpkin skin sits on their plinth as a trophy; the *Pumpkin Hoist* victory pose lifts it overhead.
2. **Locker and profile card:** your pumpkin sits on your player card.

Option B is a post-EA experiment only if a 16-player readability test shows steals stay readable through the swap (it would need the loose pumpkin to always show the default, so "default-looking = up for grabs" stays a rule). Team modes (Capture's home pumpkins) are a separate decision when those modes are built.

### 1.2 Pumpkin skin rules (BASELINE CANDIDATE on LOCKED colour rules)

| Must | Why |
|---|---|
| Carved openings glow in the objective's orange; the Lit Fuse glow and its orange→red ramp are untouched and smooth | The glow *is* the objective read (art bible §5, rig contract §11) |
| Squat round pumpkin silhouette within about ±10% of the default's bounds; stem and accessories ≤ about 15% of the height (PLACEHOLDER numbers, set from the real pumpkin mesh) | Approximate gameplay silhouette; a carried pumpkin must still sit in the carry volume |
| Fuse anchor at the same place; stem restyles never hide it | Fuse readability |
| Nothing on or around the stem that reads as a wick, candle, lamp or flame, and no numbers or text near it | The stem is where the Lit Fuse lives; a second "flame" or a number there reads as fuse or countdown information |
| Carry beacon, curl tether, loose-state ground marker and pickup prompt untouched | Recognizable pickup state |
| Never look like the map's muted, unlit decor pumpkins (the Crooked Suburb kit keeps decor pumpkins muted and non-glowing) | Decor must never be confused with the objective |
| No element that suggests a timer (clock faces, hourglasses, countdown numbers) | Would be read as fuse information |
| Mid-to-dark shell values, or pale shells with a dark carved rim | Keeps the glow contrast |
| One material on a shared pumpkin atlas where possible ([[ASSET_PRODUCTION_BACKLOG]] §5) | Memory and draw calls |
| Preview as carried, loose and in Lit Fuse in the Locker | Players buy what they will see |

### 1.3 Catalog direction

| Pumpkin skin | Concept | Source | Window |
|---|---|---|---|
| **Tallow Pumpkin** | wax-dripped shell with frozen drips running down from the shoulders; a plain waxy stem, no wicks or candles | Coin shop (Medium) | EA |
| **Patchwork Pumpkin** | stitched quilt-fabric shell, button stem, darned seams | Coin shop | EA |
| **Hallows' Lantern** | the classic crooked-grin jack with deeper carving and a tall stem that ends in a Curl | Hallows' Eve event shop (returns yearly) | Preseason (Halloween 2026) |
| **Porchlight Pumpkin** | carved like a little lit house (windows and a round door, glowing with the objective's own light), a brass letterbox slot, a woven welcome-mat band around the base; the stem untouched | RolaWorks group reward (recommended, [[PREMIUM_AND_GROUP_REWARDS]]) | Preseason |
| **Inkwell Pumpkin** | ink-black shell with bone-cream line art, an ink-drip stem | Coin shop | Preseason (full plan) |
| **Wax-Sealed Pumpkin** | twine-wrapped, a plum wax seal on the front | S1 pass premium tier 5 | S1 |
| **Parcel Pumpkin** | brown-paper wrapped, string bow, stamped "THIS SIDE BOO" | S1 pass free tier 12 | S1 |
| **Dead Letter Pumpkin** | envelope-paper shell with a crooked address, a quill stem | S1 pass premium tier 37 | S1 |
| **Season Seal Pumpkin** | ink-black shell carved with the season sigil, gilt rim | Ranked, Diamond and above ([[RANKED_REWARD_PLAN]]) | S1 |
| **Hoarfrost Pumpkin** | frosted shell, icicle-curl stem, warm glow inside | Longest Night event shop | S1 |
| **Old Keeper** | a worn, moss-patched, much-loved pumpkin | Milestone: long career possession time | S1 (full plan) |
| **Bone China Pumpkin** | glazed porcelain, gold-mended cracks | Prestige shop line | S2+ |
| **Moth Moon Pumpkin** | moth-fuzz shell, a moth perched on the stem | Moth Moon event | Spring |
| **Fairground Pumpkin** | painted ring-toss stripes, a prize ribbon | Firefly Fair event | Summer |

Rejected: turnip or gourd shapes that leave the round silhouette, glass or see-through pumpkins (hide the glow read), skull-shaped pumpkins (reads as a different object), clock-face pumpkins (timer read).

## 2. Emotes

### 2.1 Rules (BASELINE CANDIDATE)

- **Length:** 1.5–3 s; loops end by 6 s or on any input. No long forced loops.
- **Where:** Hub, pre-match, results, and in a live match only while not carrying and not ragdolled; any movement or action input cancels it.
- **No attack look-alikes in live matches:** an emote that mimics an attack's read (the Skeleton's *Lose Your Head* looks like Rattle Apart) is Hub, pre-match and results only.
- **Never gameplay:** emotes play on the client skin; the gameplay body, hitbox and timing are unaffected.
- **Audio:** ≤ 1 s, its own audio category, mutable per player, rate-limited (PLACEHOLDER: one emote sound per 8 s per player).
- **Rate limit:** server-validated cooldown (PLACEHOLDER: 2 s between emotes).
- **No harassment tools:** no emote aimed at a specific player, no emote that repeats on a downed player, no gestures that read as rude in common cultures, nothing that covers the screen.
- **No screen-obscuring effects:** an emote's VFX stays inside the character's soft envelope.
- **Slots:** four (`Emote:1–4`, existing runtime).

### 2.2 Universal vs signature (BASELINE CANDIDATE)

- **Universal emotes** work on every monster. Each needs a version per monster (base clip plus a per-monster pass), so the cost grows with the roster ([[ASSET_PRODUCTION_BACKLOG]] §3). Cap: about two a season once the roster passes eight.
- **Signature emotes** belong to one monster and show its personality. Cheaper per item; ideal for Mastery 5 and the shop.

### 2.3 Concept briefs

| Emote | Type | Category | Beat | Source |
|---|---|---|---|---|
| **Lantern Swing** | universal | celebration | pulls out a small lantern and swings it in a slow crooked arc | Coin shop |
| **Moon Bow** | universal | celebration | a deep, over-formal bow to the moon | Coin shop |
| **Boo!** | universal | spooky gag | ducks, pops up at the camera with a short "boo" (≤ 0.6 s audio) | Coin shop |
| **Shoo, Shoo** | universal | mild taunt | flicks the air like shooing a cat | Coin shop |
| **Big Yawn** | universal | mild taunt | an enormous bored yawn, a little stretch | Coin shop |
| **Porch Wave** | universal | team / social | a friendly two-handed wave | group-reward candidate |
| **Point the Way** | universal | team interaction | points firmly in a direction with a nod (useful in team modes) | Coin shop, team-mode launch |
| **Lick and Stamp** | universal | celebration | licks a stamp and slaps it on the air; a 2D stamp mark pops and fades | S1 pass premium |
| **Special Delivery** | universal | social | presents an envelope forward with a bow | S1 pass free |
| **Return to Sender** | universal | mild taunt | flicks an envelope away over the shoulder | S1 pass premium (full plan) |
| **Ear Scratch** | Werewolf | personality | scratches behind an ear with a hind leg, gets carried away | Mastery 5 |
| **Tail Chase** | Werewolf | gag | chases its own tail one lap, gets dizzy | Coin shop |
| **Hat Trick** | Witch | personality | the hat lifts on its own, something peeks out, the hat slams down | Mastery 5 |
| **Stir the Air** | Witch | personality | the casting hand stirs an invisible cauldron, a curl of smoke rises | Coin shop |
| **Taffy Stretch** | Ghost | personality | stretches tall like pulled taffy and snaps back | Mastery 5 |
| **Peekaboo** | Ghost | gag | hides behind its own tail curl, peeks out | Coin shop |
| **Lose Your Head** | Skeleton | gag | the skull pops off, bounces once, is caught and screwed back on (not in live matches) | Mastery 5 |
| **Rib Xylophone** | Skeleton | personality | plays a short tune on its ribs (≤ 1 s audio) | Coin shop |

Paired emotes (high-fives, hugs) are POST-EA: they need synchronised positioning and a consent prompt.

## 3. Victory poses

Shown in the Top 3 to everyone in the match ([[PRESENTATION_ARCHITECTURE]] §5): never 16 hero animations, 1st strongest. A pose is 2–4 s, ends on a held key pose for the camera, and keeps the face readable.

### 3.1 Defaults (HIGH VALUE, preseason after the Mastery set, joint with the presentation lane)

A custom victory clip is not required at EA ([PROJECT_STATE.md](../../PROJECT_STATE.md): "the victory slot is supported, with no custom clip required"), so these follow the Mastery set (about weeks 5–7 at the assumed capacity) and the generic fallback covers Top 3 until then.

| Monster | Default pose |
|---|---|
| Werewolf | **Moon Howl**: hunches, throws the head back, howls with the tail curled up |
| Witch | **Brim Tip**: the hat tips itself in a bow while the casting hand flourishes |
| Ghost | **Curl Flourish**: spins once and finishes in a tall Curl with a sly grin |
| Skeleton | **Knuckle Flex**: slams fists together, jaw wide, ribs rattling |

### 3.2 Concepts

| Pose | Type | Beat | Source |
|---|---|---|---|
| **Pumpkin Hoist** | universal | lifts the player's own pumpkin skin over the head like a trophy | Coin shop (pairs with pumpkin skins) |
| **Crooked Bow** | universal | a theatrical lopsided bow, one arm sweeping | Coin shop |
| **Pumpkin Throne** | universal | sits on the pumpkin like a throne, legs (or tail) crossed | Coin shop (full plan) |
| **Signed, Sealed** | universal | stamps a giant wax seal onto the podium | S1 pass premium tier 35 |
| **Tail Flag** | Werewolf | the tail curls up like a banner while it stands proud | Mastery 8 |
| **Hat Tower** | Witch | the hat stretches twice as tall for a beat, then flops | Mastery 8 |
| **Taffy Spiral** | Ghost | spirals upward into a tall Curl and hangs there | Mastery 8 |
| **Wrong Way Round** | Skeleton | collapses, reassembles with the skull backwards, fixes it with a shrug | Mastery 8 |

High-rank Ranked presentation is a podium effect, not a pose ([[RANKED_REWARD_PLAN]] §3).

## 4. Titles

### 4.1 Architecture (BASELINE CANDIDATE)

One title slot, shown under the name on the profile card, the Top 3 and the scoreboard. Titles are account-wide text with a Figma type treatment.

| Source | Pattern | Rule |
|---|---|---|
| Mastery (per monster, M2 / M6 / M10) | monster flavour; M10 is the monster's epithet | Never uses "Master" (a Ranked tier name) |
| Ranked (season, Diamond and above) | "S1 Diamond", "S1 Nightmare", "S1 Legend" | The only titles that claim competitive skill |
| Battle Pass | the season's theme | Season exclusive |
| Milestones | what you did a lot of | Count-based; honest about effort, not skill |
| Events | the event's fantasy | Returns yearly |
| Founder / community | First Night, Good Neighbor | Never sold |
| Coin shop | flavour and jokes | Cheap; never implies achievement |

Rules: ≤ 20 characters; no rarity words; no meme slang that dates; no edgy or gore words; nothing that implies skill unless it was earned in Ranked; no titles that mock other players.

### 4.2 Examples

- **Mastery:** Werewolf *Night Prowler* (M2), *Moon-Howler* (M6), *The Hunchback Hunter* (M10). Witch *Hexling*, *Brim Reaper*, *The Hat That Walks*. Ghost *Taffy Thief*, *Sticky Fingers*, *The Taffy Phantom*. Skeleton *Bonehead*, *Rattletrap*, *The Rattle Bruiser*.
- **Ranked:** *S1 Diamond*, *S1 Master*, *S1 Nightmare*, *S1 Legend*.
- **Pass (S1):** *Postmarked*, *Wrong Address*, *First Class*, *Express Post*; free: *Pen Pal*, *Letter Opener*, *Night Post*, *Midnight Mail* (tier 50, every finisher).
- **Milestones:** *Pumpkin Keeper* (career possession hours), *Butterfingers* (forced drops survived, opt-in joke), *Fuse Dancer* (Lit Fuse bursts), *Long Haul* (longest possession), *Regular* (official matches played).
- **Events:** *Lantern Carver* (Hallows' Eve), *Candle Keeper* (Longest Night), *Moth Chaser* (Moth Moon), *Fairgoer* (Firefly Fair).
- **Founder / community:** *First Night* (founder), *Good Neighbor* (group, optional).
- **Shop:** *Porch Goblin*, *Cobble Creeper*, *Night Owl*, *Lamp Lurker*, *Attic Dweller*, *Moon Gazer*, *Crooked Smile*, *Pumpkin Pal*.

## 5. Banners, stamps and the profile card

### 5.1 Direction (BASELINE CANDIDATE, Figma owns the art)

The player card is a crooked cut card in Midnight Paper & Ink: ink-plum ground, bone-cream type, a banner illustration behind the name, three stamp slots, the title, the monster's tarot-style portrait.

**Banner motifs:** torn storybook pages, curled ironwork gates, moon over crooked rooftops, lantern rows, ink spills, crooked chimneys, monster signatures (a paw print, the hat's shadow, a taffy curl, a bone pile), postage sheets and airmail borders for S1.

**Production scope:** one master frame template (2:1, with a thin "strip" crop for the scoreboard row); a banner is one illustration layer on that template. Static by default; only Ranked Nightmare/Legend frames and a few Prestige banners get a subtle loop (candle flicker, a drifting ink Curl), always ≤ 3 Hz with no flashing. One sprite sheet per season keeps uploads and memory low.

### 5.2 Stamps

Postage-style marks (runtime `ProfileBadge`, three slots). A season's pass stamps form one **Stamp Sheet** illustrated as a single artboard and cut into stamps, which keeps 2D cost low and makes the set feel like a collection. Achievement stamps (Mastery sigils, Ranked seals, First Night) carry an "Earned" postmark. Risk to manage: stamp bloat. Keep shop stamps few and good; the Stamp Album groups by season so the Locker never becomes a wall of icons.

## 6. Podium effects

### 6.1 Rules (BASELINE CANDIDATE on LOCKED presentation and accessibility rules)

- 1.5–2.5 s, plays once per Top 3 reveal; 1st plays fully, 2nd and 3rd at reduced scale.
- Stays inside the podium volume or behind the winner; never covers faces, names or titles.
- No white flash, nothing above 3 Hz, no camera shake (Reduced Camera Motion and Reduced Flash honoured).
- Particle budget per effect (PLACEHOLDER: ≤ 60 live particles), drawn from the shared VFX flipbook sheet; LOW quality shows a static or minimal version.
- Not a gameplay effect: never appears during a live match.

### 6.2 Concepts

| Effect | Beat | Source |
|---|---|---|
| **Moth Bloom** | paper moths lift off the plinth in a spiral and scatter into the dark | Coin shop |
| **Candle Ring** | a ring of short candles lights one by one around the winner, then gutters to Curl-shaped smoke | Coin shop |
| **Ink Curl** | ink spills from the plinth edge and curls up behind the winner into the Curl motif | Coin shop |
| **Paper Moonrise** | a cut-paper moon rises on a visible string behind the winner, a soft rim light follows | Coin shop |
| **Crooked Spotlight** | a leaning streetlamp creaks into frame and spotlights the winner in warm light | Coin shop |
| **Leaf Twirl** | a spiral of plum and amber leaves | Hallows' Eve / autumn |
| **Bat Garland** | a paper-cut bat garland unfolds across the top of the podium | Coin shop |
| **Moth Mail** | letters and paper moths flutter up and away | S1 pass premium tier 20 |
| **Wax Press** | a giant wax seal presses down on the plinth and cracks into petals (no shake) | Ranked Platinum, per season sigil |
| **Carved Plinth** | the plinth rises as carved storybook stone with the winner's monster sigil | Ranked Master (recurring) |
| **Nightmare Bloom** | violet-black ink blooms behind the winner, two ember eyes open in it | Ranked Nightmare (recurring) |
| **Legend's Moon** | a huge crooked moon fills the backdrop with the season sigil | Spookside Legend (recurring) |
