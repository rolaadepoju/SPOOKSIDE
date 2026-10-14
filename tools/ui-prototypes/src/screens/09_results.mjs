// 09 POSTMATCH / RESULTS: PM-10 Top 3, PM-20 Scoreboard, PM-30 Rewards. WIP, NOT APPROVED.
import { ic, sh, btn, frame, kb, pad, portrait, coin, xp, candles, bar, lvl, MONSTERS } from "../kit.mjs";
import { stamp, scoreRow, rewardCard, challengeCard } from "../parts.mjs";

const night = (extra = "") => `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 30%,#2A2541 0%,#1A1F33 40%,#0E1018 80%)${extra}"></div>
  <svg class="abs" style="inset:0;width:100%;height:100%" viewBox="0 0 1920 1080" preserveAspectRatio="xMidYMid slice"><circle cx="1620" cy="150" r="70" fill="#E9E7F4" opacity=".9"/><circle cx="1620" cy="150" r="200" fill="#E9E7F4" opacity=".06"/>
  ${Array.from({ length: 40 }, (_, i) => `<circle cx="${(i * 397) % 1920}" cy="${(i * 211) % 520}" r="${1 + (i % 3)}" fill="#F3E9D6" opacity="${0.2 + (i % 5) * 0.1}"/>`).join("")}</svg>`;

// A crooked doorway podium. place 1 tallest.
function doorway(x, w, h, place, id, name, score, you = false) {
  const base = 860, top = base - h;
  const lean = place === 2 ? -10 : place === 3 ? 12 : 0;
  return `<svg class="abs" style="left:${x - 40}px;top:${top - 140}px" width="${w + 80}" height="${h + 260}" viewBox="${x - 40} ${top - 140} ${w + 80} ${h + 260}">
    <path d="M${x - 14} ${base + 20} L${x - 14 + lean * 0.3} ${top + 40} Q${x + w * 0.45 + lean} ${top - 110} ${x + w + 14 + lean * 0.5} ${top + 50} L${x + w + 14} ${base + 20} Z" fill="#E9DCBF" stroke="#1B1626" stroke-width="6"/>
    <path d="M${x + 16} ${base} L${x + 16 + lean * 0.3} ${top + 54} Q${x + w * 0.45 + lean} ${top - 70} ${x + w - 16 + lean * 0.5} ${top + 60} L${x + w - 16} ${base} Z" fill="#1E2336" stroke="#1B1626" stroke-width="5"/>
    <ellipse cx="${x + w / 2}" cy="${base - 10}" rx="${w * 0.42}" ry="34" fill="${place === 1 ? "#F6C55E" : "#8FB4F0"}" opacity="${place === 1 ? 0.45 : 0.18}"/>
    ${place === 1 ? [0.28, 0.5, 0.72].map((f, i) => `<g transform="translate(${x + w * f + lean * 0.4} ${top - 40 - (i === 1 ? 46 : 0)})"><rect x="-8" y="0" width="16" height="34" fill="#F8F0DE" stroke="#1B1626" stroke-width="4"/><path d="M0 -26 C10 -14 10 -6 0 -2 C-10 -6 -10 -14 0 -26Z" fill="#FFE29A"/><circle cx="0" cy="-12" r="26" fill="#F6C55E" opacity=".25"/></g>`).join("") : ""}
    <path d="M${x - 30} ${base + 18} h${w + 60} v26 h-${w + 60}z" fill="#1B1626"/>
  </svg>
  ${portrait(id, `position:absolute;left:${x + w * 0.08}px;top:${top + 20}px;width:${w * 0.84}px;height:${h - 40}px`)}
  <div class="abs" style="left:${x - 10}px;top:${base + 40}px;width:${w + 20}px">${sh(`s-ribbon ${you ? "candle" : "paper"} plate-s`, `<div class="row between" style="padding:10px 30px 10px 18px"><span class="t-compact c-ink" style="font-weight:800;font-size:${place === 1 ? 22 : 19}px">${name}</span><span class="t-score c-ink" style="font-size:${place === 1 ? 30 : 24}px">${score}</span></div>`, { style: "--cut:0px" })}</div>
  <div class="abs" style="left:${x + w / 2 - 70}px;top:${top - (place === 1 ? 190 : 110)}px;width:140px;text-align:center">${stamp(["1st", "2nd", "3rd"][place - 1], { color: "var(--ink)", bg: place === 1 ? "var(--candle)" : "var(--paper-raised)", size: place === 1 ? 46 : 32, rot: [-6, 5, -4][place - 1], style: "border-width:4px" })}</div>`;
}

const top3 = `${night()}
  <svg class="abs" style="left:610px;top:90px;width:700px;height:700px" viewBox="0 0 200 200"><path d="M100 8 L112 60 L160 22 L130 74 L192 72 L136 98 L190 132 L128 120 L150 182 L106 134 L92 196 L82 134 L34 178 L64 118 L8 128 L62 96 L10 64 L72 74 L46 18 L92 60Z" fill="#1B1626" opacity=".9"/></svg>
  <div class="abs col center" style="left:0;right:0;top:44px;gap:6px"><span class="t-section c-candle">Keep the Pumpkin · Crooked Suburb</span><span class="t-hero c-bone" style="font-size:60px">Top Keepers</span></div>
  ${doorway(380, 330, 420, 2, "werewolf", "Nightowl_42", "860", true)}
  ${doorway(1210, 330, 380, 3, "witch", "hexley", "640")}
  ${doorway(780, 360, 540, 1, "skeleton", "BoneDaddy", "1,240")}
  <div class="abs row gap24" style="left:50%;bottom:30px;transform:translateX(-50%);align-items:center">
    <span class="t-body c-bone">You placed <b class="c-candle">2nd</b> of 12</span>
    ${btn({ label: "Continue", size: "m", glyph: pad("A"), icon: "" })}
  </div>
  <div class="abs row gap8 t-caption c-moonm" style="right:40px;bottom:44px">${pad("B")}Skip to rewards</div>
  <div class="anno" data-n="1" style="left:40px;top:40px;max-width:380px">Reveal: 3rd, 2nd, then 1st lands with the candles lighting (≈ 4 s total). Skippable at once; auto-continues after 6 s. The player's own row is candle wherever they placed.</div>`;

const ROWS = [
  [1, "BoneDaddy", "skeleton", "1,240", "Hold 48s"], [2, "Nightowl_42", "werewolf", "860", "Hold 31s", true], [3, "hexley", "witch", "640", "Hold 22s"], [4, "taffy_t", "ghost", "410", "Hold 12s"],
  [5, "PumpkinPatch", "werewolf", "380", "Hold 11s"], [6, "crookedcat", "witch", "300", "Hold 9s"], [7, "Lanternjaw", "skeleton", "240", "Hold 8s"], [8, "mothball", "ghost", "180", "Hold 5s"],
  [9, "wobblyhat", "witch", "120", "Hold 4s"], [10, "gravelgus", "skeleton", "90", "Hold 3s"], [11, "nibbles", "werewolf", "40", "Hold 1s"], [12, "quietmoth", "ghost", "20", "", false, true],
];
const board = `${night()}
  <div class="abs" style="left:50%;top:60px;transform:translateX(-50%) rotate(-.4deg)">${sh("s-panel paper plate-l grain", `<div class="col" style="padding:30px 40px 28px;width:1180px;gap:6px">
    <div class="row between" style="margin-bottom:10px"><div class="col"><span class="t-section c-ink2">Keep the Pumpkin · Crooked Suburb</span><span class="t-title c-ink">Scoreboard</span></div>
      <div class="row gap16"><span class="t-body c-ink">You placed <b>2nd</b> of 12</span>${stamp("2nd", { size: 26, rot: 6 })}</div></div>
    <div class="row t-hud-label c-ink2" style="padding:0 18px;gap:16px;height:28px"><span style="width:52px;text-align:center">#</span><span style="width:40px"></span><span class="grow">Player</span><span style="width:150px">Monster</span><span style="width:120px">Longest hold</span><span style="width:90px;text-align:right">Score</span></div>
    ${ROWS.map(([p, n, m, sc, h, you, left]) => scoreRow({ place: p, name: n, monster: m, score: sc, hold: h, you, left, w: 1100 })).join("")}
    <div class="row between" style="margin-top:18px"><span class="row gap8 t-caption c-ink2">${pad("Y")}Details: steals, hits</span>${btn({ label: "Continue", size: "m", glyph: pad("A") })}</div>
  </div>`, { style: "--cut:18px" })}</div>`;

const rewards = `${night()}
  <div class="abs" style="left:50%;top:70px;transform:translateX(-50%)">${sh("s-panel paper plate-l grain", `<div class="col" style="padding:34px 44px 30px;width:1240px;gap:22px">
    <div class="row between"><div class="col"><span class="t-section c-ink2">2nd of 12 · Keep the Pumpkin</span><span class="t-title c-ink" style="font-size:46px">Nice haunting!</span></div>
      <span class="t-note c-ink2" style="font-size:26px;transform:rotate(-3deg)">Here's your haul.</span></div>
    <div class="row gap24" style="align-items:stretch">
      <div style="position:relative">${rewardCard({ kind: "xp", amount: "+180", label: "XP", w: 230, h: 260 })}<div class="abs" style="left:96px;top:214px">${stamp("Level 8", { bg: "var(--candle)", icon: "level", size: 22, rot: 8 })}</div></div>
      ${rewardCard({ kind: "coins", amount: "+120", label: "Coins", w: 230, h: 260 })}
      ${rewardCard({ kind: "mastery", amount: "+180", label: "Werewolf Mastery", w: 230, h: 260 })}
      ${rewardCard({ kind: "title", amount: "Title", label: "Unlocked", state: "new", sub: "Witch · Mastery 2", w: 230, h: 260 })}
    </div>
    <div class="col gap8"><div class="row between"><span class="row gap12 t-compact c-ink" style="font-weight:800">${lvl(8, 34)}Level 8</span><span class="t-caption c-ink2">40 / 520 XP · Level 10 opens Ranked</span></div>${bar(8, { gain: 0, h: 16 })}</div>
    <div class="col gap8"><div class="row between"><span class="row gap12 t-compact c-ink" style="font-weight:800">${ic("mastery", "", "font-size:26px")}Werewolf Mastery 4</span><span class="t-caption c-ink2">2,860 / 3,500 · next: signature emote</span></div>${bar(70, { gain: 9, cls: "candle", h: 16 })}</div>
    ${challengeCard({ title: "Hold the pumpkin for 60 seconds", progress: 47, of: 60, w: 1150 })}
    <div class="row between" style="margin-top:6px"><span class="t-caption c-ink2">Next game starts in 0:25 in the Hub.</span>
      <div class="row gap16">${btn({ label: "Back to Hub", kind: "secondary", size: "m", glyph: pad("B") })}${btn({ label: "Play again", size: "m", icon: "play", glyph: pad("A") })}</div></div>
  </div>`, { style: "--cut:18px" })}</div>
  <div class="anno" data-n="1" style="left:40px;top:40px;max-width:330px">Order: XP counts up → Level stamp → Coins → Mastery candle fills → challenge ticks. Each step ≤ 0.8 s; any press finishes all of them. Only rewards the server actually granted appear.</div>`;

export const frames = [
  frame({ id: "PM-10", title: "Top 3", body: top3 }),
  frame({ id: "PM-20", title: "Scoreboard (12 of 16 shown)", body: board }),
  frame({ id: "PM-30", title: "Rewards results", body: rewards }),
];
