# Player feedback system

Status (2026-10-22): **live in DEV and production, VERIFIED end to end.** The owner created the
Roblox experience secret `SPOOKSIDEWEBHOOK` (the universe's own Discord webhook URL) in both
universes; the game server posts the fixed embed (`Platform/FeedbackDiscord`) straight to it.
Verified with one labelled test per universe: DEV `SPK-FB-NWDMGE`, production `SPK-FB-AMN9WY`
(the player saw "Sent", which the server answers only after Discord's 2xx on `?wait=true`; server
log `delivered`). The relay (§4) stays as the fallback used only when the webhook secret is absent.

Earlier status (2026-10-14): code ready, delivery not configured. Players can send feedback from
Settings → Feedback on every place with a platform role (Router excluded in practice: nobody has a
UI there).

The panel is **TEMP/WIP UI** (slice Kit: Frame, UICorner, UIStroke). The Midnight Paper and Ink
pass replaces the visuals; the flow, the copy rules and the `feedback.submit` contract stay.

## 1. What a player can do

- Settings → **Feedback** opens the form.
- Pick one category: **Bug, Suggestion, Feature idea, Balance, UI / UX, Other.**
- Write up to **750 characters** (a live counter shows `n / 750`). Text only, no attachments.
- The form says: *"Basic game and device info (your username, level, where you are in the game,
  input type) is attached so we can look into it. Please don't include personal details."*
- **Send** is enabled once a category is picked and the message has at least 3 characters.
- On success: *"Got it. Thanks for helping improve SPOOKSIDE. Report SPK-FB-XXXXXX"*.
- On failure the form says so, e.g. *"Couldn't send that right now. Try again in a bit."* A failed
  send is never shown as received.
- Reports grant nothing: no Coins, XP, Mastery, items or cosmetics. Feedback is not telemetry; it
  is sent only when the player presses Send.

## 2. Trust model

The client may send exactly four keys. Anything else is refused (`REQUEST_INVALID` from the intent
schema; `FEEDBACK_INVALID` from the policy if a payload ever gets past it).

| Client sends | Kind | Notes |
|---|---|---|
| `category` | enum | `bug`, `suggestion`, `feature`, `balance`, `uiux`, `other` |
| `message` | text | ≤ 3,000 bytes on the wire; ≤ 750 characters after cleaning |
| `input` | enum, optional | `keyboard`, `gamepad`, `touch`. Untrusted hint, labelled "client-reported" in Discord |
| `platform` | enum, optional | `desktop`, `console`, `mobile`. Untrusted hint, labelled "client-reported" in Discord |

The **server** fills in everything else from its own state (`FeedbackHandlers.context`):
UserId, username, display name, level (from the loaded profile), build (`place v<PlaceVersion>`),
PlaceId, place role, environment (`private-test`, `production` or `studio`), JobId, Hub Casual
state, mode, map, match phase, submission time and the report id. The client cannot name another
player or override any of these.

Never attached: the raw profile, DataStore keys, session lease or lock ids, tokens or secrets,
other players' data, chat history, or a server dump.

## 3. Server pipeline (`feedback.submit`)

| Step | Where | Rule |
|---|---|---|
| Schema | `Shared/Platform/Intents` | Exactly the four keys above, typed |
| Rate bucket | `Platform/RateLimiter` `feedback` | burst 2, 4 per minute (spam guard on the remote itself) |
| Cooldown | `Platform/FeedbackPolicy` | one valid report per **45 s** per player (`FEEDBACK_COOLDOWN`, with `retryIn`) |
| Session cap | `FeedbackPolicy.SESSION_CAP` | **12** per player per server session (`FEEDBACK_LIMIT`) |
| Profile gate | `FeedbackHandlers` | `PROFILE_NOT_READY` until the player's server facts exist |
| Clean | `FeedbackPolicy.sanitize` | CRLF → LF, tabs → spaces, control characters dropped, trimmed, ≥ 3 blank lines collapsed, ≤ 20 line breaks; `FEEDBACK_EMPTY` under 3 characters, `FEEDBACK_TOO_LONG` over 750 |
| Mentions | `FeedbackPolicy.neutralizeMentions` | a zero-width space after every `@` and inside `<@`, `<@&`, `<#`, so `@everyone`, `@here`, user, role and channel mentions cannot ping |
| Report id | `FeedbackPolicy.reportId` | `SPK-FB-` + 6 characters from an unambiguous alphabet (no 0/O, 1/I/L) |
| Count | `FeedbackPolicy.record` | a valid attempt counts toward the cooldown and cap whether or not delivery succeeds, so retries cannot bypass either |
| Deliver | `Platform/Roblox/RobloxFeedback` | HTTPS POST of `FeedbackDiscord.payload` to the `SPOOKSIDEWEBHOOK` secret (`Secret:AddSuffix("?wait=true")`); success only on a 2xx; one retry on a network error or 5xx. Without that secret: POST to the relay, success only on a 2xx with `{ ok: true }` |
| Answer | `FeedbackHandlers` | `ok` with `{ reportId }`, or `FEEDBACK_UNAVAILABLE` |

The server log line is `[Feedback] SPK-FB-XXXXXX <category> from <UserId>: delivered` or
`not delivered (<reason>)`. It never prints the message, the relay URL or the token.

## 4. The relay (`tools/feedback-relay/`)

A small HTTPS service and the **only** holder of the Discord webhook. Roblox servers never see the
webhook; clients never see the relay.

- **Auth:** `Authorization: Bearer <FEEDBACK_TOKEN>`, compared in constant time (SHA-256 digests).
  Tokens shorter than 32 characters never match. Wrong token → 401, nothing sent.
- **Validation:** version 1 envelope; only the known report fields; report id format; category id;
  1–750 characters (zero-width spaces not counted); typed context (username pattern, numeric ids,
  known place role and environment); hints from the fixed enums; `submittedAt` within ±300 s
  (replay window); body ≤ 16 KB. Anything else → 400, nothing sent.
- **Discord message (fixed shape):** webhook username "SPOOKSIDE Feedback" (no avatar override),
  one embed titled `[<Category>] SPK-FB-XXXXXX` (category in words, not only colour), the message
  inside a code block (no markdown, links or mentions render; backticks are replaced so the block
  cannot be closed), fixed fields (Category, Player, Level, Place, Environment, Build, Hub Casual,
  Mode · Map · Phase, Server, Input and Platform marked client-reported, Submitted), footer with
  the report id. Every request sets `allowed_mentions: { "parse": [] }`.
- **Confirmation:** posts with `?wait=true`, answers `{ ok: true }` only after Discord accepted the
  message. Discord 429 or 5xx → 503 (the game server retries once); other refusals → 502.
- **Logs:** report id, category and status only. Never the token, the webhook URL or player text.
- **Hosting:** `relay.mjs` is platform-agnostic; `worker.mjs` is the Cloudflare Worker entry
  (`wrangler.toml` holds no secrets). Not deployed by any script in this repository.

## 5. Secrets: where they live

| Secret | Lives in | Never in |
|---|---|---|
| Discord webhook URL (live path, 2026-10-21) | Roblox experience secret `SPOOKSIDEWEBHOOK`, one per universe (DEV and production each their own channel) | git, client, replicated config, attributes, remotes, analytics, profiles, logs, error messages |
| Discord webhook URL (relay fallback) | relay host secret `DISCORD_WEBHOOK_URL` | the game, git, logs |
| Relay bearer token | relay host secret `FEEDBACK_TOKEN` and Roblox experience secret `spk_feedback_relay_token` | git, client, replicated config, attributes, remotes, logs |
| Relay URL | Roblox experience secret `spk_feedback_relay_url` | git, client |

The Discord message (`Platform/FeedbackDiscord`, spec `FeedbackDiscord.spec`): title
`[Category] SPK-FB-XXXXXX · DEV|PRODUCTION`, the neutralised message in a code block, and fields
Category, Player (username, display name, UserId), Level, Environment, Place (role + place id),
Build (place version), Mode · Map · Phase, Hub Casual, Device (client-reported input and
platform), Submitted (UTC + Discord relative time) and Server (first 8 characters of the JobId).
Never an IP, cookie, token, secret, reserved-server access code or private account data; mentions
are disabled (`allowed_mentions.parse = []`).

`RobloxFeedback` reads the Roblox secrets with `HttpService:GetSecret` and passes them to
`RequestAsync` as Secret values (`Authorization` via `Secret:AddPrefix("Bearer ")`). The relay URL
is a secret too, so the design never depends on an unguessable endpoint alone. CI scans the repo
(`tools/feedback-relay/relay.test.mjs`): no committed Discord webhook URL anywhere, and no
`webhook`, `discord`, `GetSecret` or relay-secret reference in `src/shared`, `src/client` or the
skin templates.

## 6. Failure behaviour

| Situation | Player sees | Counts toward cooldown |
|---|---|---|
| Relay secrets not set (today) | "Couldn't send that right now. Try again in a bit." | yes |
| `HttpEnabled` off | same | yes |
| Relay down, Discord down or rate limited | same (after one retry) | yes |
| Too soon | "Thanks! You can send more feedback in N s." | n/a |
| Session cap reached | "Thanks for all the feedback! That's the limit for this session." | n/a |
| Empty / too long | "Tell us a little more first." / "That's a bit long. Keep it under 750 characters." | no |

## 7. Manual setup (required before Discord delivery works)

These need the account owner. Nothing here is automated, and no real secret exists in the repo.

1. **Discord webhook.** In the team's private Discord server: Edit Channel on the feedback channel
   → Integrations → Webhooks → New Webhook → name it "SPOOKSIDE Feedback" → Copy Webhook URL.
   Keep the URL private; anyone with it can post to the channel.
2. **Relay token.** Generate a long random token (43 characters):
   ```bash
   node -e "console.log(require('crypto').randomBytes(32).toString('base64url'))"
   ```
3. **Deploy the relay** (Cloudflare Workers; any HTTPS host that can run `relay.mjs` works):
   ```bash
   cd tools/feedback-relay
   npx wrangler login
   npx wrangler deploy
   npx wrangler secret put FEEDBACK_TOKEN
   npx wrangler secret put DISCORD_WEBHOOK_URL
   ```
   Paste the token and the webhook URL when prompted. Note the deployed URL
   (`https://spookside-feedback-relay.<account-subdomain>.workers.dev`).
4. **Smoke the relay** from your machine:
   ```bash
   RELAY_URL=https://spookside-feedback-relay.<account-subdomain>.workers.dev FEEDBACK_TOKEN=<token> node tools/feedback-relay/smoke.mjs
   ```
   Expect `200 {"ok":true,...}` and an `[Other] SPK-FB-TEST23` message in the channel with
   `@everyone` shown as text, not a ping. Repeat with a wrong token and expect `401`.
5. **Roblox experience secrets.** Creator Dashboard → the SPOOKSIDE experience (universe
   10770745836) → Secrets → create:
   - `spk_feedback_relay_url` = the deployed relay URL, domain = the relay host
     (`spookside-feedback-relay.<account-subdomain>.workers.dev`);
   - `spk_feedback_relay_token` = the token from step 2, same domain.
   Studio test sessions use Studio's own local secrets (Game Settings → Security), not the
   dashboard store; see Roblox's "Secrets stores" documentation for the current format.
6. **HTTP requests.** The Rojo projects set `HttpService.HttpEnabled = true`; confirm Game Settings
   → Security → "Allow HTTP Requests" is on for the experience after the next publish.
7. **Verify live.** In a private server: Settings → Feedback → Bug → send a short message. Expect the
   success line with a report id, the same id in Discord, and `[Feedback] SPK-FB-… delivered` in the
   server log (Developer Console → Server).

**Rotation.** New token: generate, `wrangler secret put FEEDBACK_TOKEN`, update
`spk_feedback_relay_token`, then restart running servers. Leaked webhook: delete it in Discord,
create a new one, `wrangler secret put DISCORD_WEBHOOK_URL`.

## 8. Readiness

- **Private test:** ready once §7 is done. Volume is tiny (cooldown 45 s, cap 12 per session).
- **Public:** also needs a moderation and triage owner for the channel, a decision on Roblox text
  filtering for staff-only display (reports are shown only to the team, never to other players),
  a relay-side global rate limit sized for real traffic, and a privacy-policy line about the
  attached context.

## 9. Tests

- `tests/Feedback.spec.luau`: every category delivers with an `SPK-FB-` id; trusted fields come
  from the server and cannot be sent; malformed, empty, oversized and wrong-type reports are
  refused; cooldown, session cap and retries; mentions neutralised; a failed delivery is
  `FEEDBACK_UNAVAILABLE` and still counts; no rewards; sanitising; the panel, intent schema and
  policy agree; the panel says sent only on a confirmed delivery.
- `tools/feedback-relay/relay.test.mjs` (CI): auth, validation, freshness, size, Discord payload
  shape and mention safety, failure mapping, log hygiene, and the repo secret scans.
