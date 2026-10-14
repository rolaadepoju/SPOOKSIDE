# Public launch UI gate V1

**WIP, NOT APPROVED.** What must be visually finished before the **full public release**. There is no public Early Access, so this gate is the only one between a private test and the public. A smaller polished launch beats a big unfinished one: anything not ready is **hidden**, not shipped rough. Back to [00_HOME](../00_HOME.md).

## Hard rules

- No programmer UI, default Roblox buttons, default selection boxes or `TextScaled` body text survives.
- No placeholder icon or button unless it was deliberately styled and approved.
- No "Beta", "Early Access", "WIP", "test" or DEV chrome in any public place (automated check).
- No screen without its loading, empty and error states.
- No unfinished screen is reachable: its nav entry is absent.
- Every approved frame exists in Figma (the source of truth) and its exports are in Roblox.

## Area checklist

| Area | Must be true at launch |
|---|---|
| FTUE | loading, first pick, every lesson prompt, help card: final art, final copy, phone + controller checked |
| Beginner | HUD, Road to Spookside chip, post-match, graduation (full + interrupted + skipped) |
| Hub | PLAY ticket (all 8 Current Game states), slip, nav, chips, toasts; phone top-edge nav; TV focus map |
| Casual | monster select + ready + JIP quick loadout; roster rail built for growth (not a fixed four-card row) |
| Keep HUD | strip, objective line, Lit Fuse stage, action hints, touch layout validated in playtest |
| Results | ending, Top 3, scoreboard (16 rows on 640×360), rewards; every step skippable |
| Rewards | every reward type the server can grant has a tile; nothing displayed that isn't granted |
| Locker | every category that ships has content and empty states; craft classes, no rarity |
| Mastery | shelf, compact candles, level-up moment; rewards match the server plan |
| Challenges | all states incl. expired and monster-specific |
| Profile | public-friendly stats only |
| Settings | the P0 eight, live-applying, saved; read-only state |
| Ranked entry | locked/eligibility screen at minimum; if Ranked isn't public, the nav entry still explains when it opens |
| Errors / loading | every state in [NOTIFICATION_SYSTEM_V1](NOTIFICATION_SYSTEM_V1.md) with human copy |
| Mobile | every reachable screen checked at 844×390 and 640×360; touch targets ≥ 44 pt |
| Controller | every screen has initial focus, back target, no traps (`FocusGraph` passes), glyphs live-swap |
| Accessibility | UI scale 80–140%, Reduced Motion/Flash/Camera Shake honoured, nothing colour-only, contrast table re-run |
| Marketplace | thumbnail + icon for the listing; art only for products actually launching |
| Portraits | approved Blender beauty renders for every monster (current renders show topology and are WIP) |

## Refuse to ship

1. The current runtime Hub (sidebar of identical buttons + stretched PLAY).
2. The three-box podium.
3. Blackletter stamps for gameplay-critical words.
4. A Keep HUD without live scores for you and the leader.
5. Monster cards built from WIP renders with visible topology.
