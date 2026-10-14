// Tests for the feedback relay and the "no Discord secrets in the game" rule.
// Run: node --test tools/feedback-relay/

import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

import { MAX_MESSAGE_CHARACTERS, discordPayload, handle, neutralize, tokenMatches } from "./relay.mjs";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const TOKEN = "t".repeat(48);
const WEBHOOK = "https://discord.com/api/webhooks/123/fake"; // short: not a real-looking token
const ENV = { FEEDBACK_TOKEN: TOKEN, DISCORD_WEBHOOK_URL: WEBHOOK };
const NOW = 1_800_000_000;

function report(overrides = {}) {
  return {
    reportId: "SPK-FB-ABC234",
    category: "bug",
    categoryLabel: "Bug",
    message: "The pumpkin fell through the floor",
    context: {
      userId: 1400765970,
      username: "player1",
      displayName: "Player One",
      level: 4,
      build: "place v42",
      placeId: 79897567833540,
      placeRole: "Hub",
      environment: "private-test",
      jobId: "job-1",
      casualState: "playing",
      modeId: "keep_the_pumpkin",
      mapId: "crooked_suburb",
      phase: "Live",
      submittedAt: NOW - 2,
    },
    hints: { input: "gamepad", platform: "console" },
    ...overrides,
  };
}

function request(body, token = TOKEN) {
  return {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: typeof body === "string" ? body : JSON.stringify(body),
  };
}

function discord(status = 200) {
  const calls = [];
  const fetch = async (url, init) => {
    calls.push({ url, init, payload: JSON.parse(init.body) });
    return { status };
  };
  return { calls, fetch };
}

async function run(body, options = {}) {
  const fake = options.discord ?? discord();
  const lines = [];
  const result = await handle(request(body, options.token), options.env ?? ENV, {
    fetch: fake.fetch,
    now: () => NOW,
    log: (line) => lines.push(line),
  });
  return { ...result, json: JSON.parse(result.body), calls: fake.calls, lines };
}

test("a valid report reaches Discord once and is confirmed", async () => {
  const result = await run({ v: 1, report: report() });
  assert.equal(result.status, 200);
  assert.deepEqual(result.json, { ok: true, reportId: "SPK-FB-ABC234" });
  assert.equal(result.calls.length, 1);
  const url = new URL(result.calls[0].url);
  assert.equal(url.searchParams.get("wait"), "true", "Discord confirms the message exists");
  const payload = result.calls[0].payload;
  assert.equal(payload.username, "SPOOKSIDE Feedback");
  assert.deepEqual(payload.allowed_mentions, { parse: [] });
  assert.equal(payload.avatar_url, undefined);
  assert.match(payload.embeds[0].title, /^\[Bug\] SPK-FB-ABC234$/, "category in text, not only colour");
});

test("every category is labelled in words", async () => {
  for (const [category, label] of [
    ["bug", "Bug"],
    ["suggestion", "Suggestion"],
    ["feature", "Feature Idea"],
    ["balance", "Balance"],
    ["uiux", "UI / UX"],
    ["other", "Other"],
  ]) {
    const payload = discordPayload(report({ category }));
    assert.ok(payload.embeds[0].title.includes(label), category);
    assert.equal(payload.embeds[0].fields[0].value, label);
  }
});

test("a wrong, missing or short token is refused without calling Discord", async () => {
  for (const token of ["wrong", "", TOKEN + "x", TOKEN.slice(1)]) {
    const result = await run({ v: 1, report: report() }, { token });
    assert.equal(result.status, 401, token);
    assert.equal(result.calls.length, 0);
  }
  assert.equal(await tokenMatches("short", "short"), false, "a weak configured token never matches");
});

test("an unconfigured relay answers 503 and never pretends", async () => {
  const result = await run({ v: 1, report: report() }, { env: { FEEDBACK_TOKEN: TOKEN } });
  assert.equal(result.status, 503);
  assert.equal(result.json.ok, false);
  const bad = await run(
    { v: 1, report: report() },
    { env: { FEEDBACK_TOKEN: TOKEN, DISCORD_WEBHOOK_URL: "https://example.com/hook" } },
  );
  assert.equal(bad.status, 503, "only a Discord webhook URL is accepted");
  assert.equal(bad.calls.length, 0);
});

test("malformed, extra, stale and oversized reports are refused", async () => {
  const cases = [
    report({ category: "rant" }),
    report({ reportId: "SPK-FB-abc" }),
    report({ message: "" }),
    report({ message: "a".repeat(MAX_MESSAGE_CHARACTERS + 1) }),
    report({ extra: "field" }),
    report({ context: { ...report().context, username: "<@&1>" } }),
    report({ context: { ...report().context, placeRole: "Admin" } }),
    report({ context: { ...report().context, submittedAt: NOW - 3600 } }),
    report({ hints: { input: "telepathy" } }),
  ];
  for (const body of cases) {
    const result = await run({ v: 1, report: body });
    assert.equal(result.status, 400, JSON.stringify(body).slice(0, 80));
    assert.equal(result.calls.length, 0);
  }
  assert.equal((await run({ v: 2, report: report() })).status, 400);
  assert.equal((await run("not json")).status, 400);
  assert.equal((await run("x".repeat(20_000))).status, 413);
  const get = await handle({ method: "GET", headers: {}, body: "" }, ENV, {});
  assert.equal(get.status, 405);
});

test("a Studio report (empty JobId, no level, empty hints) is accepted", async () => {
  const context = { ...report().context, jobId: "", level: undefined, environment: "studio" };
  const result = await run({ v: 1, report: report({ context, hints: [] }) });
  assert.equal(result.status, 200, result.lines.join("; "));
});

test("750 multi-byte characters still fit", async () => {
  const result = await run({ v: 1, report: report({ message: "🎃".repeat(MAX_MESSAGE_CHARACTERS) }) });
  assert.equal(result.status, 200);
  // 750 "@" become 1,500 characters once the game server breaks each mention; still one report.
  const ats = "@\u200B".repeat(MAX_MESSAGE_CHARACTERS);
  assert.equal((await run({ v: 1, report: report({ message: ats }) })).status, 200);
});

test("player text can never mention, link or break out of its block", async () => {
  const message = "@everyone @here <@&42> <@7> <#9> ``` [click](https://evil.example) **bold**";
  const result = await run({ v: 1, report: report({ message }) });
  const payload = result.calls[0].payload;
  const description = payload.embeds[0].description;
  assert.ok(description.startsWith("```\n") && description.endsWith("\n```"));
  const inner = description.slice(4, -4);
  assert.ok(!inner.includes("```"), "cannot close the code block");
  assert.ok(!inner.includes("@everyone") && !inner.includes("@here"));
  assert.ok(!inner.includes("<@&") && !inner.includes("<@7") && !inner.includes("<#"));
  assert.deepEqual(payload.allowed_mentions, { parse: [] });
  // The schema is fixed: player text only ever lands in the description.
  assert.equal(payload.username, "SPOOKSIDE Feedback");
  assert.equal(payload.embeds.length, 1);
  assert.equal(payload.embeds[0].url, undefined);
  assert.equal(payload.embeds[0].image, undefined);
  assert.equal(neutralize("@everyone").includes("@everyone"), false);
});

test("Discord failures are failures; 429 and 5xx are marked retryable", async () => {
  assert.equal((await run({ v: 1, report: report() }, { discord: discord(429) })).status, 503);
  assert.equal((await run({ v: 1, report: report() }, { discord: discord(500) })).status, 503);
  const refused = await run({ v: 1, report: report() }, { discord: discord(404) });
  assert.equal(refused.status, 502);
  assert.equal(refused.json.ok, false);
  const unreachable = await handle(request({ v: 1, report: report() }), ENV, {
    fetch: async () => {
      throw new Error("offline");
    },
    now: () => NOW,
  });
  assert.equal(unreachable.status, 502);
});

test("logs never carry the token, the webhook or player text", async () => {
  const result = await run({ v: 1, report: report({ message: "secret player words" }) });
  const bad = await run({ v: 1, report: report() }, { token: "nope" });
  for (const line of [...result.lines, ...bad.lines]) {
    assert.ok(!line.includes(TOKEN));
    assert.ok(!line.includes("discord.com"));
    assert.ok(!line.includes("secret player words"));
  }
});

// The game must never hold a Discord webhook or the relay secrets' values.
function trackedFiles() {
  const out = execFileSync("git", ["ls-files", "-z"], { cwd: ROOT, encoding: "utf8" });
  return out.split("\0").filter(Boolean);
}

test("no Discord webhook URL is committed anywhere", () => {
  const webhook = /discord(?:app)?\.com\/api\/webhooks\/\d+\/[\w-]{20,}/i;
  for (const file of trackedFiles()) {
    if (/\.(png|jpe?g|fbx|blend|rbxm|rbxl|rbxlx|glb|ttf|otf|wav|ogg|mp3|ico)$/i.test(file)) continue;
    const full = path.join(ROOT, file);
    if (!fs.existsSync(full) || fs.statSync(full).size > 2_000_000) continue;
    assert.ok(!webhook.test(fs.readFileSync(full, "utf8")), file);
  }
});

test("client-visible code never mentions webhooks or reads the relay secrets", () => {
  const roots = ["src/shared", "src/client", "assets/skins"].map((dir) => path.join(ROOT, dir));
  const forbidden = [/webhook/i, /discord/i, /GetSecret/, /spk_feedback_relay/, /FEEDBACK_TOKEN/];
  const walk = (dir) =>
    fs.existsSync(dir)
      ? fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
          const full = path.join(dir, entry.name);
          return entry.isDirectory() ? walk(full) : [full];
        })
      : [];
  for (const file of roots.flatMap(walk)) {
    if (!/\.(luau|lua|json|meta\.json)$/i.test(file)) continue;
    const text = fs.readFileSync(file, "utf8");
    for (const pattern of forbidden) assert.ok(!pattern.test(text), `${file} matches ${pattern}`);
  }
});

test("the server reads the relay secrets only through HttpService:GetSecret", () => {
  const server = path.join(ROOT, "src/server/Platform/Roblox/RobloxFeedback.luau");
  const text = fs.readFileSync(server, "utf8");
  assert.ok(text.includes(":GetSecret(name)"));
  assert.ok(!/https?:\/\//.test(text), "no endpoint URL in source");
  assert.ok(!/print\([^)]*(token|url)\b/i.test(text), "secrets are never printed");
});
