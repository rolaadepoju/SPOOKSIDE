// PLANNING ONLY. Conceptual map archetypes for Capture and Hoard as route graphs, used by the
// pacing checks in capture-maps.mjs / hoard-maps.mjs. These are NOT production maps, layouts or
// asset commitments (docs/modes/TEAM_MODE_MAP_REQUIREMENTS.md). Coordinates are studs on the
// ground plane [x, z, height]. Each concept is authored as one team's half (Capture, 180°) or
// quarter (Hoard, 90°) and rotated, so every team gets identical timings by construction.
//
// Edge info: factor (path bend over straight distance, default 1.1), kind ("main", "flank",
// "shortcut", "vertical", "room", "spawn", "outer", "inner"), width (studs, the narrowest point).

import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { rotateTemplate } from "./lib/graph.mjs";

function capture(id, title, theme, template) {
	const built = rotateTemplate({ prefixes: ["A_", "B_"], ...template });
	return {
		id,
		title,
		theme,
		mode: "capture",
		...built,
		teams: {
			1: { pedestal: "A_ped", spawn: "A_spawn" },
			2: { pedestal: "B_ped", spawn: "B_spawn" },
		},
		center: "C",
	};
}

function hoard(id, title, theme, template) {
	const built = rotateTemplate({ prefixes: ["T1_", "T2_", "T3_", "T4_"], ...template });
	const teams = {};
	for (let team = 1; team <= 4; team++) {
		teams[team] = { bank: `T${team}_bank`, spawn: `T${team}_spawn` };
	}
	return { id, title, theme, mode: "hoard", ...built, teams, center: "C" };
}

export const CAPTURE_MAPS_CONCEPTS = [
	capture(
		"capture_lantern_feud",
		"Lantern Feud",
		"Crooked Suburb: two cul-de-sacs facing off across Lantern Plaza",
		{
			nodes: {
				A_ped: [-135, 0], // Hearth parlour: pedestal and capture circle
				A_spawn: [-150, -45], // spawn room behind the hearth, no sightline to it
				A_door_f: [-112, 0],
				A_door_n: [-128, -25],
				A_door_s: [-128, 25], // side door with a throw window
				A_yard: [-92, 0], // front yard: defensive depth
				A_alley_n: [-90, -45], // Leaning Row lantern alley
				A_alley_s: [-90, 45],
				A_porch: [-62, -38, 4], // porch-roof shortcut
				A_street: [-50, 0], // main street
				A_lane_n: [-55, -85], // back lane (flank)
				A_lane_s: [-55, 85],
				C: [0, 0], // Lantern Plaza, neutral centre
				Cn: [0, -75, 5], // Bell Tower terrace (its mirror Cs is the patch mound)
			},
			shared: [["Cn", "Cs"]],
			edges: [
				["A_spawn", "A_door_n", { kind: "spawn", factor: 1.2 }],
				["A_spawn", "A_alley_n", { kind: "spawn", factor: 1.2 }],
				["A_ped", "A_door_f", { kind: "room" }],
				["A_ped", "A_door_n", { kind: "room" }],
				["A_ped", "A_door_s", { kind: "room" }],
				["A_door_f", "A_yard", { kind: "main", width: 16 }],
				["A_door_n", "A_alley_n", { kind: "flank", width: 14 }],
				["A_door_s", "A_alley_s", { kind: "flank", width: 14 }],
				["A_yard", "A_street", { kind: "main", width: 16 }],
				["A_yard", "A_porch", { kind: "shortcut", width: 10, factor: 1.25 }],
				["A_alley_n", "A_porch", { kind: "shortcut", width: 10 }],
				["A_porch", "A_street", { kind: "shortcut", width: 10 }],
				["A_alley_n", "A_lane_n", { kind: "flank", width: 14 }],
				["A_alley_s", "A_lane_s", { kind: "flank", width: 14 }],
				["A_street", "C", { kind: "main", width: 16 }],
				["A_lane_n", "Cn", { kind: "flank", width: 12, factor: 1.1 }],
				["A_lane_s", "Cs", { kind: "flank", width: 12, factor: 1.1 }],
				["Cn", "C", { kind: "vertical", width: 12, factor: 1.25 }],
			],
		}
	),
	capture(
		"capture_twin_wings",
		"Twin Wings",
		"Mansion grounds: two wings of one crooked mansion, ballroom between, gardens outside",
		{
			nodes: {
				A_ped: [-140, 0], // wing parlour
				A_spawn: [-128, 52], // servants' quarters
				A_door_f: [-118, 0],
				A_door_n: [-135, -28], // conservatory door
				A_door_s: [-132, 26], // terrace doors (also the balcony stair)
				A_balcony: [-110, 32, 12], // upper balcony
				A_gallery: [-85, 0], // portrait gallery (interior main route)
				A_garden_n: [-92, -55], // hedge garden
				A_garden_s: [-82, 58], // fountain lawn
				A_roof: [-60, 36, 14], // roof walk
				A_hall: [-45, 0],
				C: [0, 0], // ballroom
				Cc: [0, 0, 18], // chandelier catwalk above the ballroom
				Cn: [0, -68], // hedge maze heart (its mirror Cs is the fountain)
			},
			shared: [["Cn", "Cs"]],
			edges: [
				["A_spawn", "A_door_s", { kind: "spawn", factor: 1.2 }],
				["A_spawn", "A_hall", { kind: "spawn", factor: 1.15 }], // servants' passage: forward exit, not via the parlour
				["A_ped", "A_door_f", { kind: "room" }],
				["A_ped", "A_door_n", { kind: "room" }],
				["A_ped", "A_door_s", { kind: "room" }],
				["A_door_f", "A_gallery", { kind: "main", width: 16 }],
				["A_door_n", "A_garden_n", { kind: "flank", width: 14, factor: 1.15 }],
				["A_door_s", "A_balcony", { kind: "vertical", width: 10, factor: 1.4 }],
				["A_door_s", "A_garden_s", { kind: "flank", width: 14, factor: 1.15 }],
				["A_balcony", "A_roof", { kind: "vertical", width: 10 }],
				["A_gallery", "A_hall", { kind: "main", width: 16 }],
				["A_garden_n", "Cn", { kind: "flank", width: 12, factor: 1.15 }],
				["A_garden_s", "Cs", { kind: "flank", width: 12, factor: 1.15 }],
				["A_hall", "C", { kind: "main", width: 18 }],
				["A_roof", "Cc", { kind: "vertical", width: 10, factor: 1.2 }],
				["Cc", "C", { kind: "vertical", width: 10, factor: 1.5 }],
				["Cn", "C", { kind: "shortcut", width: 12, factor: 1.3 }],
			],
		}
	),
	capture(
		"capture_last_train",
		"Last Train",
		"Moonlit trainyard: two depots, a turntable centre, a boxcar corridor and a signal gantry",
		{
			nodes: {
				A_ped: [-150, 0], // depot hall
				A_spawn: [-130, -50], // engine shed
				A_door_f: [-128, 0], // platform gate
				A_door_n: [-145, -30], // freight door
				A_door_s: [-145, 30], // ticket office
				A_platform: [-105, 10],
				A_freight: [-112, -55],
				A_water: [-110, 55, 6], // water tower deck
				A_tracks: [-55, 4], // open sidings (main)
				A_cars: [-62, -24], // walk-through boxcars (narrow shortcut)
				A_coal: [-60, -72], // coal hills
				A_gantry: [-58, 40, 12], // signal gantry stair
				C: [0, 0], // turntable
				Cg: [0, 0, 14], // signal gantry span over the turntable
				Cn: [0, -80], // coal-to-water crossing (its mirror Cs)
			},
			shared: [["Cn", "Cs"]],
			edges: [
				["A_spawn", "A_door_n", { kind: "spawn", factor: 1.2 }],
				["A_spawn", "A_cars", { kind: "spawn", factor: 1.1 }], // forward exit, not via the depot
				["A_ped", "A_door_f", { kind: "room" }],
				["A_ped", "A_door_n", { kind: "room" }],
				["A_ped", "A_door_s", { kind: "room" }],
				["A_door_f", "A_platform", { kind: "main", width: 16 }],
				["A_door_n", "A_freight", { kind: "flank", width: 14 }],
				["A_door_s", "A_water", { kind: "flank", width: 12, factor: 1.2 }],
				["A_platform", "A_tracks", { kind: "main", width: 16 }],
				["A_platform", "A_cars", { kind: "shortcut", width: 10 }],
				["A_cars", "C", { kind: "shortcut", width: 10, factor: 1.15 }],
				["A_platform", "A_water", { kind: "shortcut", width: 10 }],
				["A_water", "A_gantry", { kind: "vertical", width: 10, factor: 1.3 }],
				["A_freight", "A_coal", { kind: "flank", width: 14 }],
				["A_coal", "Cn", { kind: "flank", width: 14, factor: 1.1 }],
				["A_water", "Cs", { kind: "flank", width: 12, factor: 1.15 }],
				["A_tracks", "C", { kind: "main", width: 16 }],
				["A_gantry", "Cg", { kind: "vertical", width: 10, factor: 1.15 }],
				["Cg", "C", { kind: "vertical", width: 10, factor: 1.5 }],
			],
		}
	),
];

// BUILT. Last Train as built: the route graph of src/shared/Maps/LastTrain/Layout.luau with every
// edge measured on the real collision grid (length, width) by Maps/LastTrain/Analysis, exported by
// `node tools/mode-design/export-last-train.mjs --write` into lib/last-train-graph.json. Unlike the
// concepts above this is the production layout's measurement (docs/maps/LAST_TRAIN.md).
function builtCapture() {
	const here = dirname(fileURLToPath(import.meta.url));
	const data = JSON.parse(readFileSync(join(here, "lib", "last-train-graph.json"), "utf8"));
	const nodes = {};
	for (const n of data.nodes) {
		nodes[n.id] = [n.x, n.z, n.y ?? 0];
	}
	const edges = data.edges.map((e) => {
		const a = nodes[e.from];
		const b = nodes[e.to];
		const straight = Math.hypot(a[0] - b[0], a[1] - b[1], (a[2] ?? 0) - (b[2] ?? 0));
		return [e.from, e.to, { kind: e.kind, width: e.width, factor: Math.max(1, e.length / straight) }];
	});
	return {
		id: "capture_last_train_built",
		title: "Last Train (built layout)",
		theme: "Moonlit trainyard as built: two depots, a turntable hub, flank yards, a signal gantry",
		mode: "capture",
		nodes,
		edges,
		teams: {
			1: { pedestal: data.teams[0].ped, spawn: data.teams[0].spawn },
			2: { pedestal: data.teams[1].ped, spawn: data.teams[1].spawn },
		},
		center: "C",
	};
}

export const CAPTURE_MAPS_BUILT = [builtCapture()];

// Concepts first, then the built layouts: every consumer analyses the same list.
export const CAPTURE_MAPS = [...CAPTURE_MAPS_CONCEPTS, ...CAPTURE_MAPS_BUILT];

export const HOARD_MAPS = [
	hoard(
		"hoard_carousel_crossing",
		"Carousel Crossing",
		"Haunted fairgrounds: four sideshow tents around a crooked carousel",
		{
			nodes: {
				T1_bank: [0, -106], // tent cellar (the hoard)
				T1_spawn: [-36, -124], // caravan spawn, offset from the hoard
				T1_yard_w: [-26, -88],
				T1_yard_e: [26, -88],
				T1_back: [0, -130], // back gate to the outer midway
				B41: [-58, -58], // border patch between team 4 and team 1 (pumpkin spawns)
				R41: [-92, -92], // outer midway corner
				I1: [0, -32], // carousel ring
				C: [0, 0], // carousel
			},
			shared: [
				["B41", "B12", "B23", "B34"],
				["R41", "R12", "R23", "R34"],
				["I1", "I2", "I3", "I4"],
			],
			edges: [
				["T1_spawn", "T1_back", { kind: "spawn" }],
				["T1_spawn", "T1_yard_w", { kind: "spawn" }],
				["T1_bank", "T1_yard_w", { kind: "room" }],
				["T1_bank", "T1_yard_e", { kind: "room" }],
				["T1_bank", "T1_back", { kind: "room" }],
				["T1_yard_w", "B41", { kind: "main", width: 14 }],
				["T1_yard_e", "B12", { kind: "main", width: 14 }],
				["T1_yard_w", "I1", { kind: "main", width: 14, factor: 1.15 }],
				["T1_back", "R41", { kind: "outer", width: 12, factor: 1.15 }],
				["T1_back", "R12", { kind: "outer", width: 12, factor: 1.15 }],
				["R41", "B41", { kind: "outer", width: 12 }],
				["B41", "I1", { kind: "inner", width: 14 }],
				["B41", "I4", { kind: "inner", width: 14 }],
				["I1", "I2", { kind: "inner", width: 16, factor: 1.2 }],
				["I1", "C", { kind: "inner", width: 16 }],
			],
		}
	),
	hoard(
		"hoard_four_stilts",
		"Four Stilts",
		"Swamp town: four stilt-house hoards on a boardwalk ring around a flooded mill with a loft",
		{
			nodes: {
				T1_bank: [0, -104, 8], // stilt house (raised hoard)
				T1_spawn: [32, -124],
				T1_ramp_w: [-20, -84],
				T1_ramp_e: [20, -84],
				T1_dock: [0, -128], // back dock
				W41: [-58, -58], // boardwalk junction (pumpkin spawns)
				D41: [-94, -94], // outer dock corner
				M1: [0, -30], // mill wheelhouse door
				C: [0, 0], // flooded mill floor
				L: [0, 0, 12], // mill loft
			},
			shared: [
				["W41", "W12", "W23", "W34"],
				["D41", "D12", "D23", "D34"],
				["M1", "M2", "M3", "M4"],
			],
			edges: [
				["T1_spawn", "T1_dock", { kind: "spawn" }],
				["T1_spawn", "T1_ramp_e", { kind: "spawn" }],
				["T1_bank", "T1_ramp_w", { kind: "room", factor: 1.3 }],
				["T1_bank", "T1_ramp_e", { kind: "room", factor: 1.3 }],
				["T1_bank", "T1_dock", { kind: "room", factor: 1.3 }],
				["T1_ramp_w", "W41", { kind: "main", width: 12 }],
				["T1_ramp_e", "W12", { kind: "main", width: 12 }],
				["T1_ramp_w", "M1", { kind: "main", width: 12, factor: 1.2 }],
				["T1_dock", "D41", { kind: "outer", width: 10, factor: 1.15 }],
				["T1_dock", "D12", { kind: "outer", width: 10, factor: 1.15 }],
				["D41", "W41", { kind: "outer", width: 10 }],
				["W41", "M1", { kind: "inner", width: 12 }],
				["W41", "M4", { kind: "inner", width: 12 }],
				["M1", "M2", { kind: "inner", width: 12, factor: 1.25 }],
				["M1", "C", { kind: "inner", width: 14 }],
				["M1", "L", { kind: "vertical", width: 8, factor: 1.5 }],
			],
		}
	),
	hoard(
		"hoard_harvest_crossroads",
		"Harvest Crossroads",
		"Crooked Suburb: one hoard per compass district around Lantern Plaza (concept, see docs)",
		{
			nodes: {
				T1_bank: [0, -74, 5], // district hoard (Bell Tower terrace in the north)
				T1_spawn: [-46, -92], // back-lane spawn (the existing district spawns sit here)
				T1_path_w: [-30, -58],
				T1_path_e: [30, -58],
				T1_lane: [0, -94], // back lane
				K41: [-92, -92], // corner house
				R1: [0, -32], // plaza ring
				C: [0, 0], // pumpkin shrine
			},
			shared: [
				["K41", "K12", "K23", "K34"],
				["R1", "R2", "R3", "R4"],
			],
			edges: [
				["T1_spawn", "T1_lane", { kind: "spawn" }],
				["T1_spawn", "T1_path_w", { kind: "spawn", factor: 1.2 }],
				["T1_bank", "T1_path_w", { kind: "room" }],
				["T1_bank", "T1_path_e", { kind: "room" }],
				["T1_bank", "T1_lane", { kind: "room" }],
				["T1_bank", "R1", { kind: "main", width: 10, factor: 1.2 }],
				["T1_path_w", "R4", { kind: "main", width: 12, factor: 1.15 }],
				["T1_path_e", "R2", { kind: "main", width: 12, factor: 1.15 }],
				["T1_lane", "K41", { kind: "outer", width: 14 }],
				["T1_lane", "K12", { kind: "outer", width: 14 }],
				["K41", "T1_path_w", { kind: "shortcut", width: 10, factor: 1.2 }],
				["R1", "R2", { kind: "inner", width: 16, factor: 1.1 }],
				["R1", "C", { kind: "inner", width: 16 }],
			],
		}
	),
];
