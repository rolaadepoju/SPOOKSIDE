// 05 HUB: Hub HUD (HUB-01), Hub navigation, PLAY / Current Game (CG-*).
import { ic, sh, btn, ibtn, coin, bar, portrait, world, actor, nameTag, frame, pad, lvl } from "../kit.mjs";

// The recommended PLAY: Gate Ticket. `state` drives the Current Game slip above it.
export function playTicket({ w = 470, h = 148, label = "PLAY", focus = false, state = "live", glyph = "", phone = false } = {}) {
  const disabled = state === "unavailable";
  const joining = state === "joining";
  const fill = disabled ? "is-disabled" : "candle";
  const stubW = Math.round(h * 0.86);
  return sh(
    `ticket s-ticket ${fill} plate-l ${focus ? "is-hover" : ""}`,
    `<div class="abs row" style="left:${phone ? 26 : 40}px;top:0;bottom:0;right:${stubW}px;gap:${phone ? 10 : 16}px">
       ${glyph}${joining ? ic("soon", "", `font-size:${phone ? 34 : 52}px`) : ic("play", "", `font-size:${phone ? 30 : 46}px`)}
       <span class="t-hero" style="font-size:${joining ? (phone ? 24 : 40) : phone ? 36 : 64}px;letter-spacing:.02em">${joining ? "Joining…" : label}</span>
     </div>
     <div class="perf" style="right:${stubW}px"></div>
     <div class="abs col center" style="right:0;top:0;bottom:0;width:${stubW}px;gap:4px">
       ${ic("curl", "", `font-size:${phone ? 34 : 56}px;${disabled ? "" : "color:var(--ink)"}`)}
       <span class="t-hud-label" style="font-size:${phone ? 10 : 12}px">${disabled ? "Closed" : "Admit one"}</span>
     </div>`,
    { style: `width:${w}px;height:${h}px;--cut:14px`, focus, tag: "button" }
  );
}

// Current Game slip: the paper note pinned above the ticket.
const CG = {
  intermission: { dot: "var(--candle)", k: "Next game", line: "Starting soon · 6/16", sub: "Pick your monster when it opens" },
  loadout: { dot: "var(--candle)", k: "Picking monsters", line: "Picking monsters · 11/16", sub: "You can still get in" },
  live: { dot: "var(--moss-ink)", k: "In progress", line: "In progress · 2:10 left", sub: "Jump in now · 11/16" },
  closed: { dot: "var(--ink-muted)", k: "Closing", line: "Last minute · 0:48 left", sub: "Next game right after" },
  post: { dot: "var(--teal-ink)", k: "Results", line: "Results are up", sub: "Next game in 0:25" },
  next: { dot: "var(--candle-deep)", k: "Next game", line: "New game · be first in", sub: "Keep · Crooked Suburb" },
  joining: { dot: "var(--candle-deep)", k: "Joining", line: "Heading to Crooked Suburb", sub: "Hold tight" },
  unavailable: { dot: "var(--rose-ink)", k: "Resting", line: "Matches are resting. Back soon.", sub: "Your progress is safe" },
};
export function currentGame(state = "live", { w = 470, phone = false } = {}) {
  const s = CG[state];
  return sh(
    "s-panel paper tilt-l plate-s",
    `<div class="col" style="padding:${phone ? "10px 14px 12px" : "16px 22px 18px"};gap:${phone ? 4 : 6}px">
       <div class="row between"><span class="t-section c-ink2" style="font-size:${phone ? 11 : 14}px">Current game</span>
         <span class="row gap8 t-caption c-ink" style="font-size:${phone ? 12 : 15}px"><i style="width:${phone ? 9 : 12}px;height:${phone ? 9 : 12}px;border-radius:50%;background:${s.dot};border:2px solid var(--ink)"></i>${s.k}</span></div>
       <div class="row gap12">${ic("pumpkin", "c-pumpkin", `font-size:${phone ? 22 : 34}px;--icon-cut:var(--paper)`)}
         <div class="col"><span class="t-title c-ink" style="font-size:${phone ? 17 : 28}px">Keep the Pumpkin</span><span class="t-caption c-ink2" style="font-size:${phone ? 12 : 15}px">Crooked Suburb</span></div></div>
       <div class="divider" style="margin:${phone ? 2 : 4}px 0"></div>
       <span class="t-compact c-ink" style="font-weight:700;font-size:${phone ? 13 : 18}px">${s.line}</span>
       ${phone ? "" : `<span class="t-caption c-ink2">${s.sub}</span>`}
     </div>`,
    { style: `width:${w - 30}px;margin-left:14px;--cut:14px` }
  );
}

export function profileChip({ phone = false } = {}) {
  const s = phone ? 0.62 : 1;
  return sh(
    "s-plaque night-glass plate-s",
    `<div class="row" style="gap:${14 * s}px;padding:${10 * s}px ${18 * s}px ${10 * s}px ${10 * s}px">
      <div style="position:relative;width:${64 * s}px;height:${64 * s}px;border-radius:50%;background:radial-gradient(circle at 50% 70%,#3A4468,#161A2A);border:${3 * s}px solid var(--bone);overflow:hidden">${portrait("werewolf", `position:absolute;inset:6% -14% -30%;`)}</div>
      <div class="col" style="gap:${5 * s}px">
        <span class="t-compact" style="font-weight:800;font-size:${phone ? 13 : 20}px">Nightowl_42</span>
        <div class="row" style="gap:${8 * s}px">${lvl(7, 30 * s)}${bar(62, { cls: "night", h: Math.max(8, 10 * s), style: `width:${150 * s}px;border-width:2px` })}</div>
      </div></div>`,
    { style: `--cut:${10 * s}px` }
  );
}

export function coinChip({ amount = "1,240", phone = false } = {}) {
  return sh("s-plaque night-glass plate-s", `<div class="row gap8" style="padding:${phone ? "5px 10px" : "9px 16px"}">${coin(phone ? 16 : 24)}<span class="t-currency" style="font-size:${phone ? 13 : 20}px">${amount}</span></div>`, { style: "--cut:8px" });
}

const NAV = [
  ["locker", "Locker"],
  ["rewards", "Rewards", true],
  ["profile", "Profile"],
  ["ranked", "Ranked", false, "Lv 10"],
  ["settings", "Settings"],
];
export function hubNav({ focus = -1, phone = false, glyphs = false } = {}) {
  return `<div class="col" style="gap:${phone ? 6 : 12}px">${NAV.map(([icon, label, dot, lock], i) => {
    const out = i === focus ? 26 : [0, 10, 4, 14, 6][i];
    const content = phone
      ? `${ic(icon, "", "font-size:20px")}<span class="t-button" style="font-size:12px">${label}</span>`
      : `${ic(icon)}<span class="t-button">${label}</span>${lock ? `<span class="row gap4 t-caption c-ink2" style="font-size:13px;margin-left:2px">${ic("lock", "", "font-size:15px")}${lock}</span>` : ""}`;
    return `<div style="position:relative;margin-left:${-40 + out}px">${sh(
      `ribbon s-ribbon paper plate-s ${i === focus ? "is-hover" : ""}`,
      `<span style="width:40px"></span>${content}${dot ? `<i class="dot abs" style="right:${phone ? 4 : 8}px;top:${phone ? -4 : -5}px"></i>` : ""}`,
      { style: phone ? "height:40px;padding:0 22px 0 6px;gap:6px" : "", focus: i === focus, tag: "button" }
    )}</div>`;
  }).join("")}</div>`;
}

function hubWorld() {
  return `${world("hub", { seed: 11 })}
  <div class="pt pt-gate abs" style="left:700px;top:250px;width:520px;height:600px"></div>
  ${actor("witch", 470, 600, 210)}${nameTag("hexley", 560, 590)}
  ${actor("skeleton", 1270, 640, 220, { flip: true })}${nameTag("BoneDaddy", 1360, 628)}
  ${actor("ghost", 1110, 560, 150)}${nameTag("taffy_t", 1170, 548)}
  ${actor("werewolf", 820, 690, 330)}${nameTag("Nightowl_42", 960, 682, { you: true })}
  <div class="vignette"></div>`;
}

const hubDesktop = `${hubWorld()}
  <div class="abs" style="left:32px;top:76px">${profileChip()}</div>
  <div class="abs" style="right:32px;top:84px">${coinChip()}</div>
  <div class="abs" style="left:0;top:330px">${hubNav()}</div>
  <div class="abs col" style="right:48px;bottom:56px;gap:0">${currentGame("live")}<div style="margin-top:-6px">${playTicket()}</div></div>
  <div class="abs t-caption" style="left:126px;top:22px;color:var(--moon-muted)">Roblox top bar</div>`;

const states = ["intermission", "loadout", "live", "closed", "post", "next", "joining", "unavailable"];
const cgSheet = `<div class="abs" style="inset:0;background:var(--deep-moon)"></div>
  <div class="abs t-title" style="left:64px;top:48px;color:var(--bone)">Current Game × PLAY: every state of the Hub's own Casual rotation</div>
  <div class="abs t-body c-moon" style="left:64px;top:104px;width:1700px">PLAY never searches for a server: the Hub hosts the game. The slip tells you where the rotation is; the ticket always means "get me into this game". Status dot + word + line, never colour alone.</div>
  ${states.map((s, i) => {
    const x = 64 + (i % 4) * 460, y = 190 + Math.floor(i / 4) * 440;
    const lbl = { intermission: "INTERMISSION", loadout: "LOADOUT (late join ok)", live: "LIVE · JIP OPEN", closed: "LIVE · JIP CLOSED", post: "POSTMATCH", next: "NEXT ROUND", joining: "JOINING (pressed)", unavailable: "UNAVAILABLE" }[s];
    const label = { closed: "NEXT GAME", post: "NEXT GAME", unavailable: "PLAY" }[s] || "PLAY";
    return `<div class="abs col" style="left:${x}px;top:${y}px;gap:0;transform:scale(.88);transform-origin:0 0">
      <div class="t-section c-candle" style="margin-bottom:14px">${lbl}</div>
      ${currentGame(s, { w: 470 })}<div style="margin-top:-6px">${playTicket({ state: s, label })}</div>
      ${s === "closed" ? `<div class="t-caption c-moon" style="margin-top:14px;width:440px">JIP closed: PLAY queues you for the next game ("NEXT GAME"), it never refuses silently.</div>` : ""}
      ${s === "unavailable" ? `<div class="t-caption c-moon" style="margin-top:14px;width:440px">Disabled keeps its reason on the slip and stays focusable.</div>` : ""}
    </div>`;
  }).join("")}`;

export const frames = [
  frame({ id: "HUB-01", title: "Hub HUD · desktop 1920×1080", note: "World is a placeholder composite of review renders; the real view is the 3D Hub.", body: hubDesktop }),
  frame({ id: "CG-STATES", title: "Current Game / PLAY states", body: cgSheet }),
];
