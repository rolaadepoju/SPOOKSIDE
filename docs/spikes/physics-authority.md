# Spike: physics authority (Server Authority vs network ownership)

- **Branch:** `spike/physics-authority`. It is throwaway. Only this document is a candidate for merging.
- **Goal:** choose the physics and network architecture for the SPOOKSIDE greybox. The criteria are the locked Decision 4 criteria in `PROJECT_STATE.md`.
- **Status:** in progress.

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

### Results

(Filled in as they run.)
