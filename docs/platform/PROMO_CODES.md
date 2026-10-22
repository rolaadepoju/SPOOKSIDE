# Promo codes

Players redeem codes from **Rewards → Codes** (a door at the bottom of the Rewards book). The panel
sends only the typed text; the server decides everything else.

## Launch code

| Field | Value |
|---|---|
| Code | `MIDNIGHTMAIL` (case-insensitive; spaces around it are trimmed) |
| Reward | 300 Coins, once per account (ledger key `promo:midnight_mail_launch`) |
| Opens | the public launch: live config `firstNight.launchAt` (the same moment First Night uses). While it is 0 the code answers **Not active yet** |
| Closes | end of Season 1, 2026-12-01T16:00:00Z (1 Dec 2026, 10:00 CST); after that **Expired** |
| DEV universe | the launch condition is waived (environment `private-dev`) so the code can be tested before launch; the end date still applies |
| Decision | owner, 2026-10-21 ([DECISION_LOG](../decisions/DECISION_LOG.md)); the reward may not rise above 300 Coins without owner approval |

## How it works

- `src/server/Platform/PromoCampaigns.luau` (server only) builds the campaign list from live config at
  server start and after each live-config reload. No code, reward or date replicates to clients.
  `Entitlements/PromoRewards.CAMPAIGNS` (shared) stays empty.
- `reward.promo` (strict `promo` rate bucket: burst 3, 5 per minute) → `PromoRewards.redeem` →
  `RewardHandlers.claim`: one atomic profile update, committed before the answer. The ledger entry
  makes a second redemption, a rejoin or another server answer **Already redeemed**.
- Answers (`UX/PromoCodeView`): Redeemed (with the reward the server granted), Already redeemed,
  Invalid code, Expired, Not active yet, Try again (rate limit or profile not ready).
- Flag `promoRewards` ships on (`Flags/FeatureFlags`).

## Analytics

Low-cardinality events with `userId` and `kind` only: `promo_open`, `promo_attempt`,
`promo_success`, `promo_invalid`, `promo_already_redeemed`, `promo_not_active`, `promo_expired`,
`promo_failed`. `kind` is the controlled id (`midnight_mail_launch`) for a known code and `unknown`
otherwise. The typed text never reaches analytics or logs.

## Verification

- Specs: `tests/PromoCodes.spec.luau` (9 cases: shipped flag and valid list; not active before launch;
  +300 once with case and spacing; rejoin keeps the redemption; expired after the end; DEV before
  launch; unknown text never in analytics; list is server-only; panel answers).
- DEV Player (earlier build of the 2026-10-22 polish pass, seen on screen, no file saved): Redeemed
  "+300 Coins" (wallet 1,280 → 1,580); a repeat → Already redeemed; `WRONGCODE1` → Invalid code; Enter
  submits.
- Production Player on `894b982b`: **Not active yet**, wallet unchanged at 210
  ([evidence](../testing/evidence/final-polish-2026-10-22/prod-codes-not-active-yet.jpg)). The owner's
  one-time production redemption was deliberately not burned.
- NOT VERIFIED: a production redemption after the public launch (it opens when `launchAt` is set).

## Adding a code

Add a campaign to `PromoCampaigns.build` with its own ledger key, an `ANALYTICS_IDS` entry and a
spec; rewards stay cosmetic or modest Coins/XP (`RewardClaim.problems` refuses attacks, RP and
multipliers). Record the reward in [ECONOMY](../architecture/ECONOMY.md) §9.8.
