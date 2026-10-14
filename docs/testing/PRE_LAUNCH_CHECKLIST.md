# Pre-launch checklist (living, started 2026-10-14)

Things that must be true before any public or larger test. Each item names its source. Tick an item only with evidence.

## Universe and places

- [ ] **The production universe has its own `PlaceConfig` entry before anything is published to it** (review P2-7). A universe missing from `PlaceConfig` runs as an unconfigured place: a local match on any place with a map, with **memory profiles**. That would ship a game that does not save.
- [ ] The production entry declares **no** `matchMaps` and **no** `devMinPlayers`. Those are private-dev test tools (`MatchMapRules`; production offers only `live` catalog maps).
- [ ] Every map offered in production is `live` in `MapCatalog`, and `MapLoader` has a builder for it. `build-dev-places.mjs` checks the builder for declared dev maps.
- [ ] Audience and release are deliberate developer decisions. The dev universe stays "Only available to you and your collaborators".
- [ ] Every asset is owned by RolaWorks, checked with `GetProductInfo`: kit meshes and atlases, skins, the hero pumpkin once imported, and any audio.

## Runtime behaviour to prove live

- [ ] The full slice live ([MORNING_LIVE_TEST](MORNING_LIVE_TEST.md)) with one account, then with two or more.
- [ ] Shutdown of a live Match server closes its entry and listing (`closeForShutdown`), including Roblox's soft-shutdown and migration (review P2-3; engine behaviour unverified).
- [ ] A group post-match return live with two or more players: one teleport, one Hub server (review P2-1, fixed in code and specs only).
- [ ] Lone lobbies at low population: needs a decision (review P2-6; memo in [OVERNIGHT_SLICE_REVIEW_STATUS](../reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md)).
- [ ] Persistence check 6 (process kill with a player in) and check 13 (outage at match end) on real services ([PERSISTENCE_STUDIO_VERIFICATION](PERSISTENCE_STUDIO_VERIFICATION.md)).

## Content and presentation

- [ ] Figma approval of every P0 screen; the code screens rebuilt to the frames ([FIGMA_PRIORITY_SLICE](../reconciliation/FIGMA_PRIORITY_SLICE.md) §8–9).
- [ ] The hero pumpkin imported and checked in Studio lighting ([hero-pumpkin](../art/objective/hero-pumpkin.md)).
- [ ] The Hub Gate imported and integrated into `HubPlaza`: colliders, PLAY at the portal, light, live board ([hub-gate](../art/hub/hub-gate.md)).
- [ ] Final environments replace the dev Hub plaza, the woods-gate stand-in and the Beginner greybox yard.
- [ ] Audio approved and implemented on the four SoundGroups ([audio-brief](../art/audio-brief.md)).

## Data, performance and devices

- [ ] An analytics sink chosen and implemented. Until then nothing is delivered ([ANALYTICS_AUDIT](ANALYTICS_AUDIT.md)).
- [ ] Quality tiers and a device pass on PC, console, a phone and a low-end phone ([PERF_SNAPSHOT_2026-10-14](PERF_SNAPSHOT_2026-10-14.md)).
- [ ] Gamepad focus maps, a physical-gamepad pass (menus trap focus and return it in code; review P2-9), the console title-safe pass and the phone thumb-zone review.

## Dev tools that must stay inert in production

- [ ] `/spk` answers only in Studio and for allow-listed UserIds in the private dev universe (`DevCommands`). `test-level5` refuses outside it.
- [ ] Dev log lines (analytics names, refused intents) are printed only in Studio and the private dev universe. Handler crashes are warned everywhere, to the server log only.
