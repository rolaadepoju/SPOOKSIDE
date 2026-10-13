# Cloud lane report: tutorial, Hub and UX foundations

Dedicated report for the `cloud/tutorial-hub-ux-foundations` lane (kept out of [[SESSION_JOURNAL]] to avoid merge collisions). Back to [[00_HOME]]. The spec itself: [UX_SPEC_INDEX](../ux/UX_SPEC_INDEX.md).

## Scope

Design and documentation only, 2026-10-13. Deliberately orthogonal to the local integration lane (persistence, SettlementRelay, economy, MatchService, ProfileSystem, Hub/Beginner runtime state, playtime rewards, post-match routing). **No runtime code, config, timers, economy numbers, tests or Figma files were changed.** No Studio, Figma or device verification was performed or is claimed.

## Branch and base

- Branch: `cloud/tutorial-hub-ux-foundations`.
- Requested base `integration/full-production @ 539083d` is **not on the remote**; the lane was built on the pushed tip `origin/integration/full-production` = `8bc248c`. The change set is new files under `docs/ux/`, this report and one added line in `docs/00_HOME.md`, so it applies on top of `539083d` (see [UX_SPEC_INDEX](../ux/UX_SPEC_INDEX.md) §4).
- Docs referenced by wiki link that exist only on `cloud/economy-and-balance` / `cloud/persistence-and-place-foundations` today: ECONOMY, BALANCE_REPORT, HUB_AND_BEGINNER, MATCH_STAGING, PERSISTENCE. They resolve once integration lands them.

## Delivered

`docs/ux/`: UX_SPEC_INDEX, FTUE_AND_BEGINNER, HUB_UX, REWARDS_UX, RANKED_UX, POST_MATCH_UX, LOCKER_AND_MASTERY_UX, MIDNIGHT_PAPER_AND_INK, FIGMA_FILE_PLAN, RESPONSIVE_INPUT_MATRIX, UX_ANALYTICS_PLAN, EARLY_ACCESS_UX_QUESTIONS, IMPLEMENTATION_HANDOFF, plus ERROR_STATES_UX and COPY_DECK.

## Key decisions made in the spec (SPEC, changeable by editing the docs)

- **FTUE:** a ≤ 6 s skippable reveal, a first monster pick, then **the Yard**: ten lessons in the existing `TutorialFlow` stage order (no runtime reordering), each with trigger, server-observed success, cue, a five-level fallback ladder (prompt → emphasis → ink demo → environment assist → help card) and persistence. Lit Fuse is felt, not read (no numeric heat). "Stealing" is taught as the universal *snatch the loose pumpkin*, because only Pounce can force a drop today.
- **Beginner:** a real multiplayer loop from match 1; lessons that need other players become first-time tips (max twice per account); one new system per results screen; the Road to Spookside reads the graduation level from data, so faster or slower balance needs no redesign.
- **Graduation:** finish match → results with a Level 5 bridge-lantern beat → "Spookside is calling…" → bridge travel → ≤ 12 s skippable sequence → first Current Game call to action. Interrupted arrivals get a ≤ 5 s variant; completed graduation never replays.
- **Hub:** Current Game (the Gate) is the primary destination and PLAY is one input away everywhere; four secondary physical destinations (Ranked stop, Notice Board, Wardrobe, Practice Pen); everything else menu-only; a single Next Up card with a fixed priority list that never shows monetization; no arrival modals except graduation and the season intro.
- **Rewards:** claim-next Daily as a lantern path with no streak language; Playtime as moon phases counting only active official match time and stopping at 90 minutes with no "keep playing" copy; Challenges with shape-coded difficulty and no in-match pop-ups; Battle Pass with catch-up/bonus-week/late-season *hooks only*; Premium and group rewards confined to Perks, non-P2W.
- **Ranked:** the full portal → queue → found → travel → roster → loadout → results loop with locked, cancelling, aborted, reconnect, excused-failure and resting states; no join-in-progress path exists.
- **Post-match:** podium → scoreboard (16 rows fit a landscape phone) → rewards (full reveal for new players, compact later) → per-type decisions; skipping never loses anything.
- **Locker/Mastery:** one picker component in five contexts, a rail that scales 4 → 20+, no numbers or rarity on attacks, Mastery as a per-monster shrine that is visibly not a second Battle Pass.
- **Design system:** Midnight Paper & Ink tokens with measured contrast, shippable-font rule, cut-card shapes, focus, motion and safe areas; Figma plan for pages 00–29 with frame naming tied to state IDs.

## Contradictions found (recorded, not resolved)

Full register: [UX_SPEC_INDEX](../ux/UX_SPEC_INDEX.md) §5 (D-01 … D-15). Most significant: the Playtime rule differs between this base and the economy branch (D-02); Ghost cannot complete the tutorial's `attack` stage as coded (D-05); **forced drops are Werewolf-only** in the current simulation, which makes ForcedDrop challenges monster-locked (D-06); Casual Play Again has no runtime path (D-09); reached time-limited rewards can be silently lost (D-11); audio categories in settings are incomplete (D-15).

## Follow-ups for other lanes

F-01 … F-23 in [IMPLEMENTATION_HANDOFF](../ux/IMPLEMENTATION_HANDOFF.md) §3. None were implemented here.

## Open product decisions

Q-01 … Q-24 in [EARLY_ACCESS_UX_QUESTIONS](../ux/EARLY_ACCESS_UX_QUESTIONS.md), each with a recommendation and the telemetry that would decide it. Most urgent: the launch slice against the October 18–21 EA target (Q-20), forced-drop fairness (Q-15), Beginner population and fill (Q-23), auto-granting time-limited rewards (Q-09).

## Files deliberately not touched

All of `src/`, `tests/`, `tools/`, `greybox/`, `spikes/`, `dev/`; specifically `src/server/Match/`, `src/server/Profile/`, `src/server/Systems/ProfileSystem.luau`, `src/server/Systems/PlatformSystem.luau`, `src/shared/Economy/` (not on this base), `src/shared/Profile/`, `src/shared/Match/`, `src/shared/Routing/`, `src/shared/Platform/`, `src/shared/Meta/`, `src/shared/Challenges/`, `src/shared/Seasons/`, `src/shared/Tutorial/`. Existing docs were not edited (including FIGMA_UX_MAP, SCREEN_STATE_CONTRACTS, DECISION_LOG and SESSION_JOURNAL) except one added link line in `00_HOME.md`.

## Verification done

- Every relative link in the new docs resolves (checked by script); every `§` reference into another doc resolves to an existing heading, including references into the economy-branch docs; every screen/state, discrepancy, follow-up and question ID that is referenced is defined.
- Rule sweeps: Level 5 graduation never mid-match and Level 10 Ranked target are consistent; Custom grants no progression everywhere it appears; Premium and group rewards are non-P2W; one equipped attack; 16-player ceiling; no Ranked join-in-progress; Figma remains the final UI source of truth.
- `stylua`, `selene`, the headless specs and the type check were **not run**: the toolchain is not installed in this container, and the change set contains no `src/` or `tests/` files, so those checks are unaffected.
