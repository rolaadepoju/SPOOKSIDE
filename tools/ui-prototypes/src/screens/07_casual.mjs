// 07 CASUAL / CURRENT GAME: LS-01 Monster Select (loadout) and LS-03 Ready, roster scaling study.
import { ic, sh, btn, frame, kb, pad, world, MONSTERS, M, monsterCard, candles, portrait } from "../kit.mjs";
import { stamp, plaque, attackBadge } from "../parts.mjs";

function select({ ready = false } = {}) {
  const m = M.werewolf;
  const rail = MONSTERS.map((x, i) => monsterCard(x, { state: i === 0 ? (ready ? "selected" : "selected-focus") : i % 2 ? "default-r" : "default", w: 150, h: 214, compact: true, sub: false })).join("");
  return `${world("hub", { seed: 11, dim: 0.55 })}
  <div class="abs" style="left:180px;top:250px;width:760px;height:700px;background:radial-gradient(ellipse at 50% 88%,rgba(246,197,94,.32),transparent 55%)"></div>
  <svg class="abs" style="left:250px;top:715px" width="620" height="110"><ellipse cx="310" cy="55" rx="300" ry="44" fill="#1B1626" stroke="#3A4260" stroke-width="3"/><ellipse cx="310" cy="48" rx="300" ry="44" fill="#232A42" stroke="#1B1626" stroke-width="4"/></svg>
  ${portrait("werewolf", "position:absolute;left:320px;top:250px;width:480px;height:520px")}
  <div class="abs col" style="left:64px;top:72px;gap:6px">
    <span class="t-section c-candle">Keep the Pumpkin · Crooked Suburb</span>
    <span class="t-title c-bone" style="font-size:48px">Choose your monster</span>
  </div>
  <div class="abs" style="left:50%;top:60px;transform:translateX(-50%)">${plaque(`<div class="row gap24" style="padding:10px 24px"><div class="col center"><span class="hud-k" style="font-size:12px">Starts in</span><span class="t-timer" style="font-size:44px">0:14</span></div><div style="width:2px;height:48px;background:var(--night-line)"></div><div class="col center"><span class="hud-k" style="font-size:12px">Ready</span><span class="t-hud-num" style="font-size:34px">${ready ? 9 : 8}<span class="c-moonm" style="font-size:22px">/12</span></span></div></div>`)}</div>
  <div class="abs" style="right:64px;top:70px">${btn({ label: "Back to Hub", kind: "night", size: "s", icon: "back", glyph: kb("Esc") })}</div>
  <div class="abs col" style="left:1010px;top:200px;gap:22px;width:820px">
    <div class="col gap4"><span class="t-hero c-bone" style="font-size:84px">${m.name}</span><span class="t-title c-candle" style="font-size:30px">${m.title}</span>
      <span class="t-body c-moon" style="margin-top:8px;width:640px">A big, low hunter. Waits, then springs. Best at knocking the pumpkin out of someone's arms.</span></div>
    ${attackBadge(m, { w: 700 })}
    <div class="row gap24" style="margin-top:4px">
      ${sh("s-plaque night-glass plate-s", `<div class="row gap16 on-night" style="padding:12px 18px">${candles(4, { now: 3 })}<div class="col"><span class="t-compact c-bone" style="font-weight:800">Mastery 4</span><span class="t-caption c-moon">Next: signature emote at 5</span></div></div>`, { style: "--cut:10px" })}
      ${sh("s-plaque night-glass plate-s", `<div class="row gap12" style="padding:12px 18px"><span class="c-candle" style="font-size:26px">${ic("equipped")}</span><div class="col"><span class="t-compact c-bone" style="font-weight:800">Default</span><span class="t-caption c-moon">Change in Locker</span></div></div>`, { style: "--cut:10px" })}
    </div>
    <span class="t-caption c-moonm row gap8">${ic("soon", "", "font-size:20px;color:var(--candle)")}New attacks are on the way.</span>
  </div>
  <div class="abs row" style="left:64px;bottom:56px;gap:22px;align-items:flex-end">${rail}
    <div class="col center" style="width:120px;height:214px;border:3px dashed var(--night-line);gap:10px;color:var(--moon-muted)">${ic("soon", "", "font-size:40px;color:var(--candle)")}<span class="t-caption" style="text-align:center;font-size:13px">More monsters on the way</span></div></div>
  <div class="abs col" style="right:64px;bottom:56px;gap:14px;align-items:flex-end">
    ${ready
      ? `<div class="row gap16">${btn({ label: "Change", kind: "secondary", size: "m", icon: "back", glyph: pad("B") })}${stamp("Ready!", { color: "var(--moss-ink)", icon: "ready", size: 40, rot: -5, style: "padding:12px 26px;border-width:5px" })}</div>
         <span class="t-caption c-moon">Locked in as Werewolf. Starts when everyone's ready or at 0:00.</span>`
      : `${btn({ label: "Ready", icon: "ready", glyph: pad("Y"), style: "height:84px;padding:0 54px" })}<span class="t-caption c-moon">Your pick is in. Ready starts it sooner.</span>`}
  </div>
  <div class="abs row gap24 t-caption c-bone" style="left:50%;bottom:16px;transform:translateX(-50%);padding:8px 16px;background:rgba(14,16,24,.75)">
    <span class="row gap8">${pad("A")}Pick</span><span class="row gap8">${pad("Y")}Ready</span><span class="row gap8">${pad("B")}${ready ? "Change" : "Back"}</span><span class="row gap8">${pad("LB")}${pad("RB")}Monster</span></div>`;
}

// Roster scaling: the rail never becomes a fixed four-card screen.
const mini = (n, i) => `<div style="width:${n}px;height:${n * 1.42}px;background:var(--paper-raised);clip-path:url(#arch);position:relative;border:0;${i === 0 ? "outline:4px solid var(--candle)" : ""}">${portrait(MONSTERS[i % 4].id, "position:absolute;inset:8% 8% 22%")}</div>`;
const scaling = `<div class="abs on-deep" style="inset:0;background:var(--deep-moon)"></div>
  <div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-candle">Monster select · roster scaling</span><span class="t-title c-bone">One hero, one rail. The rail grows; the screen doesn't.</span>
  <span class="t-body c-moon" style="width:1700px">The hero stage and info column never change. Only the rail changes: a single row up to 8, a paged row with LB/RB page tabs up to ~12, and from 13 a "Monster Book" grid with filters (Owned, Mastery, New) that opens over the rail. Favourites pin left. Coming-soon teasers are capped at one card.</span></div>
  ${[["4 (launch)", 4, 1], ["8", 8, 1], ["12 (paged 1/2)", 8, 2], ["20+ · Monster Book", 0, 0]].map(([t, n, pages], r) => `<div class="abs col gap12" style="left:64px;top:${260 + r * 190}px"><span class="t-section c-moon">${t}</span>
    ${n ? `<div class="row gap12" style="align-items:flex-end">${Array.from({ length: n }, (_, i) => mini(78, i)).join("")}${pages > 1 ? `<span class="row gap8 t-caption c-bone" style="margin-left:14px">${pad("LB")} Page 1 / 2 ${pad("RB")}</span>` : ""}</div>`
      : `<div class="row gap16"><div style="display:grid;grid-template-columns:repeat(10,62px);gap:10px">${Array.from({ length: 20 }, (_, i) => mini(62, i)).join("")}</div>
         <div class="col gap8" style="margin-left:20px">${["All", "Owned", "Mastery 5+", "New"].map((f, i) => `<span class="t-button" style="font-size:14px;padding:8px 14px;background:${i === 0 ? "var(--candle)" : "var(--night)"};color:${i === 0 ? "var(--ink)" : "var(--bone)"}">${f}</span>`).join("")}</div></div>`}
  </div>`).join("")}`;

export const frames = [
  frame({ id: "LS-01", title: "Monster select (Hub loadout)", note: "Hero stage uses the WIP render; in game it is the live 3D skin.", body: select() }),
  frame({ id: "LS-03", title: "Ready state", body: select({ ready: true }) }),
  frame({ id: "LS-SCALE", title: "Roster scaling 4 → 8 → 12 → 20+", body: scaling }),
];
