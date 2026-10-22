# lc-2026-10-22.5 — private deployment handoff

Prepared 2026-10-22. Branch `integration/full-production`; source commit **`d260b035`**.
**PUBLISHED 2026-10-22 (~05:48–06:13Z) to all ten places, both universes Private; Player smoke
intentionally deferred by the owner** ([deploy record](../testing/evidence/deploy/DEPLOY_2026-10-21.md),
last section). Do not describe .5 as smoke-passed. (Originally prepared as not deployed: the owner
then asked for the publish only.)

## Two blocker fixes

1. **Casual turnover:** a departed locked player keeps their historical result seat. Public PLAY
   and the match runtime cap the complete round roster at 16, rather than reusing a leaver's seat.
   Reconnects keep their original entry, loadout and Capture team. New Capture entrants reserve a
   valid team before roster insertion. Contributions are retained; the result maximum was not raised.
   Result construction retries three times without yielding. A terminal failure is logged with the
   match id and releases the rotation gate; no partial/forged result is settled.
2. **Midnight Mail expiry:** tick, arrival and request normalization call the existing archive/rollover
   system and commit grants. At expiry, earned Free and entitled Premium rewards are granted under
   the same permanent tier ledger keys as manual claims. Final XP, entitlement and claim marks move
   to `BattlePass.History.pass_mm1`; active fields clear without starting another season. A delayed
   receipt archives earned premium rewards whether the pass is still the profile's current record
   or already in History. Failed commits retry; receipt acknowledgments still require a successful save.

Directly related medium fixes: runtime passes carry UTC windows and reject Pass XP/claims at the
exact end even through stale references; a failed/missing/malformed-version config reload retains
the server's previous config instead of resetting the launch timestamp. Custom spectator behavior,
Custom Closed-phase reconnect and the unresolved Game Pass preset race remain for a later patch.

## Verification completed locally

- `RoundTurnover.spec`: **4/4** — full Keep, Capture churn/team capacity, historical entry retention,
  exactly-once settlement, next-round policy, transient and terminal construction failure.
- `PassExpiryRuntime.spec`: **8/8** — online Free/Premium, offline arrival, delayed receipts before
  and after archival, receipt/archive replay, failed-commit retry, exact end and config-read fallback.
- Full headless suite: **2,112 passed, 0 failed (193 spec files)**.
- Formatting, Selene (**0 errors/warnings**), pure type check, client type check (45 baseline
  diagnostics unchanged), UI static checks, pass/Mastery/pumpkin asset checks, feedback/secret
  tests (**13/13**), config/rewards balance smoke: **PASS**.
- All five DEV and all five production files built and validated; production-test build: **PASS**.
- These are headless/runtime-policy checks, not a new live 16-account or paid-purchase test.

## Creator Hub

**VR: OFF for launch in DEV and production.** Reopened settings confirm both unchecked.
Production was already off on entering this pass; DEV VR was unchecked and saved here. Final
device views show Desktop, Mobile, Tablet and Console enabled in both universes. No other setting
was deliberately edited. Both experiences remain **Private**. No Robux or real money spent; nothing
purchased. Cross-server chat, Quick Words, genre, audience fee, art and monetization were untouched.

## Files to publish manually

All files are in `C:\Users\rolaa\Documents\SPOOKSIDE` and contain source `d260b035`.
Use **Studio → Publish As → RolaWorks → correct universe → overwrite the exact place**.
Do DEV first, verify it, then production. Keep both universes Private. Do not use Open Cloud
place publishing: the existing project runbook records SurfaceAppearance problems with that path.

| Role | DEV file / place ID | Production file / place ID |
|---|---|---|
| Router | `spookside-dev-router.rbxlx` / `102083241386412` | `spookside-prod-router.rbxlx` / `101237011794976` |
| Beginner / Yard | `spookside-dev-beginner.rbxlx` / `117252960645693` | `spookside-prod-beginner.rbxlx` / `128043530827058` |
| Hub | `spookside-dev-hub.rbxlx` / `79897567833540` | `spookside-prod-hub.rbxlx` / `138850929679441` |
| Ranked & Custom | `spookside-dev-match.rbxlx` / `131727241603398` | `spookside-prod-match.rbxlx` / `88170098465064` |
| First Knock | `spookside-dev-tutorial.rbxlx` / `78418564011821` | `spookside-prod-tutorial.rbxlx` / `104134382392644` |

DEV universe: `10770745836`. Production universe: `10771775715`.
Built-file hashes and gate output are in `docs/testing/evidence/launch-blockers-2026-10-22/`.

## Remaining owner steps, in order

1. Publish all five DEV files above; reopen the published places and verify the new modules
   `RoundParticipants`, `SettlementGuard` and `PassCatalog.finish` are present.
2. On a fresh DEV server, check Router → Hub, one Casual round → results → next round, Pass Book
   and rejoin. Check Capture admission when accounts are available. Do not alter the real season
   clock to test expiry; the focused runtime specs already cover its exact boundary.
3. Publish all five production files to the production IDs, keeping the experience Private.
4. On a fresh production server, smoke Router → Hub, Profile, Shop, Pass Book, Casual results/next
   round and rejoin. Confirm no game-script errors. Do not buy anything or redeem the production
   launch code to test it early.
5. Recheck VR unchecked and both experiences Private. Record publish confirmations, place versions
   if available, and smoke results in the deploy log; then request targeted independent re-audit.

**Not done by this pass:** Studio publish, deployed-source readback, new Player smoke.
The existing multi-account/hardware/purchase risks remain accepted and unverified.

## Launch controls remain unchanged

Production `firstNight.launchAt` stays **0**. Only at actual Public launch does the owner set
`PlatformLiveConfig/current` → `settings["firstNight.launchAt"] = T` (integer UTC Unix seconds).
First Night's deadline is `T + 5,184,000`; `MIDNIGHTMAIL` opens from T for 300 Coins once per
account and expires at `2026-12-01T16:00:00Z`. Midnight Mail remains independently active until
that same end. Neither Public nor the under-16 fee was activated here.
