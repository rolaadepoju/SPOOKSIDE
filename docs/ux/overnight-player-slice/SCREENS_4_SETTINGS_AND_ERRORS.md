# Screens 4: Settings essentials and error states

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


Part of the [overnight player-slice spec](README.md). Runtime facts from `feb2b5c`; **I** implemented, **M** missing.

## ST-01 Settings essentials

### What exists in the runtime (and what does not)

| Brief item | Key (`Input/ControlSettings`) | Range / default | Exists? | Anything consumes it today? |
|---|---|---|---|---|
| Master volume | `MasterVolume` | 0–1 / 1 | I | Sequence audio only (`SequencePlayer`) |
| Music volume | `MusicVolume` | 0–1 / 0.8 | I | Sequence audio only |
| SFX volume | `SfxVolume` | 0–1 / 1 | I | Sequence audio only |
| Ambience volume | none |: | **M** (C-22) | No ambience audio exists yet |
| Reduced motion | `ReducedCameraMotion` | bool / false | I (camera); no UI key | Cinematic glides → cuts; camera punch off (Camera shake at 0% also cuts glides today, OPS-38) |
| Reduced camera shake | `CameraShake` | 0–1 / 1 | I | Camera punch scale |
| Reduced flash | `ReducedFlash` | bool / false | I | Ink Snap grade and light pulse off |
| UI scale | `UIScale` | 0.8–1.4 / 1 | I | Nothing yet (no production UI) |
| Subtitles / cue text | `Subtitles` | bool / false | I | Nothing yet |
| Mobile button size | `MobileButtonSize` | small/default/large | I | Nothing yet (no touch buttons bound) |
| Controller focus / Back | not a setting |: |: | Always on (LOCKED) |

Three runtime facts decide how this screen must behave:

1. **The client never loads settings.** `PresentationSettings.set` has no caller (I), so every player runs on defaults today, including Reduced Flash and Reduced Camera Motion. Accessibility settings that do not apply are worse than none.
2. **Read path:** only `query.hub.settings` on the Hub (I). The Beginner and Match places have **no way for the client to read saved settings** (`query.state` carries live config, not profile settings, I) (OPS-08).
3. **Write path:** only the `UpdateSettings` remote, registered on Beginner and Match places (I). The Hub cannot save. `UpdateSettings` **replaces** the whole table after `sanitize` (I), so a partial save resets every other key to its default.

**Slice decision:** one player-facing **Reduced motion** toggle writes `ReducedCameraMotion` and the client also applies it to UI motion (Midnight Paper & Ink §12.4 already treats it that way). No new runtime key is needed for Reduced Motion. Ambience needs a new key (`AmbienceVolume`, runtime lane).

### Screen block

| Field | Spec |
|---|---|
| **Purpose** | Let any player make the game comfortable (sound, motion, flash, size) in a few seconds, from anywhere, with changes that apply instantly and stick. |
| **Player state** | Any place with UI: Hub (menu), First Haunt (menu), match (pause-free overlay; the match keeps running). |
| **Hierarchy** | Three tabs, in order: **Sound** (Master, Music, Effects, Ambience) · **Comfort** (Reduced motion, Camera shake, Reduced flash, Subtitles) · **Display & controls** (UI size with live preview, Button size on touch devices, the controls card for the active input). Each tab ends with **Reset this tab**. A one-line description under each option. No Graphics tab (no quality tiers exist). |
| **Primary action** | Changing a value (applies at once). There is no Save button: changes save automatically. |
| **Secondary actions** | Switch tabs (LB/RB, Q/E, tap); **Reset this tab** (confirm inline: "Reset? / Yes / No"); Close. |
| **Copy** | `st.title` "Settings" · tabs `st.tab.sound` "Sound", `st.tab.comfort` "Comfort", `st.tab.display` "Display & controls" · options and descriptions in [COPY_DECK.md](COPY_DECK.md) §7 · `st.reset` "Reset this tab" · `st.saved` "Saved" (quiet, 1 s) · `st.notSaved` "Applies now. Can't save here yet." (only where saving is impossible) · `st.readOnly` "Your settings can't save right now." |
| **Error state** | Save refused (`rateLimited`, `malformed`, `tooLarge`, `profileNotReady`, or `error` from the remote wrapper: raw reasons from `UpdateSettings`, I): keep the local value applied, retry once after 2 s, then show `st.notSaved`. On the Hub, or on a server where `MatchService.start` did not run (no map or no registered match), the remote does not exist: apply locally and show `st.notSaved` until the gateway intent exists (F-16). Read-only profile: the remote answers `profileNotReady`, so detect read-only from `query.state.readOnly`, apply locally and show `st.readOnly`. |
| **Controller** | Initial focus: the first option of the current tab (Sound → Master). Up/down through options, left/right adjusts (sliders in 10% steps; toggles flip), LB/RB switch tabs, **Reset this tab** last in each tab; Back closes Settings and returns focus to the menu entry that opened it. No free-text fields. |
| **Landscape phone** | Full-screen panel; tabs as a top row; one option per row ≥ 48 pt tall; sliders as `Slider/Ink` with − and + end buttons (≥ 44 pt) so fine adjustment never needs a precise drag; Close top-left (inside the safe area); live preview of UI size on the panel itself. |
| **Accessibility** | Every toggle shows On/Off text, not a lit/unlit lantern alone. Slider values shown as "80%". UI size preview never pushes Close or the tabs off-screen at 1.4 (the panel's own scale is clamped so the controls stay reachable). Reduced motion applies to the panel itself the moment it is toggled. |
| **Transition in / out** | In: panel slides in from the menu (Reduced motion: fade). Out: slides back; focus returns to the opener. |
| **Runtime data** | Read: `query.hub.settings` (Hub, I); **M** elsewhere. Write: `UpdateSettings(fullTable)` on Beginner/Match (I); **M** on the Hub. The client must always send the **full** sanitized table (never a single key) because the server replaces it. Apply: `PresentationSettings.set` (I, no caller yet) plus the UI layer's own scale and motion. |
| **Analytics** | Proposed `ux_settings_changed { key, bucket }` (server-side on a successful save). |

### Runtime asks this screen needs (for the local lane)

1. A `settings.get` / `settings.update` pair on the platform gateway, valid on every role, that **merges** a validated partial table (so later `Controls` overrides are not wiped). F-16, F-04.
2. `AmbienceVolume` (and later `UiVolume`) keys in `ControlSettings` with sanitize specs.
3. A client settings controller that loads once per place and calls `PresentationSettings.set`, so accessibility settings actually apply.

---

## Error states for the slice

Rules (from [ERROR_STATES_UX](../ERROR_STATES_UX.md) §1, unchanged): no backend words; say what happened, whether anything was lost, and what to do; never blame the player; no all-caps alarm words; a short reference only on full-screen kick states.

### What the slice's calls can actually return

| Call (runtime) | Can return | Presentation |
|---|---|---|
| `query.hub`, `query.beginner`, `query.state` | `PROFILE_NOT_READY`; `NOT_AVAILABLE_HERE` (`query.hub` off the Hub, `query.beginner` off the Beginner place; never `query.state`); `RATE_LIMITED`, `REQUEST_INVALID`, `INTERNAL`; `SERVICE_UNAVAILABLE` from the client wrapper when the remote is missing, the invoke errors or the answer is not a table | Skeleton + "Loading your stuff…" (`ERR-01`); retry with backoff; never a modal |
| `casual.join` | `MATCH_UNAVAILABLE`, `QUEUE_MODE_UNAVAILABLE`, `SERVICE_UNAVAILABLE`, `PARTY_NOT_LEADER`, `PARTY_BUSY`, `TELEPORT_IN_PROGRESS`, `QUEUE_ALREADY_JOINED`, `TELEPORT_FAILED`, `MAINTENANCE`, `RATE_LIMITED`, `REQUEST_INVALID`, `INTERNAL`; `NOT_AVAILABLE_HERE` off the Hub | `CG-10` table in [SCREENS_2](SCREENS_2_HUB_AND_PLAY.md). Never in practice: `MATCH_FULL`, `MATCH_ENDING`, `MATCH_NOT_JOINABLE`, `PROFILE_NOT_READY` (OPS-18) |
| `hub.return` | `PROFILE_NOT_READY` (Beginner only), `NOT_AVAILABLE_HERE` (Beginner Level 1–4; the Hub and Router), `SERVICE_UNAVAILABLE`, `TELEPORT_IN_PROGRESS`, `TELEPORT_FAILED`, `RATE_LIMITED`, `REQUEST_INVALID`, `INTERNAL` | Inline on `PM-40`: "Couldn't get you to the Hub. Trying again…" then **Try again** |
| `beginner.next` | `MATCH_IN_PROGRESS`, `SERVICE_UNAVAILABLE`, `PROFILE_NOT_READY`, `PARTY_NOT_LEADER`, `NOT_AVAILABLE_HERE` (Level 5+ or graduated), `TELEPORT_FAILED` (every travel refusal, including one already in progress), `MAINTENANCE`, `RATE_LIMITED`, `REQUEST_INVALID`, `INTERNAL` | `MATCH_IN_PROGRESS`: silent, retry after `Closed`; others as their rows below |
| `graduation.complete` | `GRADUATION_NOT_PENDING`; `PROFILE_NOT_READY` (loading, **and always for read-only profiles**); `NOT_AVAILABLE_HERE` off the Hub; `RATE_LIMITED`, `REQUEST_INVALID`, `INTERNAL` | Silent. Retry once on not-ready unless `query.hub.readOnly` (then it cannot succeed and the sequence replays on a later arrival); ignore not-pending |
| `RequestLoadout` (raw reasons, not `ErrorCodes`) | `rateLimited`, `notInMatch`, `malformed`, `locked`, catalog reasons, `error`; answers ok even when the profile write is refused (OPS-43) | `LS-01` error row |
| `UpdateSettings` (raw reasons) | `rateLimited`, `malformed`, `tooLarge`, `profileNotReady` (also for read-only profiles), `error` (wrapper) | `ST-01` error row |
| Push `teleportFailed` | `{ code = "TELEPORT_FAILED" }` | `ERR-12` |
| Kick (profile) | Raw text with an internal reason appended (I) | `ERR-02` / `ERR-23` copy (F-23) |

### Slice error catalogue

| ID | Situation | Type | Copy (`err.*`) | Action | Recovery |
|---|---|---|---|---|---|
| `ERR-01` | Profile still loading | Skeleton + disabled actions with reason | "Loading your stuff…" | none | Auto; after 30 s show `ERR-01b` "Still loading. Your progress is safe." |
| `ERR-02` | Profile could not load (kick) | Roblox kick message | "We couldn't load your SPOOKSIDE save. Your progress is safe. Please rejoin in a minute. (Ref P-2)" | Rejoin | Needs F-23: replace the raw `(%s)` reason with a short reference |
| `ERR-03` | Read-only profile | Banner | Hub (the view model disables PLAY): "Your progress can't save right now. Try rejoining soon." · First Haunt and matches: "Your progress can't save right now. You can still play." | none | Clears on a later join (OPS-37) |
| `ERR-09` | No playable match | PLAY disabled with reason | "Matches are resting. Back soon." | none | Portal refresh (10 s) |
| `ERR-10` | Party rules | Toast / inline | "Your party leader starts games." · "Someone in your party is busy. Try again soon." | Leave party (secondary) | n/a |
| `ERR-12` | Travel failed | Hub banner, or inline on a Match/Beginner screen | "Couldn't reach that game. Try again?" (graduation travel retries on its own and never shows this, OPS-41) | **Try again** | Server retry policy already ran (I) |
| `ERR-19` | Too fast | Button locks 2 s | "One sec…" | none | Auto |
| `ERR-20` | Maintenance | Banner / PLAY reason | "Spookside is getting a tune-up. Back soon." | none | Live config |
| `ERR-21` | Generic | Toast or inline | "Something went bump. Try again." | **Try again** | n/a |
| `ERR-22` | Not available here | Hide the action; toast if reached | "You can do that in the Hub." | none | n/a |
| `ERR-23` | Session opened elsewhere (kick) | Roblox kick message | "You joined SPOOKSIDE somewhere else, so this session closed. Your progress is safe. (Ref P-3)" | Rejoin | F-23 |
| `ERR-28` | Graduation already done | Silent | n/a | n/a | Normal Hub |
| `ERR-29` | Beginner match still running | Silent | n/a | n/a | Retry after `Closed` |
| `ERR-L1` | Loadout pick refused or not saved | Inline under READY | "That one's resting right now." · "Couldn't lock that in. Your last pick counts." | none | Server lock resolves the last valid pick (I) |
| `ERR-S1` | Settings not saved | Inline under the option | "Applies now. Can't save here yet." | none | Retry on the next place that can save |
| `ERR-R1` | Results not available | Results card | "Results are on their way." then "Rewards added" | none | Settlement runs server-side from `Ending` (I) |
| `ERR-R2` | Settlement still saving | Rewards card | "Saving your rewards…" | none | Rewards hold ≤ 30 s (I) |

`ERR-04…08`, `-11`, `-13…18`, `-24…27`, `-30`, `-31` from the full catalogue belong to systems that are out of the slice or cannot reach the client today; they stay specified in [ERROR_STATES_UX](../ERROR_STATES_UX.md) and are not drawn for the slice.

### Error presentation per platform

| | Desktop | Phone (landscape) | Console |
|---|---|---|---|
| Toast | Bottom-centre, 3 s | Top-centre (thumbs are at the bottom), 3 s | Bottom-centre inside title-safe, 4 s |
| Banner | Top of the HUD under the Roblox top bar | Same, inside the safe area, one line | Top inside title-safe |
| Inline | Under the control | Under the control, never under the thumb | Under the focused control; focus does not move |
| Try again | Button beside the message | ≥ 44 pt in the right thumb zone | Focusable; A retries |
