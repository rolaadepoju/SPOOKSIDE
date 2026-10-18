# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

SPOOKSIDE is a Roblox game written in strict Luau. The source lives on disk and is synced into Roblox Studio with Rojo. Tool versions are pinned in `rokit.toml`.

## Project Operating Rules

- SPOOKSIDE is a production-quality Roblox multiplayer game, not a prototype dump. Prefer deliberate, maintainable architecture over fast hacks.
- Never invent APIs, asset IDs or test results. Never claim something was verified when it was not.
- When verification requires Studio, inspect and playtest through the Roblox Studio MCP.
- Edit Rojo-managed source in this repository. Do not duplicate or manually rewrite it in Studio.
- Figma is the design source of truth for polished GUI work. Do not generate generic AI-looking UI from vague prompts.
- Blender is the source of truth for custom 3D assets. Favor custom, cohesive models over random Toolbox assets.
- Final production-visible assets (monsters, characters, hero props, buildings, major environment pieces, cinematic and visually important world objects) are Blender-authored meshes, never code-built Parts or procedural geometry. Code-built geometry is only for greybox, collision, invisible gameplay bodies, markers, tests and temporary placeholders. Before calling a visible asset production-ready, check whether it should be a Blender model (art-bible §17).
- Run destructive Blender build, reset and export scripts only in a separate background Blender (`blender -b --factory-startup`). Never factory-reset or reload the user's interactive Blender, never alter unrelated Blender files or saved preferences, and verify the target before destructive operations.
- Keep a consistent visual language. Avoid generic low-poly and AI-slop aesthetics.
- The server stays authoritative for gameplay, scoring, progression, purchases and security-sensitive state.
- Design systems to work on PC, mobile, tablet and console where applicable.
- Before a large change, inspect the relevant existing systems and plan around them instead of blindly replacing them.
- Run the formatting, lint and build checks after meaningful code changes.
- Get explicit approval before publishing, spending Robux, uploading paid assets, deleting important project data or making any irreversible external change.
- Keep documentation in sync when the architecture or a major project decision changes.
- Make each git commit a logical checkpoint with a clear message.
- When blocked by something that truly requires the user, stop and state the single action needed. Otherwise continue autonomously.

## Commands

- `rokit install` installs the pinned toolchain: Rojo, Wally, Selene and StyLua. The first time, Wally must be approved with `rokit add UpliftGames/wally`.
- `rojo serve` live-syncs `src/` into Studio. Connect from the Rojo Studio plugin.
- `rojo build -o SPOOKSIDE.rbxlx` builds a place file. It is gitignored.
- `stylua src` formats the code. Use `stylua --check src` for the CI check.
- `selene src` lints the code.
- `wally install` installs packages. Do not run it until `wally.toml` has dependencies.

- `node tools/tests/run-luau-tests.mjs [filter]` runs the headless Luau specs in `tests/` against `src/shared`, `src/server` and the greybox config (virtual DataModel, Luau CLI). Only engine-free modules can be tested this way.
- `node tools/tests/typecheck.mjs` type-checks the pure `src/shared` module roots with luau-lsp (engine globals stubbed).
- `node tools/tests/typecheck-client.mjs` type-checks `src/client` (and the `src/shared` it requires) with luau-lsp against the real Roblox types in `tools/tests/types/` and a Rojo sourcemap, so client `require`s and engine members resolve. It is a ratchet: real-bug classes (unknown global, argument count, unknown engine member, nilable used as non-nil, lint warnings) must be zero, other old-solver diagnostics are baselined per file in `tools/tests/typecheck-client.baseline.json` and may not grow (`--update-baseline` records fixes; `--all` lists everything).
- `node tools/tests/ui-static-checks.mjs` checks the client UI source for rules only the source shows (no Hub sidebar, no per-frame UI work, no travel copy on same-server screens, one owner per ScreenGui, TEMP art centralized). `node tools/tests/ui-layout-render.mjs` regenerates the layout-rect SVGs in `docs/ui/runtime-validation/layout/`.
- `node tools/audio/apply-uploads.mjs <map.json>` writes verified Roblox audio ids for owner-approved sounds into `src/shared/Audio/SoundRegistry.luau` and `assets/audio/audio_manifest.json` (refusing anything unapproved); `--check` (also run by the static UI checks) enforces it. See `docs/audio/AUDIO_RUNTIME.md`.
- `node tools/balance/run-balance.mjs [--scenario <name>] [--preset <name>]` runs the headless economy simulations against the real production modules; `--report` regenerates `docs/balance/BALANCE_REPORT.md`. See `tools/balance/README.md`.

CI (`.github/workflows/ci.yml`) runs `stylua --check src tests tools/balance`, `selene src tests tools/balance`, the headless specs, the type check, the static UI checks and a balance smoke run. Run them before you finish a change. Engine-dependent code is verified in Studio through the MCP.

## Architecture

`default.project.json` maps each folder to a place in the game:

| Disk | Game | Runs on |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | both (visible to clients) |
| `src/server` | `ServerScriptService.Server` | server only |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | each client |

Rojo projects:

| Project | Use |
|---|---|
| `default.project.json` | **Production.** `src/` plus the skin templates in `assets/skins/` (`ReplicatedStorage.MonsterSkins`), with the Server Authority place settings (AuthorityMode Server, NextGenerationReplication, Input Action System, fixed simulation, streaming). |
| `character-spike.project.json` / `.place.project.json` | **Character harness**: skin-variant experiments, probes and the Studio Harness over the production presentation; mounts `src/shared` and `src/client/Presentation` (at `ReplicatedStorage.Presentation`). |
| `greybox-monsters.project.json` / `.place.project.json` | **Gameplay test harness**: greybox arena and dummies; mounts `src/shared`. |
| `crooked-suburb.project.json` | **Crooked Suburb test place**: the production project plus the imported Blender kits (`ServerStorage.MapKit`, `MapKit2` from `assets/environment/crooked_suburb/kit*`) and the DEV map assembler in `dev/crooked-suburb/` (built from `Shared/Maps/CrookedSuburb/Layout` and `Dressing`), ShadowMap lighting, solo start. Build with `rojo build crooked-suburb.project.json -o crooked-suburb-test.rbxlx`. |
| `production-test.project.json` | **Production runtime test place**: the production project plus a throwaway greybox map built by `dev/production-test/` (DEV ONLY), short rounds, solo start. Also the ONLY project that sets the DEV test-gate attributes (`SS_VampireTest`, `SS_LaunchMonsterTest`, `SS_MummyTest`), which now open only the Studio grant shortcuts `/spk test-vampire` and `/spk test-launch-monsters`; all ten monsters ship in every build (`docs/art/launch-monsters/LAUNCH_MONSTER_TEST_WIRING.md`). Build with `rojo build production-test.project.json -o production-test.rbxlx` and play in Studio. |
| `hero-pumpkin-preview.project.json` | **Hero pumpkin DEV preview**: the production project plus `dev/hero-pumpkin/client`, which rebuilds the v2 Blender mesh locally with EditableMesh (no upload) and registers it with `PumpkinPresenter.useDevPreview`. Studio only; needs the experience setting "Allow Mesh / Image APIs". Serve it with `rojo serve hero-pumpkin-preview.project.json`. |

Rojo turns `init.server.luau` and `init.client.luau` into the folder's own Script or LocalScript. Their sibling folders become children of that script, so the entry scripts reach them with `script:FindFirstChild("Systems")` or `script:FindFirstChild("Controllers")`.

**Two-phase bootstrap.** Each side has a single entry script. It requires every ModuleScript in `src/server/Systems/` or `src/client/Controllers/` and calls each module's `init()` in turn. Then it calls each module's `start()` inside `task.spawn`. To add a system, drop in a module that returns a table with optional `init` and `start` functions. You never edit the entry script.
- Put cross-module wiring in `init()`. Don't yield there.
- Put loops and yielding work in `start()`.
- Load order inside a phase is not guaranteed.

**Shared code.**
- `src/shared/Types.luau` holds exported types that cross the client/server boundary, such as remote payloads and the profile schema. It returns `{}` because a ModuleScript must return a non-nil value.
- `src/shared/Config.luau` is a frozen table of tuning values. It replicates to clients, so it must never hold secrets. The server never trusts values the client reports.
- `src/shared/Util/` is for pure helpers.

The server is authoritative. Clients handle input, UI and rendering, and the server validates everything that arrives through remotes.

## Conventions

- Every `.luau` file starts with `--!strict`. Use ModuleScripts, not `_G`. Selene has `global_usage = "deny"`.
- StyLua style: tabs, 100-column lines, double quotes, parentheses on every call.
- Wally output (`Packages/`, `ServerPackages/`) is gitignored and is not mapped in `default.project.json` yet. When you add the first dependency, add a `Packages` entry under `ReplicatedStorage` (and `ServerPackages` under `ServerScriptService` for server deps).
- The roblox-dev plugin skills (`roblox-dev:new-system`, `roblox-security`, `roblox-datastores`, and others) cover this project's patterns. Use them when you add gameplay systems, remotes or saved data.
- CI runs on pushes to `main` and on all pull requests.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- For codebase questions, first run `graphify query "<question>"` when graphify-out/graph.json exists. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).

## Orientation

- Start from `docs/00_HOME.md`. Use Graphify before broad repo reads.
- Product direction: `docs/PRODUCT_BLUEPRINT.md` and `docs/architecture/` (16-player ceiling, PC/mobile/console, data-driven monsters and attacks).
- Economy: every earning/spending number lives in `src/shared/Economy/` with a tuning status; rules in `docs/architecture/ECONOMY.md`, simulated results in `docs/balance/BALANCE_REPORT.md`.
- The authoritative gameplay simulation lives in `src/shared/Gameplay/` (started by `src/server/Systems/GameplaySystem` when the place role runs a match runtime, `PlaceDirectory.runsMatchRuntime`: Beginner, Match and unconfigured test places with a `workspace.Map`; a Match server builds its reserved map with `src/server/Maps/MapLoader`). `greybox/shared/Sim.luau` is a facade that starts it with the greybox arena. Client presentation (imported skins, monster profiles, effects) lives in `src/client/Presentation/` with skin templates in `assets/skins/`; `spikes/character/` is a harness over it. The runtime UI (Midnight Paper & Ink) lives in `src/client/UI/`: tokens in `Theme`, primitives in `UI/Ink` (the TEMP shape kit is `Ink/Shapes`), screens in `UI/Screens`, routed by `UI/Router` over the pure `src/shared/UX` view models; see `docs/ui/runtime-validation/RUNTIME_UI_V1.md`. See `docs/graph/PROJECT_GRAPH.md`.
- The Beginner place (levels 1-4) is THE YARD: `src/server/Beginner/` builds the Yard beside the real Crooked Suburb Keep arena and runs its local rounds; pure data and rules in `src/shared/Maps/Yard/`; see `docs/architecture/THE_YARD.md`.
- Canonical docs override the summary and index pages in `docs/graph/`, `docs/indexes/` and `docs/decisions/`.
- Graphify findings are not permission to refactor code.
