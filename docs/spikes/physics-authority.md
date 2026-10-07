# Spike: physics authority (Server Authority vs network ownership)

- **Branch:** `spike/physics-authority`. It is throwaway. Only this document is a candidate for merging.
- **Goal:** choose the physics and network architecture for the SPOOKSIDE greybox. The criteria are the locked Decision 4 criteria in `PROJECT_STATE.md`.
- **Status:**
  - S1–S5 have run at L0 in a single-client session.
  - 2-client tests M1 and M2 have run, but the session's simulated latency wasn't active, so they're effectively L0.
  - The "approx L1" results use the legacy `IncomingReplicationLag` setting, which turned out not to delay attributes evenly. They are indicative only.
  - **Real-latency validation is still outstanding.**
  - The recommendation is provisional (see section 4).

## 1. Documentation review (2026-10-07)

### Supported

- **Server Authority is fully released and opt-in.** It was announced as a full release on 2026-07-09. Setting `Workspace.AuthorityMode = Server` also sets five more properties:
  - `NextGenerationReplication`
  - `PlayerScriptsUseInputActionSystem`
  - `SignalBehavior = Deferred`
  - `UseFixedSimulation`
  - `StreamingEnabled`
- **`RunService:BindToSimulation(fn, StepFrequency = Hz30, priority = 2000)`** is the fixed-rate step. It reruns during resimulation.
  - Only members tagged "Simulation Access" may be used inside it.
  - Use `time()` for timing.
  - Run effects in a separate render step.
- **`RunService.Rollback`, `Misprediction`, `IsResimulating()`, `SetPredictionMode()` and `GetPredictionStatus()`** exist.
- **Gameplay input must use the Input Action System.** `InputContext` objects must be descendants of the `Player`.
- **The Ctrl+Shift+F6 visualizer** shows:
  - prediction success rate
  - input accept rate
  - client–server step delta
  - server heartbeat FPS
  - predicted-instance count
  - input drop reasons

  The documentation says a server heartbeat below 59 means degraded quality.
- **The Studio Network Simulator** adds latency, jitter and packet loss. The documentation recommends it specifically for Server Authority.

### Beta or limited

- **NextGenerationReplication is still labeled Beta.**
- **Engineers said the engine "was never built with the determinism" that Server Authority needs.** Multi-part mechanisms jitter more.
- **Other players' characters are rendered slightly in the past by default.**
- **Animation:**
  - at most 8 playing tracks per Animator
  - the Animate script has no custom emotes or strafing
  - `AnimationTrack` handles must not be cached across a rollback
- **Attributes:** the first 64 per instance replicate. Names and string values are capped at 50 characters.
- **RemoteEvents are not on the simulation timeline.** Staff estimate they can be about 40–50 ms off.
- **Tool welds and seats are still client-authoritative,** so the objective must not be a Tool.
- **The Camera InputAction no longer syncs.** Use `Player:GetCameraState()`, which is tagged Simulation Access.
- **Mobile and console clients can trail desktop updates by a few days.**
- **Server CPU use increases.** In the beta, engineers said 20+ player servers "need a lot of work".
- **Studio's Incoming Replication Lag setting has a bug report** saying it doesn't match real lag, and `GetNetworkPing()` ignores it.

### Simulation Access tags that matter for SPOOKSIDE (from the API reference)

- **Allowed:**
  - `BasePart:ApplyImpulse`, `AssemblyLinearVelocity`, `CFrame`, `GetTouchingParts`, `SetNetworkOwner`
  - `Humanoid:ChangeState`, `GetState`, `WalkSpeed`, `MoveDirection`, `Move`, `AutoRotate`, `JumpHeight`
  - `Constraint.Enabled`, `Attachment0`, `Attachment1`
  - `AnimationConstraint.IsKinematic`, `MaxForce`, `MaxTorque`, `Transform`
  - `InputAction:GetState`, `Enabled`
  - `Player:GetCameraState`
- **Not allowed:**
  - `JointInstance.Enabled`, `C0`, `C1`, which covers Motor6D
  - `Humanoid.PlatformStand`

  **Consequence:** a classic Motor6D ragdoll cannot be toggled inside the simulation.

## 2. Studio checks (Studio 0.741.19, the open Baseplate place)

- `Enum.AuthorityMode` has two options: `Server` (0) and `Automatic` (1).
- **`Workspace.AuthorityMode` can't be read from the MCP plugin context.** The read fails with "lacking capability RobloxScript".
- **The other five related properties aren't script-visible members.** It must be set in the Properties panel.
- **Rojo 7.7.0 can write all six properties into a *built* place.** This was tested with `rojo build` into the scratchpad:
  - `AuthorityMode` → token 0
  - `NextGenerationReplication`, `PlayerScriptsUseInputActionSystem` and `UseFixedSimulation` → 2
  - `SignalBehavior` is serialized as `SignalBehavior2`

  Live `rojo serve` is not expected to set them, because the plugin lacks the permission.
- **In a Play session with the current settings:**
  - `RunService:BindToSimulation` is callable, so fixed simulation is active.
  - The character root's network owner is the player, which suggests `AuthorityMode` is currently `Automatic`.
  - The R15 character spawns with Avatar Joint Upgrade joints: 15 `AnimationConstraint` (kinematic, `MaxTorque` 3000), 14 `BallSocketConstraint` (enabled, limits on, for example elbow `UpperAngle` 20 and twist 5–120) and 15 accessory `RigidConstraint`.
  - **Implication:** a physics ragdoll can be toggled entirely through Simulation Access members, using `AnimationConstraint.Enabled` or `IsKinematic` plus `Humanoid:ChangeState`. That makes Ragdoll A plausible under Server Authority, though it still needs testing.

## 3. Experiments

### Setup

- **Rojo project:** `spike-authority.project.json`, served on port 34873. Production `src/` is not included.
- **Code layout:** `spike/authority/{shared,server,client}`.
  - `Sim.luau` holds the shared `BindToSimulation` step.
  - The server builds the test arena, per-player `InputContext`s, two R15 dummies (one still, one moving) and the server-owned objective.
- **Arena:** generated at runtime at X = 1400, away from the Baseplate. It includes a slope, stairs, a wall corner, a crate pile and a bridge over the void.
- **Inputs (Input Action System):**
  - Dash: LeftShift or ButtonB
  - Grab/Throw: E, left mouse or ButtonX. Hold and release to charge a throw.
  - HeavyDash (test-only heavy impact): R or ButtonY
- **Probe design:**
  - **S1:** a dash that sets velocity for 0.18 s inside the simulation step. The client predicts its own character.
  - **S2 and S3:** hit detection runs only on the server, inside the step. Light hits shove and stun; heavy hits launch and ragdoll. Clients never report hits.
  - **S4 (Ragdoll A):**
    - disable the non-root `AnimationConstraint`s
    - make the limbs collidable in a self-non-colliding group
    - set the Humanoid to the `Physics` state
    - recover after 0.75 s with an anti-chain window
    - stuck safety check after 1 s
  - **S5:** a server-owned ball part attached to the carrier with a `RigidConstraint`. Throws use `Player:GetCameraState()`.
- **Debug overlay:** shows the predicted and server-side holder, timers, the local versus server objective position delta, and server counters.

### Test conditions

- **Session:** Studio solo Play, which is one client plus a server in the same process. Driven by the Studio MCP: keyboard input tools, server-side harness scripts that position actors between trials, and client-side recorders.
- **Targets:** two R15 dummies with Avatar Joint Upgrade joints. A dummy can be a victim but can't attack.
- **Server Authority verified at runtime:**
  - the server owns both the character root and the objective (`GetNetworkOwner() == nil`)
  - the server reports them as `Authoritative`
  - the client reports them as `Predicted`
- **L0** means no added latency.
- **"Approx L1"** means Studio's legacy `NetworkSettings.IncomingReplicationLag = 0.1`, set from the client context and restored to 0 afterward.
  - A Developer Forum bug report says this setting doesn't match real lag behavior, so these numbers are indicative only.
  - The proper L1 and L2 runs with Studio's Network Simulator, and any multi-client tests, have **not** been run yet.
- **Rendering ran at about 15 FPS** because Studio throttles an unfocused window. Client numbers are about prediction behavior, not device performance.
- **Misprediction data** comes from `RunService.Misprediction`, connected from the MCP plugin context.
  - Its payload is an array of `{ Instance, Properties, Attributes }`.
  - An early per-object counter of mine read it wrongly (always 0). Totals from that period are still valid.

### S1: movement and dash

**PASS at L0.**

- **Walking and jumping:** they start within one rendered frame of the input (66 ms at about 15 FPS).
- **Dash:** it starts on the same rendered frame as the input, both at L0 and at approx L1 (11 of 11 at 0 ms).
- **Cooldown:** mashing 10 presses in about 1.6 s produced one dash per 1.2 s window.
- **Distance:** on a clear lane, 7 of 7 dashes went exactly 11.69 studs (0% variation). Two shorter dashes in the first run (about 9.0 studs) were collisions with the objective or a dummy.
- **Corrections:** zero mispredictions across the 7-dash lane run at L0.
- **Air dash:** it triggers while the character is falling.

### S2: dash impacts validated by the server

**PASS at L0.**

- **Clean head-on dashes:** 10 of 10 registered.
- **Near-misses** (4.6 studs sideways, every trial confirmed to have dashed): 0 of 6 registered.
- **Dashing away from a target directly behind:** 4 of 4 were rejected, with the reason "not in front" logged.
- **Borderline sideways offsets:** hits at 3.0 and 3.5 studs, no hit at 3.9 and 4.2. The effective reach is about 3.9 studs center-to-center, which is generous. **NEEDS TUNING.**
- **Exploit check:** a client script set its own dash attributes outside the simulation, teleported its root next to the dummy and set a 500 studs/s velocity.
  - The server ignored all of it: its position and attributes were unchanged and there was no hit.
  - **The exploiting client's own view diverged silently** (about 57 studs) while it was idle. It snapped back to the server's state on its next real input.
  - Hits never come from client reports, so there's nothing for a client to fake.
  - Coding rule: **our own client code must never write predicted state outside the simulation.** Doing so causes silent desync.

### S3: light and heavy knockback

The first light-hit implementation **FAILED**: the victim moved only 0.4 studs.

- **Cause:** a single velocity set gets braked away by the grounded Humanoid. `WalkSpeed = 0` during the stun braked it actively, and the attacker's body stayed pressed against the victim.
- **Fix:** a 0.15 s forced push window, the same technique as the dash, with braking only after the push.

**After the fix, PASS at L0:**

- **Light (on a dummy):** 10 of 10 registered, 4.2–4.6 studs (about 9% spread). On the local player: 5.8 studs, 5 of 5. No ragdolls. The shove is **small and probably too subtle: NEEDS TUNING.**
- **Heavy (on a dummy):** 9 of 9 ragdolled, 48.7–51.2 studs (about 5% spread). On the local player: 10 of 10, 48.2–49.9 studs. Probably **too far for a small arena: NEEDS TUNING.**
- **Light hits never ragdolled. Heavy hits always ragdolled.**

**Approx L1, server decides hits and applies them immediately: FAIL for the victim's feel.**

- The victim's own screen snapped at the start of every knockback: about 5–5.7 studs on light hits and 12–16.6 studs on heavy launches.
- Average resimulation was about 116 ms, and the client-perceived ragdoll was 0.53–0.66 s.
- The client learns of the hit about one round-trip late, then corrects to where the server already has it.

**Approx L1 with a 0.12 s hit-stop (`HIT_STOP`): PASS.**

- **Method:** the server decides the hit now and replicates the scheduled hit (`hStart`, `hDir`, `hTier`, `hMult`). Both sides apply it at `hStart`, so the victim's client has the hit before the launch begins. This is the "fuse" technique from the Server Authority documentation.
- **Result:** the launch snaps disappeared. The client-perceived ragdoll became 0.70–0.75 s, matching the server.
- **Residual:** about 1–2 stud corrections during the ragdoll, from ragdoll physics diverging between client and server.
- **Requirement:** this only works while round-trip latency stays under `HIT_STOP`. L2 (about 250 ms) needs a real test.

**Approx L1, attacker side, with character bodies colliding: NEEDS TUNING.**

- About 9 corrections per dash, with 1–6 stud jumps averaging about 2.5 studs.
- **Cause:** the locally predicted attacker's body shoves a body the server simulates (the dummy, or another player), and the client can't predict how it reacts. One server-only attribute write on the attacker (`dRej`) also mispredicted.

**Approx L1, characters pass through each other (`CHARACTER_COLLISION = false`, hits stay logical server checks), attacker's dash not cut on hit: PASS.**

- Hits: 11 of 11.
- Corrections: 11, one per harness teleport and none from the hits.
- Visible jumps: one, of 2.3 studs.

### S4: Ragdoll A (physics ragdoll)

**PASS at L0.** Ragdoll B (the visual-only fallback) was not needed and was not built.

- **Ragdoll switching:** the ragdoll is toggled entirely through Simulation Access members:
  - `AnimationConstraint.Enabled` (non-root joints)
  - limb `CanCollide` and `CollisionGroup`
  - `Humanoid:ChangeState(Physics / GettingUp)`

  The R15 rig's existing limited `BallSocketConstraint`s do the rest.
- **Terrain test:** 30 heavy hits that launched the dummy into a wall corner, a stair riser, the back face of a wedge, a crate pile, and off the void edge (6 each). Every one ragdolled, recovered in 0.74–0.75 s, and ended upright and running.
  - **Floors:** no part fell through a floor; the lowest point was about 0.6 studs under the floor top, from limbs resting on it.
  - **Flings:** none; peak speed was 81 studs/s, the launch speed.
  - **Stuck states:** none needed recovery (`stuckRecoveries = 0`).
- **Walls:** the obstacle hits bounced back off vertical faces with no tunneling.
- **Void edge:** all 5 void-edge hits were caught by the out-of-bounds reset mid-ragdoll.
- **Untested:** the stuck-recovery path itself, since nothing got stuck to trigger it.
- **Noise:** Roblox's default Animate script logs "Unhandled humanoid state: Physics" during ragdolls. It's harmless, and the production animation controller replaces it.

### S5: objective grab, carry, throw and authority

**PASS at L0.**

- **Carry:** the pumpkin attaches with a `RigidConstraint` to an attachment on the carrier's root, never as a Tool. It showed 0.000 studs of offset from the attachment across 65 frames of walking, jumping and dashing, and the same at approx L1. **The non-physical visual-carry fallback wasn't needed.**
- **Grab and throw:** both happen on the input frame on the client. Charged throws use `Player:GetCameraState()`, which works server-side inside the simulation.
- **Convergence:** the throw trajectory sampled on the client and the server matched exactly, with the client about 45 ms ahead as designed. Zero spatial divergence at L0.
- **Pickup protection, heavy hit:** a heavy hit 0.3 s after pickup ragdolled the carrier, who **kept** the objective. This is by design.
- **Light hit after protection:** the carrier kept the objective.
- **Heavy hit after protection:** forced a drop, and the pumpkin popped straight up at the carrier's position.
- **Carrier knocked out of bounds:** the objective was dropped and reset.
- **Objective out of bounds:** reset to its home position several times.
- **Exploit check:** the client set `holder` outside the simulation, teleported the pumpkin and attached the carry constraint to itself. The server state was unchanged. Only the exploiting client's own view diverged.

**Approx L1:**

- **With automatic prediction: grab FAILED.** The client predicted the grab, but a newer server snapshot overwrote it, and the pumpkin appeared in hand about 151 ms after the input. No Misprediction event fired, which suggests the objective wasn't in the automatic prediction set.
- **With `RunService:SetPredictionMode(objective, On)` on the client: PASS.**
  - grab and throw both at 0 ms after input
  - carry offset 0.000
  - one flight correction, of 2.8 studs
  - 4 mispredictions across the whole grab, carry and throw sequence
- **Throws are too strong for the arena.** Charge 0.31 (76 studs/s) and charge 0.83 (102 studs/s) both left the arena. **NEEDS TUNING.**
- **Unprompted grab attempts** appeared in the logs. They're consistent with focus clicks hitting the left-mouse binding on Grab. That binding needs a UX decision.

### Multi-client session: 2 clients, Studio "Server & Clients"

- **Setup:** the session was started with the Network Simulator reportedly at about 100 ms. Each window (server, Player1, Player2) was driven separately through the Studio MCP.
- **Latency was not actually applied.**
  - A test-only RemoteFunction measured a round-trip of 15–47 ms, median about 32 ms.
  - One-way server-to-client attribute delay, timed against the shared wall clock, had a median of 13–22 ms.
  - Both are local-baseline numbers, so the multiplayer results below are effectively at **L0**.
- **The legacy lag setting is invalid under Server Authority.** With `IncomingReplicationLag = 3.0` on Player2's process, the objective's `Carry.Attachment1` property arrived about 3 s late, but its `holder` **attribute** arrived within about 0.16–0.26 s. The setting doesn't delay the next-generation replication stream evenly.
  - **Consequence:** every "approx L1" result above is **indicative only, not proof.**
  - This matters most for the hit-stop. Hit-stop depends on the scheduled-hit attributes arriving before the launch, and this setting may have delivered those attributes early.
  - **The hit-stop has to be re-validated under real Network Simulator latency.**

**M1: player-against-player dash hits (Player1 attacks Player2), 11 trials: PASS at L0.**

- **Server:** 11 of 11 hits. Light hits pushed 5.3–5.8 studs and heavy hits 49.3–49.5 studs.
- **Attacker's view:** no corrections caused by hits. A field-level capture showed the only corrections on the attacker came from the harness teleports: the teleport itself, plus a 0.8 stud settle because the harness places the root above standing height.
- **Victim's view:** the ragdoll lasted 0.73 s, matching the server. There was about 1.8 studs of residual correction per heavy ragdoll and nothing visible on light hits.
- **Watching the other player:** 1–3 stud corrections, about 1.5 per trial.

**M2: contested pickups: PARTIAL.**

- **Simultaneous presses can't be reproduced with this tooling.**
  - The MCP keyboard tool runs sequences one after the other.
  - `VirtualInputManager:SendKeyEvent` is blocked in the plugin context ("lacking capability RobloxScript").
- **Uncontested grabs:** 10 of 10 succeeded.
- **Server arbitration under repeated late presses:** about 14 late grab attempts by Player2 were all denied as "already held". The server never had two holders, and the carry constraint always pointed at the real holder.
- **A phantom-grab window couldn't be created reliably,** because of the uneven legacy-lag behavior above. Player2's simulation already saw `holder = 2` and correctly predicted "denied".
- **Tie-break bias (found in code review):** when two grab edges land in the *same server step*, the winner is whichever actor `Sim.step` iterates first. That's table order, not fairness. Production needs an explicit tie-break, for example the earliest input timestamp, then a seeded coin flip.

### Not yet tested (needs a manual session)

- **Real latency.** The Network Simulator profile has to be confirmed as actually active. The test-only RTT probe is a quick way to check: expect a round-trip of about 200 ms or more for 100 ms in each direction.

- **Network Simulator runs at real L1 and L2,** including whether L2 latency exceeds the 0.12 s hit-stop.
- **Multiple clients:**
  - contested pickups and lockouts (criterion 6)
  - player-against-player hits where both sides are predicted clients
  - how other players look in their slightly-in-the-past rendering
- **Real phone and controller input.** No touch bindings exist in the spike yet.
- **CPU cost of resimulation on low-end devices.** Each correction resimulated about 110–140 ms of simulation, and ragdolls are the heaviest case.
- **The network-ownership baseline (N3 and N5) was not built.** See the recommendation below.

## 4. Recommendation (provisional, pending the multi-client and lag session)

**Choose Server Authority for the greybox.** The evidence so far:

- **Security:** it meets the hard requirement directly.
  - The client only supplies inputs.
  - Hits, knockback and objective ownership are decided by the server.
  - Every exploit attempt (teleporting, flinging, faking dash state, claiming or moving the objective) failed on the server.
  - The network-ownership alternatives either trust the client to apply its own knockback, which fails the locked security requirement, or hand ownership to the server mid-hit, which the documentation warns causes jitter.
- **Local feel:** dash, grab and throw all start on the input frame at approx L1.
- **Knockback and ragdoll:** stable across 30 terrain hits.
- **Carry:** jitter-free.

**These patterns are required for it to feel good:**

1. **Hit-stop.** Schedule knockback a short time after the server's decision (about 0.12 s, tuned against the real latency distribution).
2. **No character-to-character body collision.** Hits and separation are logical, server-side spatial checks.
3. **Never write predicted state outside `BindToSimulation`** on either side. Keep server-only bookkeeping in plain Lua, not attributes on predicted instances.
4. **Force prediction on gameplay-critical objects** the local player interacts with (`SetPredictionMode(..., On)`).
5. **Keep simulation and rendering separate.** Ragdoll physics will produce small corrections, which visual smoothing or VFX can hide.

**Why the network-ownership baseline wasn't built:** you said to stop comparing once one option clearly wins. Server Authority meets the security requirement and measured well at L0 and approx L1. Network ownership can't meet the security requirement for knockback without the ownership handover the documentation warns against.

**Caveat:** every latency result behind these patterns, including that the hit-stop removes the victim snap, comes from the legacy lag setting, which delays attributes unevenly. The hit-stop is the most important pattern to confirm under real Network Simulator latency.

**What would revisit this decision:**
- if the real Network Simulator or multi-client session shows a blocking failure
- if hit-stop can't cover realistic latency
- if resimulation cost is too high on target phones

