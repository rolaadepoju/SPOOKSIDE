// Composite components shared by the screens (docs/ui/UI_COMPONENT_LIBRARY_V1.md). WIP, NOT APPROVED.
import { ic, sh, btn, ibtn, coin, xp, candles, bar, portrait, M } from "./kit.mjs";

export const stamp = (text, { color = "var(--ink)", bg = "var(--paper-raised)", icon = "", rot = -6, size = 18, style = "" } = {}) =>
  `<span class="stamp" style="color:${color};background:${bg};font-size:${size}px;transform:rotate(${rot}deg);${style}">${icon ? ic(icon, "", `font-size:${size + 4}px`) : ""}${text}</span>`;

// HUD plaque on night glass. k = label, v = value.
export const plaque = (inner, { style = "", cls = "night-glass", focus = false } = {}) => sh(`s-plaque ${cls} plate-s`, inner, { style: `--cut:10px;${style}`, focus });

// Toast: a paper tag. priority low | med | high.
export function toast(text, { priority = "low", icon = "ready", sub = "", w = 420 } = {}) {
  const tone = { low: ["paper-raised", "var(--ink)"], med: ["paper-raised", "var(--teal-ink)"], high: ["danger", "var(--rose-ink)"] }[priority];
  return sh(`s-tag ${tone[0]} plate-s`, `<div class="row gap12" style="padding:12px 18px 12px 34px;min-height:56px">${ic(icon, "", `font-size:26px;color:${tone[1]}`)}
    <div class="col"><span class="t-compact c-ink" style="font-weight:800">${text}</span>${sub ? `<span class="t-caption c-ink2">${sub}</span>` : ""}</div></div>`, { style: `width:${w}px;--cut:10px` });
}

// Inline banner inside a panel or across the top of a screen. tone error | warning | success | info | net
export function banner(title, line, { tone = "error", action = "", w = 640 } = {}) {
  const t = { error: ["var(--rose-ink)", "error"], warning: ["var(--amber-ink)", "warning"], success: ["var(--moss-ink)", "success"], info: ["var(--teal-ink)", "info"], net: ["var(--amber-ink)", "retry"] }[tone];
  return sh("s-rect paper-raised plate-s", `<div class="row gap16" style="padding:14px 18px;border-left:10px solid ${t[0]}">${ic(t[1], "", `font-size:30px;color:${t[0]}`)}
    <div class="col grow"><span class="t-compact c-ink" style="font-weight:800">${title}</span><span class="t-caption c-ink2">${line}</span></div>${action}</div>`, { style: `width:${w}px;--cut:0px` });
}

export function scoreRow({ place, name, monster, score, you = false, left = false, hold = "", w = 1000, compact = false }) {
  const top = place <= 3 && !left;
  const placeEl = top
    ? `<span class="t-rank" style="width:${compact ? 34 : 52}px;text-align:center;font-size:${compact ? 15 : 24}px;color:var(--ink);transform:rotate(-6deg);display:inline-block">${place}${["st", "nd", "rd"][place - 1]}</span>`
    : `<span class="t-score c-ink2" style="width:${compact ? 34 : 52}px;text-align:center;font-size:${compact ? 14 : 22}px">${left ? "–" : place}</span>`;
  return `<div class="row" style="position:relative;height:${compact ? 24 : 56}px;padding:0 ${compact ? 8 : 18}px;gap:${compact ? 8 : 16}px;width:${w}px;background:${you ? "var(--candle)" : "transparent"};${you ? "box-shadow:3px 4px 0 var(--ink);" : ""}border-bottom:${you ? "0" : "2px dashed rgba(27,22,38,.18)"};${left ? "opacity:.6" : ""}">
    ${placeEl}
    <div style="width:${compact ? 20 : 40}px;height:${compact ? 20 : 40}px;border-radius:50%;border:2px solid var(--ink);background:radial-gradient(circle at 50% 70%,#3A4468,#161A2A);position:relative;overflow:hidden;flex:none">${portrait(monster, "position:absolute;inset:4% -18% -30%")}</div>
    <span class="t-compact c-ink grow" style="font-weight:${you ? 800 : 700};font-size:${compact ? 12 : 19}px">${name}${you ? ` <span class="t-hud-label" style="font-size:${compact ? 9 : 12}px;background:var(--ink);color:var(--candle);padding:2px 6px;margin-left:6px">You</span>` : ""}${left ? ` <span class="t-caption c-inkm" style="font-size:${compact ? 10 : 14}px">· Left</span>` : ""}</span>
    ${compact ? "" : `<span class="t-caption c-ink2" style="width:150px">${M[monster].name}</span><span class="t-caption c-ink2" style="width:120px">${hold}</span>`}
    <span class="t-score c-ink" style="width:${compact ? 50 : 90}px;text-align:right;font-size:${compact ? 14 : 28}px">${score}</span>
  </div>`;
}

// Reward card: paper tile, category art top, amount stamped bottom.
export function rewardCard({ kind = "xp", amount = "+180", label = "XP", state = "revealed", w = 200, h = 230, sub = "" }) {
  const art = {
    xp: xp(78),
    coins: coin(78),
    mastery: `<div style="transform:scale(1.6)">${candles(4, { now: 3, total: 5 })}</div>`,
    title: `<span class="t-rank" style="font-size:20px;background:var(--ink);color:var(--candle-bright);padding:8px 12px;transform:rotate(-3deg);display:inline-block">Moonbiter</span>`,
    stamp: `<span style="color:var(--rose-ink);font-size:76px">${ic("pounce")}</span>`,
    banner: `<div style="width:120px;height:70px;background:linear-gradient(135deg,#2A3048,#13283A);border:3px solid var(--ink);clip-path:polygon(0 0,100% 0,100% 100%,50% 82%,0 100%)"></div>`,
    attack: `<span style="color:var(--ink);font-size:70px;border-bottom:7px solid #E0453A">${ic("pounce")}</span>`,
    challenge: `<span style="color:var(--ink);font-size:70px">${ic("challenges")}</span>`,
  }[kind];
  const locked = state === "locked";
  return sh(`s-panel ${locked ? "paper-shade" : "paper-raised"} ${state === "new" ? "plate-l" : ""}`,
    `<div class="col center" style="position:absolute;inset:0;padding:16px;gap:10px;${locked ? "filter:grayscale(.6);opacity:.65" : ""}">
       <div class="col center" style="height:100px">${art}</div>
       <span class="t-score c-ink" style="font-size:${amount.length > 7 ? 22 : 30}px">${amount}</span>
       <span class="t-section c-ink2" style="font-size:13px;text-align:center">${label}</span>
       ${sub ? `<span class="t-caption c-inkm" style="font-size:13px;text-align:center">${sub}</span>` : ""}
     </div>
     ${state === "new" ? `<div class="abs" style="right:-14px;top:-12px">${stamp("New", { color: "var(--teal-ink)", icon: "new", rot: 8, size: 15 })}</div>` : ""}
     ${locked ? `<div class="abs row gap4 t-caption c-ink" style="left:12px;top:10px">${ic("lock", "", "font-size:18px")}Mastery 4</div>` : ""}`,
    { style: `width:${w}px;height:${h}px;--cut:14px` });
}

export function challengeCard({ title, scope = "", progress = 35, of = 60, reward = "+150", rewardKind = "coins", state = "active", period = "Daily", w = 760 }) {
  const done = state === "complete" || state === "claimed";
  const expired = state === "expired";
  return `<div style="position:relative;width:${w}px;height:112px">${sh(`s-ticket ${expired ? "paper-shade" : "paper-raised"} plate-s`,
    `<div class="row" style="position:absolute;inset:0">
      <div class="col center" style="width:120px;height:100%;gap:4px;color:var(--ink)">${ic(period === "Weekly" ? "ranked" : "challenges", "", "font-size:38px")}<span class="t-hud-label" style="font-size:11px">${period}</span></div>
      <div style="width:0;height:76%;border-left:3px dashed rgba(27,22,38,.45)"></div>
      <div class="col grow" style="padding:0 22px;gap:8px">
        <div class="row gap8"><span class="t-compact c-ink" style="font-weight:800;font-size:19px;${expired ? "text-decoration:line-through" : ""}">${title}</span>${scope}</div>
        <div class="row gap12">${bar(done ? 100 : (progress / of) * 100, { cls: done ? "candle" : "", h: 14, style: "width:340px" })}<span class="t-caption c-ink" style="font-weight:800">${done ? `${of} / ${of}` : `${progress} / ${of}`}</span></div>
      </div>
      <div class="col center" style="width:170px;gap:6px">
        ${state === "claimed" ? stamp("Claimed", { color: "var(--moss-ink)", icon: "ready", size: 15 }) : expired ? `<span class="t-caption c-inkm">Expired</span>` : `<div class="row gap8">${rewardKind === "coins" ? coin(26) : xp(26)}<span class="t-currency c-ink">${reward}</span></div>`}
        ${state === "complete" ? btn({ label: "Claim", size: "s", icon: "claim" }) : ""}
      </div>
    </div>`, { style: `width:${w}px;height:112px;--cut:10px`, focus: state === "complete-focus" })}</div>`;
}

export function settingRow({ icon, label, desc, control, focus = false, w = 980 }) {
  return `<div class="row" style="position:relative;width:${w}px;padding:14px 20px;gap:18px;${focus ? "background:var(--paper-raised);box-shadow:0 0 0 4px var(--candle),0 0 18px 4px rgba(246,197,94,.6);" : "border-bottom:2px dashed rgba(27,22,38,.2)"}">
    <span style="font-size:30px;color:var(--ink)">${ic(icon)}</span>
    <div class="col grow"><span class="t-compact c-ink" style="font-weight:800;font-size:19px">${label}</span><span class="t-caption c-ink2">${desc}</span></div>
    ${control}</div>`;
}
export const slider = (pct, { w = 300 } = {}) => `<div class="row gap16"><div style="position:relative;width:${w}px;height:28px">
  <div class="bar" style="position:absolute;left:0;right:0;top:8px;height:14px"><i style="width:${pct}%;background:var(--ink)"></i></div>
  <div style="position:absolute;left:calc(${pct}% - 14px);top:-2px;width:30px;height:32px;background:var(--candle);border:3px solid var(--ink);box-shadow:2px 3px 0 var(--ink);clip-path:polygon(50% 0,100% 30%,100% 100%,0 100%,0 30%)"></div></div>
  <span class="t-currency c-ink" style="width:56px;text-align:right">${pct}%</span></div>`;
export const toggle = (on) => `<div class="row gap12" style="width:160px;justify-content:flex-end"><span class="t-button c-ink" style="font-size:16px">${on ? "On" : "Off"}</span>
  <div style="position:relative;width:76px;height:40px;border:3px solid var(--ink);background:${on ? "var(--ink)" : "var(--paper-shade)"};box-shadow:2px 3px 0 var(--ink);clip-path:polygon(6px 0,100% 0,100% calc(100% - 6px),calc(100% - 6px) 100%,0 100%,0 6px)">
    <div style="position:absolute;top:4px;${on ? "right:4px" : "left:4px"};width:28px;height:26px;background:${on ? "var(--candle)" : "var(--paper-raised)"};border:2.5px solid var(--ink);${on ? "box-shadow:0 0 10px 3px rgba(246,197,94,.75)" : ""}"></div></div></div>`;
export const stepper = (val) => `<div class="row gap8">${ibtn("back", { size: "s", style: "transform:scale(.9)" })}<span class="t-currency c-ink" style="width:70px;text-align:center">${val}</span>${ibtn("back", { size: "s", style: "transform:scale(.9) rotate(180deg)" })}</div>`;

// Touch action button (phone). state ready | cooldown | pressed | disabled
export function touchBtn(icon, { size = 76, label = "", state = "ready", primary = false, cd = 0.6, pumpkin = false } = {}) {
  const ring = state === "cooldown" ? `<svg class="abs" style="inset:-6px;width:calc(100% + 12px);height:calc(100% + 12px);transform:rotate(-90deg)"><circle cx="50%" cy="50%" r="${size / 2 + 3}" fill="none" stroke="var(--candle)" stroke-width="5" stroke-dasharray="${Math.PI * (size + 6) * (1 - cd)} 999"/></svg>` : "";
  return `<div class="col center" style="gap:4px">${sh(`s-circle ${primary ? (pumpkin ? "pumpkin-fill" : "candle") : "night-glass"} plate-s ${state === "pressed" ? "is-pressed" : ""}`,
    `<div class="col center" style="position:absolute;inset:0;${state === "cooldown" ? "opacity:.45" : ""}">${ic(icon, "", `font-size:${size * 0.46}px`)}</div>${ring}
     ${state === "cooldown" ? `<span class="abs t-hud-num" style="font-size:${size * 0.28}px;left:0;right:0;top:50%;transform:translateY(-50%);text-align:center;color:var(--bone)">2</span>` : ""}`,
    { style: `width:${size}px;height:${size}px;--cut:0px;${primary ? "" : "--edge:rgba(243,233,214,.55)"}` })}
    ${label ? `<span class="t-hud-label" style="font-size:11px;color:var(--bone);text-shadow:0 1px 2px #000">${label}</span>` : ""}</div>`;
}

export function attackBadge(m, { w = 520, equipped = true } = {}) {
  return sh("s-panel paper-raised plate-s", `<div class="row" style="padding:16px 20px;gap:18px;border-left:10px solid ${m.sig}">
    <div class="col center" style="width:64px;height:64px;background:var(--ink);color:var(--bone);font-size:40px;clip-path:polygon(8px 0,100% 0,100% calc(100% - 8px),calc(100% - 8px) 100%,0 100%,0 8px)">${ic(m.atk)}</div>
    <div class="col grow gap4"><div class="row gap12"><span class="t-title c-ink" style="font-size:26px">${m.attack}</span>${equipped ? `<span class="t-hud-label" style="font-size:11px;background:var(--ink);color:var(--candle);padding:3px 7px">Equipped</span>` : ""}</div>
      <span class="t-caption c-ink2" style="font-size:15px">${m.desc}</span>
      <span class="row gap8 t-caption c-ink" style="font-weight:800">${ic("pumpkin", "c-pumpkin", "font-size:18px;--icon-cut:var(--paper-raised)")}${m.tag}</span></div></div>`, { style: `width:${w}px;--cut:12px` });
}

// Shop / marketplace frame templates (framework only, no products).
export function productCard({ name = "TBD COSMETIC", kind = "Costume skin", price = "coins", state = "default", w = 260, art = "werewolf" }) {
  const priceEl = {
    coins: `<div class="row gap8">${coin(24)}<span class="t-currency c-ink">— —</span></div>`,
    robux: `<div class="row gap8"><span style="width:22px;height:22px;border:3px solid var(--ink);transform:rotate(45deg);display:inline-block"></span><span class="t-currency c-ink">TBD</span></div>`,
    free: `<span class="t-button c-mossink" style="font-size:16px">Free reward</span>`,
    mastery: `<span class="row gap8 t-caption c-ink" style="font-weight:800">${ic("mastery", "", "font-size:20px")}Mastery 10</span>`,
    group: `<span class="row gap8 t-caption c-ink" style="font-weight:800">${ic("party", "", "font-size:20px")}Group reward</span>`,
  }[price];
  const tag = sh("s-tag candle plate-s", `<div style="padding:8px 14px 8px 26px">${priceEl}</div>`, { style: "--cut:8px" });
  return `<div style="position:relative;width:${w}px">${sh(`s-panel paper-raised`, `<div class="col" style="padding:12px;gap:10px">
     <div style="position:relative;height:${w * 0.95}px;background:radial-gradient(ellipse at 50% 80%,#3A4468,#161A2A 75%);clip-path:polygon(0 0,calc(100% - 12px) 0,100% 12px,100% 100%,0 100%)">${portrait(art, "position:absolute;inset:8% 10% 0;" + (state === "locked" ? "filter:grayscale(1) brightness(.6)" : ""))}
       ${state === "owned" ? `<div class="abs" style="left:10px;top:12px">${stamp("Owned", { color: "var(--moss-ink)", icon: "owned", size: 14 })}</div>` : ""}
       ${state === "equipped" ? `<div class="abs" style="left:10px;top:12px">${stamp("Equipped", { color: "var(--ink)", bg: "var(--candle)", icon: "equipped", size: 14 })}</div>` : ""}
       ${state === "soon" ? `<div class="abs col center" style="inset:0;background:rgba(14,16,24,.7);color:var(--candle);font-size:70px">${ic("soon")}<span class="t-section" style="font-size:13px;color:var(--bone)">Coming soon</span></div>` : ""}
       ${state === "locked" ? `<div class="abs col center" style="inset:0;color:var(--bone);font-size:44px;gap:6px">${ic("lock")}<span class="t-caption">Reach Mastery 10</span></div>` : ""}
     </div>
     <div class="col"><span class="t-compact c-ink" style="font-weight:800">${name}</span><span class="t-caption c-ink2">${kind}</span></div>
     ${state === "default" || state === "insufficient" ? tag : `<div style="height:38px"></div>`}
     ${state === "insufficient" ? `<span class="t-caption c-roseink" style="font-weight:700">Need 420 more Coins</span>` : ""}
   </div>`, { style: `width:${w}px;--cut:14px` })}</div>`;
}
