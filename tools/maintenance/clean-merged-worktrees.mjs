// Removes CLEAN, MERGED auxiliary worktrees (launch directive §26), conservatively:
//   * only worktrees under .claude/worktrees whose HEAD is contained in the base branch, with no
//     tracked or untracked changes and not locked (from tools/maintenance/audit-worktrees.mjs);
//   * skipped when any running process's command line mentions the worktree path;
//   * every IGNORED file under art/ or docs/ (exports, Blender backups, renders) that has no
//     byte-identical copy at the same path in the main checkout is copied first into a
//     preservation folder outside the repo (one per worktree, original relative paths);
//   * removal uses `git worktree remove` WITHOUT --force (Git itself refuses anything unclean);
//   * branches are kept (their commits are already in the base branch).
// Dry run by default; `--apply` removes. Writes docs/maintenance/WORKTREE_CLEANUP.md.
//
//   node tools/maintenance/clean-merged-worktrees.mjs [--apply] [--limit N]

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";

const root = resolve(".");
const args = process.argv.slice(2);
const apply = args.includes("--apply");
const limitIndex = args.indexOf("--limit");
const limit = limitIndex >= 0 ? Number(args[limitIndex + 1]) : Infinity;
const preserveRoot = resolve(root, "..", "SPOOKSIDE_preserved_worktrees");

const audit = JSON.parse(readFileSync(join(root, "docs", "maintenance", "WORKTREE_AUDIT.json"), "utf8"));
const candidates = audit.filter((r) => r.merged && r.tracked === 0 && r.untracked === 0 && !r.locked);

function run(cmd, cmdArgs, cwd) {
	try {
		return execFileSync(cmd, cmdArgs, { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], maxBuffer: 1 << 26 });
	} catch (error) {
		return { error: String(error.stderr || error.message) };
	}
}

const processes = String(
	run("powershell", ["-NoProfile", "-Command", "Get-CimInstance Win32_Process | ForEach-Object { $_.CommandLine }"], root) || "",
).toLowerCase();

function hash(file) {
	return createHash("sha256").update(readFileSync(file)).digest("hex");
}

const report = [];
let removed = 0;
let preservedFiles = 0;
for (const row of candidates) {
	if (removed >= limit) break;
	const path = join(root, row.path);
	if (!existsSync(path)) continue;
	if (processes.includes(path.toLowerCase())) {
		report.push(`| ${row.path} | skipped: in use by a running process | 0 |`);
		continue;
	}
	const status = run("git", ["status", "--porcelain", "--ignored", "--untracked-files=all"], path);
	if (typeof status !== "string") {
		report.push(`| ${row.path} | skipped: status failed | 0 |`);
		continue;
	}
	const lines = status.split(/\r?\n/).filter(Boolean);
	if (lines.some((l) => !l.startsWith("!!"))) {
		report.push(`| ${row.path} | skipped: no longer clean | 0 |`);
		continue;
	}
	let kept = 0;
	for (const line of lines) {
		const rel = line.slice(3).replace(/\/$/, "");
		if (!(rel.startsWith("art/") || rel.startsWith("docs/"))) continue;
		const source = join(path, rel);
		const files = [];
		const listing = run("git", ["ls-files", "--others", "--ignored", "--exclude-standard", "--", rel], path);
		for (const f of typeof listing === "string" ? listing.split(/\r?\n/).filter(Boolean) : []) files.push(f);
		if (files.length === 0 && existsSync(source)) files.push(rel);
		for (const f of files) {
			const from = join(path, f);
			if (!existsSync(from)) continue;
			const main = join(root, f);
			if (existsSync(main) && hash(main) === hash(from)) continue;
			kept++;
			if (apply) {
				const to = join(preserveRoot, row.path.split(/[\\/]/).pop(), f);
				mkdirSync(dirname(to), { recursive: true });
				copyFileSync(from, to);
			}
		}
	}
	preservedFiles += kept;
	if (!apply) {
		report.push(`| ${row.path} | would remove (${(row.bytes / 1024 ** 3).toFixed(2)} GiB) | ${kept} to preserve |`);
		removed++;
		continue;
	}
	const result = run("git", ["worktree", "remove", path], root);
	if (typeof result !== "string") {
		report.push(`| ${row.path} | NOT removed: ${result.error.split("\n")[0]} | ${kept} preserved |`);
		continue;
	}
	removed++;
	report.push(`| ${row.path} | removed (${(row.bytes / 1024 ** 3).toFixed(2)} GiB) | ${kept} preserved |`);
}

const out = [
	"# Worktree cleanup",
	"",
	`${apply ? "APPLIED" : "DRY RUN"} by \`node tools/maintenance/clean-merged-worktrees.mjs${apply ? " --apply" : ""}\`. Preservation folder: \`${preserveRoot}\` (unique ignored art/docs files, original relative paths). Branches were kept.`,
	"",
	"| Worktree | Result | Unique ignored files |",
	"|---|---|---|",
	...report,
	"",
	`${removed} ${apply ? "removed" : "would be removed"}; ${preservedFiles} unique ignored file(s) ${apply ? "preserved" : "would be preserved"}.`,
	"",
];
mkdirSync(join(root, "docs", "maintenance"), { recursive: true });
writeFileSync(join(root, "docs", "maintenance", "WORKTREE_CLEANUP.md"), out.join("\n"));
console.log(`${apply ? "removed" : "dry run:"} ${removed}; unique ignored files: ${preservedFiles}`);
