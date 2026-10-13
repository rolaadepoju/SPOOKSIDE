# Team-mode HUD, presentation, audio and accessibility requirements

**Information requirements, not visual design.** Figma is the source of truth for every production screen ([[FIGMA_UX_MAP]]). This page tells the Figma pass *what each mode's HUD must answer*, in what priority, on which platform, and which audio and accessibility rules apply. Rules: [[CAPTURE_DESIGN]], [[HOARD_DESIGN]], [[TEAM_MODE_SHARED_RULES]]. Back to [[TEAM_MODES]].

All entries are BASELINE CANDIDATE unless tagged otherwise.

## 1. Principles

1. **Answer the question the player has right now.** Show nothing else. No kill feed, no damage numbers, no XP popups during Live.
2. **The world carries the state first, the HUD confirms it.** The pumpkin itself shows Jostle cracks and its Candle; the hoard pile shows its size; the Hearth glows. The HUD is the summary.
3. **Never hue alone.** Every team or state cue has a **symbol or shape** plus colour, and a text or subtitle equivalent for every meaningful sound ([[CROSS_PLATFORM_REQUIREMENTS]] §4, §6).
4. **Midnight Paper & Ink**, the Crooked & Candlelit language. No giant esports overlays, no neon, no simulator clutter. Saturated orange is reserved for the pumpkin object itself.
5. **Safe areas.** Nothing overlaps Roblox's built-in UI (chat top-left, the Roblox menu), notches or TV overscan.
6. **Presentation never decides gameplay.** HUD elements read the server's semantic events and replicated state ([[TEAM_MODE_SHARED_RULES]] §16). A missed event can never desync gameplay; the next state snapshot corrects the HUD.

## 2. Shared vocabulary of glyphs

These are shape-first state glyphs, used on the HUD and on world markers. The final art comes from Figma.

| Meaning | Glyph concept | Notes |
|---|---|---|
| Pumpkin home | pumpkin on a little stand | Capture |
| Rearming (locked) | the stand with a small padlock tick | counts as home |
| Carried by an enemy | a pumpkin in a grasping hand | plus the carrier's kit tag |
| Loose | a pumpkin with a bounce mark | |
| Returning | a wisp arrow curling home | |
| Candle | a ring around the pumpkin glyph that depletes clockwise | the number appears only in the last 10 s |
| Hoard count | the team symbol plus a numeral | Hoard |
| Being raided | a small "out" chip with a count ("1 out") | Hoard |
| Crown Lantern | a floating lantern over the leader | world plus HUD |
| Ally / enemy | rounded tag / pointed tag | independent of the kit |
| Team kit | symbol (crescent, leaf, wing, key) plus pattern plus colour | [[TEAM_MODE_SHARED_RULES]] §3.1 |

## 3. Capture HUD

### 3.1 What it must answer

| Question | Element | Priority |
|---|---|---|
| Who's winning, and how much time is left? | **Score plate:** both kit symbols, captures (out of 3 as pips), the clock. During Last Stand or Sudden Death the clock becomes the **state plate**. | P1 |
| Where is **my** pumpkin, and is it safe? | **Pumpkin state pair** (my side / their side): state glyph, Candle ring when away. **World marker** on my pumpkin, visible through walls. | P1 |
| Where is **their** pumpkin? | Same pair (their side) plus a world marker | P1 |
| Am I carrying? Am I about to fumble? | **Carrier state:** a carry halo under my character, the Jostle crack on the carried pumpkin (world), and a small carry chip on the HUD. No numeric meter. | P1 (only while carrying) |
| Can my team score right now? | **Home requirement:** a lock icon on my Hearth's marker and on my side of the pair while my pumpkin is away. When I'm a pending carrier, the prompt says why. | P1 (contextual) |
| Is it overtime, and why? | **State plate:** "SUDDEN DEATH: next capture wins · home rule off" or "LAST STAND: Moon's pumpkin is still out", with role text for my team | P1 (when active) |
| Which team am I on? | My kit symbol on the score plate (my side always left), ally tags over teammates, my kit banner during the Huddle and the join overlay | P1 |
| What should I do right here? | **Contextual prompt** (one at a time) near the action button area | P2 |
| What just happened? | **Objective feed:** at most 2 lines, 3 s each, objective events only ("Bone stole your pumpkin", "Moon captured · 2–1", "Your pumpkin is home") | P3 |

### 3.2 Contextual prompts (copy is PLACEHOLDER; final copy via the UX copy pass)

| Situation | Prompt |
|---|---|
| Near the enemy stand, can steal | "Grab: Steal" |
| Near the enemy stand, rearming | "Locked: 2" (countdown) |
| Near my loose pumpkin | "Grab: Send it home" |
| Near the enemy's loose pumpkin | "Grab: Take it" |
| Carrying | "Throw: Pass · Hold to charge" (shown for the first 3 carries a session, then hidden) |
| Pending in my Hearth | "Your pumpkin is gone. Hold here until it's back, or go get it." |
| My pumpkin stolen (not carrying) | "Your pumpkin was stolen!" plus a direction arrow to the carrier |

### 3.3 Overtime and Last Stand states

The plate replaces the clock and must be readable without colour or sound:

- A bell icon.
- A **state word** in large type: "SUDDEN DEATH" or "LAST STAND".
- One rule line.
- One role line for my team.
- A remaining-time bar (the 120 s or 30 s cap).

Subtitles carry the same text.

## 4. Hoard HUD

| Question | Element | Priority |
|---|---|---|
| Where do we stand? | **Standings strip:** four rows (symbol, Hoard count, "N out" chip), sorted live; my row highlighted with a shape marker (not just a tint); the Crown Lantern beside the leader (beside each tied leader) | P1 |
| How much is in each hoard? | The counts in the strip. World: pile tiers and the Crown Lantern. | P1 |
| How long is left, and what phase is it? | **Clock plus phase label** (Dusk, Night, Witching Hour); Sudden Harvest replaces the clock | P1 |
| Where is the next harvest, and when? | **Next-harvest timer** plus wave markers that appear at the 5 s telegraph (world markers at the sprouting points), plus a count of loose pumpkins ("6 loose") | P2 |
| What am I carrying? | **Carry chip:** a neutral pumpkin or a "stolen from Moth" pumpkin (symbol); the Jostle crack on the pumpkin in the world | P1 (while carrying) |
| Is my hoard being raided? | "Being raided!" plus a direction marker, the "1 out" chip on my row, and markers on my team's stolen pumpkins | P1 |
| Can I steal or deposit here? | Contextual prompt: "Grab: Raid" / "Sealed" (at or below the floor) / "Sealed for a moment" (interval) / "Bank it!" (auto deposit; the prompt confirms it) / "Grab: Bring it back" (my stolen pumpkin) | P2 |
| Is it the final minute? | Witching Hour state: the phase label changes, the standings strip enlarges, the bell plus subtitle "Witching Hour: last harvest!" | P1 (final minute) |
| Did the lead change? | A brief banner "MOTH TAKES THE LEAD" (2 s), the row slides, the Crown Lantern moves in the world | P2 |

## 5. World-space indicators (both modes)

| Indicator | Rule |
|---|---|
| Pumpkin markers | Every pumpkin that matters (Capture: both; Hoard: carried, loose and wave pumpkins) has a through-wall marker with an **owner symbol** and a **state glyph**. Distance-scaled, clamped to the screen edge with an arrow when off-screen. |
| Carrier | A ring under the carrier in their kit pattern, plus the pumpkin itself (orange, reserved) |
| Jostle | A visible crack and wobble on the carried pumpkin at one Jostle, healed when it expires. The fumble pop is a distinct shape burst. |
| Candle | Wax burning down on the stolen pumpkin, guttering at 10 s (flicker ≤ 3 Hz) |
| Hearth circle / hoard maw | A ground decal in the team pattern. The Hearth circle shows a **lock** when the home rule blocks capture. |
| Crown Lantern | A floating lantern over the leading hoard, visible map-wide |
| Teammates and enemies | Rounded tag (ally) or pointed tag (enemy) over heads within range; the team symbol on the tag |

**Quality tiers:** team indicators, pumpkin markers, Jostle cracks, the Candle, Hearth and maw decals and the Crown Lantern **never reduce**. Decorative trails, sparkles and pile detail reduce first ([[CROSS_PLATFORM_REQUIREMENTS]] §5).

## 6. Platform information priority

| Priority | Desktop (KB/M) | Mobile / tablet | Console / TV |
|---|---|---|---|
| **P1 always** | Score or standings plate top-centre; pumpkin state pair or my row; clock or state plate | The same, compact: score plate top-centre at minimum size; pumpkin pair as two glyphs; standings collapse to **my row plus the leader** (tap to expand, never needed to play) | The same as desktop at TV-safe sizes and margins; larger glyphs |
| **P1 contextual** | Carry chip, home lock, "being raided" alert, overtime plate | The same; alerts sit above the thumb zones, never under the action buttons | The same |
| **P2** | Contextual prompt near the bottom centre; next-harvest timer | The prompt sits **above the Grab button** (it names the action on that button); the next-harvest timer goes beside the clock | The prompt shows the controller glyph for Grab |
| **P3** | Objective feed (2 lines) | **Hidden by default** on phones (the world markers and alerts already carry it) | Shown, 2 lines |
| Never | Kill feed, damage numbers, per-player score popups during Live, minimap | same | same |

- **Mobile:** the touch layout keeps the five action buttons ([[CROSS_PLATFORM_REQUIREMENTS]] §2). No HUD element sits in the thumb arcs. P1 text uses the design-system minimum, never smaller.
- **Console:** all of it reads at couch distance. Nothing on the HUD needs a cursor. The Team Huddle and join overlay are focus-navigable.

## 7. Presentation overlays (non-HUD)

| Overlay | When | Rule |
|---|---|---|
| Mode card | Intro | Mode name plus a 1-line rule ("Steal theirs. Bring it home. Keep yours." / "Harvest. Hoard. Raid.") |
| Side reveal | End of the intro | Personal "DEFEND" or "STEAL" (Capture) and "YOURS" (Hoard) glyphs; cuts under Reduced Camera Motion |
| Team Huddle | Loadout | My team's cards (monster, attack, ready), my kit banner; focus-navigable |
| Join overlay | Join in progress | The existing `JoinInProgressOverlay` plus team kit, score or standings, time, objective summary |
| Capture / lead-change banners | Live | Top-centre, ≤ 2 s, non-blocking, no camera takeover |
| Outro | Ending | Map end event, Top 3 (the winning team's top 3), scoreboard grouped by team, rewards. A draw or shared win shows both banners. |

## 8. Audio event requirements (events, not assets)

- **Every sound below has a visual equivalent** (the right-hand column). No critical information is carried by audio alone.
- Team-relative variants exist so "ours" and "theirs" sound different.
- Categories follow the existing settings: SFX, Music, Voice/UI, Ambience.

| Event | Who hears it | Character (direction for the sound pass) | Category | Visual equivalent |
|---|---|---|---|---|
| Steal: my pumpkin (Capture) or my hoard (Hoard) | Owners: 2D alarm; everyone else: 3D at the stand or maw | Owners: a cracked bell and a hollow knock. Others: a wooden creak. | SFX | Alert text, direction arrow, state glyph |
| Pickup or catch | 3D at the pumpkin | A soft "thup"; a catch adds a little chime | SFX | Carry ring |
| Pass thrown | 3D | A whoosh scaled by charge | SFX | Wisp trail |
| Jostle | 3D at the carrier, louder for the carrier | A dry crack | SFX | Crack on the pumpkin |
| Fumble | 3D | A pop plus a rattle, distinct from the Jostle | SFX | Pop burst, loose glyph |
| Return (grab or auto) | Owners: 2D reassuring chime; attackers: 2D "denied" pluck; 3D wisp hum | warm vs muted | SFX | Wisp trail, returning glyph |
| Capture | Scoring team: 2D triumphant sting; other team: 2D low drum; 3D lantern roar at the Hearth | short, ≤ 2 s | SFX + Music sting | Banner, score pip, Hearth flare |
| Pending capture | The carrier: a soft held tone | patience, not alarm | SFX | Prompt plus lock on the circle |
| Candle warning (10 s) | Both teams: 3D guttering hiss; owners also a 2D tick | a slow tick (no faster than 2 per second) | SFX | Guttering visual plus number |
| Deposit (Hoard) | Depositing team: 2D "thock" plus coin-free chime; 3D at the maw | satisfying, short | SFX | Pile grows, count ticks |
| Lob-in | The thrower: a personal flourish | swish plus thock | SFX | "Lob!" text |
| Raid completed against us | Victims: 2D crack | short | SFX | Row ticks down |
| Lead change | Everyone: 2D, varied for "we lead" vs "they lead" | a bell chord | SFX | Banner, Crown Lantern moves |
| Wave telegraph | Everyone: 3D vine creak at the patch plus a 2D cue | an earthy rumble | SFX | World markers, next-harvest timer |
| Witching Hour or overtime start | Everyone: 2D bell toll; music layer change | a single toll, not repeated | Music + SFX | State plate, subtitles |
| Final 10 seconds | Everyone: a ticking clock at ≤ 1 tick per second | calm tension | SFX | The clock enlarges; no flashing |
| Own objective in danger (Capture: enemy carrier near their Hearth with our pumpkin; Hoard: our pile at the floor + 1 while being raided) | Owners: 2D heartbeat-like low pulse | low, not shrill | SFX | Direction arrow plus state glyph |

Subtitle and cue text: every row above that isn't purely ambient has a short cue-text line when Subtitles / cue text is on.

## 9. Accessibility

| Requirement | Rule |
|---|---|
| Team colour redundancy | Every team cue has kit symbol + pattern + colour. Ally and enemy tags differ in shape. A FUTURE "Relative team colours" option recolours allies to one fixed kit. |
| Symbols | Readable as silhouettes at 24 px. Never colour-filled shapes that only differ by hue. |
| Colour-blind resilience | Capture's kits differ strongly in luminance (Moon dark blue vs Bone cream). The four Hoard kits are validated in Figma with deuteranopia, protanopia and tritanopia simulation; luminance steps between kits are required. |
| Reduced camera motion | Side reveals and banners use cuts and fades. No whip pans or FOV punches on objective beats. |
| Reduced flash | Hearth flares, the lead-change glow and pile shimmer are capped. Nothing flashes above 3 Hz (the existing rule). Ink Snap darkens, it doesn't flash white. |
| Readable overtime | The state plate carries word, rule and role text, independent of colour and sound (§3.3) |
| Controller focus | Team Huddle, join overlay, results and the Custom options are focus-navigable, with visible focus |
| Mobile legibility | P1 text at the design-system minimum; standings collapse to my row plus the leader; prompts above the Grab button |
| Audio independence | Every sound in §8 has a visual equivalent and cue text |
| Haptics | Supplementary only: a pulse on Jostle, fumble and steal-alert when enabled. Never the only signal. |

## 10. Figma work this adds (for [[FIGMA_UX_MAP]] later)

The existing map lists the **Capture HUD** and **Hoard HUD** as FUTURE. This spec adds the information requirements for them, plus:

- Team Huddle (Loadout, team modes)
- the team-mode join overlay
- the Sudden Death, Last Stand and Sudden Harvest state plates
- world-marker and glyph sheets
- team identity kits

Add them to `FIGMA_UX_MAP.md` when the Figma pass is scheduled. This lane doesn't edit the UX map, to avoid colliding with the UX lane.
