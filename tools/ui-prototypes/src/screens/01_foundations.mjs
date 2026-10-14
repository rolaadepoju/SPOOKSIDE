// 01 TOKENS · 02 TYPOGRAPHY · 03 FOUNDATIONS (shapes, surfaces, icons).
import { ic, sh, btn, coin, xp, frame } from "../kit.mjs";

const GROUPS = [
  ["Night · the moonlit dark", [["Deep Moon", "#0E1018", "scrims, results backdrop"], ["Moon Base", "#151827", "HUD plaques, screen base"], ["Night Surface", "#1E2336", "dark rows, raised night"], ["Night Raised", "#2A3048", "hover on night"], ["Night Line", "#3A4260", "edges on night"]]],
  ["Paper · menus you hold", [["Paper Surface", "#EFE3CA", "panels, cards"], ["Raised Paper", "#F8F0DE", "top sheet, buttons"], ["Paper Shade", "#D9C9A8", "tracks, disabled, pressed"], ["Paper Line", "#BCA986", "dividers on paper"]]],
  ["Ink · text on paper, every plate", [["Ink Primary", "#1B1626", "text, borders, plates"], ["Ink Secondary", "#4A4258", "secondary text"], ["Ink Muted", "#5E5669", "captions, disabled text"], ["Bone", "#F3E9D6", "text on night"], ["Moon Text", "#B9C0D8", "secondary on night"]]],
  ["Light · the only things that glow", [["Candle", "#F6C55E", "primary action, focus, selected"], ["Candle Bright", "#FFE29A", "carved light, Mastery flame"], ["Candle Deep", "#C98E2A", "pressed candle"], ["Moon Teal", "#5BB8B0", "moon accent, New"], ["Moon Blue", "#8FB4F0", "XP"]]],
  ["State · always with a shape or word", [["Success", "#7DCB7A", "+ check"], ["Danger", "#F26B82", "+ octagon !"], ["Warning", "#F0A040", "+ triangle"], ["Locked", "#5C5568", "+ padlock"], ["Pumpkin", "#F27A1F", "THE OBJECTIVE ONLY"]]],
  ["Economy · progress · ranked", [["Coin Copper", "#D08A45", "coin rim"], ["Coin Patina", "#7CC9AE", "coin face"], ["Ranked Silver", "#C9CFE0", "Ranked mode accent"], ["Ranked Deep", "#13283A", "Ranked mode surface"], ["Plum Haze", "#3B2552", "ATMOSPHERE ONLY: sky, vignette"]]],
];

const tokens = `<div class="abs" style="inset:0;background:var(--deep-moon)"></div>
<div class="abs col gap8" style="left:64px;top:52px;width:1790px">
  <span class="t-section c-candle">01 · Colour roles</span>
  <span class="t-hero c-bone" style="font-size:56px">Paper in the hand, ink on the night.</span>
  <span class="t-body c-moon" style="width:1500px">Menus are paper sheets you hold; the HUD is ink stamped onto the night. Plum is the sky, never a panel. Candle is the only UI colour that glows, so it always means "act here" or "this is you". Pumpkin orange belongs to the objective.</span>
</div>
${GROUPS.map(([g, list], gi) => `<div class="abs col gap12" style="left:${64 + (gi % 3) * 600}px;top:${300 + Math.floor(gi / 3) * 480}px;width:560px">
  <span class="t-section c-moon">${g}</span>
  ${list.map(([n, h, use]) => `<div class="row gap16"><div style="width:96px;height:62px;background:${h};border:3px solid ${["#0E1018", "#151827", "#1B1626", "#13283A"].includes(h) ? "#3A4260" : "#1B1626"};box-shadow:4px 6px 0 #000;clip-path:polygon(0 0,calc(100% - 10px) 0,100% 10px,100% 100%,0 100%)"></div>
    <div class="col"><span class="t-compact c-bone" style="font-weight:800">${n}</span><span class="t-caption c-moonm">${h} · ${use}</span></div></div>`).join("")}
</div>`).join("")}`;

const RAMP = [
  ["Display", "t-display", "88 / 44 / 104", "Merriweather Black · caps · ≤ 3 words", "TIME!"],
  ["Hero", "t-hero", "64 / 34 / 76", "Merriweather Black · caps", "PLAY"],
  ["Title", "t-title", "40 / 24 / 48", "Merriweather Black · sentence case", "Choose your monster"],
  ["Rank Label", "t-rank", "24 / 16 / 30", "Merriweather Black · caps", "Nightmare"],
  ["Section", "t-section", "18 / 13 / 24", "Builder Sans ExtraBold · caps · +10%", "Current game"],
  ["Button", "t-button", "22 / 16 / 28", "Builder Sans ExtraBold · caps · +6%", "Ready"],
  ["Body", "t-body", "20 / 15 / 28", "Builder Sans Medium · 1.35", "Hold the pumpkin to score. First to 100 wins."],
  ["Compact Body", "t-compact", "17 / 14 / 24", "Builder Sans Medium", "Crouch, then lunge. Lands one heavy hit."],
  ["Caption", "t-caption", "15 / 13 / 22", "Builder Sans SemiBold", "Switch any time between matches."],
  ["Timer", "t-timer", "48 / 28 / 56", "Builder Sans ExtraBold · tabular", "2:41"],
  ["HUD Number", "t-hud-num", "40 / 24 / 48", "Builder Sans ExtraBold · tabular", "860"],
  ["Score", "t-score", "28 / 18 / 34", "Builder Sans ExtraBold · tabular", "1,240"],
  ["Currency", "t-currency", "20 / 15 / 26", "Builder Sans ExtraBold · tabular", "+120"],
  ["HUD Label", "t-hud-label", "14 / 13 / 20", "Builder Sans ExtraBold · caps · +10%", "Leader"],
  ["Note", "t-note", "22 / 16 / 28", "Patrick Hand · one line, flavour only", "Psst. The fence is hoppable."],
];
const type = `<div class="abs grain" style="inset:0;background:var(--paper)"></div>
<div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-ink2">02 · Typography</span><span class="t-title c-ink">Two families and one accent. Shippable Roblox fonts only.</span>
<span class="t-body c-ink2" style="width:1700px">Merriweather Black is the storybook print voice for titles and stamps. Builder Sans carries every functional word and number (Figtree stands in here: Builder Sans isn't available outside Roblox). Patrick Hand is the margin note, one line at most. Grenze Gotisch is retired: blackletter caps fail the 9-year-old phone test and read medieval.</span></div>
<div class="abs col" style="left:64px;top:250px;width:1790px">
${RAMP.map(([n, c, s, spec, ex]) => `<div class="row" style="border-top:2px dashed rgba(27,22,38,.25);padding:${c === "t-display" ? 6 : 10}px 0;gap:24px">
  <div class="col" style="width:300px;flex:none"><span class="t-compact c-ink" style="font-weight:800">${n}</span><span class="t-caption c-ink2">${s} px · Desk / Phone / TV</span><span class="t-caption c-inkm" style="font-size:13px">${spec}</span></div>
  <div class="${c} c-ink" style="${c === "t-display" ? "font-size:76px" : ""}">${ex}</div></div>`).join("")}
</div>`;

const ICONS = ["play", "curl", "locker", "rewards", "challenges", "mastery", "profile", "settings", "ranked", "custom", "shop", "party", "menu", "back", "close", "ready", "lock", "unlock", "owned", "equipped", "soon", "retry", "new", "claim", "completed", "warning", "success", "error", "info", "help", "level", "xp", "coin", "score", "timer", "pumpkin", "grab", "throw", "dash", "attack", "jump", "pounce", "hexgust", "phaseglide", "rattle", "audio", "music", "sfx", "ambience", "motion", "flash", "shake", "scale", "controller", "keyboard", "touch"];
const icons = `<div class="abs" style="inset:0;background:var(--moon-base)"></div>
<div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-candle">03 · Icon family</span><span class="t-title c-bone">Inked, carved, bold. One 2.2 u stroke, round caps, never perfectly straight.</span></div>
<div class="abs" style="left:64px;top:190px;width:1800px;display:grid;grid-template-columns:repeat(14,1fr);gap:18px 10px">
${ICONS.map((n) => `<div class="col center gap8" style="height:118px;background:var(--paper);color:var(--ink);border:3px solid var(--ink);box-shadow:3px 4px 0 #000;--icon-cut:var(--paper)">${ic(n, "", "font-size:48px")}<span class="t-caption" style="font-size:12px;color:var(--ink-2)">${n}</span></div>`).join("")}
</div>
<div class="abs row gap32" style="left:64px;top:840px">
  <div class="col gap8"><span class="t-section c-moon">On night, 24 u</span><div class="row gap16 c-bone" style="font-size:24px">${["play", "locker", "rewards", "profile", "settings", "ranked", "lock", "timer"].map((n) => ic(n)).join("")}</div></div>
  <div class="col gap8"><span class="t-section c-moon">Economy art (full colour, not tintable)</span><div class="row gap16">${coin(56)}${xp(56)}<span class="c-pumpkin" style="font-size:56px;--icon-cut:var(--moon-base)">${ic("pumpkin")}</span></div></div>
  <div class="col gap8"><span class="t-section c-moon">Attack identity (signal colour stripe only in menus)</span><div class="row gap16">${[["pounce", "#E0453A"], ["hexgust", "#D24BB0"], ["phaseglide", "#54D3E0"], ["rattle", "#E8C83A"]].map(([n, c]) => `<span style="font-size:44px;color:var(--bone);border-bottom:6px solid ${c};padding-bottom:6px">${ic(n)}</span>`).join("")}</div></div>
</div>`;

const SHAPES = [
  ["Major panel", "s-panel paper", "one big cut top-right, a small one bottom-left", 340, 210],
  ["Compact panel", "s-panel paper-raised", "same family, 10 u cut", 260, 150],
  ["Button (ticket)", "s-ticket candle", "two cuts: TL + BR", 260, 64],
  ["HUD plaque", "s-plaque night-glass", "four small cuts, night glass", 220, 70],
  ["Doorway card", "s-arch paper-raised", "crooked arch, apex left of centre", 180, 270],
  ["Ribbon bookmark", "s-ribbon paper", "V-notched tail, peeks from the edge", 240, 56],
  ["Tag (toast, price)", "s-tag paper-raised", "pointed left end", 260, 64],
  ["Slip (receipt, reward line)", "s-slip paper", "torn right edge", 260, 80],
];
const foundations = `<div class="abs" style="inset:0;background:var(--deep-moon)"></div>
<div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-candle">03 · Shape, surface, plate</span><span class="t-title c-bone">Cut paper on an ink plate. Never the same rounded rectangle twice.</span>
<span class="t-body c-moon" style="width:1600px">Every raised element is a paper or night shape sitting on a hard, unblurred ink plate offset down-right (misregistered print). Edges are hand-cut (2 u displacement), never vector-perfect. In Roblox each shape is a 9-slice image; the corners stay crisp at any size.</span></div>
${SHAPES.map(([n, c, d, w, h], i) => `<div class="abs col gap12" style="left:${64 + (i % 4) * 460}px;top:${270 + Math.floor(i / 4) * 360}px">
  ${sh(c, "", { style: `width:${w}px;height:${h}px;--cut:${c.includes("panel") && w > 300 ? "16px" : "10px"}` })}
  <span class="t-compact c-bone" style="font-weight:800;margin-top:10px">${n}</span><span class="t-caption c-moonm" style="width:380px">${d}</span></div>`).join("")}
<div class="abs col gap12" style="left:64px;top:1010px"><span class="t-section c-moon">Plates</span></div>`;

export const frames = [
  frame({ id: "TOKENS", title: "01 Tokens · colour roles", body: tokens }),
  frame({ id: "TYPE", title: "02 Typography · roles and platform sizes", cls: "f-desk", body: type, extra: 'style="height:1180px"' }),
  frame({ id: "ICONS", title: "03 Icon family V1", body: icons }),
  frame({ id: "SHAPES", title: "03 Shape language", body: foundations }),
];
