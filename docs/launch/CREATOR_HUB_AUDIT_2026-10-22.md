# Creator Hub audit (2026-10-22)

## Current setting verification — blocker-fix pass

**VR: OFF for launch in DEV and production.** Production was already unchecked when reopened;
DEV VR was unchecked and saved in this pass, then both settings pages were reloaded and read back.
Final device lists show Desktop, Mobile, Tablet and Console checked in both universes. No other
Creator Hub setting was deliberately changed. Both experiences remain **Private**. No fee,
Robux, real money or purchase. The owner will deploy prepared `.5` (`d260b035`) manually;
deployment and new Player smoke remain pending. See [handoff](PRIVATE_CANDIDATE_2026-10-22_5.md).

## Original read-only inspection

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
| 1 | **VR OFF for launch in DEV and production**, reloaded and verified in the blocker-fix pass | Complete; no VR launch support claimed |
| 2 | **Cross-server chat** is ON | Confirm it is wanted |
| 3 | The chat **Quick Words** category shows a Draft marker | Publish or remove the draft |
| 4 | Five detail-page thumbnails and three active Home thumbnails exist; the first inspected alt text is blank; no video | Missing alt text / additional feature art is optional polish; no upload needed to establish thumbnail presence |
| 5 | **Genre** is locked until 2026-11-20 | Wait, then set it |
| 6 | **Under-16 audience**: reaching it needs 250 engaged players or a 1,000 Robux refundable fee (not paid) | Owner decision; no Robux spent |
| 7 | **Maturity questionnaire**: the individual answers cannot be viewed without Restart | Leave as is unless content changes |
| 8 | **Going public**: the control is Manage audience → Release publicly on Roblox → Continue | Press only at the owner's launch; NOT pressed |
| 9 | **At the public launch**, set live config `firstNight.launchAt`: it starts First Night's 60 days and opens `MIDNIGHTMAIL` ([PROMO_CODES](../platform/PROMO_CODES.md)) | Same moment as #8 |

## Prepared, not activated

The Public control in finding 8 remains unpressed. Publish and smoke-test the fixed .5 candidate
before targeted re-audit; the live .4 code still contains the two audited blockers. Season 1 keeps
running while Private. First Night's 60-day countdown remains unset (`launchAt = 0`); private
testers can already earn its free identity reward. The Christmas event is not started.
