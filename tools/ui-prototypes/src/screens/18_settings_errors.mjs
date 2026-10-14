// 18 SETTINGS · 21 ERRORS / NOTIFICATIONS. WIP, NOT APPROVED.
import { ic, sh, btn, ibtn, frame, kb, pad, world, actor, coin } from "../kit.mjs";
import { stamp, plaque, toast, banner, settingRow, slider, toggle, stepper } from "../parts.mjs";
import { keepHud } from "./08_keep.mjs";

const dimHub = (seed = 11, d = 0.62) => `${world("hub", { seed, dim: d })}<div class="vignette"></div>`;
const sec = (t) => `<div class="t-section c-ink2" style="padding:18px 20px 6px">${t}</div>`;

const settings = `${dimHub()}
  <div class="abs" style="left:50%;top:44px;transform:translateX(-50%)">${sh("s-panel paper plate-l grain", `<div class="col" style="padding:28px 30px 24px;width:1060px">
    <div class="row between" style="padding:0 20px 8px"><span class="t-title c-ink" style="font-size:44px">Settings</span>${stamp("Saved", { color: "var(--moss-ink)", icon: "ready", size: 16, rot: 4 })}</div>
    ${sec("Sound")}
    ${settingRow({ icon: "audio", label: "Master", desc: "Everything at once.", control: slider(80), w: 1000 })}
    ${settingRow({ icon: "music", label: "Music", desc: "Songs and stings.", control: slider(60), w: 1000 })}
    ${settingRow({ icon: "sfx", label: "Effects", desc: "Hits, pops, footsteps and buttons.", control: slider(90), w: 1000 })}
    ${settingRow({ icon: "ambience", label: "Ambience", desc: "Wind, crickets and the creaky town.", control: slider(70), w: 1000 })}
    ${sec("Comfort")}
    ${settingRow({ icon: "motion", label: "Reduced motion", desc: "Fewer camera moves and calmer menus.", control: toggle(false), focus: true, w: 1000 })}
    ${settingRow({ icon: "shake", label: "Reduced camera shake", desc: "Hits barely shake the camera.", control: toggle(false), w: 1000 })}
    ${settingRow({ icon: "flash", label: "Reduced flash", desc: "Softer impact flashes and glows.", control: toggle(true), w: 1000 })}
    ${sec("Display")}
    ${settingRow({ icon: "scale", label: "UI size", desc: "Make menus and the HUD bigger or smaller.", control: stepper("100%"), w: 1000 })}
    <div class="row between" style="padding:18px 20px 0">${btn({ label: "Reset all", kind: "quiet", glyph: pad("X") })}${btn({ label: "Done", icon: "ready", glyph: pad("B") })}</div>
  </div>`, { style: "--cut:18px" })}</div>
  <div class="anno" data-n="1" style="left:40px;top:60px;max-width:330px">One list, no tabs (8 settings fit). Changes apply live and save on Done; B also saves and closes. "Reset all" is the only confirmation here.</div>`;

const connection = `${keepHud()}
  <div class="abs" style="inset:0;background:rgba(14,16,24,.72)"></div>
  <div class="abs" style="left:50%;top:50%;transform:translate(-50%,-50%)">${sh("s-panel paper plate-l", `<div class="col center" style="padding:40px 56px 34px;width:760px;gap:18px;text-align:center">
    <div class="row gap16 c-ink" style="font-size:84px">${ic("soon")}</div>
    <span class="t-title c-ink" style="font-size:44px">Connection lost</span>
    <span class="t-body c-ink2">Trying to reconnect. Your Coins, XP and Mastery from finished matches are safe.</span>
    <div class="row gap12 t-caption c-ink2">${ic("retry", "", "font-size:20px")}Attempt 2 of 5 · next try in 4s</div>
    <div class="row gap16" style="margin-top:10px">${btn({ label: "Leave", kind: "secondary", size: "m", glyph: pad("B") })}${btn({ label: "Try now", icon: "retry", size: "m", glyph: pad("A"), focus: true })}</div>
  </div>`, { style: "--cut:18px" })}</div>
  <div class="anno" data-n="1" style="left:40px;top:180px;max-width:330px">The only modal allowed during Live play. Gameplay input is suspended underneath. After the last try: "We couldn't reconnect" + Back to Spookside.</div>`;

const profileErr = `<div class="abs on-deep" style="inset:0;background:radial-gradient(ellipse at 50% 40%,#1E2336,#0E1018 75%)"></div>
  <div class="abs col center" style="left:0;right:0;top:170px;gap:22px;text-align:center">
    <svg width="240" height="200" viewBox="0 0 240 200"><path d="M40 190 L44 70 Q120 -6 196 72 L200 190Z" fill="#1E2336" stroke="#3A4260" stroke-width="6"/><path d="M84 112 C94 128 110 130 118 120 C108 110 94 108 84 112Z M156 112 C146 128 130 130 122 120 C132 110 146 108 156 112Z" fill="#F6C55E"/><path d="M70 190 h100" stroke="#0E1018" stroke-width="10"/></svg>
    <span class="t-hero c-bone" style="font-size:56px">We couldn't open your save</span>
    <span class="t-body c-moon" style="width:820px">Roblox's save service didn't answer. Nothing is lost; your progress is still there, we just can't reach it right now.</span>
    <div class="row gap16" style="margin-top:12px">${btn({ label: "Play without saving", kind: "secondary", size: "m", glyph: pad("B") })}${btn({ label: "Try again", icon: "retry", glyph: pad("A"), focus: true })}</div>
    <span class="t-caption c-moonm" style="margin-top:6px">Playing without saving: nothing from this session is kept. PRODUCT DECISION: offer this, or keep PLAY closed while read-only.</span>
  </div>
  <div class="abs t-caption c-moonm" style="right:40px;bottom:30px">Support code PSL-04 (shown small, never as the message)</div>`;

const ROWS = [
  ["LOW", "Saved · Equipped · challenge +1", "2.5 s", "Bottom-centre tag (desktop) / top-right (phone)", "Replaces the previous LOW", "1"],
  ["MEDIUM", "Reward unlocked · Mastery milestone · Next game ready", "4 s", "Top-centre slip under the HUD", "Queues behind another MEDIUM (max 3 queued)", "1 (+1 LOW)"],
  ["HIGH", "Connection · Save unavailable · Purchase failed · Match unavailable", "Until resolved", "Banner across the top, or the one allowed modal", "Pre-empts everything; never queued behind", "1"],
];
const notif = `<div class="abs" style="inset:0;background:var(--moon-base)"></div>
  <div class="abs col gap8" style="left:64px;top:52px"><span class="t-section c-candle">21 · Notifications and confirmations</span><span class="t-title c-bone">Never more than two things talking at once.</span></div>
  <div class="abs" style="left:64px;top:170px;width:1790px">${sh("s-rect paper plate-s", `<div class="col" style="padding:8px 0">
    <div class="row t-hud-label c-ink2" style="padding:10px 20px;gap:20px"><span style="width:110px">Priority</span><span style="width:440px">Examples</span><span style="width:150px">Duration</span><span style="width:440px">Where</span><span style="width:420px">Stacking / replacement</span><span style="width:120px">Max visible</span></div>
    ${ROWS.map((r) => `<div class="row t-compact c-ink" style="padding:12px 20px;gap:20px;border-top:2px dashed rgba(27,22,38,.2)"><b style="width:110px">${r[0]}</b><span style="width:440px">${r[1]}</span><span style="width:150px">${r[2]}</span><span style="width:440px">${r[3]}</span><span style="width:420px">${r[4]}</span><span style="width:120px">${r[5]}</span></div>`).join("")}
  </div>`, { style: "--cut:0px" })}</div>
  <div class="abs col gap16" style="left:64px;top:470px"><span class="t-section c-moon">Toasts</span>${toast("Equipped", { icon: "equipped", w: 360 })}${toast("Mastery 5 · Signature emote", { priority: "med", icon: "mastery", sub: "Werewolf", w: 420 })}${toast("Next game is ready", { priority: "med", icon: "play", sub: "PLAY from the Hub", w: 420 })}${toast("Purchase didn't go through", { priority: "high", icon: "error", sub: "No Coins were spent.", w: 440 })}</div>
  <div class="abs col gap16" style="left:620px;top:470px"><span class="t-section c-moon">High banners</span>
    ${banner("Match unavailable", "That game just closed. The next one opens in a moment.", { tone: "warning", w: 620 })}
    ${banner("Save paused", "Progress will save when the connection is back.", { tone: "net", w: 620 })}
    ${banner("That code didn't work", "Check the letters and try again.", { tone: "error", w: 620 })}
    ${banner("Ranked is resting", "Ranked queues are closed right now. Casual is open.", { tone: "info", w: 620 })}</div>
  <div class="abs col gap16" style="left:1320px;top:470px"><span class="t-section c-moon">Confirmations (only these)</span>
    ${[["Leave this match?", "You'll keep what you've earned so far.", "Leave", "Stay"], ["Reset all settings?", "Sound, comfort and display go back to default.", "Reset", "Cancel"], ["Leave the Ranked queue?", "You'll lose your place in line.", "Leave queue", "Keep waiting"]].map(([t, l, a, b]) => sh("s-panel paper-raised plate-s", `<div class="col gap8" style="padding:18px 20px;width:520px"><span class="t-title c-ink" style="font-size:24px">${t}</span><span class="t-caption c-ink2">${l}</span><div class="row gap12" style="justify-content:flex-end;margin-top:6px">${btn({ label: b, kind: "secondary", size: "s", glyph: pad("B") })}${btn({ label: a, kind: "danger", size: "s", glyph: pad("A") })}</div></div>`, { style: "--cut:12px" })).join("")}
    <span class="t-caption c-moonm" style="width:520px">Never confirm: equipping, picking a monster, opening a panel, claiming, changing a setting.</span></div>`;

export const frames = [
  frame({ id: "ST-01", title: "Settings (P0 list)", body: settings }),
  frame({ id: "ERR-01", title: "Connection lost (the one in-match modal)", body: connection }),
  frame({ id: "ERR-02", title: "Profile / save error", body: profileErr }),
  frame({ id: "NOTIF", title: "Notification hierarchy + confirmations", body: notif }),
];
