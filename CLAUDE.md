# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

SPOOKSIDE is a Roblox game written in strict Luau. The source lives on disk and is synced into Roblox Studio with Rojo. Tool versions are pinned in `rokit.toml`.

## Commands

- `rokit install` installs the pinned toolchain: Rojo, Wally, Selene and StyLua. The first time, Wally must be approved with `rokit add UpliftGames/wally`.
- `rojo serve` live-syncs `src/` into Studio. Connect from the Rojo Studio plugin.
- `rojo build -o SPOOKSIDE.rbxlx` builds a place file. It is gitignored.
- `stylua src` formats the code. Use `stylua --check src` for the CI check.
- `selene src` lints the code.
- `wally install` installs packages. Do not run it until `wally.toml` has dependencies.

CI (`.github/workflows/ci.yml`) runs `stylua --check src` and `selene src`. Run both before you finish a change. There is no test framework yet.

## Architecture

`default.project.json` maps each folder to a place in the game:

| Disk | Game | Runs on |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | both (visible to clients) |
| `src/server` | `ServerScriptService.Server` | server only |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | each client |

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
