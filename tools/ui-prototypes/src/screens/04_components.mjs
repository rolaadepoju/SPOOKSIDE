// 04 COMPONENTS: the library with its states. WIP, NOT APPROVED.
import { ic, sh, btn, ibtn, coin, xp, candles, bar, frame, kb, pad, MONSTERS, M, monsterCard, lvl } from "../kit.mjs";
import { stamp, plaque, toast, banner, scoreRow, rewardCard, challengeCard, settingRow, slider, toggle, stepper, touchBtn, attackBadge, productCard } from "../parts.mjs";

const H = (t, x, y, sub = "") => `<div class="abs col" style="left:${x}px;top:${y}px"><span class="t-section c-candle">${t}</span>${sub ? `<span class="t-caption c-moonm" style="margin-top:4px">${sub}</span>` : ""}</div>`;
const cap = (t) => `<span class="t-caption c-moonm" style="font-size:13px;margin-top:10px;text-align:center">${t}</span>`;

const STATES = [["Default", ""], ["Hover", "is-hover"], ["Pressed", "is-pressed"], ["Focused", "focus"], ["Disabled", "is-disabled"], ["Loading", "loading"]];
const KINDS = [["Primary", "primary", "Ready", "ready"], ["Secondary", "secondary", "Change", "back"], ["Danger", "danger", "Leave", "close"], ["Quiet", "quiet", "Skip", ""]];

const buttons = KINDS.map(([kn, kind, label, icon], r) => `<div class="abs row" style="left:64px;top:${200 + r * 96}px;gap:36px;align-items:center">
  <span class="t-compact c-bone" style="width:120px;font-weight:800">${kn}</span>
  ${STATES.map(([sn, st]) => `<div class="col center" style="width:220px">${
    kind === "quiet"
      ? `<div style="background:var(--paper);padding:2px 10px">${btn({ label, kind, state: st === "is-disabled" ? "" : st, style: st === "is-disabled" ? "opacity:.45" : "" })}</div>`
      : btn({ label: st === "loading" ? "Joining…" : label, kind, size: "m", icon: st === "loading" ? "" : icon, state: st === "focus" || st === "loading" ? "" : st, focus: st === "focus", loading: st === "loading", glyph: st === "focus" ? pad("A") : "" })
  }</div>`).join("")}
</div>`).join("");

const sheetA = `<div class="abs" style="inset:0;background:var(--moon-base)"></div>
${H("04 · Buttons", 64, 52, "One Primary per view. Focus = candle mat + lift + glyph. Disabled keeps its reason next to it. Loading = carved eyes, one request per press.")}
<div class="abs row" style="left:220px;top:140px;gap:36px">${STATES.map(([s]) => `<span class="t-hud-label c-moon" style="width:220px;text-align:center">${s}</span>`).join("")}</div>
${buttons}
${H("Icon buttons · seals", 64, 610)}
<div class="abs row gap32" style="left:64px;top:660px;align-items:center">
  ${ibtn("close")}${ibtn("back")}${ibtn("settings", { focus: true })}${ibtn("menu", { cls: "night-glass" })}${ibtn("help", { cls: "night-glass" })}${ibtn("close", { cls: "paper-raised is-pressed" })}
  ${ibtn("rewards", { badge: '<i class="dot abs" style="right:-4px;top:-4px"></i>' })}
</div>
${H("Input glyphs", 760, 610, "Swap live with the last input. Phone shows none.")}
<div class="abs row gap12" style="left:760px;top:672px;align-items:center">${["E", "Q", "Shift", "Esc", "Enter", "Tab"].map(kb).join("")}<span style="width:20px"></span>${["A", "B", "X", "Y", "LB", "RB", "LT", "RT"].map(pad).join("")}</div>
${H("Controller hint bar", 64, 760)}
<div class="abs row gap24" style="left:64px;top:800px;padding:10px 18px;background:rgba(14,16,24,.85);border-top:2px solid var(--night-line)">
  <span class="row gap8 t-caption c-bone">${pad("A")}Select</span><span class="row gap8 t-caption c-bone">${pad("B")}Back</span><span class="row gap8 t-caption c-bone">${pad("LB")}${pad("RB")}Tabs</span><span class="row gap8 t-caption c-bone">${pad("Y")}Details</span></div>
${H("HUD plaques (night glass)", 760, 760)}
<div class="abs row gap16" style="left:760px;top:800px;align-items:center">
  ${plaque(`<div class="col center" style="padding:8px 26px"><span class="t-timer">2:41</span></div>`)}
  ${plaque(`<div class="col center" style="padding:8px 26px"><span class="t-timer c-candle">0:24</span><span class="hud-k" style="font-size:11px">Last 30 seconds</span></div>`)}
  ${plaque(`<div class="row gap12" style="padding:10px 18px">${ic("pumpkin", "c-pumpkin", "font-size:30px;--icon-cut:var(--moon-base)")}<span class="t-compact" style="font-weight:800">Loose!</span></div>`)}
</div>
${H("Toasts (max 2 visible, newest replaces oldest LOW)", 64, 880)}
<div class="abs row gap24" style="left:64px;top:920px">${toast("Saved", { priority: "low", icon: "ready", w: 300 })}${toast("Finish unlocked", { priority: "med", icon: "new", sub: "Werewolf · Mastery 7", w: 380 })}${toast("Connection is wobbly", { priority: "high", icon: "warning", sub: "Trying again…", w: 400 })}</div>
${H("Stamps and overlays", 1280, 880)}
<div class="abs" style="left:1280px;top:920px;display:flex;flex-wrap:wrap;gap:18px 22px;width:600px">
  ${stamp("Ready!", { color: "var(--moss-ink)", icon: "ready" })}${stamp("Picked", { color: "var(--moss-ink)", icon: "ready", rot: 4 })}${stamp("Equipped", { bg: "var(--candle)", icon: "equipped", rot: -3 })}${stamp("Owned", { color: "var(--moss-ink)", icon: "owned", rot: 5 })}
  ${stamp("Claimed", { color: "var(--moss-ink)", icon: "completed", rot: -8 })}${stamp("New", { color: "var(--teal-ink)", icon: "new", rot: 6 })}${stamp("Locked", { color: "var(--locked)", icon: "lock", rot: -4 })}${stamp("Coming soon", { color: "var(--ink-2)", icon: "soon", rot: 3 })}${stamp("Maxed", { color: "var(--ink)", bg: "var(--candle-bright)", icon: "mastery", rot: -5 })}
</div>
${H("Banners: error · warning · success · info", 64, 1040)}
<div class="abs col gap16" style="left:64px;top:1080px">
  ${banner("We couldn't open your save", "You can still play. Progress from this session won't save.", { tone: "error", action: btn({ label: "Retry", kind: "secondary", size: "s", icon: "retry" }) })}
  ${banner("Saving…", "Your Coins and Mastery are on their way to the save.", { tone: "warning" })}
</div>
<div class="abs col gap16" style="left:760px;top:1080px">
  ${banner("Saved", "Everything from that match is safe.", { tone: "success" })}
  ${banner("Read-only save", "Your settings and progress can't save right now.", { tone: "info" })}
</div>
${H("Tooltip · ink note", 1460, 1090)}
<div class="abs" style="left:1460px;top:1130px">${sh("s-panel paper plate-s", `<div class="col" style="padding:12px 16px;width:360px;gap:4px"><span class="t-note c-ink">Coins?</span><span class="t-caption c-ink2" style="font-size:15px">Save Coins for attacks and style, coming soon.</span></div>`, { style: "--cut:10px" })}</div>`;

const MS = [["Default", "default"], ["Focused", "focus"], ["Picked", "selected"], ["Picked + focus", "selected-focus"], ["Coming soon", "soon"], ["Resting (flagged off)", "disabled"]];
const sheetB = `<div class="abs" style="inset:0;background:var(--moon-base)"></div>
${H("Doorway card (Card/Monster)", 64, 52, "Tilt in a rail; focus straightens, lifts and sits on the candle mat. Selected adds the stamp: focus and selection never look alike.")}
<div class="abs row" style="left:80px;top:150px;gap:64px;align-items:flex-start">${MS.map(([n, s], i) => `<div class="col center">${monsterCard(MONSTERS[i % 4], { state: s, w: 220, h: 320 })}${cap(n)}</div>`).join("")}</div>
${H("Attack badge", 64, 560)}<div class="abs col gap16" style="left:64px;top:600px">${attackBadge(M.werewolf)}${attackBadge(M.ghost, { equipped: true })}</div>
${H("Currency chip", 680, 560, "Earn stamps the delta; spending is never red.")}
<div class="abs col gap16" style="left:680px;top:620px">
  ${plaque(`<div class="row gap8" style="padding:8px 14px">${coin(26)}<span class="t-currency">1,240</span></div>`)}
  <div class="row gap12">${plaque(`<div class="row gap8" style="padding:8px 14px">${coin(26)}<span class="t-currency">1,360</span></div>`)}${stamp("+120", { color: "var(--ink)", bg: "var(--candle)", rot: -8, size: 16 })}</div>
  <div class="row gap12">${plaque(`<div class="row gap8" style="padding:8px 14px">${coin(26)}<span class="t-currency">840</span></div>`)}<span class="t-currency c-moon">−400</span></div>
</div>
${H("Level · XP", 1000, 560)}
<div class="abs col gap16" style="left:1000px;top:610px;width:420px">
  <div class="row gap12">${lvl(7)}<div class="col grow gap4"><div class="row between"><span class="t-caption c-bone">Level 7</span><span class="t-caption c-moon">320 / 450 XP</span></div>${bar(56, { gain: 15, cls: "night" })}</div></div>
  <div class="row gap12">${stamp("Level 8", { bg: "var(--candle)", icon: "level", rot: -5, size: 24 })}<span class="t-caption c-moon">overflow fills, stamps, then a fresh bar</span></div>
</div>
${H("Mastery candles (10)", 1480, 560, "lit · current (brightest) · unlit · milestone label")}
<div class="abs col gap12 on-night" style="left:1480px;top:640px">${candles(4, { now: 3, big: true })}<div class="row between t-caption c-moonm" style="width:330px"><span>M1</span><span>M4 now</span><span>M10 Inkwork</span></div></div>
${H("Reward cards", 64, 900)}
<div class="abs row gap24" style="left:64px;top:940px">
  ${rewardCard({ kind: "xp", amount: "+180", label: "XP" })}${rewardCard({ kind: "coins", amount: "+120", label: "Coins" })}${rewardCard({ kind: "mastery", amount: "+180", label: "Werewolf Mastery" })}
  ${rewardCard({ kind: "title", amount: "Title", label: "Unlocked", state: "new", sub: "Mastery 2" })}${rewardCard({ kind: "attack", amount: "Eligible", label: "New attack slot", state: "locked", sub: "Unlocks at" })}
</div>
${H("Challenge card", 1180, 900)}
<div class="abs col gap16" style="left:1180px;top:940px;transform:scale(.88);transform-origin:0 0">
  ${challengeCard({ title: "Hold the pumpkin for 60 seconds", w: 760 })}
  ${challengeCard({ title: "Knock the pumpkin loose 3 times", progress: 3, of: 3, state: "complete", period: "Daily", scope: `<span class="row gap4 t-caption c-ink2">${ic("pounce", "", "font-size:16px")}Werewolf</span>`, w: 760 })}
  ${challengeCard({ title: "Play 10 matches", progress: 10, of: 10, state: "claimed", period: "Weekly", reward: "+300", w: 760 })}
</div>
${H("Settings controls", 64, 1260)}
<div class="abs" style="left:64px;top:1300px;background:var(--paper);padding:8px 0;box-shadow:4px 6px 0 #000">
  ${settingRow({ icon: "music", label: "Music", desc: "Songs and stings.", control: slider(70), w: 900 })}
  ${settingRow({ icon: "flash", label: "Reduced flash", desc: "Softer impact flashes and glows.", control: toggle(true), focus: true, w: 900 })}
  ${settingRow({ icon: "scale", label: "UI size", desc: "Make menus and the HUD bigger or smaller.", control: stepper("100%"), w: 900 })}
</div>
${H("Touch actions (phone)", 1060, 1300, "ready · cooldown · pressed · carrying")}
<div class="abs row gap32" style="left:1060px;top:1370px;align-items:center;padding:28px;background:#2A3048;border-radius:4px">
  ${touchBtn("grab", { size: 96, primary: true, label: "Grab" })}${touchBtn("throw", { size: 96, primary: true, pumpkin: true, label: "Throw" })}${touchBtn("pounce", { size: 76, label: "Pounce" })}${touchBtn("pounce", { size: 76, state: "cooldown", label: "Pounce" })}${touchBtn("dash", { size: 68, label: "Dash" })}${touchBtn("dash", { size: 68, state: "pressed", label: "Dash" })}
</div>
${H("Score rows", 64, 1660)}
<div class="abs" style="left:64px;top:1700px;background:var(--paper);padding:10px 0;box-shadow:4px 6px 0 #000">
  ${scoreRow({ place: 1, name: "BoneDaddy", monster: "skeleton", score: "1,240", hold: "Hold 48s", w: 900 })}
  ${scoreRow({ place: 2, name: "Nightowl_42", monster: "werewolf", score: "860", you: true, hold: "Hold 31s", w: 900 })}
  ${scoreRow({ place: 3, name: "hexley", monster: "witch", score: "640", hold: "Hold 22s", w: 900 })}
  ${scoreRow({ place: 4, name: "taffy_t", monster: "ghost", score: "410", hold: "Hold 12s", w: 900 })}
  ${scoreRow({ place: 9, name: "quietmoth", monster: "ghost", score: "90", left: true, w: 900 })}
</div>
${H("Shop / product frame (template only)", 1060, 1660, "No products, no prices. TBD labels until a product is approved.")}
<div class="abs row gap24" style="left:1060px;top:1710px">${productCard({ name: "TBD COSMETIC", price: "coins", w: 240 })}${productCard({ name: "Inkwork", kind: "Mastery 10 skin", price: "mastery", state: "locked", art: "witch", w: 240 })}${productCard({ name: "Default", kind: "Werewolf skin", state: "equipped", w: 240 })}</div>`;

export const frames = [
  frame({ id: "COMP-A", title: "04 Components A · buttons, glyphs, HUD, toasts, stamps, banners", cls: "f-sheet", body: sheetA, extra: 'style="height:1260px"' }),
  frame({ id: "COMP-B", title: "04 Components B · cards, progress, rewards, settings, touch, rows, shop", cls: "f-sheet", body: sheetB, extra: 'style="height:2160px"' }),
];
