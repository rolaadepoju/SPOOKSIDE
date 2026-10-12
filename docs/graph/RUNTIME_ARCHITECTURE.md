# Runtime architecture

A summary. Canonical: [rig-contract.md](../art/rig-contract.md) ("Chosen implementation"), [character-framework.md](../spikes/character-framework.md) §2, §3, §7, [physics-authority.md](../spikes/physics-authority.md) §4. Back to [[00_HOME]].

## Server Authority

- `Workspace.AuthorityMode = Server` for the greybox and production.
- The client supplies inputs only. Hits, knockback, ragdoll and objective ownership are decided on the server.
- Exploit attempts (teleport, fling, faked dash, claiming or moving the objective) failed on the server in the spike.

## Hidden gameplay body

- The frozen R15 template: invisible, server-authoritative, the only thing that collides, has mass or can be hit.
- Gameplay parts are identified by the contract name list or a tag, never "every BasePart child".
- Layered-clothing `WrapTarget`s are removed (their names collide with skin bone names).

## Client visual skins

- Each client clones the imported FBX skin into a client-only folder from replicated skin ids.
- The skin is **never parented into the character**, so it can never join the gameplay assembly.
- A client driver puts `RootPart` on `HumanoidRootPart` and each contract bone on its gameplay joint every frame.
- `X_` bones (jaw, brow, eyes, tail and so on) ride on top as presentation only.

## Gameplay body vs skin separation

Visual parts are sanitized at build time:
- no collision, touch or query; massless; cosmetic collision group;
- only the driven root anchored;
- no scripts, Humanoids, sounds, prompts or extra constraints.

So **gameplay queries exclude visual parts**, and **cosmetic presentation cannot affect physics**. Skins of any shape share the same hull, hitbox and carry point (gameplay neutrality).

## Replicated animation state

| Layer | Where it plays | What it covers |
|---|---|---|
| Gameplay body | Server (or the Server Authority `Animate` path) | Locomotion, carry, throw, ability poses, get-up. Replicates to all clients, including the owner |
| Presentation | Each client, on the skin's own `AnimationController` | Idle/locomotion flavour, anticipation, impact holds, `X_` bones, Skeleton offsets, Ghost stretch, victory, cinematics |

- Clients never play tracks on the predicted gameplay rig (partial application, dropped markers).
- Presentation tracks start from **replicated authoritative attributes/events** on every client.

## Marker policy

- Markers fire only where a track plays and do not replicate, so they come from client presentation tracks.
- They sync VFX, sound, camera and UI around an authoritative event.
- **Gameplay never waits on a marker.**

## Ability timing

The server owns ability timing and hit validation. The client starts its presentation from the replicated event and aligns markers to it (Pounce markers within 20 ms of the authoritative release; Witch release within 1 ms).

## Pumpkin and carry

- Universal carry point `(0, 5.5, −1.5)` in `HumanoidRootPart` space; no skin geometry within 1.75 studs of it.
- The Blender validator enforces the gap exactly; the Studio check is advisory.
- Carry ownership is server state (`Sim` holder); the skin only poses around it.

Related: [[CHARACTER_PIPELINE]], [[MONSTER_SYSTEMS]], [[DECISION_LOG]].
