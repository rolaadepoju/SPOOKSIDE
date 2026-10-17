// node summarize.mjs <res.log> : prints one compact row per monster/placement from the RESULT lines.
import fs from "node:fs";
const order = ["Werewolf","Witch","Ghost","Skeleton","Vampire","Mummy","Patchwork","Scarecrow","Gargoyle","Slime"];
const rs = {};
for (const l of fs.readFileSync(process.argv[2], "utf8").split("\n")) if (l.startsWith("RESULT ")) { const j = JSON.parse(l.slice(7)); rs[j.monster] = j; }
const f = (x, d = 2) => (x == null ? "n/a" : x.toFixed(d));
const rows = [];
for (const m of order) for (const pl of ["OLD", "CANDIDATE"]) {
  const a = rs[m][pl].agg;
  rows.push({ m, pl, pass: a.PASS, fail: a.failing.join(","), body: a.body_gap, head: a.head_gap, torso: a.torso_gap, sph: a.sphere_gap - 0.5, hl: a.handL, hr: a.handR, st: a.stretch, st995: a.stretch995, vf: a.pump_vis_front, vb: a.pump_vis_back, fh: a.face_hidden_front, pose: rs[m][pl].pose });
}
if (process.argv[3] === "md") {
  const L = ["| Monster | OLD | CANDIDATE | OLD key numbers | CANDIDATE key numbers | Failing criterion (OLD / CANDIDATE) |", "|---|---|---|---|---|---|"];
  const k = (r) => `gap ${f(r.body)} (head ${f(r.head)}, torso ${f(r.torso)}), sphere-0.5 ${f(r.sph)}, hands ${f(r.hl)}/${f(r.hr)}, stretch ${f(r.st)} (p99.5 ${f(r.st995)}), vis F/B ${f(r.vf, 0)}/${f(r.vb, 0)}%, face hidden ${f(r.fh, 0)}%`;
  for (let i = 0; i < rows.length; i += 2) { const o = rows[i], c = rows[i + 1]; L.push(`| ${o.m} | ${o.pass ? "PASS" : "FAIL"} | ${c.pass ? "PASS" : "FAIL"} | ${k(o)} | ${k(c)} | ${o.fail || "-"} / ${c.fail || "-"} |`); }
  console.log(L.join("\n"));
} else for (const r of rows) console.log(JSON.stringify(r));
