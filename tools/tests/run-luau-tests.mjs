// Headless Luau test runner for SPOOKSIDE production code.
//
// Builds the virtual DataModel bundle (tools/tests/luau-bundle.mjs: src/shared → ReplicatedStorage.Shared,
// src/server → ServerScriptService.Server, src/client/Presentation → its client path, tests/ →
// ServerStorage.Tests) and runs every *.spec.luau with the Luau CLI. Modules keep normal Roblox
// requires, so the code under test is the exact code Rojo syncs. Only pure modules can be tested
// here: anything that touches Roblox services or engine datatypes must be verified in Studio.
//
// Usage: node tools/tests/run-luau-tests.mjs [filter]

import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { buildBundle, luaString, root } from "./luau-bundle.mjs";

const filter = process.argv[2] ?? "";

const { modules } = buildBundle();
const specs = modules
	.filter((m) => m.file.endsWith(".spec.luau"))
	.filter((m) => m.path.join(".").toLowerCase().includes(filter.toLowerCase()));

const epilogue = `
local specs = { ${specs.map((s) => `byPath[${luaString(s.path.join("/"))}]`).join(", ")} }
local passed, failed = 0, 0
for _, spec in specs do
	local ok, cases = pcall(require, spec)
	if not ok then
		failed += 1
		print("FAIL  " .. spec:GetFullName() .. " (load): " .. tostring(cases))
		continue
	end
	local names = {}
	for name in cases do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local success, err = pcall(cases[name])
		if success then
			passed += 1
		else
			failed += 1
			print("FAIL  " .. spec.Name .. " :: " .. name .. "\\n      " .. tostring(err))
		end
	end
end
print(string.format("%d passed, %d failed (%d spec files)", passed, failed, #specs))
if failed > 0 then
	error("tests failed", 0)
end
`;

const out = buildBundle({ epilogue }).source;

// One directory per process, so parallel runs (several worktrees) never share a bundle.
const outDir = join(tmpdir(), `spookside-luau-tests-${process.pid}`);
mkdirSync(outDir, { recursive: true });
const bundle = join(outDir, "bundle.luau");
writeFileSync(bundle, out);

const luau = process.env.LUAU ?? "luau";
try {
	const stdout = execFileSync(luau, [bundle], { cwd: root, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
	process.stdout.write(stdout);
} catch (error) {
	process.stdout.write(error.stdout ?? "");
	process.stderr.write(error.stderr ?? String(error));
	process.exit(1);
}
