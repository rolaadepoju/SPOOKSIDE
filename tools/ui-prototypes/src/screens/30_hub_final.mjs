// FINAL PASS · Hub navigation concepts A / B / C and the selected hybrid. WIP, NOT APPROVED.
// Rule changes vs V1: "paper is for things, night is for places" and the display serif only for
// PLAY, monster names, result moments and stamps.
import { ic, sh, btn, ibtn, frame, kb, pad, world, actor, nameTag, portrait, coin, lvl, bar, MONSTERS, monsterCard } from "../kit.mjs";
import { stamp, plaque, challengeCard } from "../parts.mjs";

// ---------- Gate Ticket v1.1: Current Game is printed on the ticket ----------
const ST = {
  intermission: { label: "PLAY", dot: "var(--candle-deep)", line: "Starts in 0:14 · 8 ready", stub: "Soon" },
  live: { label: "PLAY", dot: "var(--moss-ink)", line: "Live · 2:10 left · 11/16", stub: "Live" },
  closed: { label: "NEXT GAME", dot: "var(--ink-muted)", line: "This round is closing · next one soon", stub: "Closing" },
  queued: { label: "YOU'RE IN", dot: "var(--moss-ink)", line: "Next game in 0:40 · we'll bring you", stub: "In" },
  joining: { label: "STEP IN", dot: "var(--candle-deep)", line: "Into the Gate…", stub: "Go" },
  resting: { label: "PLAY", dot: "var(--rose-ink)", line: "Games are resting. Back soon.", stub: "Rest" },
};
export function gateTicket(state = "live", { w = 540, h = 170, phone = false, focus = false, glyph = "" } = {}) {
  const s = ST[state];
  const k = phone ? 0.58 : 1;
  const stubW = Math.round(h * 0.82);
  const rest = state === "resting";
  return sh(`ticket s-ticket ${rest ? "is-disabled" : "candle"} plate-l ${focus ? "is-hover" : ""}`,
    `<div class="abs col" style="left:${40 * k}px;top:0;bottom:0;right:${stubW + 12 * k}px;justify-content:center;gap:${4 * k}px">
       <span class="row" style="gap:${8 * k}px;font:800 ${14 * k + (phone ? 2 : 0)}px/1 var(--f-ui);letter-spacing:.1em;text-transform:uppercase;color:var(--ink-2)">${ic("pumpkin", "c-pumpkin", `font-size:${18 * k + 2}px;--icon-cut:var(--candle)`)}Keep the Pumpkin${phone ? "" : " · Crooked Suburb"}</span>
       <span class="row" style="gap:${12 * k}px">${glyph}<span style="font:900 ${phone ? (s.label.length > 6 ? 23 : 40) : s.label.length > 6 ? 46 : 64}px/1 var(--f-display);letter-spacing:.01em;color:var(--ink);white-space:nowrap">${s.label}</span></span>
       <span class="row" style="gap:${8 * k}px;font:700 ${17 * k + (phone ? 2 : 0)}px/1.1 var(--f-ui);color:var(--ink);white-space:nowrap;overflow:hidden"><i style="flex:none;width:${12 * k + 1}px;height:${12 * k + 1}px;border-radius:50%;background:${s.dot};border:2px solid var(--ink)"></i>${phone ? s.line.split(" · ").slice(0, 2).join(" · ") : s.line}</span>
     </div>
     <div class="perf" style="right:${stubW}px"></div>
     <div class="abs col center" style="right:0;top:0;bottom:0;width:${stubW}px;gap:${6 * k}px">
       ${state === "queued" ? `<span style="font-size:${46 * k}px;color:var(--moss-ink)">${ic("ready")}</span>` : ic("curl", "", `font-size:${44 * k + 4}px;color:var(--ink)`)}
       <span style="font:900 ${13 * k + 2}px/1 var(--f-ui);letter-spacing:.12em;text-transform:uppercase;border:2.5px solid var(--ink);padding:${4 * k + 1}px ${7 * k + 1}px;transform:rotate(-6deg)">${s.stub}</span>
     </div>`,
    { style: `width:${w * k}px;height:${h * k}px;--cut:${14 * k}px`, focus, tag: "button" });
}

// ---------- shared chrome ----------
function profile({ phone = false, settings = false, menu = false, coins = true, focus = "" } = {}) {
  const k = phone ? 0.64 : 1;
  const chip = sh("s-plaque night-glass plate-s", `<div class="row" style="gap:${12 * k}px;padding:${8 * k}px ${16 * k}px ${8 * k}px ${8 * k}px">
      <div style="position:relative;width:${56 * k}px;height:${56 * k}px;border-radius:50%;background:radial-gradient(circle at 50% 70%,#3A4468,#161A2A);border:${3 * k}px solid var(--bone);overflow:hidden">${portrait("werewolf", "position:absolute;inset:6% -14% -30%")}</div>
      <div class="col" style="gap:${5 * k}px"><span style="font:800 ${18 * k + (phone ? 3 : 0)}px/1 var(--f-ui)">Nightowl_42</span>
        <div class="row" style="gap:${8 * k}px">${lvl(7, 26 * k + 2)}${bar(62, { cls: "night", h: 8, style: `width:${110 * k}px;border-width:2px` })}${coins ? `<span class="row" style="gap:${5 * k}px;margin-left:${6 * k}px">${coin(16 * k + 3)}<span style="font:800 ${15 * k + 2}px/1 var(--f-ui)">1,240</span></span>` : ""}</div></div></div>`, { style: `--cut:${10 * k}px`, focus: focus === "profile" });
  const seal = (icon, label) => `<div class="col center" style="gap:3px">${sh(`ibtn s-circle night-glass ${focus === icon ? "is-hover" : ""}`, ic(icon), { tag: "button", style: `width:${52 * k}px;height:${52 * k}px;font-size:${26 * k}px;--edge:rgba(243,233,214,.4)`, focus: focus === icon })}<span style="font:800 ${11 * k + 1}px/1 var(--f-ui);letter-spacing:.08em;text-transform:uppercase;color:var(--moon-text);text-shadow:0 1px 2px #000">${label}</span></div>`;
  return `<div class="row" style="gap:${12 * k}px;align-items:flex-start">${chip}${settings ? seal("settings", "Settings") : ""}${menu ? seal("menu", "Menu") : ""}</div>`;
}
const hubWorld = ({ props = false, dim = 0, phone = false } = {}) => `${world("hub", { seed: 11, dim })}
  ${props ? worldProps() : ""}
  <div class="pt pt-gate abs" style="left:700px;top:250px;width:520px;height:600px;${dim ? `filter:brightness(${1 - dim})` : ""}"></div>
  ${actor("witch", 470, 600, 210, { dim })}${phone ? "" : nameTag("hexley", 560, 590)}
  ${actor("skeleton", 1250, 640, 220, { flip: true, dim })}${phone ? "" : nameTag("BoneDaddy", 1340, 628)}
  ${actor("ghost", 1110, 560, 150, { dim })}
  ${actor("werewolf", 820, 690, 330, { dim })}${phone ? "" : nameTag("Nightowl_42", 960, 682, { you: true })}
  <div class="vignette"></div>`;

// Physical Hub destinations (B): the real ones are Blender props; these are stand-ins.
function worldProps() {
  return `<svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080">
    <g transform="translate(150 470)"><path d="M0 330 L6 30 Q70 -18 140 26 L146 330Z" fill="#2A2235" stroke="#0B0D16" stroke-width="5"/><path d="M73 40 V320 M18 60 h50 M80 60 h52" stroke="#0B0D16" stroke-width="4"/><circle cx="60" cy="190" r="5" fill="#F6C55E"/><circle cx="86" cy="190" r="5" fill="#F6C55E"/><ellipse cx="73" cy="335" rx="110" ry="22" fill="url(#pool)"/></g>
    <g transform="translate(1520 560)"><path d="M14 0 v250 M196 0 v250" stroke="#0B0D16" stroke-width="10"/><path d="M0 20 L210 10 L214 150 L4 158Z" fill="#3A2C22" stroke="#0B0D16" stroke-width="5"/>
      <path d="M24 34 h56 v62 h-56z M98 30 h44 v40 h-44z M150 40 h46 v70 h-46z M100 82 h38 v52 h-38z" fill="#E9DCBF" stroke="#0B0D16" stroke-width="3"/><circle cx="52" cy="38" r="4" fill="#F26B82"/><circle cx="120" cy="34" r="4" fill="#F6C55E"/></g>
  </svg>`;
}
const worldPrompt = (x, y, label, icon, glyph = "", near = false) => `<div class="abs col center" style="left:${x}px;top:${y}px;transform:translateX(-50%);gap:6px">
  ${sh(`s-tag ${near ? "paper" : "night-glass"} plate-s`, `<div class="row gap8" style="padding:6px 14px 6px 22px">${ic(icon, "", `font-size:20px;color:${near ? "var(--ink)" : "var(--bone)"}`)}<span style="font:800 15px/1 var(--f-ui);letter-spacing:.06em;text-transform:uppercase;color:${near ? "var(--ink)" : "var(--bone)"}">${label}</span>${glyph}</div>`, { style: "--cut:7px" })}
  <i style="width:2px;height:22px;background:rgba(243,233,214,.45)"></i></div>`;

// A night book (a place) holding paper things.
const nightBook = (x, y, w, h, title, body, sub = "") => `<div class="abs" style="left:${x}px;top:${y}px">${sh("s-panel night plate-l", `<div class="abs row between" style="left:30px;right:24px;top:22px"><div class="col gap4"><span class="t-section c-moon" style="font-size:13px">${sub}</span><span style="font:800 30px/1 var(--f-ui);letter-spacing:.04em;text-transform:uppercase;color:var(--bone)">${title}</span></div><div class="row gap8">${kb("Esc")}${sh("ibtn s-circle night-glass s", ic("close"), { tag: "button", style: "--edge:rgba(243,233,214,.4)" })}</div></div>${body}`, { style: `width:${w}px;height:${h}px;--cut:18px;--edge:var(--night-line)` })}</div>`;
const lockerBody = `<div class="abs row gap24" style="left:30px;top:100px">${MONSTERS.map((m, i) => monsterCard(m, { state: i === 0 ? "selected" : "default", w: 160, h: 236, compact: true })).join("")}</div>`;
const rewardsBody = `<div class="abs col gap12" style="left:30px;top:100px;transform:scale(.82);transform-origin:0 0">${challengeCard({ title: "Knock the pumpkin loose 3 times", progress: 3, of: 3, state: "complete", w: 860 })}${challengeCard({ title: "Hold the pumpkin for 60 seconds", progress: 47, of: 60, w: 860 })}${challengeCard({ title: "Play 3 matches", progress: 3, of: 3, state: "claimed", reward: "+100", w: 860 })}</div>`;

// ---------- A · Evolved rail: a pocket strip of crooked sign tabs under your profile ----------
const TABS = [["locker", "Locker"], ["rewards", "Rewards", true], ["profile", "Profile"], ["ranked", "Ranked", false, true], ["settings", "Settings"]];
function pocketStrip({ focus = -1, phone = false, open = -1 } = {}) {
  const k = phone ? 0.8 : 1;
  return `<div class="row" style="gap:${8 * k}px;align-items:flex-start;margin-left:${6 * k}px">${TABS.map(([icon, l, dot, lock], i) => {
    const f = i === focus, o = i === open;
    return `<div style="position:relative;transform:rotate(${[-2, 1.5, -1, 2, -1.5][i]}deg)${f || o ? " translateY(4px)" : ""}">${sh(`s-plaque ${o ? "candle" : "night-glass"} plate-s ${f ? "is-hover" : ""}`,
      `<div class="col center" style="width:${64 * k}px;height:${58 * k}px;gap:${4 * k}px;color:${o ? "var(--ink)" : "var(--bone)"}">${ic(icon, "", `font-size:${24 * k}px`)}<span style="font:800 ${11 * k + 1}px/1 var(--f-ui);letter-spacing:.06em;text-transform:uppercase">${lock ? `${l}` : l}</span></div>
       ${dot ? `<i class="dot abs" style="right:-4px;top:-4px;width:12px;height:12px"></i>` : ""}${lock ? `<span class="abs" style="right:-6px;bottom:-6px;font-size:${16 * k}px;color:var(--bone);background:var(--night);border:2px solid var(--night-line);border-radius:50%;padding:2px;line-height:0">${ic("lock")}</span>` : ""}`,
      { style: `--cut:${8 * k}px`, focus: f, tag: "button" })}</div>`;
  }).join("")}</div>`;
}
function hubA(state = "live", { panel = false, focus = -1, ticketFocus = false, glyphs = false } = {}) {
  return `${hubWorld({ dim: panel ? 0.5 : 0 })}
  <div class="abs col" style="left:32px;top:76px;gap:14px">${profile()}${pocketStrip({ focus, open: panel ? 0 : -1 })}</div>
  ${panel ? nightBook(40, 300, 760, 420, "Locker", lockerBody, "Werewolf · skins") : ""}
  <div class="abs" style="right:44px;bottom:48px">${gateTicket(state, { focus: ticketFocus, glyph: glyphs ? pad("A") : "" })}</div>`;
}

// ---------- B · World-first: the town is the menu, one quick-menu seal for speed ----------
const QUICK = [["locker", "Locker", "Y"], ["rewards", "Rewards", "X"], ["profile", "Profile", ""], ["ranked", "Ranked", ""], ["settings", "Settings", ""]];
const quickMenu = (focus = 0) => sh("s-panel paper plate-l", `<div class="col" style="padding:10px 0;width:300px">${QUICK.map(([i, l, g], n) => `<div class="row gap12" style="padding:10px 18px;${n === focus ? "background:var(--candle);box-shadow:inset 0 0 0 3px var(--ink)" : n ? "border-top:2px dashed rgba(27,22,38,.18)" : ""}">${ic(i, "", "font-size:24px;color:var(--ink)")}<span style="font:800 18px/1 var(--f-ui);color:var(--ink);flex:1">${l}</span>${n === 1 ? '<i class="dot"></i>' : ""}${n === 3 ? `<span class="row gap4 t-caption c-ink2">${ic("lock", "", "font-size:15px")}Lv 10</span>` : ""}${g ? pad(g) : ""}</div>`).join("")}</div>`, { style: "--cut:12px" });
function hubB(state = "live", { panel = false, ticketFocus = false, glyphs = false, near = true } = {}) {
  return `${hubWorld({ props: true, dim: panel ? 0.35 : 0 })}
  ${worldPrompt(223, 420, "Locker", "locker", near ? kb("E") : "", near)}${worldPrompt(1625, 500, "Rewards", "rewards")}
  <i class="dot abs" style="left:1712px;top:494px"></i>
  <div class="abs" style="left:32px;top:76px">${profile({ menu: true, focus: panel ? "menu" : "" })}</div>
  ${panel ? `<div class="abs" style="left:380px;top:150px">${quickMenu(0)}</div>` : ""}
  <div class="abs" style="right:44px;bottom:48px">${gateTicket(state, { focus: ticketFocus, glyph: glyphs ? pad("A") : "" })}</div>`;
}

// ---------- C · Ticket wallet: every destination is a ticket tucked behind PLAY ----------
const WAL = [["ranked", "Ranked", false, true], ["profile", "Profile"], ["rewards", "Rewards", true], ["locker", "Locker"]];
function wallet(state = "live", { focus = -1, phone = false, pulled = -1, glyphs = false, ticketFocus = false } = {}) {
  const k = phone ? 0.58 : 1;
  const peek = 50 * k;
  const tickets = WAL.map(([icon, l, dot, lock], i) => {
    const up = i === focus || i === pulled ? 22 * k : 0;
    const shift = [30, 6, 46, 18][i] * k;
    return `<div class="abs" style="right:${shift}px;bottom:${170 * k - 14 * k + (WAL.length - 1 - i) * peek + up}px;transform:rotate(${[2.5, -2, 1.5, -1][i]}deg);z-index:${i}">${sh(`s-ticket ${i === pulled ? "candle" : "paper"} plate-s ${i === focus ? "is-hover" : ""}`,
      `<div class="row" style="height:${peek}px;padding:0 ${18 * k}px;gap:${10 * k}px;color:var(--ink)">${ic(icon, "", `font-size:${24 * k + 2}px`)}<span style="font:800 ${17 * k + 3}px/1 var(--f-ui);letter-spacing:.06em;text-transform:uppercase">${l}</span>${lock ? `<span class="row gap4" style="font:700 ${13 * k + 2}px/1 var(--f-ui);color:var(--ink-2)">${ic("lock", "", "font-size:14px")}Lv 10</span>` : ""}${i === focus && glyphs ? pad("A") : ""}</div>
       ${dot ? `<i class="dot abs" style="right:-5px;top:-5px"></i>` : ""}`,
      { style: `width:${300 * k}px;height:${84 * k}px;--cut:${10 * k}px`, focus: i === focus, tag: "button" })}</div>`;
  }).join("");
  return `<div style="position:relative;width:${540 * k}px;height:${170 * k + WAL.length * peek + 10}px">${tickets}<div class="abs" style="right:0;bottom:0;z-index:9">${gateTicket(state, { phone, focus: ticketFocus, glyph: glyphs && ticketFocus ? pad("A") : "" })}</div></div>`;
}
// C (revised): the destinations are index tabs riding on the ticket's top edge.
export function ticketTabs(state = "live", { focus = -1, pulled = -1, glyphs = false, ticketFocus = false, w = 540 } = {}) {
  const order = [["locker", "Locker"], ["rewards", "Rewards", true], ["profile", "Profile"], ["ranked", "Ranked", false, true]];
  const tw = Math.floor((w - 70) / 4);
  const tabs = order.map(([icon, l, dot, lock], i) => {
    const f = i === focus, o = i === pulled;
    return `<div style="position:relative;transform:translateY(${f || o ? -10 : 0}px) rotate(${[-1.5, 1, -0.8, 1.6][i]}deg)">${sh(`s-ticket ${o ? "candle" : "paper"} plate-s`,
      `<div class="row center" style="height:52px;gap:8px;color:var(--ink);padding-bottom:6px">${f && glyphs ? pad("A") : ic(icon, "", "font-size:22px")}<span style="font:800 15px/1 var(--f-ui);letter-spacing:.06em;text-transform:uppercase">${l}</span></div>
       ${dot ? '<i class="dot abs" style="right:-5px;top:-5px"></i>' : ""}${lock ? `<span class="abs row gap4" style="right:6px;top:-12px;font:800 11px/1 var(--f-ui);color:var(--bone);background:var(--ink);padding:3px 6px">${ic("lock", "", "font-size:11px")}Lv 10</span>` : ""}`,
      { style: `width:${tw}px;height:62px;--cut:8px`, focus: f, tag: "button" })}</div>`;
  }).join("");
  return `<div class="col" style="align-items:flex-end;gap:0"><div class="row" style="gap:8px;margin-right:22px;margin-bottom:-12px;position:relative;z-index:0">${tabs}</div><div style="position:relative;z-index:1">${gateTicket(state, { focus: ticketFocus, glyph: glyphs && ticketFocus ? pad("A") : "" })}</div></div>`;
}
function hubC(state = "live", { panel = false, focus = -1, ticketFocus = false, glyphs = false } = {}) {
  return `${hubWorld({ dim: panel ? 0.5 : 0 })}
  <div class="abs" style="left:32px;top:76px">${profile({ settings: true })}</div>
  ${panel ? nightBook(40, 250, 920, 520, "Rewards", rewardsBody, "Challenges") : ""}
  <div class="abs" style="right:44px;bottom:48px">${ticketTabs(state, { focus, pulled: panel ? 1 : -1, glyphs, ticketFocus })}</div>
  ${glyphs ? `<div class="abs row gap24 t-caption c-bone" style="left:50%;bottom:22px;transform:translateX(-50%);padding:8px 16px;background:rgba(14,16,24,.82);font-size:16px"><span class="row gap8">${pad("A")}Open</span><span class="row gap8">${pad("B")}Back</span><span class="row gap8">${kb("≡")}Settings</span></div>` : ""}`;
}

// ---------- phone ----------
const topbar = `<div class="abs row gap8" style="left:16px;top:6px;opacity:.5">${["menu", "help"].map((i) => `<div class="col center" style="width:30px;height:30px;border-radius:8px;background:rgba(14,16,24,.6);color:#fff;font-size:17px">${ic(i)}</div>`).join("")}</div>`;
const jump = `<div class="abs col center" style="right:22px;bottom:18px;width:66px;height:66px;border-radius:50%;border:2px dashed rgba(243,233,214,.4);color:rgba(243,233,214,.5);font-size:10px;font-family:var(--f-ui)">Jump</div>`;
const stick = `<div class="abs" style="left:16px;bottom:14px;width:290px;height:150px;border:2px dashed rgba(91,184,176,.45);border-radius:6px"><span class="guide-label" style="left:8px;top:6px;font-size:9px">Roblox thumbstick zone</span></div>`;
const phoneWorld = `${world("hub", { seed: 11 })}<div class="pt pt-gate abs" style="left:300px;top:90px;width:250px;height:290px"></div>${actor("werewolf", 360, 230, 150)}${actor("witch", 200, 250, 100)}${actor("skeleton", 590, 240, 110, { flip: true })}<div class="vignette"></div>${topbar}${stick}${jump}`;
function phoneHub(c) {
  const chip = `<div class="abs" style="left:16px;top:42px">${profile({ phone: true, settings: c === "C", menu: c === "B" })}</div>`;
  if (c === "A") return `${phoneWorld}<div class="abs col" style="left:16px;top:42px;gap:8px">${profile({ phone: true })}${pocketStrip({ phone: true })}</div><div class="abs" style="right:16px;top:130px">${gateTicket("live", { phone: true })}</div>`;
  if (c === "B") return `${phoneWorld}${chip}<div class="abs" style="left:420px;top:150px;transform:scale(.62);transform-origin:0 0">${worldPrompt(0, 0, "Locker", "locker", "", true)}</div><div class="abs" style="right:16px;top:130px">${gateTicket("live", { phone: true })}</div>`;
  // C on phone: the four tickets sit above PLAY as a row of 48 pt tabs (no tiny peeks).
  const tabs = WAL.slice().reverse().map(([icon, l, dot, lock]) => `<div style="position:relative">${sh("s-ticket paper plate-s", `<div class="col center" style="width:72px;height:50px;gap:3px;color:var(--ink)">${ic(icon, "", "font-size:19px")}<span style="font:800 10px/1 var(--f-ui);letter-spacing:.05em;text-transform:uppercase">${l}</span></div>${dot ? '<i class="dot abs" style="right:-4px;top:-4px;width:11px;height:11px"></i>' : ""}${lock ? `<span class="abs" style="right:-4px;bottom:-4px;font-size:12px;color:var(--ink);background:var(--paper);border:1.5px solid var(--ink);border-radius:50%;padding:1px;line-height:0">${ic("lock")}</span>` : ""}`, { style: "--cut:6px", tag: "button" })}</div>`).join("");
  return `${phoneWorld}${chip}<div class="abs col" style="right:16px;top:58px;gap:8px;align-items:flex-end"><div class="row" style="gap:6px">${tabs}</div>${gateTicket("live", { phone: true })}</div>`;
}

// ---------- state sheets ----------
const cell = (html, label, { phone = false } = {}) => {
  const sc = phone ? 0.5 : 0.22;
  const w = (phone ? 844 : 1920) * sc, h = (phone ? 390 : 1080) * sc;
  return `<div class="col gap8"><div style="position:relative;width:${w}px;height:${h}px;overflow:hidden;border:2px solid #2A3048"><div class="${phone ? "phone" : ""}" style="position:absolute;left:0;top:0;width:${phone ? 844 : 1920}px;height:${phone ? 390 : 1080}px;transform:scale(${sc});transform-origin:0 0;overflow:hidden;background:var(--moon-base)">${html}</div></div><span class="t-caption c-moon" style="font-size:14px">${label}</span></div>`;
};
function sheet(c, fn, title, blurb) {
  const cells = [
    [fn("live"), "1 · Social hub (live game in progress)"], [fn("intermission"), "2 · Intermission"], [fn("live"), "3 · Live · JIP open"], [fn("closed"), "4 · Live · JIP closed"],
    [fn("queued"), "5 · Next round queued"], [fn("live", { panel: true }), "6 · Secondary panel open"], [fn("live", { focus: c === "B" ? -1 : 0, panel: c === "B", glyphs: true, ticketFocus: c === "B" ? false : false }), "7 · Controller focus"],
  ];
  return `<div class="abs on-deep" style="inset:0;background:var(--deep-moon)"></div>
  <div class="abs col gap8" style="left:48px;top:36px"><span class="t-section c-candle">Hub concept ${c}</span><span style="font:800 34px/1.1 var(--f-ui);color:var(--bone)">${title}</span><span class="t-body c-moon" style="width:1800px;font-size:18px">${blurb}</span></div>
  <div class="abs" style="left:48px;top:190px;display:grid;grid-template-columns:repeat(4,422px);gap:26px 28px">${cells.map(([h, l]) => cell(h, l)).join("")}${cell(phoneHub(c), "8 · Landscape phone", { phone: true })}</div>`;
}

const BLURB = {
  A: "Evolved rail. Your corner, top-left: profile plaque plus five small crooked sign tabs (icon + short label) instead of a full-height column. ≈ 360 × 150 px total. Expands by focus, never by hover.",
  B: "World-first. Persistent UI is only your profile, one Menu seal and the Gate Ticket. Locker, Rewards and Ranked are places in the town with prompts that appear when you're near; the Menu seal opens the same list from anywhere.",
  C: "Ticket with index tabs. Locker, Rewards, Profile and Ranked are paper index tabs riding on the Gate Ticket, so PLAY and every destination are one object in one corner. Settings is a seal by your profile. First form (a fanned stack) was rejected: it was a sidebar on the right.",
};

export const frames = [
  frame({ id: "HUB-A-social-desktop", title: "Hub A · evolved rail · social", body: hubA("live"), final: true }),
  frame({ id: "HUB-A-live-desktop", title: "Hub A · JIP closed + Locker open", body: hubA("closed", { panel: true }), final: true }),
  frame({ id: "HUB-A-phone", title: "Hub A · phone", cls: "f-phone phone", body: phoneHub("A"), final: true }),
  frame({ id: "HUB-A-states", title: "Hub A · state sheet", body: sheet("A", (s, o = {}) => hubA(s, o), "Evolved rail: pocket strip of sign tabs", BLURB.A), final: true }),
  frame({ id: "HUB-B-social-desktop", title: "Hub B · world-first · social", body: hubB("live"), final: true }),
  frame({ id: "HUB-B-live-desktop", title: "Hub B · intermission + quick menu", body: hubB("intermission", { panel: true }), final: true }),
  frame({ id: "HUB-B-phone", title: "Hub B · phone", cls: "f-phone phone", body: phoneHub("B"), final: true }),
  frame({ id: "HUB-B-states", title: "Hub B · state sheet", body: sheet("B", (s, o = {}) => hubB(s, o), "World-first: the town is the menu", BLURB.B), final: true }),
  frame({ id: "HUB-C-social-desktop", title: "Hub C · ticket wallet · social", body: hubC("live"), final: true }),
  frame({ id: "HUB-C-live-desktop", title: "Hub C · live + Rewards pulled", body: hubC("live", { panel: true }), final: true }),
  frame({ id: "HUB-C-phone", title: "Hub C · phone", cls: "f-phone phone", body: phoneHub("C"), final: true }),
  frame({ id: "HUB-C-controller", title: "Hub C · controller focus on Rewards", cls: "f-desk tv", body: hubC("live", { focus: 1, glyphs: true }), final: true }),
  frame({ id: "HUB-C-v0-stack-rejected", title: "Hub C first form: stacked wallet (rejected: a sidebar on the right)", body: `${hubWorld()}<div class="abs" style="left:32px;top:76px">${profile({ settings: true })}</div><div class="abs" style="right:44px;bottom:48px">${wallet("live")}</div>`, final: true }),
  frame({ id: "HUB-C-states", title: "Hub C · state sheet", body: sheet("C", (s, o = {}) => hubC(s, o), "Ticket wallet: every destination is a ticket", BLURB.C), final: true }),
];
