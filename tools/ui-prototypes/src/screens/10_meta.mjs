// 10 LOCKER · 11 MASTERY · 12 REWARDS / CHALLENGES · 15 PROFILE · 16 RANKED (locked / eligibility).
import { ic, sh, btn, ibtn, frame, kb, pad, world, portrait, coin, xp, candles, bar, lvl, MONSTERS, M } from "../kit.mjs";
import { stamp, plaque, challengeCard, productCard, rewardCard } from "../parts.mjs";

const backdrop = (seed = 11) => `${world("hub", { seed, dim: 0.62 })}<div class="vignette"></div>`;
// A Hub panel: a paper book with category ribbons on its left edge.
function book({ title, cats = [], sel = 0, body, w = 1640, h = 900, mode = "paper", close = true, sub = "" }) {
  const ribbons = cats.length ? `<div class="abs col" style="left:-206px;top:120px;gap:10px">${cats.map(([icn, l], i) => sh(`ribbon s-ribbon ${i === sel ? "candle" : "paper-shade"} plate-s`, `${ic(icn)}<span class="t-button">${l}</span>`, { style: `width:${i === sel ? 236 : 222}px;margin-left:${i === sel ? -10 : 4}px;height:52px`, tag: "button" })).join("")}</div>` : "";
  return `<div class="abs" style="left:${(1920 - w) / 2 + (cats.length ? 60 : 0)}px;top:${(1080 - h) / 2 + 10}px;width:${w}px;height:${h}px">
    ${ribbons}
    ${sh(`s-panel ${mode} plate-l grain`, `<div class="abs row between" style="left:44px;right:36px;top:30px"><div class="col"><span class="t-section ${mode === "teal-deep" ? "c-moon" : "c-ink2"}">${sub}</span><span class="t-title ${mode === "teal-deep" ? "c-bone" : "c-ink"}" style="font-size:46px">${title}</span></div>
      ${close ? `<div class="row gap12"><span class="row gap8 t-caption ${mode === "teal-deep" ? "c-moon" : "c-ink2"}">${kb("Esc")}</span>${ibtn("close")}</div>` : ""}</div>${body}`, { style: `width:${w}px;height:${h}px;--cut:22px` })}
  </div>`;
}

// ---- Locker ----
const SKINS = [
  { name: "Default", kind: "Werewolf skin", state: "equipped" },
  { name: "Moonlit Finish", kind: "Finish · Mastery 7", state: "locked-m7" },
  { name: "Inkwork", kind: "Mastery 10 skin", state: "locked-m10" },
  { name: "TBD COSMETIC", kind: "Costume skin", state: "soon" },
];
const skinTile = (s, i) => {
  const lockedM = s.state.startsWith("locked");
  return `<div style="position:relative">${sh(`s-panel ${i === 1 ? "paper-raised" : "paper-raised"} plate-s`, `<div class="col" style="padding:10px;gap:8px">
    <div style="position:relative;height:330px;background:radial-gradient(ellipse at 50% 80%,#3A4468,#161A2A 75%);clip-path:polygon(0 0,calc(100% - 12px) 0,100% 12px,100% 100%,0 100%)">${portrait("werewolf", `position:absolute;inset:6% 8% 0;${lockedM ? "filter:grayscale(.85) brightness(.55)" : ""}${i === 1 ? ";filter:hue-rotate(160deg) saturate(.7) brightness(.6)" : ""}`)}
      ${s.state === "equipped" ? `<div class="abs" style="left:8px;top:10px">${stamp("Equipped", { bg: "var(--candle)", icon: "equipped", size: 13 })}</div>` : ""}
      ${lockedM ? `<div class="abs col center" style="inset:0;color:var(--bone);gap:4px">${ic("lock", "", "font-size:34px")}<span class="t-caption">${s.state === "locked-m7" ? "Mastery 7" : "Mastery 10"}</span></div>` : ""}
      ${s.state === "soon" ? `<div class="abs col center" style="inset:0;background:rgba(14,16,24,.72);color:var(--candle);gap:4px;font-size:54px">${ic("soon")}<span class="t-section" style="font-size:12px;color:var(--bone)">Coming soon</span></div>` : ""}
    </div><div class="col"><span class="t-compact c-ink" style="font-weight:800">${s.name}</span><span class="t-caption c-ink2">${s.kind}</span></div></div>`, { style: "width:250px;--cut:12px", focus: i === 1 })}</div>`;
};
const locker = `${backdrop()}${book({ title: "Locker", sub: "Werewolf · Skins", cats: [["profile", "Monsters"], ["equipped", "Skins"], ["attack", "Attacks"], ["level", "Titles"], ["completed", "Stamps"], ["rewards", "Banners"]], sel: 1, body: `
  <div class="abs row gap12" style="left:44px;top:130px">${MONSTERS.map((m, i) => `<div class="col center" style="gap:4px"><div style="width:74px;height:74px;border-radius:50%;border:4px solid ${i === 0 ? "var(--candle)" : "var(--ink)"};background:radial-gradient(circle at 50% 70%,#3A4468,#161A2A);position:relative;overflow:hidden;${i === 0 ? "box-shadow:0 0 0 3px var(--ink)" : "opacity:.8"}">${portrait(m.id, "position:absolute;inset:4% -16% -30%")}</div><span class="t-caption ${i === 0 ? "c-ink" : "c-ink2"}" style="font-weight:800">${m.name}</span></div>`).join("")}
    <span class="row gap8 t-caption c-ink2" style="margin-left:14px">${pad("LB")}${pad("RB")}</span></div>
  <div class="abs row gap24" style="left:44px;top:270px">${SKINS.map(skinTile).join("")}</div>
  <div class="abs col gap16" style="right:40px;top:130px;width:420px">
    <div style="position:relative;height:420px;background:radial-gradient(ellipse at 50% 85%,rgba(246,197,94,.25),transparent 60%),#1E2336;border:4px solid var(--ink);clip-path:url(#arch)">${portrait("werewolf", "position:absolute;inset:10% 8% 4%;filter:hue-rotate(160deg) saturate(.7) brightness(.6)")}</div>
    <div class="col gap4"><div class="row gap12"><span class="t-title c-ink" style="font-size:30px">Moonlit Finish</span><span class="t-hud-label" style="font-size:11px;background:var(--ink);color:var(--bone);padding:3px 8px">Finish</span></div>
      <span class="t-caption c-ink2" style="font-size:15px">A moon-washed coat for the Hunchback Hunter. Same monster, same Pounce.</span></div>
    <div class="row gap12">${ic("mastery", "", "font-size:26px;color:var(--ink)")}<div class="col grow gap4"><span class="t-caption c-ink" style="font-weight:800">Reach Werewolf Mastery 7</span>${bar(46, { cls: "candle", h: 12 })}</div><span class="t-caption c-ink2">M4</span></div>
    ${btn({ label: "Equip", size: "m", icon: "equipped", state: "is-disabled" })}
    <span class="t-caption c-inkm">Earned through Mastery. Not for sale.</span>
  </div>
  <div class="abs row gap16" style="left:44px;top:740px;width:1090px;padding:14px 18px;background:var(--paper-shade);border:3px dashed rgba(27,22,38,.35)">${ic("mastery", "", "font-size:30px;color:var(--ink)")}<div class="col grow"><span class="t-compact c-ink" style="font-weight:800">Two more Werewolf looks are earned, not bought</span><span class="t-caption c-ink2">Mastery 7 lights the Finish, Mastery 10 the Inkwork skin. You're at Mastery 4.</span></div>${btn({ label: "Mastery", kind: "secondary", size: "s", icon: "mastery" })}</div>
  <div class="abs row gap8 t-caption c-ink2" style="left:44px;bottom:30px">Skin classes: Default · Finish · Costume · Remake · Heirloom. Classes describe the craft, never a rarity.</div>` })}`;

// ---- Mastery ----
const MLV = [["1", "Track opens", "profile"], ["2", "Title", "level"], ["3", "Banner", "rewards"], ["4", "Attack slot + stamp", "attack"], ["5", "Signature emote", "new"], ["6", "Attack slot + title", "attack"], ["7", "Mastery Finish", "equipped"], ["8", "Attack slot + victory pose", "attack"], ["9", "Eyelight pattern", "soon"], ["10", "Inkwork skin + epithet", "completed"]];
const mastery = `${backdrop(13)}${book({ title: "Werewolf Mastery", sub: "The Hunchback Hunter", w: 1700, h: 880, body: `
  <svg class="abs" style="left:60px;top:396px" width="1580" height="60" viewBox="0 0 1580 60"><path d="M0 18 L1580 8 L1576 34 L4 44Z" fill="#6B4A2E" stroke="#1B1626" stroke-width="5"/><path d="M60 44 l14 16 M1520 36 l-14 18" stroke="#1B1626" stroke-width="6"/></svg>
  <div class="abs row" style="left:110px;top:150px;gap:0">${MLV.map(([n, l, icn], i) => {
    const lit = i < 4, now = i === 3, big = [6, 8, 9].includes(i);
    const hgt = big ? 230 : 190;
    return `<div class="col center" style="width:148px;gap:8px">
      <div style="height:250px;display:flex;align-items:flex-end;justify-content:center">
        <div style="position:relative;width:${big ? 42 : 34}px;height:${hgt}px;background:${lit ? "var(--paper-raised)" : "var(--paper-shade)"};border:4px solid var(--ink);border-radius:5px 5px 2px 2px">
          ${lit ? `<div style="position:absolute;left:50%;top:-42px;width:24px;height:36px;margin-left:-12px;border-radius:50% 50% 50% 50%/60% 60% 40% 40%;background:${now ? "var(--candle-bright)" : "var(--candle)"};box-shadow:0 0 ${now ? 34 : 18}px ${now ? 14 : 6}px rgba(255,226,154,${now ? 0.8 : 0.5})"></div>` : `<div style="position:absolute;left:50%;top:-12px;width:3px;height:12px;margin-left:-1px;background:var(--ink-muted)"></div>`}
          ${i === 9 ? `<div style="position:absolute;inset:30% 20% 20%;background:repeating-linear-gradient(45deg,#1B1626 0 4px,transparent 4px 9px);opacity:.35"></div>` : ""}
        </div></div>
      <span class="t-rank c-ink" style="font-size:22px;margin-top:54px">M${n}</span>
      <span style="font-size:28px;color:${lit ? "var(--ink)" : "var(--ink-muted)"}">${ic(icn)}</span>
      <span class="t-caption ${lit ? "c-ink" : "c-ink2"}" style="text-align:center;width:130px;font-weight:${now ? 800 : 600};font-size:14px">${l}</span>
      ${now ? stamp("You", { bg: "var(--candle)", size: 13, rot: -6 }) : ""}
    </div>`;
  }).join("")}</div>
  <div class="abs row gap32" style="left:60px;right:60px;bottom:40px;align-items:flex-end">
    ${sh("s-panel paper-raised plate-s", `<div class="col gap8" style="padding:18px 22px;width:560px"><span class="t-section c-ink2">Next candle · M5</span><span class="t-title c-ink" style="font-size:28px">Signature emote</span>${bar(81, { cls: "candle", h: 14 })}<span class="t-caption c-ink2">2,860 / 3,500 Mastery · earned by playing Werewolf</span></div>`, { style: "--cut:12px" })}
    <div class="col gap8 grow"><span class="t-section c-ink2">Your other monsters</span><div class="row gap24">${MONSTERS.slice(1).map((m) => `<div class="row gap12"><div style="width:52px;height:52px;border-radius:50%;border:3px solid var(--ink);background:#1E2336;position:relative;overflow:hidden">${portrait(m.id, "position:absolute;inset:4% -16% -30%")}</div><div class="col gap4"><span class="t-caption c-ink" style="font-weight:800">${m.name} · M${m.m}</span>${candles(m.m, { total: 10 }).replace(/class="cdl/g, 'style="transform:scale(.6);margin:0 -3px" class="cdl')}</div></div>`).join("")}</div></div>
  </div>
  <div class="abs t-caption c-ink2" style="right:60px;top:110px;width:420px;text-align:right">No Coins from Mastery. Attack slots are sidegrades: eligibility, never power.</div>` })}`;

// ---- Rewards / Challenges ----
const challenges = `${backdrop(17)}${book({ title: "Rewards", sub: "Challenges", cats: [["challenges", "Challenges"], ["mastery", "Mastery"]], sel: 0, w: 1560, h: 880, body: `
  <div class="abs col gap16" style="left:44px;top:140px">
    <div class="row between" style="width:1000px"><span class="t-section c-ink">Daily</span><span class="row gap8 t-caption c-ink2">${ic("timer", "", "font-size:18px")}New ones in 6h 12m</span></div>
    ${challengeCard({ title: "Knock the pumpkin loose 3 times", progress: 3, of: 3, state: "complete", scope: `<span class="row gap4 t-caption c-ink2">${ic("pounce", "", "font-size:16px")}Werewolf only</span>`, w: 1000 })}
    ${challengeCard({ title: "Hold the pumpkin for 60 seconds", progress: 47, of: 60, w: 1000 })}
    ${challengeCard({ title: "Play 3 matches", progress: 3, of: 3, state: "claimed", reward: "+100", w: 1000 })}
    <div class="row between" style="width:1000px;margin-top:14px"><span class="t-section c-ink">Weekly</span><span class="row gap8 t-caption c-ink2">${ic("timer", "", "font-size:18px")}New ones in 3d 4h</span></div>
    ${challengeCard({ title: "Finish in the Top 3 five times", progress: 2, of: 5, period: "Weekly", reward: "+300", w: 1000 })}
  </div>
  <div class="abs col gap16" style="right:40px;top:150px;width:400px">
    ${sh("s-panel paper-raised plate-s", `<div class="col gap12" style="padding:20px"><span class="t-section c-ink2">Ready to claim</span><div class="row gap12">${coin(40)}<span class="t-score c-ink">+150</span></div>${btn({ label: "Claim all", size: "m", icon: "claim", glyph: pad("X") })}<span class="t-caption c-ink2">Claiming is one press. Nothing expires while you're in a match.</span></div>`, { style: "--cut:12px" })}
    <div class="col gap8"><span class="t-section c-ink2">Expired</span>${challengeCard({ title: "Steal it twice", progress: 1, of: 2, state: "expired", w: 400 }).replace('width:400px;height:112px', 'width:400px;height:112px;transform:scale(1)')}</div>
  </div>` })}`;

// ---- Profile ----
const profile = `${backdrop(19)}${book({ title: "Nightowl_42", sub: "Profile", w: 1600, h: 860, body: `
  <div class="abs" style="left:44px;right:44px;top:120px;height:150px;background:linear-gradient(100deg,#13283A,#1E2336 60%,#2A2541);border:4px solid var(--ink);clip-path:polygon(0 0,100% 0,100% 82%,96% 100%,0 100%)">
    <svg class="abs" style="right:40px;top:10px" width="300" height="130" viewBox="0 0 300 130"><circle cx="230" cy="58" r="40" fill="#E9E7F4"/><path d="M0 130 L40 70 L70 90 L110 40 L150 95 L190 60 L230 100 L300 70 L300 130Z" fill="#0E1018"/></svg>
    <span class="abs t-caption c-moon" style="left:250px;bottom:12px">Banner: Moonrise (Werewolf Mastery 3)</span></div>
  <div class="abs" style="left:80px;top:180px;width:170px;height:220px;background:radial-gradient(ellipse at 50% 80%,#3A4468,#161A2A);border:5px solid var(--ink);clip-path:url(#arch);box-shadow:0 0 0 4px var(--paper)">${portrait("werewolf", "position:absolute;inset:8% 4% 0")}</div>
  <div class="abs col gap8" style="left:280px;top:290px"><div class="row gap16">${lvl(8, 46)}<span class="t-title c-ink" style="font-size:34px">Nightowl_42</span>${stamp("Moonbiter", { bg: "var(--ink)", color: "var(--candle-bright)", size: 16, rot: -3 })}</div>
    <div class="row gap12">${bar(8, { h: 12, style: "width:300px" })}<span class="t-caption c-ink2">Level 8 · 40 / 520 XP</span></div></div>
  <div class="abs col gap12" style="left:44px;top:440px;width:700px">
    <span class="t-section c-ink2">Haunting record</span>
    <div class="row gap16">${[["Matches", "142"], ["Top 3 finishes", "51"], ["Longest hold", "48s"], ["Steals", "309"]].map(([k, v]) => sh("s-plaque paper-raised plate-s", `<div class="col center" style="padding:12px 16px;width:150px"><span class="t-score c-ink">${v}</span><span class="t-caption c-ink2" style="font-size:13px">${k}</span></div>`, { style: "--cut:8px" })).join("")}</div>
    <span class="t-section c-ink2" style="margin-top:12px">Stamps</span>
    <div class="row gap16">${[["pounce", "var(--rose-ink)"], ["hexgust", "#8B2A73"], ["completed", "var(--moss-ink)"], ["mastery", "var(--candle-deep)"]].map(([i, c]) => `<div class="col center" style="width:84px;height:84px;border-radius:50%;border:4px solid ${c};color:${c};font-size:40px;transform:rotate(${[-4, 3, -2, 5][["pounce", "hexgust", "completed", "mastery"].indexOf(i)]}deg);filter:url(#rough)">${ic(i)}</div>`).join("")}<div class="col center" style="width:84px;height:84px;border-radius:50%;border:3px dashed var(--ink-muted);color:var(--ink-muted)">${ic("lock", "", "font-size:26px")}</div></div>
  </div>
  <div class="abs col gap12" style="right:44px;top:310px;width:700px">
    <span class="t-section c-ink2">Mastery</span>
    ${MONSTERS.map((m) => `<div class="row gap16" style="padding:6px 0;border-bottom:2px dashed rgba(27,22,38,.2)"><div style="width:48px;height:48px;border-radius:50%;border:3px solid var(--ink);background:#1E2336;position:relative;overflow:hidden">${portrait(m.id, "position:absolute;inset:4% -16% -30%")}</div><span class="t-compact c-ink" style="font-weight:800;width:130px">${m.name}</span>${candles(m.m, { total: 10 })}<span class="t-caption c-ink2" style="margin-left:auto">M${m.m}</span></div>`).join("")}
    <div class="row gap16" style="margin-top:12px">${sh("s-plaque teal-deep plate-s", `<div class="row gap12" style="padding:10px 16px">${ic("ranked", "", "font-size:30px;color:var(--silver)")}<div class="col"><span class="t-compact c-bone" style="font-weight:800">Ranked</span><span class="t-caption c-moon">Opens at Level 10</span></div></div>`, { style: "--cut:10px" })}<span class="t-caption c-ink2">Favourite: Werewolf · 61% of matches</span></div>
  </div>` })}`;

// ---- Ranked locked / eligibility ----
const RANKS = [["Bronze III", "#B87842", 1], ["Bronze II", "#B87842", 2], ["Bronze I", "#B87842", 3], ["Silver", "#C9CFE0", 0], ["Gold", "#E7B84A", 0], ["Platinum", "#9FD8D0", 0], ["Diamond", "#A9C4FF", 0], ["Master", "#F3E9D6", 0], ["Nightmare", "#F26B82", 0], ["Spookside Legend", "#FFE29A", 0]];
const rankBadge = ([n, c, pips], i, s = 1) => {
  const shape = i < 5 ? `<path d="M50 6 C76 6 94 26 94 50 C94 76 74 94 50 94 C24 94 6 74 6 50 C6 26 26 6 50 6Z"/>` : i < 7 ? `<path d="M50 4 L62 24 L86 18 L80 42 L96 54 L76 66 L80 90 L56 84 L50 98 L42 84 L18 90 L22 66 L4 54 L20 42 L14 18 L38 24Z"/>` : i === 7 ? `<path d="M64 6 C36 8 12 30 12 56 C12 80 32 96 56 96 C70 96 82 90 90 80 C60 82 38 62 40 36 C42 22 52 12 64 6Z"/>` : i === 8 ? `<path d="M10 30 C30 4 70 4 90 30 C98 56 86 88 50 96 C14 88 2 56 10 30Z"/>` : `<circle cx="50" cy="50" r="46"/>`;
  const inner = i < 3 ? Array.from({ length: pips }, (_, k) => `<rect x="${38 + (k - (pips - 1) / 2) * 14}" y="64" width="9" height="14" fill="#1B1626"/>`).join("") + `<path d="M58 26 C44 24 32 36 34 50 C36 60 44 66 54 66 C44 58 44 38 58 26Z" fill="#1B1626"/>`
    : i < 7 ? `<path d="M58 30 C46 28 36 38 38 50 C40 60 48 64 56 64 C46 58 46 40 58 30Z" fill="#1B1626"/>`
    : i === 8 ? `<path d="M24 46 C30 56 40 58 46 52 C40 46 30 44 24 46Z M76 46 C70 56 60 58 54 52 C60 46 70 44 76 46Z" fill="#FFE29A"/>`
    : i === 9 ? `<path d="M52 52 c-1 -4 4 -7 7 -4 4 3 2 10 -4 11 -7 1 -12 -5 -11 -12 2 -9 12 -13 20 -9 9 5 10 18 3 25 -8 9 -23 8 -30 0" fill="none" stroke="#1B1626" stroke-width="5" stroke-linecap="round"/>` : "";
  return `<div class="col center" style="gap:8px;width:${130 * s}px"><svg width="${96 * s}" height="${96 * s}" viewBox="0 0 100 100" style="filter:url(#rough) drop-shadow(3px 4px 0 #000)"><g fill="${i === 8 ? "#1B1626" : c}" stroke="#1B1626" stroke-width="5">${shape}</g>${inner}</svg><span class="t-rank c-bone" style="font-size:${15 * s}px;text-align:center">${n}</span></div>`;
};
const ranked = `${backdrop(21)}${book({ title: "Ranked", sub: "Dedicated servers · Season ladder", mode: "teal-deep", w: 1560, h: 860, body: `
  <div class="abs col center" style="left:60px;top:150px;width:520px;gap:18px">
    <div style="position:relative;width:260px;height:260px;display:flex;align-items:center;justify-content:center;color:var(--silver);font-size:220px;filter:drop-shadow(0 0 24px rgba(201,207,224,.25))">${ic("ranked")}<div class="abs" style="right:10px;bottom:20px;font-size:64px;color:var(--bone);background:var(--teal-deep);border-radius:50%;padding:8px;border:4px solid var(--silver);line-height:0">${ic("lock")}</div></div>
    <span class="t-title c-bone" style="font-size:36px;text-align:center">Ranked opens at Level 10</span>
    <span class="t-body c-moon" style="text-align:center">Learn the town first. Everyone starts Ranked on equal footing.</span>
  </div>
  <div class="abs col gap16" style="left:640px;top:150px;width:840px">
    <span class="t-section c-moon">To unlock</span>
    ${[["Reach Level 10", "8 / 10", 80, false], ["Play Casual matches", "18 / 25", 72, false], ["Finish First Haunt", "Done", 100, true]].map(([t, v, p, done]) => `<div class="row gap16" style="padding:14px 18px;background:rgba(14,16,24,.5);border-left:6px solid ${done ? "var(--moss)" : "var(--silver)"}">${ic(done ? "success" : "lock", "", `font-size:30px;color:${done ? "var(--moss)" : "var(--silver)"}`)}<div class="col grow gap8"><span class="t-compact c-bone" style="font-weight:800">${t}</span>${bar(p, { cls: "night silver", h: 12 })}</div><span class="t-currency c-bone" style="width:90px;text-align:right">${v}</span></div>`).join("")}
    <div class="row gap16" style="margin-top:8px">${btn({ label: "Not yet", size: "m", state: "is-disabled", icon: "lock" })}<span class="t-caption c-moon">Requirements come from the server; none can be bought.</span></div>
  </div>
  <div class="abs col gap12" style="left:60px;right:60px;bottom:36px"><span class="t-section c-moon">The ladder (concept marks, not approved)</span>
    <div class="row" style="justify-content:space-between">${RANKS.map((r, i) => rankBadge(r, i, 0.86)).join("")}</div></div>
  <div class="abs t-caption c-moonm" style="right:60px;top:118px">Sample targets; the real ones come from LiveConfig.</div>` })}`;

export const frames = [
  frame({ id: "LK-01", title: "Locker · Werewolf skins", body: locker }),
  frame({ id: "MS-01", title: "Monster Mastery · 10 candles on a crooked shelf", body: mastery }),
  frame({ id: "RW-01", title: "Rewards · Challenges", body: challenges }),
  frame({ id: "PF-01", title: "Profile", body: profile }),
  frame({ id: "RK-00", title: "Ranked · locked / eligibility (Ranked theme mode)", body: ranked }),
];
