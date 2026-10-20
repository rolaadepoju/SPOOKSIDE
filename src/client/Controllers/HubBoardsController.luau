--!strict
-- The Hub plaza's leaderboard notice boards: prints the top Keepers and this week's wins on the
-- authored CS_NoticeBoard meshes (Maps/HubPlaza puts an invisible text canvas, tagged HubBoard, on
-- each panel). Presentation only: the standings come from the same `query.leaderboard` answer and
-- server cache as the Social book, and the words from the pure UX/HubBoardView.
--
-- Cost and safety: one SurfaceGui per board face, built when the face streams in. The standings are
-- asked for on a slow timer (HubBoardView.REFRESH_SECONDS, one request per board, staggered), off
-- the UI thread; a refused or failed answer leaves the board's quiet "check back soon" line and
-- the next timer tries again. No per-frame work, nothing blocks, nothing here is read by gameplay.
-- Without the mesh there is no face, so nothing is built and nothing shows.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local HubBoardView = require(UX:WaitForChild("HubBoardView"))
local SocialBookView = require(UX:WaitForChild("SocialBookView"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Session = require(UI:WaitForChild("Session"))
local Theme = require(UI:WaitForChild("Theme"))
local SocialNames =
	require(UI:WaitForChild("Screens"):WaitForChild("Hub"):WaitForChild("SocialNames"))

local HubBoardsController = {}

local CANVAS = Vector2.new(540, 360) -- a 3:2 sheet, like the panel
local STAGGER_SECONDS = 2
local CHECK_SECONDS = 5

type Refs = {
	title: TextLabel,
	note: TextLabel,
	ranks: { TextLabel },
	names: { TextLabel },
	values: { TextLabel },
}

local bound: { [BasePart]: Refs } = {}
local answers: { [string]: { reply: any, at: number } } = {}

local function label(parent: Instance, name: string, font: Font, size: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.FontFace = font
	text.TextSize = size
	text.TextColor3 = Theme.text.onPaper
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Text = ""
	text.Parent = parent
	return text
end

-- The sheet: a title, a quiet note line and HubBoardView.ROWS rows, in the Paper & Ink language
-- (cream paper, ink text, an ink rule under the title).
local function build(face: BasePart): Refs
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = CANVAS
	gui.LightInfluence = 0.35 -- the lamps still warm it
	gui.MaxDistance = 70
	gui.ResetOnSpawn = false
	gui.Parent = face

	local sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.BackgroundColor3 = Theme.surface.paper
	sheet.BorderSizePixel = 0
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 28)
	pad.PaddingRight = UDim.new(0, 28)
	pad.PaddingTop = UDim.new(0, 18)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.Parent = sheet

	local title = label(sheet, "Title", Theme.font.uiHeavy, 38)
	title.Size = UDim2.new(1, 0, 0, 44)
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BackgroundColor3 = Theme.line.ink
	rule.BorderSizePixel = 0
	rule.Size = UDim2.new(1, 0, 0, 3)
	rule.Position = UDim2.fromOffset(0, 48)
	rule.Parent = sheet
	local note = label(sheet, "Note", Theme.font.uiBold, 26)
	note.TextColor3 = Theme.text.onPaperSecondary
	note.Size = UDim2.new(1, 0, 0, 34)
	note.Position = UDim2.fromOffset(0, 62)

	local refs: Refs = { title = title, note = note, ranks = {}, names = {}, values = {} }
	for index = 1, HubBoardView.ROWS do
		local y = 58 + (index - 1) * 50
		local rank = label(sheet, "Rank" .. index, Theme.font.uiHeavy, 30)
		rank.Size = UDim2.fromOffset(40, 44)
		rank.Position = UDim2.fromOffset(0, y)
		local name = label(sheet, "Name" .. index, Theme.font.uiBold, 30)
		name.Size = UDim2.new(1, -230, 0, 44)
		name.Position = UDim2.fromOffset(52, y)
		local value = label(sheet, "Value" .. index, Theme.font.uiHeavy, 28)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextColor3 = Theme.text.onPaperSecondary
		value.Size = UDim2.fromOffset(170, 44)
		value.Position = UDim2.new(1, -170, 0, y)
		refs.ranks[index] = rank
		refs.names[index] = name
		refs.values[index] = value
	end
	return refs
end

local function nameOf(userId: number): string?
	return SocialNames.get(userId)
end

local function render(face: BasePart, refs: Refs)
	local boardId = face:GetAttribute(HubBoardView.ATTRIBUTE)
	if typeof(boardId) ~= "string" or not HubBoardView.known(boardId) then
		return
	end
	local answer = answers[boardId]
	local age = if answer then os.clock() - answer.at else nil
	local panel = HubBoardView.panel(
		boardId,
		if answer then answer.reply else nil,
		nameOf,
		Session.player.UserId,
		age
	)
	refs.title.Text = panel.title
	refs.note.Text = panel.note
	refs.note.Visible = panel.note ~= ""
	for index = 1, HubBoardView.ROWS do
		local row = panel.rows[index]
		refs.ranks[index].Text = if row then tostring(row.rank) else ""
		refs.names[index].Text = if row then row.name else ""
		refs.values[index].Text = if row then row.value else ""
		local color = if row and row.isYou then Theme.text.onPaper else Theme.text.onPaperSecondary
		refs.names[index].TextColor3 = if row and row.isYou then Theme.text.onPaper else color
	end
end

local function renderAll()
	for face, refs in bound do
		render(face, refs)
	end
end

local function bind(instance: Instance)
	if not instance:IsA("BasePart") or bound[instance] then
		return
	end
	local face: BasePart = instance
	local refs = build(face)
	bound[face] = refs
	face.Destroying:Connect(function()
		bound[face] = nil
	end)
	render(face, refs)
end

-- Which board ids the bound faces ask for right now (nothing streamed in: nothing asked).
local function wanted(): { string }
	local seen: { [string]: boolean } = {}
	for face in bound do
		local boardId = face:GetAttribute(HubBoardView.ATTRIBUTE)
		if typeof(boardId) == "string" and HubBoardView.known(boardId) then
			seen[boardId] = true
		end
	end
	local out: { string } = {}
	for _, boardId in HubBoardView.boardIds() do
		if seen[boardId] then
			table.insert(out, boardId)
		end
	end
	return out
end

-- Asks for one board and prints what came back. A failed answer is remembered as "unreachable" so
-- the board says so quietly; the next timer asks again.
local function refreshBoard(boardId: string)
	local request = SocialBookView.request(SocialBookView.board(boardId), "global", nil)
	if not request then
		return
	end
	local ok, reply = pcall(Session.request, "query.leaderboard", request)
	if not ok or typeof(reply) ~= "table" then
		reply = { ok = false, code = "SERVICE_UNAVAILABLE" }
	end
	answers[boardId] = { reply = reply, at = os.clock() }
	if
		reply.ok == true
		and typeof(reply.data) == "table"
		and typeof(reply.data.rows) == "table"
	then
		local ids: { number } = {}
		for _, entry in reply.data.rows :: { any } do
			if typeof(entry) == "table" and typeof(entry.userId) == "number" then
				table.insert(ids, entry.userId)
			end
		end
		SocialNames.fetch(ids, renderAll)
	end
	renderAll()
end

-- Whether a wanted board has no answer yet or its answer is older than the refresh interval.
local function due(boardId: string): boolean
	local answer = answers[boardId]
	return answer == nil or os.clock() - answer.at >= HubBoardView.REFRESH_SECONDS
end

function HubBoardsController.start()
	task.spawn(function()
		if Session.role() ~= "Hub" then
			return
		end
		CollectionService:GetInstanceAddedSignal(HubBoardView.TAG):Connect(bind)
		for _, face in CollectionService:GetTagged(HubBoardView.TAG) do
			bind(face)
		end
		-- A coarse check, not a frame loop: a board that streams in is read within a few seconds,
		-- then each is read again only every REFRESH_SECONDS.
		while true do
			for _, boardId in wanted() do
				if due(boardId) then
					local ok = pcall(refreshBoard, boardId)
					if not ok then
						warn("[HubBoards] refresh failed; trying again later")
						answers[boardId] = { reply = nil, at = os.clock() }
					end
					task.wait(STAGGER_SECONDS)
				end
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return HubBoardsController
