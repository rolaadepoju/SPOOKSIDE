# Testing

Back to [[00_HOME]]. Policy: [PROJECT_STATE.md](../../PROJECT_STATE.md), "Testing policy".

| Gate | Tooling / evidence |
|---|---|
| **Blender validation** | `tools/blender/validate_skin.py` (also `NORMALS_INSIDE_OUT`: inward closed islands classified enclosed/partly exposed/exposed by ray parity; exposed ones FAIL), self-test `tools/blender/test_inside_out.py`, fixtures from `build_validator_fixtures.py`; rig contract §16 |
| **Studio real import** | Local 3D Importer import with Upload OFF; `spikes/character/shared/SkinValidator.luau` |
| **Single-client runtime** | `spikes/character/server/Harness.luau` (neutrality, carry, knock, motion suite), `ThrowProbe.luau`; per-monster Studio validation sections |
| **2-client gate** | Studio server + 2 clients; "2-client gate" sections in each production doc |
| **Gameplay greybox** | [monster-abilities.md](../greybox/monster-abilities.md), [physics-authority.md](../spikes/physics-authority.md) |
| **Code checks** | `stylua --check src tests`, `selene src tests`, `node tools/tests/run-luau-tests.mjs` (headless specs), `node tools/tests/typecheck.mjs` (CI) |
| **Deferred** | Real-device phone/performance validation; human playtesting until the substantial EA build |
