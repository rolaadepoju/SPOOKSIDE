// Builds the five places of the PRIVATE dev universe ("SPOOKSIDE DEV - Platform Test") from the
// project each role needs, and checks the builds before anyone publishes them (right map per role,
// the place-role gate, Studio-only persistence off, and TextChatService as the chat system, which
// the /spk developer commands need)
// (docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md, "Publishing the dev places").
//
// The place role is decided at runtime from the PlaceId (Platform/Roblox/PlaceConfig), so every
// place carries the same production code; the projects differ only in what a role needs:
//   Router, Hub, Match  default.project.json        production code + the Crooked Suburb kit; a
//                                                    Match server builds the map its reservation
//                                                    names (Maps/MapLoader); a Hub builds the same
//                                                    map far from its plaza at runtime and hosts
//                                                    its own public Casual round there
//                                                    (docs/architecture/HUB_HOSTED_CASUAL.md); a
//                                                    Router never starts a match
//   Beginner            default.project.json        THE YARD (Beginner/YardWorld) and the Beginner
//                                                    Keep arena (Crooked Suburb via Maps/MapLoader),
//                                                    both built at runtime (docs/architecture/
//                                                    THE_YARD.md); never the DevTestMap greybox
//   Tutorial            default.project.json        The First Knock builds its own world at
//                                                    runtime (Tutorial/FirstKnockWorld) from the kit
//
//   node tools/roblox/build-dev-places.mjs
//
// Writes spookside-dev-<role>.rbxlx at the repository root (gitignored) and prints the PlaceId
// each one must be published to. Publishing stays a manual Studio step (File > Publish As,
// RolaWorks, "SPOOKSIDE DEV - Platform Test", overwrite the place with that id).
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const read = (path) => readFileSync(join(root, path), "utf8");

const ROLES = [
	{ role: "Router", project: "default.project.json", devMap: false },
	{ role: "Beginner", project: "default.project.json", devMap: false },
	{ role: "Hub", project: "default.project.json", devMap: false },
	{ role: "Match", project: "default.project.json", devMap: false },
	{ role: "Tutorial", project: "default.project.json", devMap: false },
];

const problems = [];

// `--env production` builds for the PRIVATE production universe ("SPOOKSIDE", 10771775715): the
// same project, the production PlaceConfig ids, files named spookside-prod-<role>.rbxlx.
const envArg = process.argv.indexOf("--env");
const ENV = envArg >= 0 ? process.argv[envArg + 1] : "private-dev";
if (ENV !== "private-dev" && ENV !== "production") {
	console.error(`unknown --env ${ENV} (private-dev | production)`);
	process.exit(1);
}
const PREFIX = ENV === "production" ? "spookside-prod" : "spookside-dev";

// Place ids come from PlaceConfig, never from this script.
const placeConfig = read("src/server/Platform/Roblox/PlaceConfig.luau");
const devBlock = placeConfig.match(
	new RegExp(`name = "${ENV}"[\\s\\S]*?places = table\\.freeze\\(\\{([\\s\\S]*?)\\}\\)`),
);
if (!devBlock) {
	problems.push(`PlaceConfig has no ${ENV} places table`);
}
const placeIdOf = (role) => {
	const match = devBlock && devBlock[1].match(new RegExp(`\\b${role} = (\\d+)`));
	return match ? match[1] : null;
};

// Every map the dev universe declares for its Match place (PlaceConfig matchMaps, the shared
// Matchmaking/MatchMapRules contract) must have a builder in Maps/MapLoader, or the Hub would
// reserve matches the Match place cannot build.
let declared = (placeConfig.match(/matchMaps = {([^}]*)}/) || [null, ""])[1].match(/"([^"]+)"/g) || [];
if (ENV === "production") {
	// Production declares no matchMaps: its Match place offers the live catalog maps, and the
	// production entry carries no dev-only override.
	const catalog = read("src/shared/Catalog/MapCatalog.luau");
	declared = [...catalog.matchAll(/id = "([^"]+)",[^}]*?status = "live"/g)].map((m) => `"${m[1]}"`);
	const prodEntry = (placeConfig.match(/\[PRODUCTION_UNIVERSE\][\s\S]*$/) || [""])[0];
	if (/matchMaps|devMinPlayers|devRankedMinPlayers|devStore|dataScope/.test(prodEntry.replace(/--.*$/gm, ""))) {
		problems.push("the production PlaceConfig entry carries a dev-only override");
	}
}
const loader = read("src/server/Maps/MapLoader.luau");
for (const quoted of declared) {
	const id = quoted.slice(1, -1);
	if (!new RegExp(`\\n\\t${id} = [A-Za-z_.]+,`).test(loader)) {
		problems.push(`PlaceConfig matchMaps lists ${id}, but Maps/MapLoader has no builder for it`);
	}
}
if (declared.length === 0) {
	problems.push(`${ENV}: no map for the Match place (matchMaps or live catalog maps)`);
}

// The Studio-only persistence opt-in must never ship: memory in Studio, set per session only.
const storeConfig = read("src/server/Profile/ProfileStoreConfig.luau");
if (!/^ProfileStoreConfig\.STUDIO_MODE = "memory"\r?$/m.test(storeConfig)) {
	problems.push('ProfileStoreConfig.STUDIO_MODE is not "memory"');
}

const results = [];
for (const { role, project, devMap } of ROLES) {
	const placeId = placeIdOf(role);
	if (!placeId || placeId === "0") {
		problems.push(`${role}: no place id in PlaceConfig`);
		continue;
	}
	if (read(project).includes("SpooksidePersistence")) {
		problems.push(`${project} sets the Studio persistence override`);
	}
	const output = `${PREFIX}-${role.toLowerCase()}.rbxlx`;
	execFileSync("rojo", ["build", project, "-o", output], { cwd: root, stdio: "inherit" });
	const built = read(output);
	const hasDevMap = built.includes("<string name=\"Name\">DevTestMap</string>");
	if (hasDevMap !== devMap) {
		problems.push(`${role}: DevTestMap ${hasDevMap ? "present" : "missing"} in ${output}`);
	}
	// Enum.ChatVersion.TextChatService = 1 (LegacyChatService = 0, the engine default).
	const chat = built.match(/<Item class="TextChatService"[^>]*>\s*<Properties>([\s\S]*?)<\/Properties>/);
	if (!chat || !chat[1].includes('<token name="ChatVersion">1</token>')) {
		problems.push(`${role}: ${output} is not set to TextChatService`);
	}
	if ((role === "Match" || role === "Tutorial" || role === "Beginner") && !built.includes("<string name=\"Name\">MapKit2</string>")) {
		problems.push(`${role}: ${output} lacks the Crooked Suburb kit (ServerStorage.MapKit2)`);
	}
	if (role === "Tutorial" && !built.includes("<string name=\"Name\">FirstKnockWorld</string>")) {
		problems.push(`${role}: ${output} lacks The First Knock (Tutorial/FirstKnockWorld)`);
	}
	if (role === "Beginner") {
		for (const name of ["YardWorld", "YardService", "YardPresentation", "MapLoader"]) {
			if (!built.includes(`<string name="Name">${name}</string>`)) {
				problems.push(`${role}: ${output} lacks ${name} (THE YARD)`);
			}
		}
	}
	if (!built.includes("runsMatchRuntime")) {
		problems.push(`${role}: ${output} lacks the place-role match gate`);
	}
	results.push({ role, placeId, project, output });
}

for (const { role, placeId, project, output } of results) {
	console.log(`${role.padEnd(9)} place ${placeId.padEnd(16)} ${project.padEnd(30)} -> ${output}`);
}
if (problems.length > 0) {
	console.error(`\n${problems.length} problem(s):\n  ${problems.join("\n  ")}`);
	process.exit(1);
}
console.log(`\n${ENV} place builds: ok (publish each file to its place id; the universe stays PRIVATE)`);
