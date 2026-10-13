// Extracts approved imported-skin templates from a Studio-saved place (.rbxlx) into Rojo model
// files (assets/skins/<name>.rbxmx), carrying the <SharedStrings> each template references. The
// source place is only read. Templates reference already-uploaded RolaWorks asset ids; nothing is
// uploaded or changed.
//
//   node tools/roblox/extract-skin-templates.mjs <place.rbxlx> assets/skins SS_Werewolf_Default_FBX ...
//   node tools/roblox/extract-skin-templates.mjs --from ServerStorage/MapKit <place.rbxlx> \
//     assets/environment/crooked_suburb/kit CS_House_A ...
//
// Source container: ReplicatedStorage/SpikeAssets (the character harness place) unless --from
// names another (the Crooked Suburb kit lives in ServerStorage/MapKit).
import fs from "fs";
// Writes <container>/<name> subtrees of an .rbxlx as standalone .rbxmx models, carrying the
// <SharedStrings> each subtree references. Read-only on the source place.
const args = process.argv.slice(2);
let container = "ReplicatedStorage/SpikeAssets";
if (args[0] === "--from") {
  container = args[1];
  args.splice(0, 2);
}
const [file, outDir, ...names] = args;
const xml = fs.readFileSync(file, "utf8");
const shared = {};
const ssBlock = xml.match(/<SharedStrings>([\s\S]*?)<\/SharedStrings>/);
if (ssBlock) for (const m of ssBlock[1].matchAll(/<SharedString md5="([^"]+)">([\s\S]*?)<\/SharedString>/g)) shared[m[1]] = m[2];
const re = /<Item class="([^"]+)"[^>]*>|<\/Item>|<string name="Name">([^<]*)<\/string>/g;
let stack = [], m; const found = {};
while ((m = re.exec(xml))) {
  if (m[1]) stack.push({ name: null, start: m.index });
  else if (m[0] === "</Item>") {
    const top = stack.pop();
    const path = [...stack.map(s => s.name), top.name].join("/");
    for (const n of names) if (path === container + "/" + n) found[n] = xml.slice(top.start, re.lastIndex);
  } else if (m[2] !== undefined && stack.length && stack[stack.length - 1].name === null) stack[stack.length - 1].name = m[2];
}
fs.mkdirSync(outDir, { recursive: true });
for (const n of names) {
  const body = found[n];
  if (!body) throw new Error("missing " + n);
  const keys = [...new Set([...body.matchAll(/<SharedString name="[^"]+">([^<]+)<\/SharedString>/g)].map(x => x[1]))];
  const missing = keys.filter(k => !(k in shared));
  const referents = new Set([...body.matchAll(/referent="([^"]+)"/g)].map(x => x[1]));
  const refs = [...body.matchAll(/<Ref name="([^"]+)">([^<]+)<\/Ref>/g)].filter(x => x[2] !== "null" && !referents.has(x[2]));
  const out = `<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n\t<External>null</External>\n\t<External>nil</External>\n${body}\n\t<SharedStrings>\n${keys.map(k => `\t\t<SharedString md5="${k}">${shared[k]}</SharedString>`).join("\n")}\n\t</SharedStrings>\n</roblox>\n`;
  fs.writeFileSync(`${outDir}/${n}.rbxmx`, out);
  console.log(n, (out.length / 1024).toFixed(0) + "KB", "sharedKeys", keys.length, "missingShared", missing.length, "externalRefs", refs.map(r => r[1]).join(",") || "none");
}
