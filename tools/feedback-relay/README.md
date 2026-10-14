# Feedback relay

The small HTTPS service between SPOOKSIDE game servers and the team's Discord channel. It is the
only place the Discord webhook lives. Full design, trust model and setup steps:
[docs/platform/PLAYER_FEEDBACK_SYSTEM.md](../../docs/platform/PLAYER_FEEDBACK_SYSTEM.md).

| File | Role |
|---|---|
| `relay.mjs` | Platform-agnostic `handle(request, env, deps)`: bearer token check (constant time), strict report validation, freshness window, fixed Discord embed with `allowed_mentions: { parse: [] }`, `{ ok: true }` only after Discord accepted the message. |
| `worker.mjs` | Cloudflare Worker entry. |
| `wrangler.toml` | Worker config. Holds no secrets. |
| `relay.test.mjs` | Relay tests, plus repo scans: no committed Discord webhook URL, and no webhook, Discord or relay-secret reference in client-visible code. |

```bash
node --test tools/feedback-relay/relay.test.mjs
```

Secrets (`FEEDBACK_TOKEN`, `DISCORD_WEBHOOK_URL`) are set on the host with `wrangler secret put`,
never in this repository. The relay is not deployed by any script here.
