// 20 CONTROLLER · 22 EXPLORATIONS (PLAY) · 14 MARKETPLACE ART · DEV / private-test overlay. WIP, NOT APPROVED.
import { ic, sh, btn, ibtn, frame, kb, pad, world, actor, nameTag, portrait, coin, MONSTERS } from "../kit.mjs";
import { stamp, plaque } from "../parts.mjs";
import { playTicket, currentGame, profileChip, coinChip, hubNav } from "./05_hub.mjs";
import { keepHud } from "./08_keep.mjs";

// ---- Controller / TV ----
const arrow = (x1, y1, x2, y2, n) => `<svg class="abs" style="left:0;top:0;z-index:96" width="1920" height="1080"><defs><marker id="ah${n}" markerWidth="10" markerHeight="10" refX="8" refY="5" orient="auto"><path d="M0 0 L10 5 L0 10z" fill="#9FE3DB"/></marker></defs><path d="M${x1} ${y1} Q${(x1 + x2) / 2} ${Math.min(y1, y2) - 80} ${x2} ${y2}" stroke="#9FE3DB" stroke-width="4" fill="none" stroke-dasharray="10 8" marker-end="url(#ah${n})"/></svg>`;
const ctrl = `${world("hub", { seed: 11 })}
  <div class="pt pt-gate abs" style="left:700px;top:250px;width:520px;height:600px"></div>${actor("werewolf", 820, 690, 330)}<div class="vignette"></div>
  <div class="guide-safe" style="left:96px;top:54px;right:96px;bottom:54px"></div><span class="guide-label" style="left:104px;top:62px">TV title-safe 5% (96 × 54)</span>
  <div class="abs" style="left:120px;top:96px">${profileChip()}</div>
  <div class="abs" style="right:120px;top:104px">${coinChip()}</div>
  <div class="abs" style="left:96px;top:340px">${hubNav({ focus: -1 })}</div>
  <div class="abs col" style="right:130px;bottom:120px;gap:0">${currentGame("live")}<div style="margin-top:-6px">${playTicket({ focus: true, glyph: pad("A") })}</div></div>
  <div class="abs row gap24 t-caption c-bone" style="left:50%;bottom:66px;transform:translateX(-50%);padding:10px 18px;background:rgba(14,16,24,.8);font-size:20px">
    <span class="row gap8">${pad("A")}Play</span><span class="row gap8">${pad("Y")}Locker</span><span class="row gap8">${pad("X")}Rewards</span><span class="row gap8">${kb("≡")}Menu</span></div>
  ${arrow(1500, 860, 300, 380, 1)}
  <div class="anno" data-n="1" style="left:760px;top:120px;max-width:420px">Initial focus: PLAY. Left jumps to the nav (first ribbon); Up from PLAY reaches nothing else (no trap). B at the Hub root does nothing: it is the base HUD. Y and X are shortcuts so the couch never needs the nav.</div>
  <div class="anno" data-n="2" style="left:520px;top:860px;max-width:360px">Focus = candle mat + lift + 0° tilt + A glyph on the focused control. Never the default Roblox selection box.</div>`;

// ---- PLAY explorations ----
const sign = `<svg width="520" height="250" viewBox="0 0 520 250" style="filter:url(#rough) drop-shadow(6px 10px 0 #1B1626)">
  <path d="M80 6 L80 46 M440 6 L440 40" stroke="#1B1626" stroke-width="7"/><path d="M60 6 H460" stroke="#1B1626" stroke-width="10"/>
  <path d="M30 44 L494 36 L506 200 L18 214Z" fill="#7A4E2E" stroke="#1B1626" stroke-width="7"/>
  <path d="M34 92 L496 84 M38 150 L500 142" stroke="#5C3A22" stroke-width="5"/>
  <text x="250" y="160" text-anchor="middle" font-family="Merriweather" font-weight="900" font-size="104" fill="#F6C55E" stroke="#1B1626" stroke-width="5" paint-order="stroke" transform="rotate(-2 250 130)">PLAY</text>
  <path d="M460 120 c-2 -6 6 -10 10 -5 5 6 1 16 -7 16 -10 1 -16 -9 -13 -18 4 -12 19 -16 29 -9" fill="none" stroke="#F6C55E" stroke-width="6" stroke-linecap="round"/></svg>`;
const seal = `<svg width="320" height="320" viewBox="0 0 320 320" style="filter:url(#rough) drop-shadow(6px 10px 0 #1B1626)">
  <path d="M160 10 ${Array.from({ length: 24 }, (_, i) => { const a = (i / 24) * Math.PI * 2, r = i % 2 ? 150 : 138; return `L${160 + Math.sin(a) * r} ${160 - Math.cos(a) * r}`; }).join(" ")} Z" fill="#F6C55E" stroke="#1B1626" stroke-width="7"/>
  <circle cx="160" cy="160" r="104" fill="none" stroke="#C98E2A" stroke-width="6"/>
  <path d="M168 150 c-3 -10 10 -17 18 -10 10 9 4 26 -12 28 -20 2 -32 -16 -26 -34 8 -22 36 -28 54 -14 22 17 18 52 -6 64 -26 13 -60 2 -72 -24" fill="none" stroke="#1B1626" stroke-width="10" stroke-linecap="round"/>
  <path d="M10 200 L310 186 L300 246 L18 258Z" fill="#F8F0DE" stroke="#1B1626" stroke-width="6"/>
  <text x="160" y="240" text-anchor="middle" font-family="Merriweather" font-weight="900" font-size="54" fill="#1B1626" transform="rotate(-3 160 230)">PLAY</text></svg>`;
const bad = (label, style) => `<div class="col center gap8"><div style="${style};width:260px;height:76px;display:flex;align-items:center;justify-content:center;font:800 30px var(--f-ui);color:#fff;position:relative">PLAY<svg class="abs" style="left:-6px;top:-6px;width:calc(100% + 12px);height:calc(100% + 12px)" viewBox="0 0 10 10" preserveAspectRatio="none"><path d="M0 0 L10 10 M10 0 L0 10" stroke="#F26B82" stroke-width=".5"/></svg></div><span class="t-caption c-moonm">${label}</span></div>`;
const explore = `${world("hub", { seed: 23, dim: 0.45 })}
  <div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-candle">22 · PLAY explorations</span><span class="t-title c-bone">Three physical PLAYs. Recommend A: the Gate Ticket.</span></div>
  <div class="abs col gap16" style="left:64px;top:220px;width:560px"><span class="t-section c-candle">A · Gate Ticket (recommended)</span>${playTicket()}
    <span class="t-compact c-bone" style="margin-top:20px">An admission ticket to the Hub's own game. The stub carries state (Admit one / Closed / Joining) and the Curl from the Gate.</span>
    <span class="t-caption c-moon">+ wide thumb target, + holds a status slip, + reads at 64 px, + one shape across PC/phone/TV. − needs 9-slice ends with bites.</span></div>
  <div class="abs col gap16" style="left:700px;top:200px;width:540px"><span class="t-section c-moon">B · Crooked signpost</span>${sign}
    <span class="t-compact c-bone">A painted board hung from the Hub's crooked bracket.</span>
    <span class="t-caption c-moon">+ strongly "a place", + great in screenshots. − wood texture fights the paper system, chains swing (motion budget), status line has nowhere to live.</span></div>
  <div class="abs col gap16" style="left:1340px;top:200px;width:520px"><span class="t-section c-moon">C · Candle seal</span>${seal}
    <span class="t-compact c-bone">A wax seal with the Curl pressed in, PLAY on a ribbon.</span>
    <span class="t-caption c-moon">+ iconic, compact. − round shape is a small target for its weight, reads as "reward/claim", collides with the claim seal language.</span></div>
  <div class="abs col gap12" style="left:64px;top:840px"><span class="t-section c-rose">Not doing</span><div class="row gap32">
    ${bad("Green Roblox pill", "background:#3FB950;border-radius:40px")}${bad("Neon rectangle", "background:#140B1F;border:3px solid #E94BFF;box-shadow:0 0 24px #E94BFF")}${bad("Huge gradient pill", "background:linear-gradient(90deg,#FF7A00,#FF2E93);border-radius:40px")}${bad("Casino CTA", "background:radial-gradient(#FFE97A,#E5A800);border-radius:12px;box-shadow:0 0 0 4px #fff,0 0 30px #FFD400")}</div></div>`;

// ---- Marketplace / product art templates ----
const subj = (id, s = 1) => portrait(id, `position:absolute;left:12%;right:12%;bottom:6%;top:14%`);
const passIcon = (size, label = "TBD GAMEPASS", id = "witch", round = true) => `<div class="col center gap8"><div style="position:relative;width:${size}px;height:${size}px;${round ? "border-radius:50%;" : ""}overflow:hidden;background:radial-gradient(circle at 50% 70%,#3A4468,#151827 70%);box-shadow:inset 0 0 0 ${Math.max(3, size * 0.035)}px #F6C55E,inset 0 0 0 ${Math.max(5, size * 0.06)}px #1B1626">
    ${subj(id)}<div class="abs" style="right:${size * 0.1}px;top:${size * 0.1}px;color:#F6C55E;font-size:${size * 0.16}px">${ic("curl")}</div></div>
    ${size > 100 ? `<span class="t-caption c-moon">${label} · ${size}px</span>` : `<span class="t-caption c-moonm" style="font-size:11px">${size}px</span>`}</div>`;
const mkt = `<div class="abs on-deep" style="inset:0;background:var(--deep-moon)"></div>
  <div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-candle">14 · Marketplace art templates (no products approved)</span><span class="t-title c-bone">One frame, one subject, no tiny text, no fake value.</span>
  <span class="t-body c-moon" style="width:1700px">Deep Moon field, a single monster or item silhouette lit from below by a candle pool, candle rim, the Curl in one corner. Category comes from the subject and an optional glyph, never from words. Every label here is TBD until a product exists in the repo.</span></div>
  <div class="abs col gap16" style="left:64px;top:250px"><span class="t-section c-moon">Game Pass icon · 512 (Roblox shows it round-cropped)</span>
    <div class="row gap32" style="align-items:flex-end">${passIcon(300)}${passIcon(150)}${passIcon(64)}${passIcon(42)}</div></div>
  <div class="abs col gap16" style="left:820px;top:250px"><span class="t-section c-moon">Developer Product icon · 512 square</span>
    <div class="row gap32" style="align-items:flex-end">${passIcon(300, "TBD PRODUCT", "skeleton", false)}${passIcon(150, "", "skeleton", false)}${passIcon(64, "", "skeleton", false)}</div></div>
  <div class="abs col gap16" style="left:64px;top:690px"><span class="t-section c-moon">Featured shop tile · bundle tile · experience thumbnail 16:9</span>
    <div class="row gap32" style="align-items:flex-start">
      <div style="position:relative;width:520px;height:300px;background:radial-gradient(ellipse at 30% 80%,rgba(246,197,94,.35),transparent 50%),linear-gradient(120deg,#13283A,#151827 60%,#24162F);border:5px solid #1B1626;box-shadow:6px 10px 0 #000;clip-path:polygon(0 0,calc(100% - 22px) 0,100% 22px,100% 100%,0 100%)">${portrait("werewolf", "position:absolute;left:10px;bottom:0;width:300px;height:280px")}<div class="abs col" style="right:30px;top:40px;width:200px;gap:10px"><span class="t-title c-bone" style="font-size:30px">TBD SET</span><span class="t-caption c-moon">Set name, 1 line</span>${sh("s-tag candle plate-s", `<div class="row gap8" style="padding:6px 12px 6px 24px">${coin(20)}<span class="t-currency c-ink">— —</span></div>`, { style: "--cut:8px;align-self:flex-start" })}</div></div>
      <div style="position:relative;width:300px;height:300px;background:#151827;border:5px solid #1B1626;box-shadow:6px 10px 0 #000">${["witch", "ghost", "skeleton"].map((m, i) => portrait(m, `position:absolute;left:${10 + i * 80}px;bottom:${i === 1 ? 30 : 10}px;width:${i === 1 ? 150 : 130}px;height:${i === 1 ? 210 : 180}px`)).join("")}<span class="abs t-section" style="left:16px;top:14px;color:#F6C55E">TBD BUNDLE</span></div>
      <div style="position:relative;width:480px;height:270px;background:radial-gradient(ellipse at 50% 90%,rgba(242,122,31,.35),transparent 50%),linear-gradient(#0B0D15,#1A2034);border:5px solid #1B1626;box-shadow:6px 10px 0 #000;overflow:hidden">${MONSTERS.map((m, i) => portrait(m.id, `position:absolute;left:${20 + i * 112}px;bottom:-6px;width:140px;height:${[190, 170, 160, 180][i]}px`)).join("")}<div class="abs" style="left:0;right:0;top:16px;text-align:center;font:900 46px/1 var(--f-display);color:var(--bone);text-shadow:3px 4px 0 #1B1626">SPOOKSIDE</div></div>
    </div></div>
  <div class="abs col gap16" style="left:1500px;top:250px;width:360px"><span class="t-section c-moon">Entitlement badges</span>
    ${[["Premium", "Roblox Premium perk · benefits TBD", "new", "var(--teal)"], ["Group reward", "Porchlight Pumpkin · CANDIDATE", "pumpkin", "var(--pumpkin)"], ["Founder / Tester", "CONCEPT ONLY · not planned", "completed", "var(--moon-muted)"]].map(([t, l, i, c]) => sh("s-plaque night plate-s", `<div class="row gap12" style="padding:12px 16px"><span style="font-size:34px;color:${c};--icon-cut:var(--moon-base)">${ic(i)}</span><div class="col"><span class="t-compact c-bone" style="font-weight:800">${t}</span><span class="t-caption c-moonm">${l}</span></div></div>`, { style: "--cut:10px" })).join("")}
    <span class="t-caption c-moonm">No Robux-only competitive power. No "% OFF", no fake value badges, no countdown pressure.</span></div>`;

// ---- DEV / private test overlay: deliberately NOT the production language ----
const dev = `${keepHud()}
  <div class="abs" style="left:0;top:0;right:0;height:8px;background:repeating-linear-gradient(-45deg,#FF2E93 0 12px,#111 12px 24px)"></div>
  <div class="abs" style="left:12px;top:16px;font:700 14px/1.4 'Roboto Mono',monospace;color:#fff;background:#111;border:2px solid #FF2E93;padding:6px 10px">DEV · PRIVATE TEST · not public<br>build 0.4.2+ab12cd · place Hub-PT · srv 3f9e</div>
  <div class="abs" style="left:12px;bottom:60px;font:600 13px/1.5 'Roboto Mono',monospace;color:#9FE3DB;background:rgba(0,0,0,.8);padding:8px 10px;width:300px">phase LIVE · tick 30 · ping 84 ms<br>pumpkin: carried(BoneDaddy) fuse=2<br>profile: ok · session lock ok</div>
  <div class="abs" style="right:12px;bottom:200px;font:700 14px/1 'Roboto Mono',monospace;color:#111;background:#FF2E93;padding:8px 12px">F8 · report a bug</div>
  <div class="anno" data-n="1" style="left:360px;top:120px;max-width:440px">Private-test chrome uses hazard stripes, monospace and magenta: it can never be mistaken for shipped UI. Gated by a place/flag check, stripped from public places; a ship check fails the build if any DEV layer exists in the public place.</div>`;

export const frames = [
  frame({ id: "CTRL-01", title: "Controller / TV · Hub focus map, safe area, glyph bar", cls: "f-desk tv", body: ctrl }),
  frame({ id: "EXP-PLAY", title: "PLAY explorations + rejected directions", body: explore }),
  frame({ id: "MKT-01", title: "Marketplace / product art templates (TBD only)", body: mkt }),
  frame({ id: "DEV-01", title: "Private playtest overlay (never production)", body: dev }),
];
