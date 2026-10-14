// Mockup helpers for Midnight Paper & Ink V1. Every helper mirrors a component in
// docs/ui/UI_COMPONENT_LIBRARY_V1.md. Static mockups only: WIP, NOT APPROVED.

export const MONSTERS = [
  // Names, titles and attack descriptions are the runtime catalog strings (MonsterCatalog, AttackCatalog).
  { id: "werewolf", name: "Werewolf", title: "The Hunchback Hunter", attack: "Pounce", atk: "pounce", sig: "#E0453A",
    desc: "Crouch, then lunge. Lands one heavy hit on the first monster in reach.", tag: "Drops the pumpkin", m: 4 },
  { id: "witch", name: "Witch", title: "The Hat That Walks", attack: "Hex Gust", atk: "hexgust", sig: "#D24BB0",
    desc: "A cone of wind that shoves monsters away and nudges a loose pumpkin.", tag: "Works while carrying", m: 2 },
  { id: "ghost", name: "Ghost", title: "The Taffy Phantom", attack: "Phase Glide", atk: "phaseglide", sig: "#54D3E0",
    desc: "Glide through the night, shrugging off light hits. The fuse burns faster.", tag: "Works while carrying", m: 1 },
  { id: "skeleton", name: "Skeleton", title: "The Rattle Bruiser", attack: "Rattle Apart", atk: "rattle", sig: "#E8C83A",
    desc: "Fall to pieces, ignore light hits, then snap back together with a shove.", tag: "Softer while carrying", m: 3 },
];
export const M = Object.fromEntries(MONSTERS.map((m) => [m.id, m]));

export const ic = (n, c = "", style = "") => `<svg class="ic ${c}" style="${style}"><use href="#i-${n}"/></svg>`;

export const sh = (cls, inner = "", { style = "", focus = false, tag = "div", attrs = "" } = {}) =>
  `<${tag} class="sh ${cls}" style="${style}" ${attrs}><i class="bg"></i>${focus ? '<i class="ring"></i>' : ""}${inner}</${tag}>`;

// Input glyphs. kb('E') keycap, pad('A') gamepad face button. Phone shows none.
export const kb = (k) => `<span class="glyph key">${k}</span>`;
export const pad = (b) => `<span class="glyph pad-${b.toLowerCase()}">${b}</span>`;

const FILL = { primary: "candle", secondary: "paper-raised", danger: "danger", ink: "inkfill", night: "night-glass" };
export function btn({ label, kind = "primary", size = "", icon, glyph = "", state = "", style = "", focus = false, loading = false } = {}) {
  if (kind === "quiet") {
    return `<button class="btn quiet ${size} ${state}" style="${style}">${icon ? ic(icon) : ""}<span class="t-button">${label}</span>${glyph}</button>`;
  }
  const inner = loading
    ? `${ic("soon", "", "font-size:30px")}<span class="t-button">${label}</span>`
    : `${glyph}${icon ? ic(icon) : ""}<span class="t-button">${label}</span>`;
  return sh(`btn s-ticket ${FILL[kind]} ${size} ${state}`, inner, { style, focus, tag: "button" });
}
export const ibtn = (icon, { cls = "paper-raised", size = "", focus = false, style = "", badge = "" } = {}) =>
  sh(`ibtn s-circle ${cls} ${size}`, ic(icon) + badge, { focus, style, tag: "button" });

export const coin = (px = 22) => `<svg class="ic" style="font-size:${px}px"><use href="#i-coinart"/></svg>`;
export const xp = (px = 22) => `<svg class="ic" style="font-size:${px}px"><use href="#i-xpart"/></svg>`;

export const candles = (lit, { now = -1, total = 10, big = false, ms = [] } = {}) =>
  `<div class="candles">${Array.from({ length: total }, (_, i) => {
    const cls = i < lit ? (i === now ? "now" : "") : "off";
    return `<i class="cdl ${cls} ${big ? "big" : ""} ${ms.includes(i + 1) && i >= lit ? "" : ""}"></i>`;
  }).join("")}</div>`;

export const bar = (pct, { gain = 0, cls = "", h = 16, style = "" } = {}) =>
  `<div class="bar ${cls}" style="height:${h}px;${style}"><i style="width:${pct}%"></i>${gain ? `<i class="gain" style="left:${pct}%;width:${gain}%"></i>` : ""}</div>`;

// Monster portrait (WIP review render cut-outs from art/renders, see make_assets.py).
export const portrait = (id, style = "") => `<div class="pt pt-${id}" style="${style}"></div>`;

// The doorway card: an arched tarot card (Card/Monster).
export function monsterCard(m, { state = "default", w = 220, h = 330, sub = true, compact = false } = {}) {
  const focus = state === "focus" || state === "selected-focus";
  const selected = state === "selected" || state === "selected-focus";
  const soon = state === "soon";
  const disabled = state === "disabled";
  const tilt = focus || selected ? "" : state === "default-r" ? "tilt-r" : "tilt-l";
  const art = soon
    ? `<div class="abs" style="inset:22% 16% 30%;display:flex;align-items:center;justify-content:center;color:var(--candle);font-size:${w * 0.42}px;filter:drop-shadow(0 0 12px rgba(246,197,94,.7))">${ic("soon")}</div>`
    : portrait(m.id, `position:absolute;left:8%;right:8%;top:${compact ? 10 : 9}%;bottom:${compact ? 22 : 27}%;${disabled ? "filter:grayscale(1) brightness(.7)" : ""}`);
  const name = soon ? "???" : m.name;
  const subline = soon ? "Coming soon" : m.title;
  return sh(
    `s-arch ${soon ? "night" : "paper-raised"} ${tilt} ${focus ? "is-hover" : ""}`,
    `<div class="abs" style="inset:${compact ? 8 : 10}px ${compact ? 8 : 10}px auto;height:${compact ? 70 : 66}%;clip-path:url(#arch);background:${soon ? "var(--deep-moon)" : "radial-gradient(ellipse at 50% 85%, #3A4468 0%, #232A42 55%, #161A2A 100%)"}"></div>
     ${art}
     <div class="abs col" style="left:0;right:0;bottom:${compact ? 10 : 16}px;align-items:center;gap:2px;text-align:center">
       <div class="t-title" style="font-size:${compact ? 18 : 26}px;color:${soon ? "var(--bone)" : "var(--ink)"}">${name}</div>
       ${sub ? `<div class="t-caption" style="font-size:${compact ? 12 : 14}px;color:${soon ? "var(--moon-muted)" : "var(--ink-2)"}">${subline}</div>` : ""}
     </div>
     ${selected ? `<div class="abs" style="right:-12px;top:${h * 0.12}px;color:var(--moss-ink)"><span class="stamp" style="background:var(--paper-raised);font-size:14px">${ic("ready", "", "font-size:18px")}Picked</span></div>` : ""}
     ${disabled ? `<div class="abs" style="left:-6px;right:-6px;top:44%;text-align:center"><span class="t-section" style="background:var(--ink);color:var(--bone);padding:6px 12px;display:inline-block;transform:rotate(-4deg)">Resting</span></div>` : ""}`,
    { style: `width:${w}px;height:${h}px;--cut:0px;${disabled ? "opacity:.85" : ""}`, focus }
  );
}

// ---------- World backdrops (placeholder composites; the real view is the 3D game world) ----------
function rng(seed) {
  let s = seed;
  return () => ((s = (s * 16807) % 2147483647) / 2147483647);
}
function house(r, x, base, w, h, { lit = 0.5, tint = "#1A1F33", line = "#0B0D16" } = {}) {
  const lean = (r() - 0.5) * 0.18 * h;
  const roof = h * (0.45 + r() * 0.35);
  const L = x, R = x + w, T = base - h;
  const peak = x + w * (0.4 + r() * 0.2) + lean;
  let s = `<path d="M${L} ${base} L${L + lean * 0.4} ${T} L${peak} ${T - roof} L${R + lean * 0.6} ${T + r() * 10} L${R} ${base} Z" fill="${tint}" stroke="${line}" stroke-width="3"/>`;
  if (r() > 0.45) {
    const cx = L + w * (0.65 + r() * 0.15) + lean * 0.5;
    s += `<path d="M${cx} ${T - roof * 0.4} l${4 + r() * 4} ${-roof * 0.45} l18 ${2 + r() * 4} l-2 ${roof * 0.6} z" fill="${tint}" stroke="${line}" stroke-width="3"/>`;
  }
  const cols = Math.max(1, Math.round(w / 70));
  const rows = Math.max(1, Math.round(h / 80));
  for (let i = 0; i < cols; i++) {
    for (let j = 0; j < rows; j++) {
      const wx = L + (w / (cols + 1)) * (i + 1) - 13 + lean * (1 - j / rows) * 0.5 + (r() - 0.5) * 8;
      const wy = T + (h / (rows + 1)) * (j + 1) - 18 + (r() - 0.5) * 6;
      const on = r() < lit;
      s += `<path d="M${wx} ${wy + 34} L${wx + 1} ${wy + 4} Q${wx + 13} ${wy - 6} ${wx + 26} ${wy + 3} L${wx + 25} ${wy + 34} Z" fill="${on ? "#F6C55E" : "#0F121E"}" opacity="${on ? 0.55 + r() * 0.45 : 1}" stroke="${line}" stroke-width="2.5"/>`;
      if (on) s += `<ellipse cx="${wx + 13}" cy="${wy + 18}" rx="40" ry="34" fill="url(#winGlow)" opacity=".35"/>`;
    }
  }
  return s;
}
const SKY = `<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0B0D15"/><stop offset=".55" stop-color="#1A2034"/><stop offset=".8" stop-color="#2A2541"/><stop offset="1" stop-color="#151827"/></linearGradient>
  <radialGradient id="moonGlow"><stop offset="0" stop-color="#E9E7F4" stop-opacity=".45"/><stop offset="1" stop-color="#E9E7F4" stop-opacity="0"/></radialGradient>
  <radialGradient id="winGlow"><stop offset="0" stop-color="#F6C55E" stop-opacity=".7"/><stop offset="1" stop-color="#F6C55E" stop-opacity="0"/></radialGradient>
  <radialGradient id="pool"><stop offset="0" stop-color="#F6C55E" stop-opacity=".38"/><stop offset="1" stop-color="#F6C55E" stop-opacity="0"/></radialGradient>
  <radialGradient id="tealPool"><stop offset="0" stop-color="#5BB8B0" stop-opacity=".22"/><stop offset="1" stop-color="#5BB8B0" stop-opacity="0"/></radialGradient>
  <radialGradient id="pumpGlow"><stop offset="0" stop-color="#F27A1F" stop-opacity=".55"/><stop offset="1" stop-color="#F27A1F" stop-opacity="0"/></radialGradient>`;

export function pumpkinSvg(x, y, s = 1, heat = 0) {
  const body = heat > 1 ? "#FF5A1A" : heat > 0 ? "#F88A2A" : "#F27A1F";
  return `<g transform="translate(${x} ${y}) scale(${s})">
    <ellipse cx="0" cy="40" rx="190" ry="60" fill="url(#pumpGlow)"/>
    <path d="M0 -38 C-30 -52 -78 -50 -96 -14 C-112 22 -92 58 -50 62 C-28 66 -12 60 0 54 C12 60 28 66 50 62 C92 58 112 22 96 -14 C78 -50 30 -52 0 -38Z" fill="${body}" stroke="#1B1626" stroke-width="5"/>
    <path d="M0 -36 C-10 -6 -10 30 0 54 M-44 -44 C-62 -10 -58 34 -36 60 M44 -44 C62 -10 58 34 36 60" fill="none" stroke="#B4501A" stroke-width="4"/>
    <path d="M-2 -38 C-4 -54 2 -66 16 -72" fill="none" stroke="#3E5A2A" stroke-width="9" stroke-linecap="round"/>
    <path d="M-48 -6 L-26 -14 L-30 6Z M48 -6 L26 -14 L30 6Z M-40 24 Q0 44 40 24 Q20 30 10 28 L4 36 L-4 28 Q-20 30 -40 24Z" fill="#FFE29A" stroke="#1B1626" stroke-width="3"/>
    ${heat > 0 ? `<path d="M16 -72 q14 -10 10 -26" stroke="#1B1626" stroke-width="3" fill="none"/><circle cx="26" cy="-100" r="${heat > 1 ? 9 : 6}" fill="#FFE29A"/><circle cx="26" cy="-100" r="${heat > 1 ? 22 : 14}" fill="url(#pool)"/>` : ""}
  </g>`;
}

export function world(kind = "hub", { seed = 7, dim = 0, pumpkin = null } = {}) {
  const r = rng(seed);
  let houses = "";
  if (kind === "hub") {
    // Back row
    for (let x = -60; x < 1980; x += 150 + r() * 120) houses += house(r, x, 640, 120 + r() * 110, 170 + r() * 140, { lit: 0.35, tint: "#161A2B" });
    // Front row framing the plaza
    houses += house(r, -40, 860, 330, 380, { lit: 0.6, tint: "#1E2338" });
    houses += house(r, 300, 820, 230, 300, { lit: 0.5, tint: "#1C2135" });
    houses += house(r, 1440, 830, 250, 330, { lit: 0.6, tint: "#1C2135" });
    houses += house(r, 1680, 870, 300, 420, { lit: 0.55, tint: "#1E2338" });
  } else {
    for (let x = -40; x < 1980; x += 170 + r() * 120) houses += house(r, x, 600, 140 + r() * 110, 170 + r() * 160, { lit: 0.4, tint: "#161A2B" });
    houses += house(r, -80, 900, 420, 470, { lit: 0.55, tint: "#1E2338" });
    houses += house(r, 1600, 900, 420, 500, { lit: 0.5, tint: "#1E2338" });
  }
  const fence = Array.from({ length: 30 }, (_, i) => {
    const x = 520 + i * 31 + (r() - 0.5) * 6;
    return `<path d="M${x} 760 l2 -${46 + r() * 16} l7 -8 l7 8 l-1 ${50 + r() * 10}z" fill="#141826" stroke="#0B0D16" stroke-width="2"/>`;
  }).join("");
  const ground = `<path d="M0 640 Q960 600 1920 650 L1920 1080 L0 1080Z" fill="#12151F"/>
    <path d="M0 760 Q960 720 1920 770 L1920 1080 L0 1080Z" fill="#171B29"/>
    <ellipse cx="420" cy="900" rx="320" ry="90" fill="url(#pool)"/>
    <ellipse cx="1500" cy="910" rx="320" ry="90" fill="url(#pool)"/>
    <ellipse cx="960" cy="860" rx="520" ry="140" fill="url(#tealPool)"/>`;
  const lamp = (x, y, s = 1) => `<g transform="translate(${x} ${y}) scale(${s})"><path d="M0 0 L3 -230" stroke="#0B0D16" stroke-width="9"/><path d="M3 -230 q30 -12 44 6" stroke="#0B0D16" stroke-width="7" fill="none"/><path d="M36 -224 h24 l-4 30 h-16z" fill="#F6C55E" stroke="#0B0D16" stroke-width="4"/><circle cx="48" cy="-208" r="70" fill="url(#pool)"/></g>`;
  return `<svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080" preserveAspectRatio="xMidYMid slice">
    <defs>${SKY}</defs>
    <rect width="1920" height="1080" fill="url(#sky)"/>
    <circle cx="1490" cy="190" r="260" fill="url(#moonGlow)"/>
    <circle cx="1490" cy="190" r="84" fill="#E9E7F4"/><circle cx="1462" cy="176" r="14" fill="#D6D3E6"/><circle cx="1512" cy="214" r="9" fill="#D6D3E6"/>
    <path d="M0 520 Q300 470 620 520 T1300 500 T1920 530 L1920 700 L0 700Z" fill="#111423"/>
    ${houses}${ground}${kind === "hub" ? fence : ""}
    ${lamp(250, 880)}${lamp(1700, 900, 1.05)}
    ${pumpkin ? pumpkinSvg(pumpkin.x, pumpkin.y, pumpkin.s || 1, pumpkin.heat || 0) : ""}
    ${dim ? `<rect width="1920" height="1080" fill="#0E1018" opacity="${dim}"/>` : ""}
  </svg>`;
}

// A player stand-in in the world (other monsters in the Hub or the match).
export const actor = (id, x, y, h, { flip = false, dim = 0 } = {}) =>
  `<div class="pt pt-${id}" style="position:absolute;left:${x}px;top:${y}px;height:${h}px;width:${h * 0.85}px;${flip ? "transform:scaleX(-1);" : ""}${dim ? `filter:brightness(${1 - dim})` : ""}"></div>`;

export const nameTag = (name, x, y, { you = false } = {}) =>
  `<div class="abs t-caption" style="left:${x}px;top:${y}px;transform:translateX(-50%);padding:3px 10px;background:rgba(14,16,24,.72);border-radius:3px;color:${you ? "var(--candle)" : "var(--bone)"};white-space:nowrap">${name}</div>`;

// ---------- Frame + board ----------
export function frame({ id, title, cls = "f-desk", body, note = "", extra = "", final = false }) {
  return { id, final, phone: cls.includes("f-phone"), html: `<section class="item" data-id="${id}">
  <div class="lbl"><span class="wipchip">WIP · NOT APPROVED</span><b>${id}</b><span>${title}</span>${note ? `<span style="color:#6E7590;text-transform:none;letter-spacing:0;font-weight:600">${note}</span>` : ""}</div>
  <div class="frame ${cls}" id="fr-${id}" ${extra}>${body}<div class="wipmark">WIP · not approved · Midnight Paper &amp; Ink V1</div></div>
</section>` };
}

export const lvl = (n, px = 44) => `<span class="lvlw"><span class="lvl" style="min-width:${px}px;height:${px}px;font-size:${px * 0.45}px">${n}</span></span>`;
