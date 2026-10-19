--!strict
-- Team identity for Capture the Pumpkin (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §2, §5, §9):
-- who is who, never by hue alone. Each team has a SYMBOL (crescent, crossbones), a PATTERN (dots,
-- dashes) and a colour taken from the Midnight Paper & Ink palette, and the tag over a body says
-- ally or enemy by SHAPE (rounded vs pointed) independent of both. Pure data and rules: the client
-- resolves the palette keys through UI/Theme (Presentation/Objective/TeamMark draws the marks), so
-- no colour value lives here. The reserved colours (objective orange, danger rose, candle yellow)
-- are never a team fill.
--
-- Kits are PLACEHOLDER (CAPTURE_DESIGN §3): team 1 Moon, team 2 Bone. Moon is the dark one, Bone
-- the light one, so the pair survives every colour-blind simulation by luminance alone.

local CaptureTeamView = {}

-- Plain strings (the Luau old solver widens literal unions in table literals); the values are:
export type Relation = string -- "ally" | "enemy" | "neutral"
export type Symbol = string -- "crescent" | "crossbones"
export type Pattern = string -- "dots" | "dashes"
export type TagShape = string -- "rounded" | "pointed" | "plain"

-- Keys of UI/Theme.palette.
export type Kit = {
	id: number,
	name: string, -- "Moon"
	word: string, -- "MOON"
	symbol: Symbol,
	pattern: Pattern,
	fill: string, -- the mark's body
	edge: string, -- the outline that keeps the mark readable on night and on paper
	ink: string, -- text and strokes on the fill
	tone: string, -- "dark" | "light": the luminance family, for the contrast checks
}

local KITS: { [number]: Kit } = {
	[1] = table.freeze({
		id = 1,
		name = "Moon",
		word = "MOON",
		symbol = "crescent",
		pattern = "dots",
		fill = "blueInk",
		edge = "blue",
		ink = "bone",
		tone = "dark",
	}),
	[2] = table.freeze({
		id = 2,
		name = "Bone",
		word = "BONE",
		symbol = "crossbones",
		pattern = "dashes",
		fill = "bone",
		edge = "paperLine",
		ink = "ink",
		tone = "light",
	}),
}

-- The palette roles a team fill may never use: the objective, danger and "you / act here" colours.
CaptureTeamView.RESERVED = table.freeze({ "pumpkin", "rose", "roseInk", "candle", "candleBright" })

CaptureTeamView.TEAM_COUNT = 2
CaptureTeamView.KITS = table.freeze(KITS)

function CaptureTeamView.isTeam(team: unknown): boolean
	return type(team) == "number" and KITS[team] ~= nil
end

-- The kit for a team id (1 or 2), or nil for anything else (0 is no team).
function CaptureTeamView.kit(team: unknown): Kit?
	return if type(team) == "number" then KITS[team] else nil
end

-- The other team (a spectator with no team sees team 1 as "mine" and team 2 as "theirs").
function CaptureTeamView.other(team: number): number
	return if team == 1 then 2 else 1
end

function CaptureTeamView.relation(myTeam: number, team: unknown): Relation
	if not CaptureTeamView.isTeam(team) or not CaptureTeamView.isTeam(myTeam) then
		return "neutral"
	end
	local result: Relation = if team == myTeam then "ally" else "enemy"
	return result
end

-- Ally tags are rounded, enemy tags pointed: shape alone says friend or foe.
function CaptureTeamView.tagShape(relation: Relation): TagShape
	if relation == "ally" then
		return "rounded"
	elseif relation == "enemy" then
		return "pointed"
	end
	return "plain"
end

-- The word on a tag or a plate: "MOON" (the symbol and the tag shape carry the rest).
function CaptureTeamView.tagText(team: number, _relation: Relation): string
	local kit = KITS[team]
	return if kit then kit.word else "—"
end

-- What a pumpkin's owner marker says about whose it is: "YOURS" or the other team's word.
function CaptureTeamView.ownerText(myTeam: number, owner: number): string
	local relation = CaptureTeamView.relation(myTeam, owner)
	local kit = KITS[owner]
	if relation == "ally" then
		return "YOURS"
	end
	return if kit then kit.word else "—"
end

-- The Ending stamp from a finished round's final scores (MatchState.Capture `scores`, keyed "1"
-- and "2" once replicated as JSON): "Moon wins!", or "Draw!" when level or unknown.
function CaptureTeamView.endingText(scores: unknown): string
	local function scoreOf(team: number): number
		if type(scores) ~= "table" then
			return 0
		end
		local value = (scores :: any)[tostring(team)] or (scores :: any)[team]
		return if type(value) == "number" then value else 0
	end
	local first, second = scoreOf(1), scoreOf(2)
	if first == second then
		return "Draw!"
	end
	local kit = KITS[if first > second then 1 else 2]
	return kit.name .. " wins!"
end

-- A body's team from its replicated attribute (`team`, 1 or 2), else 0.
function CaptureTeamView.teamOf(value: unknown): number
	return if CaptureTeamView.isTeam(value) then value :: number else 0
end

return table.freeze(CaptureTeamView)
