// FINAL PASS · selected Hub (hybrid), Current Game state sheet, same-server transition. WIP, NOT APPROVED.
import { ic, sh, btn, frame, kb, pad, world, actor, nameTag, portrait, coin, lvl, bar, MONSTERS } from "../kit.mjs";
import { stamp, plaque } from "../parts.mjs";
import { gateTicket, ticketTabs } from "./30_hub_final.mjs";

// Shared pieces copied from 30_hub_final's private helpers (kept small on purpose).
function profile(phone = false) {
  const k = phone ? 0.64 : 1;
  const chip = sh("s-plaque night-glass plate-s", `<div class="row" style="gap:${12 * k}px;padding:${8 * k}px ${16 * k}px ${8 * k}px ${8 * k}px">
      <div style="position:relative;width:${56 * k}px;height:${56 * k}px;border-radius:50%;background:radial-gradient(circle at 50% 70%,#3A4468,#161A2A);border:${3 * k}px solid var(--bone);overflow:hidden">${portrait("werewolf", "position:absolute;inset:6% -14% -30%")}</div>
      <div class="col" style="gap:${5 * k}px"><span style="font:800 ${18 * k + (phone ? 3 : 0)}px/1 var(--f-ui)">Nightowl_42</span>
        <div class="row" style="gap:${8 * k}px">${lvl(7, 26 * k + 2)}${bar(62, { cls: "night", h: 8, style: `width:${110 * k}px;border-width:2px` })}<span class="row" style="gap:${5 * k}px;margin-left:${6 * k}px">${coin(16 * k + 3)}<span style="font:800 ${15 * k + 2}px/1 var(--f-ui)">1,240</span></span></div></div></div>`, { style: `--cut:${10 * k}px` });
  const seal = `<div class="col center" style="gap:3px">${sh("ibtn s-circle night-glass", ic("settings"), { tag: "button", style: `width:${52 * k}px;height:${52 * k}px;font-size:${26 * k}px;--edge:rgba(243,233,214,.4)` })}<span style="font:800 ${11 * k + 1}px/1 var(--f-ui);letter-spacing:.08em;text-transform:uppercase;color:var(--moon-text);text-shadow:0 1px 2px #000">Settings</span></div>`;
  return `<div class="row" style="gap:${12 * k}px;align-items:flex-start">${chip}${seal}</div>`;
}
const props = `<svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080">
  <g transform="translate(150 470)"><path d="M0 330 L6 30 Q70 -18 140 26 L146 330Z" fill="#2A2235" stroke="#0B0D16" stroke-width="5"/><path d="M73 40 V320 M18 60 h50 M80 60 h52" stroke="#0B0D16" stroke-width="4"/><circle cx="60" cy="190" r="5" fill="#F6C55E"/><circle cx="86" cy="190" r="5" fill="#F6C55E"/></g></svg>`;
const farPrompt = `<div class="abs col center" style="left:223px;top:420px;transform:translateX(-50%);gap:6px">${sh("s-tag night-glass plate-s", `<div class="row gap8" style="padding:6px 14px 6px 22px">${ic("locker", "", "font-size:20px")}<span style="font:800 15px/1 var(--f-ui);letter-spacing:.06em;text-transform:uppercase">Locker</span></div>`, { style: "--cut:7px" })}<i style="width:2px;height:22px;background:rgba(243,233,214,.45)"></i></div>`;
const hubWorld = (phone = false) => phone
  ? `${world("hub", { seed: 11 })}<div class="pt pt-gate abs" style="left:300px;top:90px;width:250px;height:290px"></div>${actor("werewolf", 360, 230, 150)}${actor("witch", 200, 250, 100)}${actor("skeleton", 590, 240, 110, { flip: true })}<div class="vignette"></div>`
  : `${world("hub", { seed: 11 })}${props}<div class="pt pt-gate abs" style="left:700px;top:250px;width:520px;height:600px"></div>
  ${actor("witch", 470, 600, 210)}${nameTag("hexley", 560, 590)}${actor("skeleton", 1250, 640, 220, { flip: true })}${nameTag("BoneDaddy", 1340, 628)}${actor("ghost", 1110, 560, 150)}${actor("werewolf", 820, 690, 330)}${nameTag("Nightowl_42", 960, 682, { you: true })}<div class="vignette"></div>`;

const finalDesktop = `${hubWorld()}${farPrompt}
  <div class="abs" style="left:32px;top:76px">${profile()}</div>
  <div class="abs" style="right:44px;bottom:48px">${ticketTabs("live")}</div>
  <div class="anno" data-n="1" style="left:520px;top:80px;max-width:420px">From A: your corner (profile, level, Coins, Settings seal). From C: the Gate Ticket carries the Current Game and four index tabs. From B: physical destinations show a world tag when they exist; the tabs never require walking.</div>`;

const phoneTabs = [["locker", "Locker"], ["rewards", "Rewards", true], ["profile", "Profile"], ["ranked", "Ranked", false, true]].map(([icon, l, dot, lock]) => `<div style="position:relative">${sh("s-ticket paper plate-s", `<div class="col center" style="width:72px;height:50px;gap:3px;color:var(--ink)">${ic(icon, "", "font-size:19px")}<span style="font:800 10px/1 var(--f-ui);letter-spacing:.05em;text-transform:uppercase">${l}</span></div>${dot ? '<i class="dot abs" style="right:-4px;top:-4px;width:11px;height:11px"></i>' : ""}${lock ? `<span class="abs" style="right:-4px;bottom:-4px;font-size:12px;color:var(--ink);background:var(--paper);border:1.5px solid var(--ink);border-radius:50%;padding:1px;line-height:0">${ic("lock")}</span>` : ""}`, { style: "--cut:6px", tag: "button" })}</div>`).join("");
const finalPhone = `${hubWorld(true)}
  <div class="abs row gap8" style="left:16px;top:6px;opacity:.5">${["menu", "help"].map((i) => `<div class="col center" style="width:30px;height:30px;border-radius:8px;background:rgba(14,16,24,.6);color:#fff;font-size:17px">${ic(i)}</div>`).join("")}</div>
  <div class="abs" style="left:16px;top:42px">${profile(true)}</div>
  <div class="abs col" style="right:16px;top:58px;gap:8px;align-items:flex-end"><div class="row" style="gap:6px">${phoneTabs}</div>${gateTicket("live", { phone: true })}</div>
  <div class="abs col center" style="right:22px;bottom:18px;width:66px;height:66px;border-radius:50%;border:2px dashed rgba(243,233,214,.4);color:rgba(243,233,214,.5);font-size:10px;font-family:var(--f-ui)">Jump</div>
  <div class="abs" style="left:16px;bottom:14px;width:290px;height:150px;border:2px dashed rgba(91,184,176,.45);border-radius:6px"><span class="guide-label" style="left:8px;top:6px;font-size:9px">Roblox thumbstick zone</span></div>`;

const arrow = (d, n) => `<svg class="abs" style="left:0;top:0;z-index:96;pointer-events:none" width="1920" height="1080"><defs><marker id="sa${n}" markerWidth="10" markerHeight="10" refX="8" refY="5" orient="auto"><path d="M0 0 L10 5 L0 10z" fill="#9FE3DB"/></marker></defs><path d="${d}" stroke="#9FE3DB" stroke-width="4" fill="none" stroke-dasharray="10 8" marker-end="url(#sa${n})"/></svg>`;
const finalController = `${hubWorld()}
  <div class="guide-safe" style="left:96px;top:54px;right:96px;bottom:54px"></div><span class="guide-label" style="left:104px;top:62px">TV title-safe 5%</span>
  <div class="abs" style="left:120px;top:96px">${profile()}</div>
  <div class="abs" style="right:120px;bottom:120px">${ticketTabs("live", { ticketFocus: true, glyphs: true })}</div>
  ${arrow("M1560 900 Q1500 800 1430 790", 1)}${arrow("M1380 760 L1660 760", 2)}
  <div class="abs row gap24 t-caption c-bone" style="left:50%;bottom:66px;transform:translateX(-50%);padding:10px 18px;background:rgba(14,16,24,.82);font-size:20px">
    <span class="row gap8">${pad("A")}Play</span><span class="row gap8">${pad("Y")}Locker</span><span class="row gap8">${pad("X")}Rewards</span><span class="row gap8">${kb("≡")}Settings</span></div>
  <div class="anno" data-n="1" style="left:700px;top:560px;max-width:430px">Initial focus PLAY. Up → the tab row (lands on Locker); Left/Right across tabs; Down → PLAY. B at the Hub root does nothing. Y/X/≡ shortcuts mean the couch never has to navigate at all.</div>`;

// ---------- Current Game state sheet ----------
const CG = [
  ["intermission", "INTERMISSION / LOADOUT", "Round is filling or players are picking. PLAY opens monster select."],
  ["live", "LIVE · JIP OPEN", "Joining mid-round is allowed. PLAY → quick loadout → step in."],
  ["closed", "LIVE · JIP CLOSED", "Late join closed. PLAY becomes NEXT GAME and queues you."],
  ["queued", "NEXT ROUND QUEUED", "You're in the next game. Press again (or B) to leave the queue."],
  ["joining", "STEPPING IN (pressed)", "Same-server: the transition card covers the move. No server words."],
  ["resting", "UNAVAILABLE", "Disabled with its reason on the ticket; still focusable."],
];
const cgSheet = `<div class="abs on-deep" style="inset:0;background:var(--deep-moon)"></div>
  <div class="abs col gap8" style="left:56px;top:40px"><span class="t-section c-candle">Current Game · this Hub's own round</span><span style="font:800 34px/1.1 var(--f-ui);color:var(--bone)">One ticket, six states. The ticket is the Current Game.</span>
  <span class="t-body c-moon" style="width:1780px;font-size:18px">Mode and map are printed on top, the big word is what pressing does, the status line says where the round is, the stub stamps the state word. Dot + word + line, never colour alone. Runtime phase names come from the Casual refactor and map onto these six, not the other way round.</span></div>
  <div class="abs" style="left:56px;top:210px;display:grid;grid-template-columns:repeat(3,580px);gap:40px 36px">${CG.map(([s, t, d]) => `<div class="col gap12"><span class="t-section c-candle">${t}</span>${gateTicket(s)}<span class="t-caption c-moon" style="width:540px;font-size:15px">${d}</span></div>`).join("")}</div>
  <div class="abs col gap12" style="left:56px;bottom:40px"><span class="t-section c-moon">Phone (same object, 0.58×, ≥ 56 pt tall)</span><div class="row gap24 phone">${gateTicket("live", { phone: true })}${gateTicket("closed", { phone: true })}${gateTicket("queued", { phone: true })}</div></div>`;

// ---------- Same-server transition ----------
function transitionCard({ scale = 1, stage = "full" } = {}) {
  const curl = (r, op, sc = 1) => {
    const pts = [];
    for (let t = 0; t <= Math.PI * 5; t += 0.06) {
      const rad = (10 + 34 * t) * sc;
      pts.push(`${(960 + rad * Math.cos(t + 1.2)).toFixed(1)} ${(540 + rad * Math.sin(t + 1.2) * 0.96).toFixed(1)}`);
    }
    return `<path d="M${pts.join(" L")}" fill="none" stroke="#F6C55E" stroke-width="${r}" stroke-linecap="round" stroke-linejoin="round" opacity="${op}"/>`;
  };
  if (stage === "wipe") {
    return `${world("hub", { seed: 11, dim: 0.2 })}<div class="pt pt-gate abs" style="left:700px;top:250px;width:520px;height:600px"></div>
      <svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080"><defs><radialGradient id="wipe"><stop offset=".55" stop-color="#0E1018"/><stop offset=".62" stop-color="#0E1018" stop-opacity="0"/></radialGradient></defs><circle cx="960" cy="560" r="760" fill="url(#wipe)"/>${curl(10, 0.9)}</svg>
      <div class="abs" style="right:44px;bottom:48px">${gateTicket("joining")}</div>`;
  }
  if (stage === "reveal") {
    return `${world("suburb", { seed: 3, pumpkin: { x: 1180, y: 690, s: 0.55 } })}${actor("werewolf", 700, 640, 330)}
      <svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080"><defs><radialGradient id="rev"><stop offset=".62" stop-color="#0E1018" stop-opacity="0"/><stop offset=".7" stop-color="#0E1018"/></radialGradient></defs><rect width="1920" height="1080" fill="url(#rev)"/></svg>
      <div class="abs col center" style="left:0;right:0;top:330px">${stamp("3", { bg: "var(--candle)", size: 120, rot: -4, style: "padding:10px 46px;border-width:7px" })}</div>`;
  }
  if (stage === "return") {
    return `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 50%,#1E2336,#0E1018 70%)"></div>
      <svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080">${curl(8, 0.35)}</svg>
      <div class="abs col center" style="left:0;right:0;top:400px;gap:16px"><span class="t-section c-candle" style="font-size:22px">Back through the Gate</span><span style="font:800 54px/1 var(--f-ui);color:var(--bone);letter-spacing:.02em">Next game in 0:25</span><span class="t-note c-moon" style="font-size:28px">Your haul is saved.</span></div>`;
  }
  return `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 50%,#1E2336,#0E1018 70%)"></div>
    <svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080">${curl(9, 0.32)}</svg>
    <div class="abs col center" style="left:0;right:0;top:250px;gap:18px">
      <span class="t-section c-candle" style="font-size:22px;letter-spacing:.2em">Through the Gate</span>
      ${stamp("Keep the Pumpkin", { bg: "var(--candle)", size: 76, rot: -3, style: "padding:14px 34px;border-width:6px" })}
      <span style="font:800 26px/1 var(--f-ui);color:var(--bone);letter-spacing:.08em;text-transform:uppercase;margin-top:10px">Crooked Suburb</span>
      <div class="row gap16" style="margin-top:34px">${sh("s-panel paper plate-s", `<div class="row gap16" style="padding:14px 22px">${ic("pumpkin", "c-pumpkin", "font-size:40px;--icon-cut:var(--paper)")}<span style="font:700 22px/1.25 var(--f-ui);color:var(--ink);width:520px">Hold the pumpkin to score. First to 2,000 wins. Too hot? Throw it.</span></div>`, { style: "--cut:12px" })}</div>
      <div class="row gap12 c-moon" style="margin-top:40px;font:700 18px/1 var(--f-ui)">${ic("soon", "", "font-size:28px;color:var(--candle)")}Lighting the lanterns…</div>
    </div>
    <div class="abs row gap24" style="left:50%;bottom:60px;transform:translateX(-50%)">${MONSTERS.map((m) => `<div class="pt pt-${m.id}" style="width:120px;height:140px;opacity:.9"></div>`).join("")}</div>`;
}
const mini = (html, label) => `<div class="col gap8"><div style="position:relative;width:520px;height:292px;overflow:hidden;border:2px solid #2A3048"><div style="position:absolute;left:0;top:0;width:1920px;height:1080px;transform:scale(${520 / 1920});transform-origin:0 0;overflow:hidden">${html}</div></div><span class="t-caption c-moon" style="font-size:14px">${label}</span></div>`;
const transition = `<div class="abs on-deep" style="inset:0;background:#07080C"></div>
  <div class="abs" style="left:40px;top:40px;width:1240px;height:698px;overflow:hidden;border:2px solid #2A3048"><div style="position:absolute;left:0;top:0;width:1920px;height:1080px;transform:scale(${1240 / 1920});transform-origin:0 0">${transitionCard()}</div></div>
  <div class="abs col gap8" style="left:40px;top:760px;width:1240px"><span class="t-section c-candle">Same-server Casual transition · "Through the Gate"</span>
  <span class="t-body c-moon" style="font-size:18px">Covers the reposition and map setup inside this Hub server. Never "finding a server", "connecting" or "teleporting". Kicker, mode stamp, map, one objective line, carved-eyes loader with lantern flavour. Holds ≥ 1.2 s, ends on the server's Countdown deadline, then the Curl opens on the map and 3 · 2 · 1 stamps. Reduced Motion: cross-fades instead of the Curl wipe.</span></div>
  <div class="abs col gap24" style="left:1340px;top:40px">${mini(transitionCard({ stage: "wipe" }), "1 · PLAY pressed: ticket stamps STEP IN, an ink Curl closes over the Gate (350 ms)")}${mini(transitionCard({ stage: "reveal" }), "3 · Curl opens on the map, 3 · 2 · 1 on the server deadline")}${mini(transitionCard({ stage: "return" }), "4 · After results: Back through the Gate, then the social Hub")}</div>`;

export const frames = [
  frame({ id: "HUB-SELECTED-final-desktop", title: "Selected Hub (hybrid) · desktop", body: finalDesktop, final: true }),
  frame({ id: "HUB-SELECTED-final-phone", title: "Selected Hub (hybrid) · phone", cls: "f-phone phone", body: finalPhone, final: true }),
  frame({ id: "HUB-SELECTED-controller", title: "Selected Hub (hybrid) · controller / TV", cls: "f-desk tv", body: finalController, final: true }),
  frame({ id: "CURRENT-GAME-state-sheet", title: "Current Game / Gate Ticket states", body: cgSheet, final: true }),
  frame({ id: "SAME-SERVER-transition", title: "Same-server transition", body: transition, final: true }),
];
