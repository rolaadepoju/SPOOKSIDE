--!strict
-- How each launch monster plays in Capture the Pumpkin: one compact phrase per monster for Monster
-- Select. Pure data. Every phrase is true to the kit it names (AttackCatalog: carrier rules, the
-- heavy rings that drop a carrier, Bat Burst and Stone Drop reach; the Last Train roof audit in
-- tests/LastTrainRoofReach.spec). A phrase fits one line on a phone (MAX_LENGTH).

local CaptureRoles = {}

CaptureRoles.MAX_LENGTH = 40

-- The one-line mode blurb on PLAY's mode card while this Hub's current game is Capture the Pumpkin.
CaptureRoles.MODE_ID = "capture_the_pumpkin"
CaptureRoles.MODE_BLURB = "Capture the Pumpkin: steal theirs."

local HINTS: { [string]: string } = {
	werewolf = "Hunter. Pounce hits hard.",
	witch = "Support. Gust nudges the pumpkin.",
	ghost = "Slippery. Glide past light hits.",
	skeleton = "Defender. Rattle Apart shrugs off hits.",
	vampire = "Carrier. Bat Burst vaults the crowd.",
	mummy = "Defender. Tangle Wrap slows carriers.",
	patchwork = "Bruiser. Slam drops close carriers.",
	slime = "Chaser. Sticky trail slows rivals.",
	scarecrow = "Defender. Crows slow dashes and grabs.",
	gargoyle = "Roof ambush. Landing drops carriers.",
}

CaptureRoles.HINTS = table.freeze(HINTS)

-- The Capture role phrase for a monster, or nil when it has none.
function CaptureRoles.hint(monsterId: string): string?
	return HINTS[monsterId]
end

return CaptureRoles
