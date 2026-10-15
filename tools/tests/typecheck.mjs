// Strict type check of SPOOKSIDE production code with luau-lsp, without the full Roblox type
// definitions (they are not vendored). Engine globals are stubbed as `any`, so this catches type
// errors in pure modules and in cross-module contracts; engine API misuse still needs Studio.
//
// Usage: node tools/tests/typecheck.mjs

import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
// One directory per process, so parallel runs (several worktrees) never share stubs.
const work = join(tmpdir(), `spookside-typecheck-${process.pid}`);
mkdirSync(work, { recursive: true });

const defs = join(work, "stubs.d.luau");
writeFileSync(defs, "declare script: any\ndeclare game: any\ndeclare workspace: any\ndeclare Random: any\ndeclare Enum: any\ndeclare Instance: any\ndeclare task: any\ndeclare function warn(...: any): ()\n");
const sourcemap = join(work, "sourcemap.json");
execFileSync("rojo", ["sourcemap", "default.project.json", "-o", sourcemap], { cwd: root });

const run = (cmd, args) => {
	try {
		return { ok: true, out: execFileSync(cmd, args, { cwd: root, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }) };
	} catch (error) {
		return { ok: false, out: (error.stdout ?? "") + (error.stderr ?? "") };
	}
};

// Directories whose modules must stay engine-free (pure, headless-testable).
const pure = ["src/shared/Catalog", "src/shared/Economy", "src/shared/Modes", "src/shared/Match", "src/shared/Profile", "src/shared/Ranked", "src/shared/Pumpkin", "src/shared/Input", "src/shared/Flags", "src/shared/Analytics", "src/shared/Routing", "src/shared/Matchmaking", "src/shared/Parties", "src/shared/CustomGames", "src/shared/Sessions", "src/shared/Meta", "src/shared/Seasons", "src/shared/Challenges", "src/shared/Entitlements", "src/shared/Leaderboards", "src/shared/Platform", "src/shared/Moderation", "src/shared/LiveOps", "src/shared/Tutorial", "src/shared/Audio", "src/shared/Onboarding", "src/shared/UX", "src/shared/Maps", "src/server/Platform", "src/server/Profile", "src/server/Match/PlayerSettlement.luau", "src/server/Dev", "src/server/Tutorial/TutorialSessions.luau", "src/client/Presentation/PresentationRegistry.luau", "src/client/Presentation/ActorBook.luau", "src/client/Presentation/PresentationSettings.luau", "src/client/Presentation/Stride.luau"];

const result = run("luau-lsp", [
	"analyze",
	"--platform=roblox",
	`--defs=${defs}`,
	`--sourcemap=${sourcemap}`,
	// Engine adapters (Roblox implementations of the platform ports) need the full Roblox type
	// definitions; they are verified in Studio instead.
	"--ignore=**/Platform/Roblox/**",
	...pure.map((dir) => join(root, dir)).filter((dir) => existsSync(dir)),
]);

const lines = result.out.split(/\r?\n/).filter((l) => l && !l.startsWith("[INFO]") && !l.startsWith("[WARN]"));
if (lines.length > 0) {
	console.log(lines.join("\n"));
	process.exit(1);
}

console.log(`typecheck: clean (${pure.length} pure module roots)`);