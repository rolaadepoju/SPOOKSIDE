# SPOOKSIDE Project State

Last updated: 2026-10-07

## Project

- **Name:** SPOOKSIDE
- **Git branch:** `main`
- **Git remote:** none configured yet
- **Phase:** the next major phase is preproduction and game design, before gameplay implementation.

## Repository

- The base Rojo scaffold is committed and the working tree is clean.

## Toolchain

Installed versions:

| Tool | Version |
|---|---|
| Rojo | 7.7.0 |
| Wally | 0.3.2 |
| Selene | 0.31.0 |
| StyLua | 2.5.2 |

## Roblox Studio

- The Roblox Studio MCP is connected and verified.
- A fresh Roblox Baseplate is open.
- `rojo serve` was tested successfully.
- Studio is connected to Rojo, and the repo synced correctly to:
  - `ReplicatedStorage.Shared`
  - `ServerScriptService.Server`
  - `StarterPlayer.StarterPlayerScripts.Client`
- No live Roblox experience has been published yet.

## Blender

- Blender 5.2.2 LTS is installed.
- The MCP for Blender addon (version 1.8) is connected on port 9876 and was verified through Claude.
- Custom 3D assets will be authored in Blender rather than relying on random Toolbox assets.

## Figma

- The Figma MCP is authenticated and verified.
- Design file: https://www.figma.com/design/rKQFL22WY1iGJOyYzX5gtP/SPOOKSIDE-UI?node-id=0-1&p=f&m=draw
- The file is currently blank. It will become the source of truth for UI design.

## Not built yet

None of the following exist yet:

- gameplay systems
- maps
- monsters
- progression systems
- production UI

## How to maintain this file

Update this file after:

- a meaningful milestone that has been verified
- a major architectural decision
- a change to the tools or the pipeline

Record only facts that have been verified, and update the "Last updated" date with each change.
