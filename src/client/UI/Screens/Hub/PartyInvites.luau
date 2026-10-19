--!strict
-- Party invitations on the client: the store both the Social book and the toast read, and the
-- toast itself. An invitation reaches the player two ways, both the server's: the `partyInvite`
-- push (a calm toast with ACCEPT / DECLINE) and the Hub payload's `partyInvites` (so one missed
-- while a book was open still shows in the Social book's Party tab). Joining is ALWAYS the
-- player's own action here; nothing on this module accepts for them, and a leader can never add
-- anyone silently (the server only creates a party membership on `party.accept`).
--
-- The toast stays until the player answers or the invitation runs out (a task.delay to the
-- server's expiry, no polling). One toast at a time; a second invitation waits its turn. Reduced
-- Motion: Ink/Motion enters it without travel. Controller: when the player is on a gamepad and no
-- book or shop is open the toast takes focus on ACCEPT (A) with DECLINE one step right, and focus
-- returns to where it was; under a book the invitation waits in the Party tab.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SocialBookView = require(Shared:WaitForChild("UX"):WaitForChild("SocialBookView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Motion = require(Ink.Motion)
local SocialNames = require(script.Parent.SocialNames)

local PartyInvites = {}

local TOAST_NAME = "PartyInviteToast"
local TOAST_Y = 150 -- below the ordinary toasts' row

local fromHub: { SocialBookView.Invite } = {}
local fromPush: { SocialBookView.Invite } = {}
local answered: { [string]: boolean } = {} -- parties answered here: hidden until they expire
local listeners: { () -> () } = {}

local function notify()
	for _, listener in table.clone(listeners) do
		task.spawn(listener)
	end
end

-- Calls `fn()` whenever the set of invitations changes. Returns a disconnect.
function PartyInvites.onChange(fn: () -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- The Hub payload's pending invitations (`partyInvites`), read on every Hub refresh.
function PartyInvites.setHub(raw: any)
	local list: { SocialBookView.Invite } = {}
	for _, entry in (if typeof(raw) == "table" then raw else {}) :: { any } do
		for _, invite in SocialBookView.liveInvites({ { entry } }, -math.huge) do
			table.insert(list, invite)
		end
	end
	local before = #PartyInvites.live()
	fromHub = list
	if #PartyInvites.live() ~= before then
		notify()
	end
end

-- The invitations still alive, soonest to run out first, minus the ones answered here.
function PartyInvites.live(): { SocialBookView.Invite }
	local now = Session.serverNow()
	local out: { SocialBookView.Invite } = {}
	for _, invite in SocialBookView.liveInvites({ fromHub, fromPush }, now) do
		if not answered[invite.partyId] then
			table.insert(out, invite)
		end
	end
	return out
end

-- Answers an invitation with the player's own choice. Returns the server's reply.
function PartyInvites.respond(
	partyId: string,
	accept: boolean
): { ok: boolean, code: string?, data: any? }
	answered[partyId] = true
	local result = Session.request(if accept then "party.accept" else "party.decline", {
		partyId = partyId,
	})
	notify()
	return result
end

-- The toast ---------------------------------------------------------------------------------------

export type Hooks = {
	refresh: () -> (), -- re-read the Hub payload (party changed)
	opened: () -> boolean, -- a book or the shop is open (the toast does not take focus then)
	joined: (any) -> (), -- the party view after an ACCEPT
}

local root: GuiObject? = nil
local hooks: Hooks? = nil
local showing: string? = nil -- party id of the toast on screen
local waiting: { string } = {} -- party ids queued behind it

local function find(partyId: string): SocialBookView.Invite?
	for _, invite in PartyInvites.live() do
		if invite.partyId == partyId then
			return invite
		end
	end
	return nil
end

local showNext: () -> ()

local function dismiss(toast: Frame?)
	showing = nil
	if toast and toast.Parent then
		toast:Destroy()
	end
	showNext()
end

local function show(partyId: string)
	local host = root
	local api = hooks
	local invite = find(partyId)
	if not host or not api or not invite then
		showNext()
		return
	end
	showing = partyId
	local view = SocialBookView.toast(invite, SocialNames.get, Session.serverNow())
	local shape = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = host,
		size = UDim2.fromOffset(440, 108),
		position = UDim2.new(0.5, 0, 0, TOAST_Y),
		anchor = Vector2.new(0.5, 0),
		name = TOAST_NAME,
		plate = "s",
		padding = 10,
		zIndex = 40,
	})
	local toast = shape.holder
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, 0, 0, 44)
	text.Parent = shape.content
	Pieces.list(text, 2, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local title = Type.label({
		parent = text,
		text = view.title,
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		scaled = true,
		box = UDim2.new(1, 0, 0, 24),
		order = 1,
	})
	local detail = Type.label({
		parent = text,
		text = view.detail,
		role = Theme.type.caption,
		color = Theme.text.onPaperSecondary,
		order = 2,
	})
	-- The name may land after the toast (a stranger's name is looked up once): redraw its words.
	SocialNames.fetch({ invite.fromUserId }, function()
		if toast.Parent then
			local fresh = SocialBookView.toast(invite, SocialNames.get, Session.serverNow())
			title.Text = fresh.title
			detail.Text = fresh.detail
		end
	end)
	local previous: GuiObject? = GuiService.SelectedObject
	local done = false
	local function finish(accept: boolean)
		if done then
			return
		end
		done = true
		local result = PartyInvites.respond(partyId, accept)
		if result.ok then
			if accept then
				Pieces.toast(host, "success", SocialBookView.LABELS.joinedParty)
				api.joined(if typeof(result.data) == "table" then result.data.party else nil)
			end
		else
			Pieces.toast(host, "error", SocialBookView.errorText(result.code))
		end
		api.refresh()
		if previous and previous.Parent and GuiService.SelectedObject == nil then
			Focus.select(previous)
		end
		dismiss(toast)
	end
	local accept = Controls.button({
		parent = shape.content,
		text = view.accept,
		style = "candle",
		small = true,
		size = UDim2.fromOffset(150, 44),
		position = UDim2.fromScale(0, 1),
		anchor = Vector2.new(0, 1),
		name = "Accept",
		onClick = function()
			finish(true)
		end,
	})
	local decline = Controls.button({
		parent = shape.content,
		text = view.decline,
		style = "paper",
		small = true,
		size = UDim2.fromOffset(150, 44),
		position = UDim2.new(0, 162, 1, 0),
		anchor = Vector2.new(0, 1),
		name = "Decline",
		onClick = function()
			finish(false)
		end,
	})
	accept.button.NextSelectionRight = decline.button
	decline.button.NextSelectionLeft = accept.button
	Motion.enter(toast, Vector2.new(0, -24), Theme.motion.toastIn)
	if Focus.directional() and not api.opened() then
		Focus.select(accept.button)
	end
	-- Gone when it runs out (no polling): the answer would only be refused.
	task.delay(math.max(0.5, invite.expiresAt - Session.serverNow()), function()
		if not done and toast.Parent then
			done = true
			if previous and previous.Parent and GuiService.SelectedObject == accept.button then
				Focus.select(previous)
			end
			dismiss(toast)
			notify()
		end
	end)
end

function showNext()
	while #waiting > 0 do
		local partyId = table.remove(waiting, 1) :: string
		if find(partyId) then
			show(partyId)
			return
		end
	end
end

local function onPush(data: any)
	if typeof(data) ~= "table" then
		return
	end
	local fresh = SocialBookView.liveInvites({ { data } }, Session.serverNow())[1]
	if not fresh then
		return
	end
	table.insert(fromPush, fresh)
	answered[fresh.partyId] = nil -- a new invitation to a party answered earlier asks again
	notify()
	if showing == fresh.partyId or table.find(waiting, fresh.partyId) then
		return
	end
	table.insert(waiting, fresh.partyId)
	if not showing then
		showNext()
	end
end

local subscribed = false

-- Wires the toast under the Hub's root. Called once by the Hub screen (not the Yard, which has no
-- parties).
function PartyInvites.start(host: GuiObject, callbacks: Hooks)
	root = host
	hooks = callbacks
	if subscribed then
		return
	end
	subscribed = true
	Session.on("partyInvite", onPush)
	-- A toast must never outlive the Hub chrome it was drawn on.
	host.Destroying:Connect(function()
		root = nil
	end)
end

return PartyInvites
