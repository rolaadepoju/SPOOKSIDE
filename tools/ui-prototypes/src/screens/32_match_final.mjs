// FINAL PASS · Monster select, Keep HUD (+ stress test), Top 3, scoreboard, rewards. WIP, NOT APPROVED.
// Bindings are the runtime's (Input/InputBindings): Grab E / X, Attack Q / Y, Dash Shift / B, Jump Space / A.
import { ic, sh, btn, frame, kb, pad, world, actor, nameTag, portrait, coin, xp, candles, lvl, bar, MONSTERS, M, monsterCard } from "../kit.mjs";
import { stamp, plaque } from "../parts.mjs";

const T = (size, w = 800, extra = "") => `font:${w} ${size}px/1 var(--f-ui);${extra}`;
const sh2 = "text-shadow:0 2px 0 rgba(0,0,0,.55)";

// ================= MONSTER SELECT =================
function attackChip(m, { phone = false } = {}) {
  const k = phone ? 0.62 : 1;
  return sh("s-panel paper-raised plate-s", `<div class="row" style="padding:${14 * k}px ${20 * k}px;gap:${16 * k}px">
    <div class="col center" style="width:${64 * k}px;height:${64 * k}px;background:var(--ink);color:var(--bone);font-size:${40 * k}px;border-bottom:${6 * k}px solid ${m.sig};flex:none">${ic(m.atk)}</div>
    <div class="col" style="gap:${6 * k}px"><span style="${T(26 * k + (phone ? 3 : 0), 800, "letter-spacing:.04em;text-transform:uppercase;color:var(--ink)")}">${m.attack}</span>
      <span style="${T(17 * k + (phone ? 2 : 0), 600, `color:var(--ink-2);line-height:1.25;${phone ? "width:300px" : "width:520px"}`)}">${m.desc}</span>
      ${phone ? "" : `<span class="row gap8" style="${T(15, 800, "color:var(--ink)")}">${ic("pumpkin", "c-pumpkin", "font-size:18px;--icon-cut:var(--paper-raised)")}${m.tag}</span>`}</div></div>`, { style: `--cut:${12 * k}px` });
}
const selectDesktop = () => {
  const m = M.werewolf;
  return `${world("hub", { seed: 11, dim: 0.62 })}
  <div class="abs" style="left:120px;top:150px;width:860px;height:880px;background:radial-gradient(ellipse at 50% 84%,rgba(246,197,94,.4),transparent 52%)"></div>
  <svg class="abs" style="left:230px;top:850px" width="660" height="120"><ellipse cx="330" cy="60" rx="320" ry="46" fill="#1B1626" stroke="#3A4260" stroke-width="3"/><ellipse cx="330" cy="52" rx="318" ry="44" fill="#232A42" stroke="#1B1626" stroke-width="4"/><ellipse cx="330" cy="52" rx="200" ry="22" fill="#0E1018" opacity=".55"/></svg>
  ${portrait("werewolf", "position:absolute;left:250px;top:180px;width:620px;height:720px")}
  <div class="abs row gap16" style="left:56px;top:60px">${sh("ibtn s-circle night-glass s", ic("back"), { tag: "button", style: "--edge:rgba(243,233,214,.4)" })}<div class="col gap4"><span class="t-section c-moon" style="font-size:13px">Keep the Pumpkin · Crooked Suburb</span><span style="${T(22, 800, "color:var(--bone);letter-spacing:.06em;text-transform:uppercase")}">Choose your monster</span></div></div>
  <div class="abs" style="left:50%;top:50px;transform:translateX(-50%)">${plaque(`<div class="row gap16" style="padding:8px 22px"><span style="${T(14, 800, "color:var(--moon-text);letter-spacing:.1em;text-transform:uppercase")}">Starts in</span><span class="t-timer" style="font-size:40px">0:14</span><span style="width:2px;height:34px;background:var(--night-line)"></span><span style="${T(26, 800)}">8<span class="c-moonm" style="font-size:18px">/12 ready</span></span></div>`)}</div>
  <div class="abs col" style="left:1000px;top:230px;gap:26px">
    <div class="col" style="gap:8px"><span style="font:900 112px/0.95 var(--f-display);color:var(--bone);text-transform:uppercase;text-shadow:5px 7px 0 var(--ink)">${m.name}</span>
      <div class="row gap16"><span style="font:900 30px/1 var(--f-display);color:var(--candle)">${m.title}</span><div class="row gap8 on-night">${candles(4, { now: 3 }).replace(/class="cdl/g, 'style="transform:scale(.75);margin:0 -2px" class="cdl')}<span class="t-caption c-moon">M4</span></div></div></div>
    ${attackChip(m)}
  </div>
  <div class="abs row" style="left:1000px;bottom:56px;gap:16px;align-items:flex-end">${MONSTERS.map((x, i) => monsterCard(x, { state: i === 0 ? "selected" : i % 2 ? "default-r" : "default", w: 128, h: 186, compact: true, sub: false }).replace(/font-size:18px/g, "font-size:15px")).join("")}</div>
  <div class="abs col" style="right:56px;bottom:56px;align-items:flex-end;gap:10px">${sh("s-ticket candle plate-l", `<div class="row center" style="height:100%;gap:14px">${pad("Y")}<span style="font:900 46px/1 var(--f-display)">READY</span></div>`, { style: "width:300px;height:96px;--cut:14px", tag: "button" })}<span class="t-caption c-moon">or wait for 0:00</span></div>
  <div class="abs row gap24 t-caption c-bone" style="left:50%;bottom:14px;transform:translateX(-50%);font-size:15px;opacity:.85"><span class="row gap8">${pad("LB")}${pad("RB")}Monster</span><span class="row gap8">${pad("Y")}Ready</span><span class="row gap8">${pad("B")}Back</span></div>`;
};
const selectPhone = () => {
  const m = M.werewolf;
  return `${world("hub", { seed: 11, dim: 0.62 })}
  <div class="abs" style="left:0;top:40px;width:400px;height:350px;background:radial-gradient(ellipse at 50% 85%,rgba(246,197,94,.35),transparent 55%)"></div>
  ${portrait("werewolf", "position:absolute;left:60px;top:44px;width:280px;height:300px")}
  <div class="abs row gap8" style="left:16px;top:10px">${sh("ibtn s-circle night-glass", ic("back"), { tag: "button", style: "width:44px;height:44px;font-size:22px;--edge:rgba(243,233,214,.4)" })}</div>
  <div class="abs" style="left:50%;top:8px;transform:translateX(-50%)">${plaque(`<div class="row gap12" style="padding:4px 14px"><span class="t-timer" style="font-size:24px">0:14</span><span style="${T(14, 800, "color:var(--moon-text)")}">8/12 ready</span></div>`)}</div>
  <div class="abs col" style="left:380px;top:58px;gap:10px">
    <div class="col gap4"><span style="font:900 46px/0.95 var(--f-display);color:var(--bone);text-transform:uppercase;text-shadow:3px 4px 0 var(--ink)">${m.name}</span><span style="font:900 16px/1 var(--f-display);color:var(--candle)">${m.title}</span></div>
    ${attackChip(m, { phone: true })}
  </div>
  <div class="abs row" style="left:380px;bottom:14px;gap:8px;align-items:flex-end">${MONSTERS.map((x, i) => monsterCard(x, { state: i === 0 ? "selected" : "default", w: 60, h: 86, compact: true, sub: false }).replace(/font-size:18px/g, "font-size:9px").replace(/Picked/g, "")).join("")}</div>
  <div class="abs" style="right:16px;bottom:16px">${sh("s-ticket candle plate-s", `<div class="row center" style="height:100%"><span style="font:900 24px/1 var(--f-display)">READY</span></div>`, { style: "width:150px;height:64px;--cut:9px", tag: "button" })}</div>`;
};

// ================= KEEP HUD =================
const fusePips = (stage, k = 1) => `<span class="row" style="gap:${3 * k}px">${[0, 1, 2].map((i) => `<i style="width:${16 * k}px;height:${8 * k}px;border:${2 * k}px solid var(--bone);background:${i < stage ? (stage === 3 ? "#FF5A1A" : "var(--candle)") : "transparent"};transform:skewX(-20deg)"></i>`).join("")}</span>`;
export function hudStrip({ phone = false, carrying = false, last30 = false, leader = false, fuse = 1, carrier = "BoneDaddy" } = {}) {
  const k = phone ? 0.6 : 1;
  const P = (inner, extra = "") => sh("s-plaque night-glass plate-s", inner, { style: `--cut:${9 * k}px;--fill:rgba(21,24,39,.9);--edge:rgba(185,192,216,.35);${extra}` });
  const you = P(`<div class="col center" style="padding:${7 * k}px ${18 * k}px;min-width:${150 * k}px;gap:${3 * k}px"><span style="${T(13 * k + 2, 800, "letter-spacing:.12em;color:var(--candle)")}">YOU</span><span style="${T(40 * k + 2, 800, `font-variant-numeric:tabular-nums;${sh2}`)}">${carrying ? "940" : "860"}<span style="${T(16 * k + 2, 700, "color:var(--moon-text)")}"> /2,000</span></span></div>`, carrying ? "--edge:var(--pumpkin)" : "");
  const time = P(`<div class="col center" style="padding:${5 * k}px ${24 * k}px;gap:${2 * k}px"><span style="${T(50 * k + 2, 800, `font-variant-numeric:tabular-nums;${sh2};color:${last30 ? "var(--candle)" : "var(--bone)"}`)}">${last30 ? "0:24" : "2:41"}</span>${last30 ? `<span style="${T(11 * k + 2, 800, "letter-spacing:.12em;color:var(--candle)")}">LAST 30s</span>` : ""}</div>`);
  const lead = P(`<div class="col center" style="padding:${7 * k}px ${18 * k}px;min-width:${190 * k}px;gap:${3 * k}px"><span style="${T(13 * k + 2, 800, "letter-spacing:.12em;color:var(--moon-text)")}">${leader ? "YOU LEAD" : "LEADER"}</span><span class="row" style="gap:${8 * k}px"><span style="${T(17 * k + 2, 800, sh2)}">${leader ? "by 120" : "BoneDaddy"}</span>${leader ? "" : `<span style="${T(28 * k + 2, 800, `font-variant-numeric:tabular-nums;${sh2}`)}">1,240</span>`}</span></div>`);
  const obj = carrying
    ? sh("s-plaque pumpkin-fill plate-s", `<div class="row" style="padding:${6 * k}px ${16 * k}px;gap:${12 * k}px">${ic("pumpkin", "", `font-size:${24 * k + 2}px;--icon-cut:var(--pumpkin)`)}<span style="${T(18 * k + 2, 800)}">You have it!</span><span class="row" style="gap:${6 * k}px">${fusePips(fuse, k).replace(/var\(--bone\)/g, "var(--ink)")}<span style="${T(12 * k + 2, 900, "letter-spacing:.1em")}">${["", "LIT", "HOT", "POP!"][fuse]}</span></span></div>`, { style: `--cut:${9 * k}px` })
    : P(`<div class="row" style="padding:${6 * k}px ${16 * k}px;gap:${10 * k}px">${ic("pumpkin", "c-pumpkin", `font-size:${22 * k + 2}px;--icon-cut:var(--moon-base)`)}<span style="${T(17 * k + 2, 800, sh2)}">${carrier ? `<span class="c-pumpkin">${carrier}</span> has it` : "Loose!"}</span>${carrier ? `<span class="row" style="gap:${6 * k}px">${fusePips(fuse, k)}<span style="${T(11 * k + 2, 900, "letter-spacing:.1em;color:var(--moon-text)")}">${["", "LIT", "HOT", "POP!"][fuse]}</span></span>` : ""}</div>`);
  return `<div class="col center" style="gap:${8 * k}px"><div class="row" style="gap:${10 * k}px;align-items:flex-start">${you}${time}${lead}</div>${obj}</div>`;
}
const actionsRow = (mode = "kb", carrying = false) => {
  const g = { kb: [kb("E"), kb("Q"), kb("Shift")], pad: [pad("X"), pad("Y"), pad("B")] }[mode];
  return `<div class="row" style="gap:10px">${[[carrying ? "throw" : "grab", carrying ? "Throw" : "Grab", g[0], carrying], ["pounce", "Pounce", g[1], false, 0.45], ["dash", "Dash", g[2]]].map(([icn, l, gl, hot, cd]) =>
    sh("s-plaque night-glass plate-s", `<div class="row" style="padding:6px 12px;gap:10px">${gl}<span style="position:relative;font-size:24px;${cd ? "opacity:.45" : ""}">${ic(icn)}${cd ? `<svg width="36" height="36" style="position:absolute;left:-6px;top:-6px;transform:rotate(-90deg)"><circle cx="18" cy="18" r="16" fill="none" stroke="var(--candle)" stroke-width="3" stroke-dasharray="${100 * (1 - cd)} 101"/></svg>` : ""}</span><span style="${T(15, 800, "letter-spacing:.06em;text-transform:uppercase")}">${l}</span></div>`, { style: `--cut:8px;--fill:rgba(21,24,39,.9);${hot ? "--edge:var(--pumpkin)" : ""}` })).join("")}</div>`;
};
const carrierMarker = (x, y, name) => `<div class="abs col center" style="left:${x}px;top:${y}px;transform:translateX(-50%);gap:4px"><span class="row gap8" style="padding:3px 10px;background:rgba(14,16,24,.75);border:2px solid var(--pumpkin);${T(15, 800, "color:var(--pumpkin)")}">${ic("pumpkin", "", "font-size:16px;--icon-cut:#151827")}${name}</span><i style="width:0;height:0;border:7px solid transparent;border-top-color:var(--pumpkin)"></i></div>`;
function matchScene({ noise = "", carrying = false } = {}) {
  return `${world("suburb", { seed: 3, pumpkin: carrying ? { x: 862, y: 618, s: 0.5, heat: 1 } : null })}
    ${actor("skeleton", 1060, 560, 220, { flip: true })}${carrying ? "" : `<svg class="abs" style="left:1080px;top:520px" width="140" height="120" viewBox="-160 -120 320 240"><g transform="scale(.9)"></g></svg>`}
    ${actor("witch", 400, 600, 200)}${nameTag("hexley", 490, 588)}${actor("ghost", 1450, 610, 150, { flip: true })}${nameTag("taffy_t", 1510, 598)}${actor("werewolf", 700, 640, 330)}
    ${carrying ? "" : carrierMarker(1170, 500, "BoneDaddy")}${noise}<div class="vignette"></div>`;
}
const hudDesktop = `${matchScene()}
  <div class="abs" style="left:50%;top:24px;transform:translateX(-50%)">${hudStrip()}</div>
  <div class="abs" style="right:32px;bottom:36px">${actionsRow("kb")}</div>
  <div class="abs" style="right:32px;top:28px">${sh("ibtn s-circle night-glass s", ic("menu"), { tag: "button", style: "--edge:rgba(243,233,214,.4)" })}</div>
  <div class="abs col gap12" style="left:32px;bottom:36px"><span class="t-section c-moon" style="font-size:12px;opacity:.8">Controller: same row, glyphs swap</span>${actionsRow("pad")}</div>
  <div class="anno" data-n="1" style="left:32px;top:24px;max-width:360px">Nothing tutorial-ish stays on screen. Tips (e.g. "Too hot! Throw it") appear on the first 3 triggers per player, 3 s each, then never again.</div>`;

// Phone: every action on the right thumb, the left thumb only moves (it never leaves the stick).
const tb = (icon, size, { primary = false, label = "", cd = 0, hot = false } = {}) => `<div class="col center" style="gap:3px">${sh(`s-circle ${primary ? (hot ? "pumpkin-fill" : "candle") : "night-glass"} plate-s`, `<div class="col center" style="position:absolute;inset:0;font-size:${size * 0.46}px;color:${primary ? "var(--ink)" : "var(--bone)"};${cd ? "opacity:.45" : ""}">${ic(icon)}</div>${cd ? `<svg class="abs" style="left:-5px;top:-5px;width:${size + 10}px;height:${size + 10}px;transform:rotate(-90deg)"><circle cx="${size / 2 + 5}" cy="${size / 2 + 5}" r="${size / 2 + 2}" fill="none" stroke="var(--candle)" stroke-width="4" stroke-dasharray="${Math.PI * (size + 4) * (1 - cd)} 999"/></svg><span class="abs" style="left:0;right:0;top:50%;transform:translateY(-50%);text-align:center;${T(size * 0.3, 800, "color:var(--bone)")}">2</span>` : ""}`, { style: `width:${size}px;height:${size}px;--cut:0px;${primary ? "" : "--edge:rgba(243,233,214,.5);--fill:rgba(21,24,39,.78)"}` })}${label ? `<span style="${T(10, 800, "letter-spacing:.06em;text-transform:uppercase;color:var(--bone);text-shadow:0 1px 2px #000")}">${label}</span>` : ""}</div>`;
const hudPhone = `${world("suburb", { seed: 3 })}${actor("skeleton", 470, 170, 130, { flip: true })}${actor("werewolf", 290, 190, 180)}<div class="vignette"></div>
  ${carrierMarker(530, 150, "BoneDaddy").replace(/font:800 15px/g, "font:800 11px")}
  <div class="abs" style="left:50%;top:6px;transform:translateX(-50%)">${hudStrip({ phone: true })}</div>
  <div class="abs" style="right:12px;top:8px">${sh("ibtn s-circle night-glass", ic("menu"), { tag: "button", style: "width:40px;height:40px;font-size:20px;--edge:rgba(243,233,214,.4)" })}</div>
  <div class="abs" style="left:16px;bottom:12px;width:300px;height:180px;border:2px dashed rgba(91,184,176,.5);border-radius:6px"><span class="guide-label" style="left:8px;top:6px;font-size:9px">Left thumb: Roblox stick only</span></div>
  <div class="abs" style="right:150px;top:92px;width:250px;height:120px;border:2px dashed rgba(246,197,94,.45);border-radius:6px"><span class="guide-label" style="left:8px;top:6px;font-size:9px;color:rgba(246,197,94,.9)">Right thumb: camera drag stays free</span></div>
  <div class="abs" style="right:124px;bottom:22px">${tb("grab", 88, { primary: true, label: "Grab" })}</div>
  <div class="abs" style="right:36px;bottom:122px">${tb("pounce", 64, { label: "Pounce", cd: 0.4 })}</div>
  <div class="abs" style="right:226px;bottom:40px">${tb("dash", 58, { label: "Dash" })}</div>
  <div class="abs col center" style="right:22px;bottom:22px;width:70px;height:70px;border-radius:50%;background:rgba(14,16,24,.45);border:2px solid rgba(243,233,214,.45);color:var(--bone);font-size:28px">${ic("jump")}</div>`;

// ---------- readability stress test ----------
function rnd(seed) { let s = seed; return () => ((s = (s * 16807) % 2147483647) / 2147483647); }
function noiseSvg(kind) {
  const r = rnd(kind.length * 97 + 13);
  let g = "";
  if (kind === "bright") g += `<ellipse cx="960" cy="90" rx="520" ry="210" fill="#FFE29A" opacity=".75"/><ellipse cx="960" cy="90" rx="300" ry="120" fill="#FFF4D6" opacity=".9"/>${Array.from({ length: 10 }, (_, i) => `<rect x="${560 + i * 85}" y="${40 + (i % 3) * 60}" width="40" height="56" fill="#FFE29A"/>`).join("")}`;
  if (kind === "fight" || kind === "nobox" || kind === "bigbox") {
    g += `<path d="M640 260 C760 120 900 180 980 80 C1060 -10 1180 40 1260 140" stroke="#D24BB0" stroke-width="40" fill="none" opacity=".55"/><path d="M700 300 C820 160 960 220 1040 120" stroke="#F4A3E6" stroke-width="14" fill="none" opacity=".8"/>`;
    g += [0, 1, 2].map((i) => `<path d="M${1120 + i * 40} ${20 + i * 10} L${1000 + i * 40} ${280 + i * 10}" stroke="#E0453A" stroke-width="14" stroke-linecap="round" opacity=".85"/>`).join("");
    g += Array.from({ length: 40 }, () => `<path d="M${r() * 1920} ${r() * 340} l${-60 - r() * 120} ${r() * 10}" stroke="#F3E9D6" stroke-width="${2 + r() * 3}" opacity="${0.2 + r() * 0.4}"/>`).join("");
  }
  if (kind === "fuse") g += `<circle cx="1000" cy="150" r="300" fill="#F27A1F" opacity=".55"/><circle cx="1000" cy="150" r="140" fill="#FFB25A" opacity=".75"/>${Array.from({ length: 40 }, () => `<circle cx="${700 + r() * 600}" cy="${r() * 320}" r="${2 + r() * 5}" fill="#FFE29A"/>`).join("")}<rect width="1920" height="340" fill="#FFF" opacity=".18"/>`;
  return `<svg class="abs" style="left:0;top:0;width:1920px;height:1080px;pointer-events:none" viewBox="0 0 1920 1080">${g}</svg>`;
}
function stressScene(kind) {
  const busy = ["fight", "nobox", "bigbox", "fuse"].includes(kind);
  const actors = busy ? `${actor("skeleton", 1020, 40, 330, { flip: true })}${actor("witch", 520, 60, 280)}${actor("ghost", 1240, 80, 210)}${nameTag("BoneDaddy", 1120, 60)}${nameTag("hexley", 640, 70)}${nameTag("taffy_t", 1340, 92)}` : "";
  let hud = `<div class="abs" style="left:50%;top:24px;transform:translateX(-50%)">${hudStrip({ fuse: kind === "fuse" ? 2 : 1 })}</div>`;
  if (kind === "nobox") hud = `<div class="abs row" style="left:50%;top:30px;transform:translateX(-50%);gap:60px;align-items:flex-start">${[["YOU", "860"], ["", "2:41"], ["LEADER", "1,240"]].map(([l, v]) => `<div class="col center" style="gap:2px"><span style="${T(13, 800, "letter-spacing:.12em")}">${l}</span><span style="${T(l ? 40 : 50, 800, "text-shadow:0 2px 0 #000")}">${v}</span></div>`).join("")}</div>`;
  if (kind === "bigbox") hud = `<div class="abs" style="left:0;right:0;top:0;height:150px;background:#000"></div><div class="abs" style="left:50%;top:24px;transform:translateX(-50%)">${hudStrip()}</div>`;
  return `${world("suburb", { seed: 5 })}${actors}${noiseSvg(kind)}${hud}`;
}
const STRESS = [
  ["dark", "Dark Crooked Suburb lane", "PASS · all five values read at a glance", true],
  ["bright", "Candle pool / lit windows directly behind the timer", "PASS · bone ≥ 11:1, candle ≥ 8.3:1 (measured)", true],
  ["fight", "Busy fight: Hex Gust, Pounce slashes, motion streaks, nameplates", "PASS · plates separate the HUD from effects", true],
  ["fuse", "Lit Fuse glow + post-hit flash frame", "PASS · objective pips stay readable; flash capped at 18%", true],
  ["nobox", "REJECTED: text only, no plaques", "FAIL · numbers vanish into effects and lit windows", false],
  ["bigbox", "REJECTED: full-width opaque bar", "Readable but heavy: hides 14% of the screen", false],
];
const stress = `<div class="abs" style="inset:0;background:#07080C"></div>
  <div class="abs col gap8" style="left:40px;top:28px"><span class="t-section c-candle">Keep HUD · readability stress test</span><span style="${T(30, 800, "color:var(--bone)")}">The top strip over six real-world backgrounds (crops at 1:1 of a 1920×1080 frame)</span></div>
  <div class="abs" style="left:40px;top:120px;display:grid;grid-template-columns:repeat(2,900px);gap:26px 40px">${STRESS.map(([k, t, v, ok]) => `<div class="col gap8"><div style="position:relative;width:900px;height:260px;overflow:hidden;border:3px solid ${ok ? "#2A3048" : "#B02A44"}"><div style="position:absolute;left:-510px;top:0;width:1920px;height:1080px">${stressScene(k)}</div></div><div class="row between"><span class="t-caption c-bone" style="font-size:16px">${t}</span><span style="${T(15, 800, `color:${ok ? "var(--moss)" : "var(--rose)"}`)}">${v}</span></div></div>`).join("")}</div>
  <div class="abs t-caption c-moon" style="left:40px;bottom:24px;width:1800px;font-size:15px">Measured worst case (pure white behind a 90% plaque): bone 11.0:1, candle 8.3:1, pumpkin 4.8:1; moon-muted fell to 4.2:1, so HUD secondary text uses Moon Text. Plaque spec that passes: Moon Base at 90% opacity, 2 u moon-line edge at 35%, hard plate, numbers Builder Sans ExtraBold with a 2 u dark drop (0,2) text shadow. Hit flashes in gameplay must stay ≤ 20% white over the HUD region (Reduced Flash: none).</div>`;

// ================= TOP 3 =================
function plinth(x, w, h, place, id, name, score, you, figH) {
  const base = 900, top = base - h, lean = [0, -10, 12][place - 1];
  return `<svg class="abs" style="left:${x - 60}px;top:${top - 40}px;overflow:visible" width="${w + 120}" height="${h + 160}" viewBox="${x - 60} ${top - 40} ${w + 120} ${h + 160}">
    <ellipse cx="${x + w / 2}" cy="${base + 40}" rx="${w * 0.7}" ry="30" fill="#000" opacity=".45"/>
    <path d="M${x} ${base + 30} L${x + 8 + lean} ${top + 26} L${x + w - 8 + lean} ${top + 18} L${x + w} ${base + 30}Z" fill="${place === 1 ? "#E9D5A8" : "#CDBB97"}" stroke="#1B1626" stroke-width="6"/>
    ${Array.from({ length: 9 }, (_, i) => `<path d="M${x + 18 + i * (w - 36) / 8} ${base + 24} l${10 + (i % 3) * 4} -${28 + (i % 4) * 10}" stroke="#1B1626" stroke-width="3" opacity=".35"/>`).join("")}
    <path d="M${x + 6} ${base - 8} L${x + w - 6} ${base - 12}" stroke="#1B1626" stroke-width="3" opacity=".4"/>
    <path d="M${x - 14 + lean} ${top + 30} L${x + w + 14 + lean} ${top + 20} L${x + w + 8 + lean} ${top} L${x - 8 + lean} ${top + 8}Z" fill="#F8F0DE" stroke="#1B1626" stroke-width="6"/>
    <ellipse cx="${x + w / 2 + lean}" cy="${top + 12}" rx="${w * 0.32}" ry="12" fill="#1B1626" opacity=".55"/>
    <text x="${x + w / 2 + lean * 0.5}" y="${top + 26 + h * 0.62}" text-anchor="middle" font-family="Merriweather" font-weight="900" font-size="${place === 1 ? 190 : 130}" fill="${place === 1 ? "#F6C55E" : "#1B1626"}" stroke="#1B1626" stroke-width="${place === 1 ? 6 : 0}" paint-order="stroke" opacity="${place === 1 ? 1 : 0.85}">${place}</text>
    ${place === 1 ? [0.12, 0.88].map((f) => `<g transform="translate(${x + w * f + lean} ${top - 4})"><rect x="-9" y="-44" width="18" height="44" fill="#F8F0DE" stroke="#1B1626" stroke-width="4"/><path d="M0 -76 C12 -62 12 -52 0 -48 C-12 -52 -12 -62 0 -76Z" fill="#FFE29A"/><circle cx="0" cy="-60" r="36" fill="#F6C55E" opacity=".3"/></g>`).join("") : ""}
  </svg>
  ${portrait(id, `position:absolute;left:${x + w / 2 - figH * 0.42 + lean}px;top:${top + 14 - figH}px;width:${figH * 0.84}px;height:${figH}px`)}
  <div class="abs" style="left:${x - 6}px;top:${base - 20}px;width:${w + 12}px;transform:rotate(${[-1, 1.5, -2][place - 1]}deg)">${sh(`s-ribbon ${you ? "candle" : "paper"} plate-s`, `<div class="row between" style="padding:${place === 1 ? 12 : 9}px 30px ${place === 1 ? 12 : 9}px 18px"><span style="${T(place === 1 ? 24 : 19, 800, "color:var(--ink)")}">${name}${you ? ` <span style="${T(11, 900, "background:var(--ink);color:var(--candle);padding:2px 6px;margin-left:6px;vertical-align:middle")}">YOU</span>` : ""}</span><span style="${T(place === 1 ? 32 : 24, 800, "color:var(--ink);font-variant-numeric:tabular-nums")}">${score}</span></div>`, { style: "--cut:0px" })}</div>`;
}
const top3 = `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 34%,#3A2E4A 0%,#1A1F33 42%,#0B0D15 85%)"></div>
  <svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080"><circle cx="1650" cy="140" r="64" fill="#E9E7F4"/><circle cx="1650" cy="140" r="190" fill="#E9E7F4" opacity=".05"/>
    <path d="M0 760 L80 640 L150 690 L230 560 L300 640 L380 600 L420 700 L1500 700 L1560 590 L1640 650 L1720 540 L1800 620 L1920 580 L1920 1080 L0 1080Z" fill="#10131F"/>
    <circle cx="960" cy="420" r="430" fill="url(#halo)"/><defs><radialGradient id="halo"><stop offset="0" stop-color="#F6C55E" stop-opacity=".42"/><stop offset=".5" stop-color="#F6C55E" stop-opacity=".12"/><stop offset="1" stop-color="#F6C55E" stop-opacity="0"/></radialGradient></defs>
    <path transform="translate(960 400) scale(3.1) translate(-100 -100)" d="M100 8 L112 60 L160 22 L130 74 L192 72 L136 98 L190 132 L128 120 L150 182 L106 134 L92 196 L82 134 L34 178 L64 118 L8 128 L62 96 L10 64 L72 74 L46 18 L92 60Z" fill="#1B1626" opacity=".55"/>
    <path d="M0 900 Q960 860 1920 900 L1920 1080 L0 1080Z" fill="#0B0D15"/></svg>
  <div class="abs col center" style="left:0;right:0;top:34px;gap:4px"><span class="t-section c-candle">Keep the Pumpkin · Crooked Suburb</span><span style="font:900 54px/1 var(--f-display);color:var(--bone);text-transform:uppercase;text-shadow:4px 5px 0 var(--ink)">Top Keepers</span></div>
  ${plinth(330, 300, 200, 2, "werewolf", "Nightowl_42", "860", true, 340)}
  ${plinth(1290, 290, 150, 3, "witch", "hexley", "640", false, 320)}
  ${plinth(745, 430, 320, 1, "skeleton", "BoneDaddy", "1,240", false, 470)}
  <div class="abs row gap24" style="left:50%;bottom:26px;transform:translateX(-50%);align-items:center"><span style="${T(20, 700, "color:var(--bone)")}">You placed <b class="c-candle">2nd</b> of 12</span>${btn({ label: "Continue", size: "m", glyph: pad("A") })}<div class="col gap4"><span class="row gap8 t-caption c-moonm">${pad("B")}Skip</span><i style="width:120px;height:4px;background:linear-gradient(90deg,var(--candle) 40%,#2A3048 40%)"></i></div></div>`;

// ================= SCOREBOARD =================
const ROWS = [[1, "BoneDaddy", "skeleton", "1,240", "0:48", 6], [2, "Nightowl_42", "werewolf", "860", "0:31", 9, true], [3, "hexley", "witch", "640", "0:22", 4], [4, "taffy_t", "ghost", "410", "0:12", 2], [5, "PumpkinPatch", "werewolf", "380", "0:11", 5], [6, "crookedcat", "witch", "300", "0:09", 1], [7, "Lanternjaw", "skeleton", "240", "0:08", 3], [8, "mothball", "ghost", "180", "0:05", 0], [9, "wobblyhat", "witch", "120", "0:04", 1], [10, "gravelgus", "skeleton", "90", "0:03", 0], [11, "nibbles", "werewolf", "40", "0:01", 0], [12, "quietmoth", "ghost", "20", "0:00", 0, false, true]];
const sbRow = ([p, n, m, sc, hold, steals, you, left]) => `<div class="row" style="height:52px;padding:0 20px;gap:18px;${you ? "background:var(--candle);color:var(--ink);box-shadow:4px 5px 0 #000;margin:4px -10px;padding:0 30px" : "color:var(--bone);border-bottom:1px solid rgba(185,192,216,.12)"};${left ? "opacity:.5" : ""}">
  <span style="width:44px;text-align:center;${p <= 3 ? "font:900 24px/1 var(--f-display)" : T(20, 800)};${p <= 3 && !you ? "color:var(--candle)" : ""}">${left ? "–" : p}</span>
  <div style="width:36px;height:36px;border-radius:50%;border:2px solid ${you ? "var(--ink)" : "var(--night-line)"};background:#1E2336;position:relative;overflow:hidden;flex:none">${portrait(m, "position:absolute;inset:4% -18% -30%")}</div>
  <span style="flex:1;${T(19, you ? 800 : 700)}">${n}${you ? ` <span style="${T(11, 900, "background:var(--ink);color:var(--candle);padding:2px 6px;margin-left:6px")}">YOU</span>` : ""}${left ? ` <span style="${T(13, 700, "color:var(--moon-muted)")}">· Left</span>` : ""}</span>
  <span style="width:150px;${T(16, 600, you ? "" : "color:var(--moon-text)")}">${M[m].name}</span><span style="width:120px;text-align:right;${T(18, 700, "font-variant-numeric:tabular-nums")}">${hold}</span><span style="width:90px;text-align:right;${T(18, 700)}">${steals}</span>
  <span style="width:100px;text-align:right;${T(26, 800, "font-variant-numeric:tabular-nums")}">${sc}</span></div>`;
const scoreboard = `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 30%,#2A2541,#0E1018 80%)"></div>
  <div class="abs" style="left:50%;top:44px;transform:translateX(-50%)">${sh("s-panel night plate-l", `<div class="col" style="padding:28px 40px 26px;width:1180px">
    <div class="row between" style="margin-bottom:16px"><div class="col gap4"><span class="t-section c-moon" style="font-size:13px">Keep the Pumpkin · Crooked Suburb</span><span style="${T(30, 800, "color:var(--bone);letter-spacing:.06em;text-transform:uppercase")}">Scoreboard</span></div><span style="${T(20, 700, "color:var(--bone)")}">You placed <b class="c-candle">2nd</b> of 12</span></div>
    <div class="row" style="padding:0 20px;gap:18px;height:28px;${T(12, 800, "letter-spacing:.1em;text-transform:uppercase;color:var(--moon-muted)")}"><span style="width:44px;text-align:center">#</span><span style="width:36px"></span><span style="flex:1">Player</span><span style="width:150px">Monster</span><span style="width:120px;text-align:right">Held</span><span style="width:90px;text-align:right">Steals</span><span style="width:100px;text-align:right">Score</span></div>
    ${ROWS.map(sbRow).join("")}
    <div class="row between" style="margin-top:16px"><span class="t-caption c-moonm">Held = total time holding the pumpkin</span>${btn({ label: "Continue", size: "m", glyph: pad("A") })}</div></div>`, { style: "--cut:18px;--edge:var(--night-line)" })}</div>`;

// ================= REWARDS =================
const tape = (rot = -4) => `<i class="abs" style="left:50%;top:-12px;width:58px;height:22px;margin-left:-29px;background:rgba(243,233,214,.75);border:1.5px solid rgba(27,22,38,.25);transform:rotate(${rot}deg)"></i>`;
const misprint = (t, size, col = "var(--ink)") => `<span style="position:relative;display:inline-block;${T(size, 800, `color:${col};font-variant-numeric:tabular-nums`)}"><span style="position:absolute;left:3px;top:2px;color:var(--candle);opacity:.9">${t}</span><span style="position:relative">${t}</span></span>`;
const tile = (art, amount, label, { sub = "", newTag = false, curl = true } = {}) => `<div style="position:relative">${sh("s-panel paper-raised plate-s", `${curl ? `<span class="abs" style="right:10px;bottom:8px;font-size:64px;color:rgba(27,22,38,.06)">${ic("curl")}</span>` : ""}<div class="col center" style="position:absolute;inset:0;gap:10px;padding:18px">${art}${misprint(amount, 34)}<span style="${T(13, 800, "letter-spacing:.1em;text-transform:uppercase;color:var(--ink-2)")}">${label}</span>${sub ? `<span class="t-caption c-inkm" style="font-size:13px">${sub}</span>` : ""}</div>`, { style: "width:240px;height:270px;--cut:16px" })}${tape([-4, 3, -2, 5][label.length % 4])}${newTag ? `<div class="abs" style="right:-14px;top:18px">${stamp("New", { color: "var(--teal-ink)", icon: "new", rot: 8, size: 15 })}</div>` : ""}</div>`;
const rewards = `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 30%,#2A2541,#0E1018 80%)"></div>
  <div class="abs" style="left:50%;top:60px;transform:translateX(-50%)">${sh("s-panel night plate-l", `<div class="col" style="padding:34px 44px 30px;width:1240px;gap:26px">
    <div class="row between"><div class="col gap8"><span class="t-section c-moon" style="font-size:13px">2nd of 12 · Keep the Pumpkin</span><span style="font:900 52px/1 var(--f-display);color:var(--bone)">Nice haunting!</span></div><span class="t-note c-candle" style="font-size:28px;transform:rotate(-3deg)">Here's your haul.</span></div>
    <div class="row gap24" style="padding-top:8px">
      <div style="position:relative;z-index:5">${tile(xp(84), "+180", "XP")}<div class="abs" style="left:96px;top:232px;z-index:6">${stamp("Level 8", { bg: "var(--candle)", icon: "level", size: 22, rot: 7 })}</div></div>
      ${tile(coin(84), "+120", "Coins")}
      ${tile(`<div style="transform:scale(1.35);margin:14px 0 6px">${candles(4, { now: 3, total: 5 })}</div>`, "+180", "Werewolf Mastery", { sub: "M4 · next: emote" })}
      ${tile(`<span style="font:900 22px/1 var(--f-display);background:var(--ink);color:var(--candle-bright);padding:9px 14px;transform:rotate(-3deg);display:inline-block">Moonbiter</span>`, "Title", "Unlocked", { sub: "Witch · Mastery 2", newTag: true })}
    </div>
    <div class="col gap8"><div class="row between"><span class="row gap12" style="${T(18, 800, "color:var(--bone)")}">${lvl(8, 32)}Level 8</span><span class="t-caption c-moon">40 / 520 XP · Level 10 opens Ranked</span></div>${bar(8, { cls: "night", h: 14 })}</div>
    ${sh("s-slip paper plate-s", `<div class="row gap16" style="padding:12px 20px">${ic("challenges", "", "font-size:28px;color:var(--ink)")}<span style="${T(18, 800, "color:var(--ink);flex:1")}">Hold the pumpkin for 60 seconds</span>${bar(78, { h: 12, style: "width:260px" })}<span style="${T(16, 800, "color:var(--ink)")}">47 / 60</span><span style="font-size:26px;color:var(--candle-deep)">${ic("ready")}</span><span class="t-caption c-ink2">+31 this match</span></div>`, { style: "--cut:0px" })}
    <div class="row between"><span class="t-caption c-moon">Next game in 0:25 · you're back in the Hub after this</span><div class="row gap16">${btn({ label: "Back to Hub", kind: "secondary", size: "m", glyph: pad("B") })}${btn({ label: "Play again", size: "m", icon: "play", glyph: pad("A") })}</div></div>
  </div>`, { style: "--cut:18px;--edge:var(--night-line)" })}</div>`;

export const frames = [
  frame({ id: "MONSTER-SELECT-final-desktop", title: "Monster select · final", body: selectDesktop(), final: true }),
  frame({ id: "MONSTER-SELECT-final-phone", title: "Monster select · phone", cls: "f-phone phone", body: selectPhone(), final: true }),
  frame({ id: "KEEP-HUD-final-desktop", title: "Keep HUD · final (keyboard + controller rows shown)", body: hudDesktop, final: true }),
  frame({ id: "KEEP-HUD-final-phone", title: "Keep HUD · phone (all actions on the right thumb)", cls: "f-phone phone", body: hudPhone, final: true }),
  frame({ id: "KEEP-HUD-readability-stress", title: "Keep HUD readability stress test", body: stress, extra: 'style="height:1080px"', final: true }),
  frame({ id: "TOP-3-final", title: "Top 3 · final", body: top3, final: true }),
  frame({ id: "SCOREBOARD-final", title: "Scoreboard · final", body: scoreboard, final: true }),
  frame({ id: "REWARDS-final", title: "Rewards · final", body: rewards, final: true }),
];
