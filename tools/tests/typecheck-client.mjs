// Type-check gate for the CLIENT code (src/client) and the shared code it requires (src/shared),
// against the real Roblox engine type definitions (tools/tests/types/globalTypes.d.luau) and a Rojo
// sourcemap, so `script.Parent`, `WaitForChild` chains and `require` resolve to the real modules.
// tools/tests/typecheck.mjs only covers the pure shared roots with every engine global stubbed as
// `any`; a wrong-typed value passed across the client UI (e.g. strip.relayout(roster, size)) was
// invisible to it.
//
// Mode: luau-lsp `analyze` with the default (old) Luau solver, the one Roblox Studio ships. The
// files are `--!strict`, but the old solver reports a lot of known false positives (refinement lost
// across a call that reassigns an upvalue, `for x in t or {}`, string literal unions widened to
// string, exact-table invariance). So the gate is a RATCHET, like rule 20 in ui-static-checks.mjs:
//
//   1. IGNORED outright: classes that are never a bug here (static require cycles, dynamic requires
//      in the entry scripts, iterating `t or {}`).
//   2. HARD (never baselined, must stay at zero): classes that indicate a real bug (unknown global,
//      argument count mismatch, a member the engine type does not have, a nilable value used as if
//      it were not nil).
//   3. BASELINED: everything else. tools/tests/typecheck-client.baseline.json records, per file,
//      how many diagnostics of each message the file has today; a file may not gain one. Fixing one
//      lowers the count (run with --update-baseline to record it).
//
// Usage:
//   node tools/tests/typecheck-client.mjs                  the CI gate
//   node tools/tests/typecheck-client.mjs --update-baseline  rewrite the baseline (refuses HARD)
//   node tools/tests/typecheck-client.mjs --all            print every diagnostic, baselined or not

import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const baselinePath = join(root, "tools", "tests", "typecheck-client.baseline.json");
const typesPath = join(root, "tools", "tests", "types", "globalTypes.d.luau");
const args = new Set(process.argv.slice(2));
const work = join(tmpdir(), "spookside-typecheck-client");
mkdirSync(work, { recursive: true });

// The vendored definitions are generated from the engine API dump, which types the selection links
// as non-nil. The engine accepts (and the UI relies on) nil there, so widen exactly these members.
const defsText = readFileSync(typesPath, "utf8");
const patched = defsText.replace(
	/^(\s*(?:NextSelection(?:Down|Left|Right|Up)|SelectionImageObject)): GuiObject$/gm,
	"$1: GuiObject?",
);
if (patched === defsText) {
	console.error("typecheck-client: the selection-link patch matched nothing; update the patch in this script");
	process.exit(2);
}
const defs = join(work, "globalTypes.d.luau");
writeFileSync(defs, patched);

const sourcemap = join(work, "sourcemap.json");
execFileSync("rojo", ["sourcemap", "default.project.json", "-o", sourcemap], {
	cwd: root,
	stdio: ["ignore", "pipe", "pipe"],
});

let raw;
try {
	raw = execFileSync(
		"luau-lsp",
		[
			"analyze",
			"--platform=roblox",
			`--defs=${defs}`,
			`--sourcemap=${sourcemap}`,
			join(root, "src", "client"),
			join(root, "src", "shared"),
		],
		{ cwd: root, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], maxBuffer: 1 << 28 },
	);
} catch (error) {
	// luau-lsp exits non-zero when it reports errors; the report is what we want.
	raw = (error.stdout ?? "") + (error.stderr ?? "");
	if (!raw.includes("): ")) {
		console.error("typecheck-client: luau-lsp failed to run\n" + raw);
		process.exit(2);
	}
}

// ---- Parse ------------------------------------------------------------------------------------
const rootNorm = root.replace(/\\/g, "/").toLowerCase();
const relPath = (file) => {
	const norm = file.replace(/\\/g, "/");
	return norm.toLowerCase().startsWith(rootNorm + "/") ? norm.slice(rootNorm.length + 1) : norm;
};
// Type errors read `path [game/...](line,col): TypeError: ...`; lint warnings read
// `path(line,col): LocalUnused: ...` (no module bracket).
const header = /^(\S.*?)(?: \[[^\]]*\])?\((\d+),(\d+)\): (\w+): (.*)$/;
const seen = new Set();
const diags = [];
let current = null;
for (const line of raw.split(/\r?\n/)) {
	if (line.startsWith("[INFO]") || line.startsWith("[WARN]")) {
		continue;
	}
	const match = header.exec(line);
	if (match) {
		current = {
			file: relPath(match[1]),
			line: Number(match[2]),
			col: Number(match[3]),
			kind: match[4],
			lines: [match[5]],
		};
		diags.push(current);
	} else if (current && line) {
		current.lines.push(line);
	}
}
// luau-lsp reports a diagnostic once per file that (transitively) pulls the module in: dedupe.
const unique = [];
for (const d of diags) {
	d.text = d.lines.join(" ").replace(/\s+/g, " ").trim();
	const id = `${d.file}:${d.line}:${d.col}:${d.text}`;
	if (!seen.has(id)) {
		seen.add(id);
		unique.push(d);
	}
}

// ---- Classify ---------------------------------------------------------------------------------
const IGNORED = [
	/^Cyclic module dependency/, // static cycles; the code requires lazily where it matters
	/^Unknown require: unsupported path/, // the entry scripts require their modules dynamically
	/^Cannot call a value of type .* in union: .*\{\| \|\}$/, // `for x in t or {} do`
];
const HARD = [
	/^Unknown global/,
	/^Argument count mismatch/,
	/^Function .* expects \d+ arguments?/,
	/Key '[^']*' not found in external type/, // a member the engine class does not have
	/is not a valid member of/,
	/^Value of type '[^']*\?' could be nil/, // nilable used as if it were not
	/^Value of type 'nil' could be nil/,
	/^Cannot call (?:a )?non-function/,
];
const keyOf = (d) => d.text.slice(0, 300);
const ignored = (d) => IGNORED.some((p) => p.test(d.text));
// Lint warnings (unused, duplicate, format string, table literal ...) are zero-tolerance: the tree
// is lint-clean today.
const hard = (d) => d.kind !== "TypeError" || HARD.some((p) => p.test(d.text));

const live = unique.filter((d) => !ignored(d));
const hardHits = live.filter(hard);
const counts = {};
for (const d of live.filter((x) => !hard(x))) {
	counts[d.file] ??= {};
	counts[d.file][keyOf(d)] = (counts[d.file][keyOf(d)] ?? 0) + 1;
}

const show = (d) =>
	`${d.file}:${d.line}:${d.col}: ${d.kind === "TypeError" ? "" : d.kind + ": "}${d.text.slice(0, 400)}`;

if (args.has("--update-baseline")) {
	if (hardHits.length > 0) {
		console.error("typecheck-client: HARD diagnostics cannot be baselined, fix them:");
		console.error(hardHits.map(show).join("\n"));
		process.exit(1);
	}
	const sorted = Object.fromEntries(
		Object.keys(counts)
			.sort()
			.map((file) => [file, Object.fromEntries(Object.entries(counts[file]).sort())]),
	);
	writeFileSync(baselinePath, JSON.stringify(sorted, null, "\t") + "\n");
	const total = Object.values(sorted).reduce((n, f) => n + Object.values(f).reduce((a, b) => a + b, 0), 0);
	console.log(`typecheck-client: baseline written (${total} diagnostics in ${Object.keys(sorted).length} files)`);
	process.exit(0);
}

const baseline = existsSync(baselinePath) ? JSON.parse(readFileSync(baselinePath, "utf8")) : {};
const failures = [];
const improved = [];
for (const [file, byKey] of Object.entries(counts)) {
	for (const [key, n] of Object.entries(byKey)) {
		const allowed = baseline[file]?.[key] ?? 0;
		if (n > allowed) {
			const hits = live.filter((d) => d.file === file && keyOf(d) === key);
			failures.push(...hits.map(show));
		}
	}
}
for (const [file, byKey] of Object.entries(baseline)) {
	for (const [key, allowed] of Object.entries(byKey)) {
		if ((counts[file]?.[key] ?? 0) < allowed) {
			improved.push(`${file}: ${key.slice(0, 100)}`);
		}
	}
}

if (args.has("--all")) {
	console.log(live.map(show).join("\n"));
}
if (hardHits.length > 0) {
	console.error("typecheck-client: real-bug diagnostics (never baselined):");
	console.error(hardHits.map(show).join("\n"));
}
if (failures.length > 0) {
	console.error("typecheck-client: new type errors (a file may not gain errors; fix them, do not baseline):");
	console.error([...new Set(failures)].join("\n"));
}
if (hardHits.length > 0 || failures.length > 0) {
	process.exit(1);
}
const baselined = Object.values(counts).reduce((n, f) => n + Object.values(f).reduce((a, b) => a + b, 0), 0);
console.log(
	`typecheck-client: ok (${baselined} baselined diagnostics, ${unique.length - live.length} ignored)` +
		(improved.length > 0
			? `\n  ${improved.length} baselined diagnostic(s) are fixed: run with --update-baseline to lock it in`
			: ""),
);
