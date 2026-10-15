# Feedback relay status

Checked 2026-10-15 on `integration/full-production` (bc18bc8 + this change). Design and setup
steps: [PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md).

## Verdict

**Code: ready. Delivery: BLOCKED. No relay URL or token is configured in the private dev
universe (10770745836).**

| Check | How | Result |
|---|---|---|
| Roblox secret `spk_feedback_relay_url` | Studio MCP, `HttpService:GetSecret` under `pcall` on "SPOOKSIDE DEV - The First Knock" (Edit DataModel). Only presence was read; no value was printed | **Absent** ("Can't find secret with given key") |
| Roblox secret `spk_feedback_relay_token` | same | **Absent** |
| `HttpService.HttpEnabled` in the open dev place | same | `true` |
| Relay deployed (Cloudflare Worker `spookside-feedback-relay`) | Repo and local tooling. `wrangler.toml` has no account or route. A local wrangler login exists, but its access token expired 2026-08-13, and wrangler is not installed in the repo. | **Unknown, with no evidence of a deploy.** No relay URL is recorded anywhere |
| Discord webhook | Relay host secret only. Never in the repo (CI scan) | Not checkable from here |

Studio's local secret store is what Studio test sessions read. The Creator Dashboard store is what
live servers read, and the MCP cannot see it. If both were set, Studio would still report "absent"
until the Studio-local secrets are added as well (Game Settings → Security).

**The single action needed from the account owner:** follow
[PLAYER_FEEDBACK_SYSTEM §7](../platform/PLAYER_FEEDBACK_SYSTEM.md) steps 1–5. That means: create
the Discord webhook, generate the token, run `wrangler deploy` plus the two `wrangler secret put`
commands, run `smoke.mjs`, and add `spk_feedback_relay_url` and `spk_feedback_relay_token` in the
Creator Dashboard and in Studio's local secrets. Until then, every send ends with
`FEEDBACK_UNAVAILABLE`. The player sees "Couldn't send that right now" and the server logs
`[Feedback] … not delivered (relay not configured)`. That is the intended honest failure.

## Code audit

| Requirement | Where | Status |
|---|---|---|
| Mentions neutralised (`@everyone`, `@here`, `<@id>`, `<@&role>`, `<#channel>`) | `FeedbackPolicy.neutralizeMentions`; again in the relay `neutralize`; `allowed_mentions: { parse: [] }`; message inside a code block with backticks replaced | OK, tested on both sides |
| Invisible or format characters | `FeedbackPolicy.sanitize` | **Fixed in this change** (see below) |
| Rate limiting | RateLimiter bucket `feedback` (burst 2, 4/min); 45 s cooldown; 12 per session. The cooldown is recorded *before* the yielding delivery, so a second request in flight is refused | OK, tested |
| Trusted metadata only | `FeedbackHandlers.context` builds it from server state. The payload may hold only `category`, `message`, `input`, `platform` (schema plus the policy's key whitelist) | OK, tested. Note: UserId and username are sent **unhashed** to the team-only Discord channel. That is the documented policy (§2). A public launch needs the privacy-policy line from §8 |
| No server secrets reach the client | Secrets are read only in `src/server/Platform/Roblox/RobloxFeedback.luau` via `GetSecret`, passed as Secret values, and never logged. CI relay test scans `src/shared`, `src/client` and the skins for `webhook`/`discord`/`GetSecret`/secret names and the whole repo for webhook URLs | OK, tested (`relay.test.mjs`, 13 pass) |
| Success only after confirmed delivery | Relay answers `{ ok: true }` only after Discord `?wait=true` 2xx. `RobloxFeedback.deliver` returns true only on 2xx and `ok == true`. The handler returns `ok` only then. `FeedbackPanel` shows "Sent" only when `SliceViews.feedbackResult` sees `ok` and a report id | OK, tested |
| Clock for the relay's ±300 s replay window | `RobloxServices.clock` = `DateTime.now()` UTC seconds | OK |

### Bug fixed: invisible characters

Zero-width spaces, bidi overrides and isolates, word joiners, the BOM and the soft hyphen passed
the server's "at least 3 characters" check. The relay does not count zero-width spaces, so a
message such as `a` + two ZWSPs + `b` was accepted by the server. That spent the player's 45 s
cooldown and then the relay refused it with a 400, which reads as a delivery failure. Bidi
overrides could also make a report read differently in Discord. `FeedbackPolicy.sanitize` now
strips U+00AD, U+200B–200F, U+202A–202E, U+2060–2064, U+2066–2069 and U+FEFF before trimming and
counting.

New specs in `tests/Feedback.spec.luau`:
- invisible-only messages are `FEEDBACK_EMPTY`, bidi controls are removed, and ordinary accents
  and emoji are untouched;
- a full-length message made only of `<@` still fits the relay's own 1–750 count once the
  server's zero-width spaces are excluded;
- a delivered report carries exactly the fields the relay accepts, with a relay-format report id.

## Verification

- Headless: `node tools/tests/run-luau-tests.mjs Feedback` passes 13 specs.
  `node --test tools/feedback-relay/relay.test.mjs` passes 13.
- Studio: secret presence only (above). No live delivery is possible until §7 is done.
