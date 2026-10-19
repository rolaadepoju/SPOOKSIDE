--!strict
-- Which authored presentation sequence plays for a moment (map intro/outro, graduation, rank
-- promotion, tutorial beats). Sequences are authored assets (Blender/Studio, art-bible §17); this
-- registry only maps moments to sequence ids and ALWAYS answers: a missing or disabled sequence
-- falls back to the generic one, so presentation can never block a match.

export type Moment =
	"MapIntro"
	| "MapOutro"
	| "Graduation"
	| "RankPromotion"
	| "RankDemotion"
	| "TopThree"
	| "Tutorial"

export type Sequence = {
	id: string,
	maxSeconds: number, -- hard cap; the lifecycle moves on regardless
	skippable: boolean,
}

local GENERIC: { [string]: Sequence } = {
	MapIntro = { id = "generic_intro", maxSeconds = 6, skippable = true },
	MapOutro = { id = "generic_outro", maxSeconds = 4, skippable = true },
	Graduation = { id = "generic_graduation", maxSeconds = 8, skippable = true },
	RankPromotion = { id = "generic_promotion", maxSeconds = 5, skippable = true },
	RankDemotion = { id = "generic_demotion", maxSeconds = 3, skippable = true },
	TopThree = { id = "generic_podium", maxSeconds = 8, skippable = true },
	Tutorial = { id = "generic_tutorial_beat", maxSeconds = 4, skippable = false },
}
for _, sequence in GENERIC do
	table.freeze(sequence)
end

local SequenceRegistry = {}

SequenceRegistry.GENERIC = table.freeze(GENERIC)

-- Authored sequences keyed by "<Moment>:<mapId or variant>". Their beats live with the map's
-- content (Shared/Maps/<content>/Presentation); the cap here is the hard limit the player obeys.
SequenceRegistry.AUTHORED = table.freeze({
	["MapIntro:crooked_suburb"] = table.freeze({
		id = "crooked_suburb_intro",
		maxSeconds = 6,
		skippable = true,
	}),
	["MapOutro:crooked_suburb"] = table.freeze({
		id = "crooked_suburb_outro",
		maxSeconds = 4.5,
		skippable = true,
	}),
	["MapIntro:last_train"] = table.freeze({
		id = "last_train_intro",
		maxSeconds = 6,
		skippable = true,
	}),
	["MapOutro:last_train"] = table.freeze({
		id = "last_train_outro",
		maxSeconds = 4.5,
		skippable = true,
	}),
} :: { [string]: Sequence })

function SequenceRegistry.resolve(
	moment: Moment,
	variant: string?,
	authored: { [string]: Sequence }?,
	disabled: { [string]: boolean }?
): Sequence
	local registry = authored or SequenceRegistry.AUTHORED
	local found = variant and registry[moment .. ":" .. variant]
	if found and not (disabled and disabled[found.id]) and found.maxSeconds > 0 then
		return found
	end
	return GENERIC[moment]
end

return table.freeze(SequenceRegistry)
