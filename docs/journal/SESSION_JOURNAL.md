# Session journal

Concise records of autonomous work sessions: what was done, what was verified, what is blocked and the next exact task. Canonical facts live in the linked docs, not here. Back to [[00_HOME]].

## 2026-10-12 autonomous session (started 15:52 CDT)

Base: `art/skeleton-production` at `2c93e9d` (clean). `main` untouched, no remote push.

### Phase 1: product and systems blueprint (branch `planning/product-blueprint`)

- Added [[PRODUCT_BLUEPRINT]] and the architecture set: [[PLACE_AND_MATCH_ARCHITECTURE]], [[MODES_AND_MATCH_FLOW]], [[MONSTER_AND_ATTACK_EXPANSION]], [[PLAYER_DATA_AND_PROGRESSION]], [[RANKED_SYSTEM]], [[PRESENTATION_ARCHITECTURE]], [[CROSS_PLATFORM_REQUIREMENTS]], [[FIGMA_UX_MAP]].
- Superseded assumptions recorded in the blueprint's table and flagged inline in `PROJECT_STATE.md` (no Ranked, one fixed ability). The EA date and launch slice were left unchanged and marked as an open scope decision.
- Indexed in [[00_HOME]], [[SYSTEMS]], [[MONSTERS]], [[DECISION_LOG]], `ROADMAP.md`.

### Phase 2: production runtime integration (branch `integration/production-runtime`, from `planning/product-blueprint`)

**Checkpoint A, production foundations (`a0d4213`).** `src/shared/Catalog` (MonsterCatalog with four live monsters and four "Coming Soon" teasers, AttackCatalog with the four proven starters and greybox tunables, SkinCatalog, Loadout, CatalogValidation), `src/shared/Pumpkin` (LitFuse, GrabArbiter, PossessionTracker extracted from the greybox Sim), `src/shared/Modes` (ModeCatalog, KeepThePumpkin tunables), `src/shared/Match` (MatchTypes, RewardRules, MatchResult), `src/shared/Input/InputBindings`, `src/server/Input/InputContexts`, `src/server/Systems/CatalogSystem`. Tooling: headless Luau test runner (`node tools/tests/run-luau-tests.mjs`) and pure-module type check (`node tools/tests/typecheck.mjs`), both in CI; `luau` and `luau-lsp` pinned in `rokit.toml`.

**Checkpoint B, shared monster presentation.** `spikes/character/shared/MonsterAnimBase.luau` now owns the lifecycle the four `*Anim` controllers duplicated; each controller is a profile with hooks for its signature presentation. The spike client chooses controllers through MonsterCatalog `presentation` keys. Both spike Rojo projects mount `src/shared` as `ReplicatedStorage.Shared`. Net −550 lines.

Studio verification (character-spike place, solo play, SkinMode V2import): Studio held exactly the committed runtime (byte counts matched); the changed modules were mirrored in through the MCP and checksum-verified against the repo (no Rojo connect: the plugin click needs a computer-use grant the user was not present to approve). Results:

| Check | Result |
|---|---|
| Catalog dispatch | Player → Werewolf, Dummy → Ghost, MovingDummy → Skeleton; idle/run switching on each |
| Ghost Phase | All 9 markers in order; LookOff 0.615 s (server 0.6 s) |
| Skeleton Rattle | Collapse, scatter markers, Reassembled 0.499 s (server 0.5 s); Rattle while carrying dropped the pumpkin and still reassembled |
| Witch Hex Gust | Skin swap moved the Dummy to the Witch controller; AttackRelease 0.198 s (windup 0.2 s); ServerRelease 0.216 s |
| Werewolf Pounce | AttackRelease −0.001 s from the windup end; Ink Snap contact fired (Impact 0.068 s after release on the victim's ragdoll) |
| Carry | Witch: carry layer on, beacon, tether, SS_HexHold anchor; Skeleton: carry layer on |
| Ragdoll | Every track off, beacon/tether removed, idle back after get-up |
| Console | No errors or warnings |

Not run: 2-client gate (needs the Studio Test UI), phone/performance.

Finding (unchanged behavior, recorded): the Werewolf's Ink Snap contact only sees victims stepped by the Werewolf controller, so a Pounce on a Witch/Ghost/Skeleton plays without the contact snap. Fix later by giving the Werewolf `preStep` every actor model.
