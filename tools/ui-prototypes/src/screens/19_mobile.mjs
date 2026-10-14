// 19 MOBILE: landscape phone 844×390 pt (safe-area inset 16, Roblox top bar respected). WIP, NOT APPROVED.
import { ic, sh, btn, ibtn, frame, world, actor, nameTag, portrait, coin, xp, candles, bar, lvl, MONSTERS, M, monsterCard } from "../kit.mjs";
import { stamp, plaque, toast, rewardCard, settingRow, slider, toggle, stepper, touchBtn, attackBadge } from "../parts.mjs";
import { playTicket, currentGame, profileChip, coinChip } from "./05_hub.mjs";

const topbar = `<div class="abs row gap8" style="left:16px;top:6px;opacity:.55">${["menu", "help"].map((i) => `<div class="col center" style="width:32px;height:32px;border-radius:8px;background:rgba(14,16,24,.6);color:#fff;font-size:18px">${ic(i)}</div>`).join("")}<span class="t-caption c-moonm" style="font-size:10px">Roblox top bar</span></div>`;
const stickZone = `<div class="abs" style="left:16px;bottom:16px;width:300px;height:170px;border:2px dashed rgba(91,184,176,.55);border-radius:6px"><span class="guide-label" style="left:8px;top:6px;font-size:9px">Thumbstick zone (Roblox dynamic stick)</span></div>`;

// Phone Hub nav: bookmarks hanging from the top edge (thumbs never live up there).
const NAV = [["locker", "Locker"], ["rewards", "Rewards", true], ["profile", "Profile"], ["ranked", "Ranked"], ["settings", "Settings"]];
const hangNav = `<div class="abs row" style="left:272px;top:0;gap:8px">${NAV.map(([i, l, dot], k) => `<div style="position:relative">${sh("s-mark paper plate-s", `<div class="col center" style="padding:10px 0 18px;gap:2px">${ic(i, "", "font-size:20px;color:var(--ink)")}<span class="t-hud-label c-ink" style="font-size:9.5px;letter-spacing:.04em">${l}</span></div>`, { style: `width:56px;height:${[66, 72, 64, 70, 66][k]}px;--cut:0px` })}${dot ? '<i class="dot abs" style="right:-4px;top:30px;width:11px;height:11px"></i>' : ""}</div>`).join("")}</div>`;

const hub = `${world("hub", { seed: 11 })}
  <div class="pt pt-gate abs" style="left:300px;top:90px;width:250px;height:290px"></div>
  ${actor("werewolf", 360, 230, 150)}${actor("witch", 200, 250, 100)}${actor("skeleton", 590, 240, 110, { flip: true })}
  <div class="vignette"></div>${topbar}
  <div class="abs" style="left:16px;top:46px">${profileChip({ phone: true })}</div>
  ${hangNav}
  <div class="abs" style="right:16px;top:12px">${coinChip({ phone: true })}</div>
  <div class="abs col" style="right:16px;top:70px;gap:0">${currentGame("live", { w: 300, phone: true })}<div style="margin-top:-4px">${playTicket({ w: 300, h: 92, phone: true })}</div></div>
  <div class="abs col center" style="right:40px;bottom:16px;width:70px;height:70px;border-radius:50%;border:2px dashed rgba(243,233,214,.4);color:rgba(243,233,214,.5)"><span class="t-caption" style="font-size:10px">Roblox jump</span></div>
  ${stickZone}`;

const hud = `${world("suburb", { seed: 3, pumpkin: { x: 980, y: 640, s: 0.6 } })}
  ${actor("skeleton", 470, 190, 120, { flip: true })}${actor("werewolf", 300, 210, 170)}
  <div class="vignette"></div>${topbar}
  <div class="abs row" style="left:50%;top:8px;transform:translateX(-50%);gap:6px;align-items:flex-start">
    ${plaque(`<div class="col center" style="padding:4px 10px;min-width:74px"><span class="hud-k" style="font-size:9px;color:var(--candle)">You</span><span class="t-hud-num">860</span></div>`)}
    ${plaque(`<div class="col center" style="padding:5px 14px"><span class="t-timer">2:41</span></div>`)}
    ${plaque(`<div class="col center" style="padding:4px 10px;min-width:96px"><span class="hud-k" style="font-size:9px">Leader</span><span class="row gap4"><span class="t-caption" style="font-weight:800;font-size:11px">BoneDaddy</span><span class="t-hud-num" style="font-size:17px">1,240</span></span></div>`)}
  </div>
  <div class="abs" style="left:50%;top:70px;transform:translateX(-50%)">${plaque(`<div class="row gap8" style="padding:4px 10px">${ic("pumpkin", "c-pumpkin", "font-size:16px;--icon-cut:var(--moon-base)")}<span class="t-caption" style="font-weight:800">Carried by <span class="c-candle">BoneDaddy</span></span></div>`)}</div>
  <div class="abs" style="right:16px;top:8px">${sh("ibtn s-circle night-glass s", ic("menu"), { tag: "button", style: "width:40px;height:40px;font-size:20px" })}</div>
  ${stickZone}
  <div class="abs" style="left:24px;top:110px">${touchBtn("dash", { size: 60, label: "Dash" })}</div>
  <div class="abs" style="right:150px;bottom:30px">${touchBtn("grab", { size: 92, primary: true, label: "Grab" })}</div>
  <div class="abs" style="right:28px;bottom:118px">${touchBtn("pounce", { size: 68, label: "Pounce", state: "cooldown", cd: 0.35 })}</div>
  <div class="abs col center" style="right:24px;bottom:22px;width:76px;height:76px;border-radius:50%;background:rgba(14,16,24,.45);border:2px solid rgba(243,233,214,.45);color:var(--bone);font-size:30px">${ic("jump")}</div>
  <div class="anno" data-n="1" style="left:120px;top:190px;max-width:200px;font-size:11px;padding:4px 8px">Dash on the left: dash with the stick thumb, attack with the right. Validate in playtest; fallback is a right arc.</div>`;

const ls = `${world("hub", { seed: 11, dim: 0.6 })}
  <div class="abs" style="left:20px;top:70px;width:300px;height:250px;background:radial-gradient(ellipse at 50% 88%,rgba(246,197,94,.3),transparent 60%)"></div>
  ${portrait("werewolf", "position:absolute;left:60px;top:70px;width:220px;height:220px")}
  ${topbar}
  <div class="abs col" style="left:16px;top:42px"><span class="t-title c-bone" style="font-size:20px">Choose your monster</span></div>
  <div class="abs" style="left:50%;top:6px;transform:translateX(-50%)">${plaque(`<div class="row gap12" style="padding:3px 12px"><span class="t-timer" style="font-size:22px">0:14</span><span class="t-caption c-moon">8/12 ready</span></div>`)}</div>
  <div class="abs col gap8" style="left:340px;top:44px;width:488px">
    <div class="col"><span class="t-hero c-bone" style="font-size:30px">Werewolf</span><span class="t-compact c-candle" style="font-weight:800">The Hunchback Hunter</span></div>
    ${sh("s-panel paper-raised plate-s", `<div class="row" style="padding:8px 10px;gap:10px;border-left:6px solid ${M.werewolf.sig}"><div class="col center" style="width:40px;height:40px;background:var(--ink);color:var(--bone);font-size:24px">${ic("pounce")}</div><div class="col"><span class="t-compact c-ink" style="font-weight:800">Pounce</span><span class="t-caption c-ink2" style="font-size:12px">Crouch, then lunge. One heavy hit on the first monster in reach.</span></div></div>`, { style: "--cut:8px" })}
    <div class="row gap8 on-night">${candles(4, { now: 3 }).replace(/class="cdl/g, 'style="transform:scale(.7);margin:0 -2px" class="cdl')}<span class="t-caption c-moon">Mastery 4</span></div>
  </div>
  <div class="abs row" style="left:16px;bottom:14px;gap:10px;align-items:flex-end">${MONSTERS.map((m, i) => monsterCard(m, { state: i === 0 ? "selected-focus" : "default", w: 74, h: 104, compact: true, sub: false }).replace(/font-size:18px/g, "font-size:11px")).join("")}</div>
  <div class="abs" style="right:16px;bottom:16px">${btn({ label: "Ready", icon: "ready", style: "height:64px;padding:0 34px" })}</div>
  <div class="abs" style="right:16px;top:6px">${btn({ label: "Back", kind: "night", size: "s", icon: "back", style: "height:40px" })}</div>`;

const res = `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 30%,#2A2541,#0E1018 80%)"></div>
  <div class="abs" style="left:16px;right:16px;top:12px;bottom:12px">${sh("s-panel paper plate-s", `<div class="col" style="padding:14px 18px;gap:10px">
    <div class="row between"><div class="col"><span class="t-section c-ink2">2nd of 12</span><span class="t-title c-ink">Nice haunting!</span></div><span class="t-note c-ink2">Here's your haul.</span></div>
    <div class="row gap12">${rewardCard({ kind: "xp", amount: "+180", label: "XP", w: 118, h: 138 }).replace(/font-size:30px/g, "font-size:20px").replace(/scale\(1.6\)/g, "scale(1)").replace(/height:100px/g, "height:56px")}${rewardCard({ kind: "coins", amount: "+120", label: "Coins", w: 118, h: 138 }).replace(/font-size:30px/g, "font-size:20px").replace(/height:100px/g, "height:56px")}${rewardCard({ kind: "mastery", amount: "+180", label: "Mastery", w: 118, h: 138 }).replace(/font-size:30px/g, "font-size:20px").replace(/scale\(1.6\)/g, "scale(.9)").replace(/height:100px/g, "height:56px")}
      <div class="col grow gap8" style="padding-left:6px"><div class="row between"><span class="row gap8 t-caption c-ink" style="font-weight:800">${lvl(8, 24)}Level 8</span>${stamp("Level up", { bg: "var(--candle)", size: 11, rot: 5 })}</div>${bar(8, { h: 10 })}<span class="t-caption c-ink2">Werewolf Mastery 4 · 2,860 / 3,500</span>${bar(70, { cls: "candle", h: 10 })}</div></div>
    <div class="row between" style="margin-top:2px"><span class="t-caption c-ink2">Next game in 0:25</span><div class="row gap8">${btn({ label: "Hub", kind: "secondary", size: "s", style: "height:44px" })}${btn({ label: "Play again", size: "s", icon: "play", style: "height:44px" })}</div></div>
  </div>`, { style: "height:100%;--cut:10px" })}</div>`;

const st = `${world("hub", { seed: 11, dim: 0.7 })}
  <div class="abs" style="left:80px;right:80px;top:10px;bottom:10px">${sh("s-panel paper plate-s", `<div class="col" style="padding:10px 14px;gap:0">
    <div class="row between" style="padding:0 6px 4px"><span class="t-title c-ink">Settings</span>${btn({ label: "Done", size: "s", icon: "ready", style: "height:44px" })}</div>
    <div class="t-section c-ink2" style="padding:6px 8px 0">Sound</div>
    ${[["audio", "Master", 80], ["music", "Music", 60], ["sfx", "Effects", 90]].map(([i, l, v]) => `<div class="row gap12" style="padding:6px 8px;border-bottom:2px dashed rgba(27,22,38,.2);height:48px"><span style="font-size:20px;color:var(--ink)">${ic(i)}</span><span class="t-compact c-ink grow" style="font-weight:800">${l}</span>${slider(v, { w: 200 }).replace(/width:56px/g, "width:44px")}</div>`).join("")}
    <div class="t-section c-ink2" style="padding:8px 8px 0">Comfort</div>
    <div class="row gap12" style="padding:6px 8px;height:48px"><span style="font-size:20px;color:var(--ink)">${ic("motion")}</span><span class="t-compact c-ink grow" style="font-weight:800">Reduced motion</span>${toggle(false)}</div>
  </div>`, { style: "height:100%;--cut:10px" })}</div>
  <div class="abs" style="left:80px;right:80px;bottom:10px;height:40px;background:linear-gradient(transparent,var(--paper));pointer-events:none"></div>
  <div class="anno" data-n="1" style="right:4px;top:60px;max-width:70px;font-size:10px;padding:3px 5px">Scrolls; Done pinned</div>`;

export const frames = [
  frame({ id: "M-HUB", title: "Phone · Hub", cls: "f-phone phone", body: hub }),
  frame({ id: "M-HUD", title: "Phone · Keep HUD + touch", cls: "f-phone phone", body: hud }),
  frame({ id: "M-LS", title: "Phone · Monster select", cls: "f-phone phone", body: ls }),
  frame({ id: "M-PM30", title: "Phone · Rewards", cls: "f-phone phone", body: res }),
  frame({ id: "M-ST", title: "Phone · Settings", cls: "f-phone phone", body: st }),
];
