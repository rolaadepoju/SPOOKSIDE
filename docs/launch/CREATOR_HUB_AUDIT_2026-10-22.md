# Creator Hub audit (2026-10-22)

A read-only inspection of the Creator Hub settings of both experiences before the public launch.
**Nothing was changed** in either experience, no fee was paid and no Robux or real money was spent.
Both universes were Private before and after (universe API: `privacyType = Private`,
`isActive = false`).

| Experience | Universe | Start place |
|---|---|---|
| Production "🎃 [SEASON 1] SPOOKSIDE" (RolaWorks) | 10771775715 | 101237011794976 |
| DEV "SPOOKSIDE DEV - Platform Test" | 10770745836 | 102083241386412 |

## Reviewed

Production in depth, DEV more briefly. Areas: identity and description, maturity
questionnaire, paid random items (crates) and their policy, monetization (Game Passes, Developer
Products, prices), badges, secrets and HTTP, API and security settings, places, playable devices,
chat and voice, localization, analytics.

- **Description** (production): Season 1 Midnight Mail, "Ends Dec 1 at 10 AM CST", 10 monsters,
  Mastery, Ranked, the RolaWorks +10% Coins and Premium +10% Account XP benefits and "No
  pay-to-win" (read back through the public places API on 2026-10-22).
- **Monetization**: Creator Hub prices match the canonical prices in `src/shared/Economy/`; the
  Creator Hub figures shown to the owner include the viewer's 10% Premium discount.
- **Secrets**: `SPOOKSIDEWEBHOOK` present in each universe (value not displayed or recorded); HTTP
  requests stay as configured (feedback delivery verified on 2026-10-22).
- Areas not listed under Findings: reviewed, nothing to flag.

## Findings for the owner (none blocks a private build)

| # | Finding | Owner action |
|---|---|---|
| 1 | **VR** is ticked in playable devices; SPOOKSIDE has never been checked in VR | Untick VR, or accept it as untested |
| 2 | **Cross-server chat** is ON | Confirm it is wanted |
| 3 | The chat **Quick Words** category shows a Draft marker | Publish or remove the draft |
| 4 | **Thumbnails** have no Season 1, Capture or Last Train art; no alt texts; no video | Add art when ready |
| 5 | **Genre** is locked until 2026-11-20 | Wait, then set it |
| 6 | **Under-16 audience**: reaching it needs 250 engaged players or a 1,000 Robux refundable fee (not paid) | Owner decision; no Robux spent |
| 7 | **Maturity questionnaire**: the individual answers cannot be viewed without Restart | Leave as is unless content changes |
| 8 | **Going public**: the control is Manage audience → Release publicly on Roblox → Continue | Press only at the owner's launch; NOT pressed |
| 9 | **At the public launch**, set live config `firstNight.launchAt`: it starts First Night's 60 days and opens `MIDNIGHTMAIL` ([PROMO_CODES](../platform/PROMO_CODES.md)) | Same moment as #8 |

## Prepared, not activated

Public release is ready to be pressed from the control in finding 8. It was not pressed and must
not be until the owner decides. Season 1 keeps running while Private; First Night and the Christmas
event are not started.
