// 06 FTUE / BEGINNER: LD-01 loading + profile ready, FTUE-02 first pick, BEG-01 Beginner HUD with
// a tutorial prompt, GRAD-01 Level 5 graduation. WIP, NOT APPROVED.
import { ic, sh, btn, frame, kb, pad, world, actor, MONSTERS, monsterCard, candles, lvl, bar } from "../kit.mjs";
import { stamp, plaque, toast } from "../parts.mjs";

const logo = (size = 120) => `<div class="col center" style="gap:${size * 0.08}px">
  <div style="font:900 ${size}px/0.9 var(--f-display);letter-spacing:.02em;color:var(--bone);text-shadow:${size * 0.04}px ${size * 0.06}px 0 var(--ink);transform:rotate(-2deg)">SPOOK<span style="color:var(--candle)">S</span>IDE</div>
  <div class="t-caption c-moonm" style="letter-spacing:.3em;text-transform:uppercase;font-size:${Math.max(11, size * 0.11)}px">Wordmark placeholder · final logo is hand-lettered art</div></div>`;

const loading = `${world("hub", { seed: 5, dim: 0.62 })}
  <div class="vignette"></div>
  <div class="abs col center" style="left:0;right:0;top:250px;gap:40px">${logo(140)}</div>
  <div class="abs col center" style="left:0;right:0;top:640px;gap:22px">
    <div class="row gap16 c-candle" style="font-size:64px;filter:drop-shadow(0 0 14px rgba(246,197,94,.7))">${ic("soon")}</div>
    <span class="t-note c-bone" style="font-size:30px">Straightening the crooked houses…</span>
    <div class="row gap32 t-caption" style="margin-top:6px">
      <span class="row gap8 c-moss">${ic("ready", "", "font-size:20px")}Town loaded</span>
      <span class="row gap8 c-candle">${ic("soon", "", "font-size:22px")}Opening your save</span>
      <span class="row gap8 c-moonm">${ic("profile", "", "font-size:20px")}Your monsters</span>
    </div>
  </div>
  <div class="abs t-caption c-moonm" style="right:40px;bottom:32px">Tip · Hold the pumpkin to score.</div>`;

const profileReady = `${world("hub", { seed: 5, dim: 0.62 })}
  <div class="vignette"></div>
  <div class="abs col center" style="left:0;right:0;top:250px">${logo(140)}</div>
  <div class="abs col center" style="left:0;right:0;top:600px;gap:26px">
    ${stamp("Save opened", { color: "var(--moss-ink)", icon: "completed", size: 26, rot: -4 })}
    <span class="t-body c-bone">Welcome back, Nightowl_42.</span>
    ${btn({ label: "Enter Spookside", icon: "play", glyph: pad("A"), focus: true })}
  </div>
  <div class="abs t-caption c-moonm" style="left:0;right:0;bottom:36px;text-align:center">Shown only when loading took longer than 3 s; otherwise the Hub opens straight away.</div>`;

const firstPick = `${world("hub", { seed: 9, dim: 0.7 })}
  <div class="abs" style="inset:0;background:radial-gradient(ellipse at 50% 60%,rgba(246,197,94,.10),transparent 60%)"></div>
  <div class="abs col center" style="left:0;right:0;top:80px;gap:10px">
    <span class="t-section c-candle">First Haunt</span>
    <span class="t-hero c-bone" style="font-size:72px">Pick your monster</span>
    <span class="t-body c-moon">Switch any time between matches.</span>
  </div>
  <div class="abs row center" style="left:0;right:0;top:300px;gap:44px;align-items:flex-start">
    ${MONSTERS.map((m, i) => `<div class="col center" style="gap:18px">${monsterCard(m, { state: i === 0 ? "focus" : i % 2 ? "default-r" : "default", w: 300, h: 440 })}
      <div class="row gap8 t-compact ${i === 0 ? "c-candle" : "c-moon"}" style="font-weight:800;padding:6px 12px;background:rgba(14,16,24,.75);border-bottom:4px solid ${m.sig}">${ic(m.atk, "", "font-size:24px")}${m.attack}</div></div>`).join("")}
  </div>
  <div class="abs col center" style="left:0;right:0;bottom:70px;gap:14px">
    <span class="t-compact c-bone" style="width:820px;text-align:center"><b style="color:var(--candle)">Werewolf · Pounce</b>  ·  Crouch, then lunge. Lands one heavy hit on the first monster in reach.</span>
    ${btn({ label: "Pick", icon: "ready", glyph: pad("A") })}
  </div>
  <div class="abs t-caption c-moonm" style="left:40px;bottom:30px;width:420px">No Back: the first pick is required, and nothing picks for you. Two presses: focus a card, then PICK.</div>`;

// Beginner HUD: the Keep HUD minus pressure, plus the tutorial prompt as an ink note.
const begHud = `${world("suburb", { seed: 3, pumpkin: { x: 1240, y: 760, s: 0.8 } })}
  ${actor("werewolf", 760, 610, 330)}
  <div class="vignette"></div>
  <div class="abs" style="left:32px;top:76px">${plaque(`<div class="row gap12" style="padding:10px 16px">${lvl(3, 34)}<div class="col gap4"><span class="hud-k" style="font-size:12px">Road to Spookside</span><div class="row gap8">${bar(40, { cls: "night", h: 10, style: "width:170px" })}<span class="t-caption c-bone">Level 3 · 2 to go</span></div></div></div>`)}</div>
  <div class="abs" style="left:50%;top:40px;transform:translateX(-50%)">${plaque(`<div class="row gap16" style="padding:10px 22px">${ic("pumpkin", "c-pumpkin", "font-size:30px;--icon-cut:var(--moon-base)")}<div class="col"><span class="hud-k">Your score</span><span class="t-hud-num" style="font-size:34px">120</span></div></div>`)}</div>
  <div class="abs" style="left:50%;top:258px;transform:translateX(-50%) rotate(-1.5deg)">${sh("s-panel paper plate-l", `<div class="row gap24" style="padding:22px 30px 22px 26px">
     <div class="col center" style="width:84px;height:84px;background:var(--ink);color:var(--candle);font-size:50px;clip-path:polygon(10px 0,100% 0,100% calc(100% - 10px),calc(100% - 10px) 100%,0 100%,0 10px)">${ic("grab")}</div>
     <div class="col gap8"><span class="t-note c-ink2" style="font-size:22px">Lesson 4</span><span class="t-title c-ink" style="font-size:38px">Grab the pumpkin</span>
       <div class="row gap12 t-compact c-ink2">Press ${kb("E")} near it</div></div></div>`, { style: "--cut:16px" })}</div>
  <div class="abs" style="left:1205px;top:600px;color:var(--candle);font-size:72px;filter:drop-shadow(0 0 12px rgba(246,197,94,.85))">${ic("jump", "", "transform:rotate(180deg)")}</div>
  <div class="abs col gap12" style="right:40px;bottom:40px;align-items:flex-end">
    ${plaque(`<div class="row gap12" style="padding:8px 14px">${kb("E")}<span class="t-compact" style="font-weight:800">Grab</span></div>`, { cls: "night-glass", style: "box-shadow:none" })}
  </div>
  <div class="abs" style="left:32px;bottom:40px">${btn({ label: "Help", kind: "night", size: "s", icon: "help" })}</div>
  <div class="anno" data-n="1" style="left:1340px;top:280px">One lesson at a time, as a pinned ink note. Verb + object, never a step count.</div>
  <div class="anno" data-n="2" style="left:420px;top:120px">Beginner chip replaces Coins: the only goal here is Level 5.</div>`;

const grad = `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 55%,#2A2541 0%,#151827 55%,#0E1018 100%)"></div>
  <svg class="abs" style="left:560px;top:120px;width:800px;height:800px;opacity:.9" viewBox="0 0 200 200"><path d="M100 8 L112 60 L160 22 L130 74 L192 72 L136 98 L190 132 L128 120 L150 182 L106 134 L92 196 L82 134 L34 178 L64 118 L8 128 L62 96 L10 64 L72 74 L46 18 L92 60Z" fill="#1B1626" stroke="#3A4260" stroke-width="1.5"/></svg>
  ${MONSTERS.map((m, i) => `<div class="pt pt-${m.id} abs" style="left:${[330, 640, 1060, 1370][i]}px;top:${[520, 470, 470, 520][i]}px;width:${[260, 300, 300, 260][i]}px;height:${[340, 390, 390, 340][i]}px;${i < 2 ? "" : "transform:scaleX(-1)"}"></div>`).join("")}
  <div class="abs col center" style="left:0;right:0;top:150px;gap:16px">
    <span class="t-section c-candle" style="font-size:22px">First Haunt complete · Level 5</span>
    ${stamp("Welcome to Spookside", { color: "var(--ink)", bg: "var(--candle)", size: 64, rot: -3, style: "padding:14px 30px;border-width:5px" })}
    <span class="t-body c-bone" style="font-size:26px">You're one of us now.</span>
  </div>
  <div class="abs" style="left:50%;bottom:120px;transform:translateX(-50%)">${sh("s-panel paper plate-l", `<div class="row gap32" style="padding:18px 30px">
      <span class="t-section c-ink2">Now open</span>
      <span class="row gap8 t-compact c-ink" style="font-weight:800">${ic("play", "", "font-size:22px")}Public games in the Hub</span>
      <span class="row gap8 t-compact c-ink" style="font-weight:800">${ic("locker", "", "font-size:22px")}Locker</span>
      <span class="row gap8 t-compact c-ink" style="font-weight:800">${ic("rewards", "", "font-size:22px")}Rewards</span>
      <span class="row gap8 t-compact c-ink2">${ic("ranked", "", "font-size:22px")}Ranked at Level 10</span>
    </div>`, { style: "--cut:14px" })}</div>
  <div class="abs" style="left:50%;bottom:28px;transform:translateX(-50%)">${btn({ label: "Let's go", icon: "play", glyph: pad("A"), focus: true })}</div>
  <div class="abs row gap8 t-caption c-moonm" style="right:40px;bottom:40px">${pad("B")}Skip</div>
  <div class="anno" data-n="1" style="left:40px;top:40px;max-width:420px">≤ 12 s full, skip after 2 s, interrupted version ≤ 5 s (stamp + LET'S GO only). Unlock list shows only what the runtime opens; no invented gift.</div>`;

export const frames = [
  frame({ id: "LD-01", title: "Loading", body: loading }),
  frame({ id: "LD-01b", title: "Profile ready (slow-load variant only)", body: profileReady }),
  frame({ id: "FTUE-02", title: "First monster choice", body: firstPick }),
  frame({ id: "BEG-01", title: "Beginner HUD + tutorial prompt", body: begHud }),
  frame({ id: "GRAD-01", title: "Level 5 graduation", body: grad }),
];
