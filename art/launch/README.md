# Launch art (Ranked, marketing, progression)

**Status: CANDIDATES, not approved.** Nothing here is uploaded to Roblox, posted or published. Uploading, posting or wiring any of it into the game needs the owner's approval. Style: Crooked & Candlelit ([art bible](../../docs/art/art-bible.md)), UI pieces in Midnight Paper & Ink ([tokens](../../docs/ui/UI_TOKENS_V1.md)).

## What is here

| Folder | Contents |
|---|---|
| `ranked/badges/{32,64,128,512}/` | **SUPERSEDED** ([`ranked/SUPERSEDED.md`](ranked/SUPERSEDED.md)): the old Wick → Crowned candidate ladder. The canonical ladder is in `ranked/v2/`. |
| `ranked/support/` | header ornament (1200/600), placement icon (32–256), promotion flourish (1024/512), progress divider (1024/512), season backdrop (1920×1080, opaque) |
| `ranked/sheets/` | `ladder_sheet.png`, `readability_64px.png` (+ `_x4` nearest-neighbour blow-up), `support_assembled.png` |
| `ranked/source/` | editable SVG per badge (`rank_<id>.svg` full, `_small.svg` for 32/64) and per support piece |
| `progression/{32,64,128,256}/` | account_xp, level_up, daily_challenge, weekly_challenge, first_keep, first_win, mastery_candle, ranked_progress |
| `progression/source/`, `progression/sheets/` | SVGs and the review sheet |
| `marketing/` | `tiktok_cover.png`, `tiktok_endcard.png` (1080×1920); `source/` holds the SVG layouts and the Blender figure layers in `source/renders/` |
| `icon/` | **Sprint 2:** game icon (1024/512) and text-free PFP (1024/400), four concepts, readability sheets; see `icon/README.md` |
| `thumbnails/` | **Sprint 2:** six 1920×1080 Roblox experience thumbnails + contact sheet and small-size checks; see `thumbnails/README.md` |
| `ranked/v2/` | **Sprint 2, canonical:** the game's ladder, Bronze III … Diamond I, Master, Nightmare, Spookside Legend; see `ranked/v2/README.md` |
| `monetization/` | **Sprint 2:** coin pack renders/cards/icons/lineup (real ShopKit meshes), Founder concept art, reusable premium cosmetic frame; see `monetization/README.md` |
| `retention/` | **Sprint 2:** seven reward presentation cards with runtime slots; see `retention/README.md` |
| `source/` | the generators (below; each sprint-2 lane keeps its scripts in `source/<lane>/`) |

## Rebuild

```
node art/launch/source/badges.mjs
node art/launch/source/ranked_support.mjs      # needs the badge SVGs (support sheet)
node art/launch/source/progression.mjs
python art/launch/source/blender/render_marketing.py all   # bpy 5.2 (pip install bpy); Cycles CPU, ~6 min
node art/launch/source/marketing.mjs
```

The Node scripts render SVG through the pre-installed Chromium (Playwright). Everything is seeded, so a rebuild is byte-stable. Lettering reuses the brand alphabet straight from `tools/ui-art/lettering.mjs` (plus `?`, `.` and `,`, which the brand file lacks). The marketing figures are the game's real meshes and actions via `tools/blender/marketing/build_launch_art.py` helpers; the logo is `assets/ui/lettering/logo_spookside.png`, unchanged.

## Design notes

- **Rank ladder:** one family (ink edge, dropped ink plate, rim band, carved inner line, one motif). The silhouette changes by tier family so the ladder reads without colour: round token (Unranked, Wick, Ember), cut-card (Lantern, Moonlit), star seal (Hexed), manor crest (Haunted), crowned crest (Crowned). No shields, wings, laurels or metal shine. 32/64 px use a simplified drawing (no grain, drips, sparks or thin lines).
- **Rank ladder SUPERSEDED (2026-10-18):** the owner confirmed the game's own ladder (Bronze III … Diamond I, Master, Nightmare, Spookside Legend). The Wick → Crowned badges stay for history only; see `ranked/SUPERSEDED.md` and `ranked/v2/`.
- **Progression icons** are full-colour economy-style art (not tintable), sitting apart from the tintable line icons. The XP tag matches `assets/ui/rewards/reward_xp_icon.png`; Level is the hex ink badge from `REWARDS_PRESENTATION_V1.md`.
- **Marketing:** the Hero Pumpkin is in its Hot Lit Fuse state (orange is fine outside gameplay, art bible §5). Monsters: Werewolf (Pounce), Witch (Hex Gust), Ghost (Idle), Vampire (Ready), each on a frame of its real action. Key art only, no gameplay is depicted. Painted background, moon, rooftops and the glow pool are render-only additions.

## Known limits

- The Hero Pumpkin v2 has no carved face, so neither piece shows one (faithful to the game asset).
- The cover's painted rooftops are mostly hidden by the crowd; the moon carries the depth.
- A `1` digit is hand-drawn in the progression icons because the brand alphabet has no digits yet.
- Not checked on a phone, in TikTok's own preview or in Studio.
