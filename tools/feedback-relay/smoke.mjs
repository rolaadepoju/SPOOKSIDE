// Sends one clearly-labelled test report to a deployed feedback relay and prints the answer.
// Reads RELAY_URL and FEEDBACK_TOKEN from the environment; never prints the token.
//
//   RELAY_URL=https://<your-relay-host>/ FEEDBACK_TOKEN=<token> node tools/feedback-relay/smoke.mjs
//
// Expect 200 { ok: true } and a "[Other] SPK-FB-TEST23" message in the Discord channel. Then run it
// once more with a wrong token and expect 401.

const url = process.env.RELAY_URL;
const token = process.env.FEEDBACK_TOKEN;
if (!url || !token) {
  console.error("Set RELAY_URL and FEEDBACK_TOKEN first.");
  process.exit(2);
}

const report = {
  reportId: "SPK-FB-TEST23",
  category: "other",
  categoryLabel: "Other",
  message: "Relay smoke test from tools/feedback-relay/smoke.mjs. @everyone must not ping.",
  context: {
    userId: 1,
    username: "relay_smoke_test",
    displayName: "Relay smoke test",
    level: null,
    build: "smoke",
    placeId: 0,
    placeRole: "Hub",
    environment: "studio",
    jobId: null,
    casualState: null,
    modeId: null,
    mapId: null,
    phase: null,
    submittedAt: Math.floor(Date.now() / 1000),
  },
  hints: {},
};

const response = await fetch(url, {
  method: "POST",
  headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
  body: JSON.stringify({ v: 1, report }),
});
console.log(response.status, await response.text());
process.exit(response.ok ? 0 : 1);
