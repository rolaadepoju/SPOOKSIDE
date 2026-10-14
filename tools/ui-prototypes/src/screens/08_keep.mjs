// 08 KEEP HUD: HUD-K (normal, carrying + Lit Fuse stages, last 30 s), PM-01 ending stamp.
import { ic, sh, frame, kb, pad, world, actor, nameTag, MONSTERS } from "../kit.mjs";
import { stamp, plaque, toast } from "../parts.mjs";

// Lit Fuse: three discrete stages, never a number. The world pumpkin carries the heat; this only names the stage.
const fuse = (stage) => `<div class="row gap4">${[0, 1, 2].map((i) => `<i style="width:22px;height:8px;border:2px solid var(--ink);background:${i < stage ? (stage === 3 ? "#FF5A1A" : "var(--candle)") : "var(--paper-shade)"};transform:skewX(-20deg)"></i>`).join("")}</div>`;

export function keepHud({ carrying = false, last30 = false, leader = false, phone = false } = {}) {
  const score = carrying ? "940" : "860";
  const timer = last30 ? "0:24" : "2:41";
  const centre = `<div class="row" style="gap:12px;align-items:flex-start">
    ${plaque(`<div class="col center" style="padding:8px 20px;min-width:150px"><span class="hud-k" style="color:var(--candle)">You</span><span class="t-hud-num">${score}<span class="c-moonm" style="font-size:18px"> / 2,000</span></span></div>`, { style: carrying ? "--edge:var(--pumpkin)" : "" })}
    <div class="col center" style="gap:6px">${plaque(`<div class="col center" style="padding:6px 26px"><span class="t-timer ${last30 ? "c-candle" : ""}">${timer}</span></div>`)}${last30 ? `<span class="t-hud-label c-candle" style="text-shadow:0 2px 0 #000">Last 30 seconds!</span>` : ""}</div>
    ${plaque(`<div class="col center" style="padding:8px 20px;min-width:190px"><span class="hud-k">${leader ? "You lead" : "Leader"}</span><span class="row gap8"><span class="t-compact" style="font-weight:800">${leader ? "by 120" : "BoneDaddy"}</span><span class="t-hud-num" style="font-size:28px">${leader ? "" : "1,240"}</span></span></div>`)}
  </div>`;
  const objective = carrying
    ? sh("s-plaque pumpkin-fill plate-s", `<div class="row gap16" style="padding:10px 22px">${ic("pumpkin", "", "font-size:30px;--icon-cut:var(--pumpkin)")}<span class="t-compact" style="font-weight:800;font-size:20px">You have it! Keep it!</span><div class="col gap4" style="align-items:center">${fuse(2)}<span class="t-hud-label" style="font-size:11px">Lit</span></div></div>`, { style: "--cut:10px" })
    : plaque(`<div class="row gap12" style="padding:8px 18px">${ic("pumpkin", "c-pumpkin", "font-size:26px;--icon-cut:var(--moon-base)")}<span class="t-compact" style="font-weight:800">Carried by <span class="c-candle">BoneDaddy</span></span></div>`);
  const actions = `<div class="col" style="gap:10px;align-items:flex-end">
    ${[["grab", carrying ? "Throw" : "Grab", kb("E"), carrying], ["pounce", "Pounce", kb("Q"), false, 0.45], ["dash", "Dash", kb("Shift")]].map(([icn, l, g, hot, cd]) =>
      plaque(`<div class="row gap12" style="padding:7px 12px 7px 14px">${g}<span class="t-compact" style="font-weight:800;width:74px">${l}</span><span style="position:relative;font-size:26px;${cd ? "opacity:.45" : ""}">${ic(hot ? "throw" : icn)}</span>${cd ? `<svg width="34" height="34" style="position:absolute;right:8px;transform:rotate(-90deg)"><circle cx="17" cy="17" r="15" fill="none" stroke="var(--candle)" stroke-width="3" stroke-dasharray="${94 * (1 - cd)} 99"/></svg>` : ""}</div>`, { style: hot ? "--edge:var(--pumpkin)" : "" })).join("")}
  </div>`;
  const scene = `${world("suburb", { seed: 3, pumpkin: carrying ? { x: 862, y: 618, s: 0.5, heat: 1 } : { x: 1180, y: 690, s: 0.55 } })}
    ${actor("skeleton", 1060, 560, 220, { flip: true })}${nameTag("BoneDaddy", 1150, 548)}
    ${actor("witch", 400, 600, 200)}${nameTag("hexley", 490, 588)}
    ${actor("ghost", 1450, 610, 150, { flip: true })}${nameTag("taffy_t", 1510, 598)}
    ${actor("werewolf", 700, 640, 330)}
    <div class="vignette"></div>`;
  return `${scene}
    <div class="abs" style="left:50%;top:28px;transform:translateX(-50%)">${centre}</div>
    <div class="abs" style="left:50%;top:${last30 ? 160 : 136}px;transform:translateX(-50%)">${objective}</div>
    <div class="abs" style="right:32px;bottom:40px">${actions}</div>
    <div class="abs" style="right:32px;top:28px">${sh("ibtn s-circle night-glass", ic("menu"), { tag: "button" })}</div>
    ${carrying ? `<div class="abs" style="left:50%;bottom:150px;transform:translateX(-50%)">${toast("Keep away from them!", { priority: "low", icon: "dash", w: 360 })}</div>` : ""}`;
}

const ending = `${world("suburb", { seed: 3, dim: 0.45, pumpkin: { x: 1180, y: 690, s: 0.55 } })}
  ${actor("skeleton", 1060, 560, 220, { flip: true })}${actor("werewolf", 700, 640, 330)}
  <div class="vignette"></div>
  <div class="abs col center" style="left:0;right:0;top:330px;gap:24px">
    ${stamp("Time!", { color: "var(--ink)", bg: "var(--candle)", size: 110, rot: -4, style: "padding:18px 46px;border-width:7px" })}
    <span class="t-title c-bone" style="text-shadow:0 3px 0 #000">BoneDaddy keeps it with 1,240</span>
  </div>
  <div class="anno" data-n="1" style="left:40px;top:40px;max-width:460px">PM-01: the stamp lands (Ink Snap, 180 ms + settle), gameplay input stops, ~1.5 s hold, then Top 3. No full-screen flash; Reduced Flash removes the ink-darken frame.</div>`;

export const frames = [
  frame({ id: "HUD-K", title: "Keep HUD · desktop (keyboard glyphs)", body: keepHud() }),
  frame({ id: "HUD-K-carry", title: "Keep HUD · carrying, Lit Fuse stage 2 of 3", body: keepHud({ carrying: true }) }),
  frame({ id: "HUD-K-final", title: "Keep HUD · last 30 seconds, you lead", body: keepHud({ last30: true, leader: true }) }),
  frame({ id: "PM-01", title: "Ending stamp", body: ending }),
];
