--!strict
-- The Ranked rank slip on the rewards sheet (docs/architecture/RANKED_SYSTEM.md §6, RANKED_UX RK-20
-- to RK-26): the player's badge and rank after this match, the rating delta, where they placed,
-- and a PROMOTED / DEMOTED / RANKED! stamp on a rank moment. Built only from THIS player's own
-- published result (SpkData.Rewards `ranked`, UX/RankedView.result); nothing here settles or
-- computes a rank. Mounted by Screens/Match/Postmatch (one hook in the rewards sheet) in the
-- sheet's top-right corner, where the margin note sits on Casual sheets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RankedView = require(Shared:WaitForChild("UX"):WaitForChild("RankedView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Motion = require(Ink.Motion)
local AudioPlayer = require(
	UI.Parent:WaitForChild("Presentation"):WaitForChild("Audio"):WaitForChild("AudioPlayer")
)

local RankedResult = {}

RankedResult.NAME = "RankedSlip"
local LEAN = 1.5

-- Shows (or refreshes) the slip in `content` for `rewards` (SpkData.Rewards). Returns the slip,
-- or nil when this result has no Ranked line (Casual, Custom, not yet saved).
function RankedResult.render(content: Instance, rewards: any): Frame?
	local existing = content:FindFirstChild(RankedResult.NAME)
	if existing then
		existing:Destroy()
	end
	local view = RankedView.result(rewards)
	if not view then
		return nil
	end
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = content,
		size = UDim2.new(0.3, 0, 0, 108),
		position = UDim2.new(1, 0, 0, 2),
		anchor = Vector2.new(1, 0),
		name = RankedResult.NAME,
		plate = "m",
		padding = 10,
		tilt = LEAN,
	})
	local inner = slip.content
	Type.label({
		parent = inner,
		text = view.badge.label,
		role = Theme.type.rank,
		size = 26,
		color = Theme.text.onPaper,
		box = UDim2.new(0.62, 0, 0, 30),
		scaled = true,
		name = "Rank",
	})
	Type.label({
		parent = inner,
		text = view.delta,
		role = Theme.type.score,
		color = if view.delta:sub(1, 1) == "+"
			then Theme.state.successInk
			else Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Right,
		box = UDim2.new(0.38, 0, 0, 30),
		position = UDim2.fromScale(0.62, 0),
		name = "Delta",
	})
	if view.placement then
		Type.label({
			parent = inner,
			text = view.placement,
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, 18),
			position = UDim2.fromOffset(0, 32),
			name = "Placement",
		})
	end
	Type.label({
		parent = inner,
		text = view.line,
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, 0, 0, 36),
		position = UDim2.fromOffset(0, 52),
		name = "Line",
	})
	local holder = slip.holder
	Motion.paperSettle(holder, LEAN, 0.4, function()
		local stamp = view.stamp
		if stamp and holder.Parent then
			if stamp == "Promoted" or stamp == "Ranked!" then
				AudioPlayer.play("Sting_RankUp") -- the rank moment (Shared/Audio/SoundRegistry)
			end
			Pieces.stamp({
				parent = holder,
				text = stamp,
				tone = view.tone,
				size = 24,
				tilt = -8,
				position = UDim2.new(0, -6, 1, 4),
				anchor = Vector2.new(0, 0.5),
				name = "RankStamp",
			}).ZIndex =
				6
		end
	end)
	return holder
end

return RankedResult
