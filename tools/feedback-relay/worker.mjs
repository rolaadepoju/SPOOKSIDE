// Cloudflare Worker entry for the feedback relay (relay.mjs). Deploy with Wrangler; set
// FEEDBACK_TOKEN and DISCORD_WEBHOOK_URL as Worker secrets (`wrangler secret put ...`), never as
// plain vars and never in this repository. See docs/platform/PLAYER_FEEDBACK_SYSTEM.md.

import { MAX_BODY_BYTES, handle } from "./relay.mjs";

export default {
  async fetch(request, env) {
    const declared = Number(request.headers.get("content-length") ?? "0");
    if (declared > MAX_BODY_BYTES) {
      return new Response(JSON.stringify({ ok: false, error: "too large" }), { status: 413 });
    }
    const result = await handle(
      { method: request.method, headers: request.headers, body: await request.text() },
      env,
      { log: (line) => console.log(`[feedback-relay] ${line}`) },
    );
    return new Response(result.body, {
      status: result.status,
      headers: { "Content-Type": "application/json" },
    });
  },
};
