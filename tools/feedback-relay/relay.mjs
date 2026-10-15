// SPOOKSIDE feedback relay (docs/platform/PLAYER_FEEDBACK_SYSTEM.md).
//
// The only thing that knows the Discord webhook. Roblox game servers POST one player report here
// with a bearer token; the relay checks the token in constant time, re-validates every field
// (the game server is trusted, but a leaked token must not turn this into an open Discord pipe),
// formats a fixed Discord embed and answers { ok: true } only after Discord accepted it.
//
// Player text never controls the webhook username, avatar, embed URLs, field schema or structure,
// and can never mention anyone: the message is shown inside a code block, mentions are broken, and
// every Discord request sets allowed_mentions { parse: [] }.
//
// Platform-agnostic: `handle(request, env, deps)` takes a plain request ({ method, headers, body })
// and returns { status, body }. worker.mjs adapts it to a Cloudflare Worker; any other host
// (a Node server, another serverless runtime) can wrap it the same way.
//
// Environment (secrets, never committed):
//   FEEDBACK_TOKEN       the shared bearer token (the Roblox secret spk_feedback_relay_token)
//   DISCORD_WEBHOOK_URL  the Discord channel webhook

export const VERSION = 1;
export const MAX_BODY_BYTES = 16 * 1024;
export const MAX_MESSAGE_CHARACTERS = 750;
export const FRESHNESS_SECONDS = 300;

export const CATEGORIES = Object.freeze({
  bug: { label: "Bug", color: 0xee7387 },
  suggestion: { label: "Suggestion", color: 0x4fa3a5 },
  feature: { label: "Feature Idea", color: 0xf6c55e },
  balance: { label: "Balance", color: 0xe39a3b },
  uiux: { label: "UI / UX", color: 0xcfc6e8 },
  other: { label: "Other", color: 0xa8977d },
});

const ROLES = new Set(["Router", "Tutorial", "Beginner", "Hub", "Match"]); // PlayerRouting.PlaceRole
const ENVIRONMENTS = new Set(["private-test", "production", "studio"]);
const INPUTS = new Set(["keyboard", "gamepad", "touch"]);
const PLATFORMS = new Set(["desktop", "console", "mobile"]);
const REPORT_ID = /^SPK-FB-[A-HJKMNP-Z2-9]{6}$/;
const WEBHOOK_NAME = "SPOOKSIDE Feedback";
const ZERO_WIDTH_SPACE = "​";

function reply(status, body) {
  return { status, body: JSON.stringify(body) };
}

function header(headers, name) {
  if (!headers) return undefined;
  if (typeof headers.get === "function") return headers.get(name) ?? undefined;
  const wanted = name.toLowerCase();
  for (const [key, value] of Object.entries(headers)) {
    if (key.toLowerCase() === wanted) return value;
  }
  return undefined;
}

// Constant-time token check: compares SHA-256 digests so neither length nor content leaks timing.
export async function tokenMatches(presented, expected) {
  if (typeof presented !== "string" || typeof expected !== "string" || expected.length < 32) {
    return false;
  }
  const encoder = new TextEncoder();
  const [a, b] = await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(presented)),
    crypto.subtle.digest("SHA-256", encoder.encode(expected)),
  ]);
  const left = new Uint8Array(a);
  const right = new Uint8Array(b);
  let difference = 0;
  for (let index = 0; index < left.length; index += 1) {
    difference |= left[index] ^ right[index];
  }
  return difference === 0;
}

// Breaks everything Discord treats as a mention, and anything that could close the code block.
export function neutralize(text) {
  return String(text)
    .replace(/@/g, `@${ZERO_WIDTH_SPACE}`)
    .replace(/<([@#])/g, `<${ZERO_WIDTH_SPACE}$1`)
    .replace(/`/g, "ˋ");
}

function plain(value, max) {
  return typeof value === "string" && value.length > 0 && value.length <= max;
}

// Optional server facts may be absent, null or "" (a Studio server has an empty JobId).
function optionalPlain(value, max) {
  return value === undefined || value === null || value === "" || plain(value, max);
}

function integer(value) {
  return Number.isSafeInteger(value) && value >= 0;
}

// Returns an error string, or null when the report has exactly the expected shape.
export function invalid(envelope, nowSeconds) {
  if (!envelope || typeof envelope !== "object" || envelope.v !== VERSION) return "version";
  const report = envelope.report;
  if (!report || typeof report !== "object") return "report";
  const allowed = new Set(["reportId", "category", "categoryLabel", "message", "context", "hints"]);
  for (const key of Object.keys(report)) if (!allowed.has(key)) return `field ${key}`;
  if (typeof report.reportId !== "string" || !REPORT_ID.test(report.reportId)) return "reportId";
  if (!Object.hasOwn(CATEGORIES, report.category)) return "category";
  if (typeof report.message !== "string") return "message";
  // The game server already broke mentions with zero-width spaces; they do not count.
  const characters = [...report.message.replaceAll(ZERO_WIDTH_SPACE, "")].length;
  if (characters < 1 || characters > MAX_MESSAGE_CHARACTERS) return "message length";
  const context = report.context;
  if (!context || typeof context !== "object") return "context";
  if (!integer(context.userId) || context.userId === 0) return "userId";
  if (!plain(context.username, 20) || !/^[A-Za-z0-9_]+$/.test(context.username)) return "username";
  if (!plain(context.displayName, 40)) return "displayName";
  if (context.level !== undefined && context.level !== null && !integer(context.level)) {
    return "level";
  }
  if (!plain(context.build, 40)) return "build";
  if (!integer(context.placeId)) return "placeId";
  if (!ROLES.has(context.placeRole)) return "placeRole";
  if (!ENVIRONMENTS.has(context.environment)) return "environment";
  for (const key of ["jobId", "casualState", "modeId", "mapId", "phase"]) {
    if (!optionalPlain(context[key], 64)) return key;
  }
  if (typeof context.submittedAt !== "number" || !Number.isFinite(context.submittedAt)) {
    return "submittedAt";
  }
  if (Math.abs(nowSeconds - context.submittedAt) > FRESHNESS_SECONDS) return "stale";
  const hints = report.hints ?? {};
  if (typeof hints !== "object") return "hints";
  if (hints.input !== undefined && !INPUTS.has(hints.input)) return "input";
  if (hints.platform !== undefined && !PLATFORMS.has(hints.platform)) return "platform";
  return null;
}

function code(value) {
  return value === undefined || value === null || value === "" ? "—" : `\`${neutralize(value)}\``;
}

// The fixed Discord message for one validated report. Only the message and a few short values are
// player- or server-supplied, and each is neutralized and shown as literal text.
export function discordPayload(report) {
  const category = CATEGORIES[report.category];
  const context = report.context;
  const hints = report.hints ?? {};
  const submitted = Math.floor(context.submittedAt);
  return {
    username: WEBHOOK_NAME,
    allowed_mentions: { parse: [] },
    embeds: [
      {
        title: `[${category.label}] ${report.reportId}`,
        color: category.color,
        description: "```\n" + neutralize(report.message) + "\n```",
        fields: [
          { name: "Category", value: category.label, inline: true },
          {
            name: "Player",
            value: `${code(context.username)} (${code(context.displayName)}) · ${context.userId}`,
            inline: true,
          },
          { name: "Level", value: code(context.level), inline: true },
          { name: "Place", value: `${code(context.placeRole)} ${context.placeId}`, inline: true },
          { name: "Environment", value: code(context.environment), inline: true },
          { name: "Build", value: code(context.build), inline: true },
          { name: "Hub Casual", value: code(context.casualState), inline: true },
          {
            name: "Mode · Map · Phase",
            value: `${code(context.modeId)} · ${code(context.mapId)} · ${code(context.phase)}`,
            inline: true,
          },
          { name: "Server", value: code(context.jobId), inline: false },
          { name: "Input (client-reported)", value: code(hints.input), inline: true },
          { name: "Platform (client-reported)", value: code(hints.platform), inline: true },
          { name: "Submitted", value: `<t:${submitted}:f>`, inline: true },
        ],
        footer: { text: `${report.reportId} · relay v${VERSION}` },
      },
    ],
  };
}

function webhookUrl(raw) {
  const url = new URL(raw);
  const host = url.hostname;
  const discord = host === "discord.com" || host === "discordapp.com" || host.endsWith(".discord.com");
  if (url.protocol !== "https:" || !discord || !url.pathname.startsWith("/api/webhooks/")) {
    throw new Error("DISCORD_WEBHOOK_URL is not a Discord webhook");
  }
  url.searchParams.set("wait", "true"); // Discord answers 200 only once the message exists
  return url.toString();
}

// One relay request. `deps.fetch` sends to Discord; `deps.now()` is UTC seconds; `deps.log` gets
// short lines that never include the token, the webhook URL or player text.
export async function handle(request, env, deps = {}) {
  const send = deps.fetch ?? globalThis.fetch;
  const now = deps.now ?? (() => Date.now() / 1000);
  const log = deps.log ?? (() => {});
  if (request.method !== "POST") return reply(405, { ok: false, error: "method" });
  if (!env || !env.FEEDBACK_TOKEN || !env.DISCORD_WEBHOOK_URL) {
    log("relay not configured");
    return reply(503, { ok: false, error: "not configured" });
  }
  const authorization = header(request.headers, "authorization") ?? "";
  const presented = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
  if (!(await tokenMatches(presented, env.FEEDBACK_TOKEN))) {
    log("refused: bad token");
    return reply(401, { ok: false, error: "unauthorized" });
  }
  const body = typeof request.body === "string" ? request.body : "";
  if (new TextEncoder().encode(body).length > MAX_BODY_BYTES) {
    return reply(413, { ok: false, error: "too large" });
  }
  let envelope;
  try {
    envelope = JSON.parse(body);
  } catch {
    return reply(400, { ok: false, error: "json" });
  }
  const why = invalid(envelope, now());
  if (why) {
    log(`refused: invalid ${why}`);
    return reply(400, { ok: false, error: "invalid" });
  }
  const report = envelope.report;
  let target;
  try {
    target = webhookUrl(env.DISCORD_WEBHOOK_URL);
  } catch {
    log("relay misconfigured: webhook url");
    return reply(503, { ok: false, error: "not configured" });
  }
  let response;
  try {
    response = await send(target, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(discordPayload(report)),
    });
  } catch {
    log(`${report.reportId}: discord unreachable`);
    return reply(502, { ok: false, error: "discord unreachable" });
  }
  if (response.status >= 200 && response.status < 300) {
    log(`${report.reportId}: delivered (${report.category})`);
    return reply(200, { ok: true, reportId: report.reportId });
  }
  log(`${report.reportId}: discord status ${response.status}`);
  // 429 and 5xx are worth the game server's single retry; other refusals are not.
  const status = response.status === 429 || response.status >= 500 ? 503 : 502;
  return reply(status, { ok: false, error: "discord refused" });
}
