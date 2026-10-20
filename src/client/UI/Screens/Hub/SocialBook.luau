--!strict
-- The Social book (Books id "social"): four sections on the Hub's night sheet, switched by four
-- paper tabs (LB / RB on a controller).
--
--   FRIENDS   friends in a Hub right now (`social.friends`). JOIN only when the server says the
--             player may and the friend is on another server; "Same server" marks the ones beside
--             you; a player who still belongs in the Yard sees who is around with a locked line.
--   PARTY     your party: leader mark, members, a clear status line, Leave; the leader can Remove
--             or Make leader; invite from a list of players on this server (never text entry);
--             invitations to you with ACCEPT / DECLINE and when they run out. Accepting is always
--             the invitee's own press.
--   HERE      the players on this server; View opens a public profile card (`query.profile`):
--             level, rank, most-played monster, candles lit, title / flair / banner through
--             UI/Ink/Identity, career. Never a wallet, rating, entitlement or setting.
--   BOARDS    Ranked (positions only), Top Keepers, This week, Level, Pumpkin time; Everyone or
--             Friends (`query.leaderboard`).
--
-- Every word and state is UX/SocialBookView (headless-tested); this file lays them out. Requests
-- go out once per open / tab / choice (never per frame, never per row); names resolve through
-- SocialNames (cached, off the UI thread). Reduced Motion: no motion beyond the Ink controls'.
-- Controller: focus starts on the section's first action (else its tab); LB / RB change section;
-- B closes the book. TEMP: the slips are Ink/Shapes; the section icons are existing Ink icons.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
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
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Identity = require(Ink.Identity)
local PartyInvites = require(script.Parent.PartyInvites)
local SocialNames = require(script.Parent.SocialNames)
local NativePromptController =
	require(UI.Parent:WaitForChild("Controllers"):WaitForChild("NativePromptController"))

local SocialBook = {}

export type NoteOptions = {
	icon: Icons.Name,
	line: string,
	stamp: string?,
	order: number?,
}

export type Hooks = {
	root: GuiObject, -- where toasts land
	state: () -> { [string]: any }?, -- the latest Hub view
	refresh: () -> (), -- re-reads the Hub view (yields)
	note: (Instance, NoteOptions) -> Frame, -- the book's torn note slip (Books)
}

local LABELS = SocialBookView.LABELS
local ROW_HEIGHT = 64
local INVITE_FRIENDS = "Invite friends" -- Roblox's own invite sheet (NativePromptController)
local TAB_KEYS = "SpooksideSocialTabs"
local KNOWN_SECONDS = 12 -- a party pushed to us outranks the Hub payload for this long
local BOARD_FRESH = 30 -- seconds a fetched board is reused before it is asked again

-- The party as the server last told us (a push or an answer), newer than the Hub payload's copy.
local known: { party: any, at: number }? = nil
local active: (() -> ())? = nil -- redraws the open book's Party section
local listening = false

-- Records a party view the server sent (nil = no party) and redraws the open book.
function SocialBook.setParty(view: any)
	known = { party = view, at = os.clock() }
	local redraw = active
	if redraw then
		redraw()
	end
end

-- Subscribes to the party push once, for the whole session (so a book opened later is current).
function SocialBook.listen(refresh: () -> ())
	if listening then
		return
	end
	listening = true
	Session.on("party", function(data: any)
		SocialBook.setParty(if typeof(data) == "table" then data.party else nil)
		refresh()
	end)
end

local function list(
	parent: Instance,
	gap: number,
	horizontal: boolean,
	align: Enum.HorizontalAlignment?
): UIListLayout
	return Pieces.list(parent, gap, horizontal, align)
end

local function header(parent: Instance, text: string, order: number, note: string?)
	local row = Instance.new("Frame")
	row.Name = "Header"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -8, 0, 28)
	row.LayoutOrder = order
	row.Parent = parent
	Type.label({
		parent = row,
		text = text,
		role = Theme.type.section,
		color = Theme.text.onNight,
		box = UDim2.fromScale(0.62, 1),
	})
	if note then
		Type.label({
			parent = row,
			text = note,
			role = Theme.type.caption,
			color = Theme.text.onNightSecondary,
			align = Enum.TextXAlignment.Right,
			box = UDim2.fromScale(0.38, 1),
			position = UDim2.fromScale(1, 0),
			anchor = Vector2.new(1, 0),
		})
	end
end

local function line(parent: Instance, text: string, order: number)
	Type.label({
		parent = parent,
		text = text,
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -8, 0, 18),
		order = order,
	})
end

type Row = { shape: Shapes.Shape, text: Frame, action: Frame }

-- One paper slip: a text column on the left (name over a caption) and an action column on the
-- right. `icon`: a small Ink icon in the left gutter.
local function slip(
	parent: Instance,
	name: string,
	order: number,
	actionWidth: number,
	icon: Icons.Name?
): Row
	local shape = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = parent,
		size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		name = name,
		plate = "s",
		padding = 10,
		order = order,
	})
	local gutter = if icon then 40 else 0
	if icon then
		local mark = Icons.new(icon, 28, shape.content, Theme.text.onPaper)
		mark.AnchorPoint = Vector2.new(0, 0.5)
		mark.Position = UDim2.fromScale(0, 0.5)
	end
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(gutter, 0)
	text.Size = UDim2.new(1, -(gutter + actionWidth + 8), 1, 0)
	text.Parent = shape.content
	list(text, 2, false)
	local action = Instance.new("Frame")
	action.Name = "Action"
	action.BackgroundTransparency = 1
	action.AnchorPoint = Vector2.new(1, 0.5)
	action.Position = UDim2.fromScale(1, 0.5)
	action.Size = UDim2.new(0, actionWidth, 1, 0)
	action.Parent = shape.content
	list(action, 8, true, Enum.HorizontalAlignment.Right)
	return { shape = shape, text = text, action = action }
end

local function lines(row: Row, title: string, caption: string?)
	Type.label({
		parent = row.text,
		text = title,
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		scaled = true,
		order = 1,
	})
	if caption then
		Type.label({
			parent = row.text,
			text = caption,
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			order = 2,
		})
	end
end

-- The book -----------------------------------------------------------------------------------------

function SocialBook.fill(body: ScrollingFrame, close: TextButton, holder: Frame, hooks: Hooks)
	local alive = true
	local tab: SocialBookView.TabId = "friends"
	local friendsReply: any = nil
	local inspect: number? = nil
	local inspectReply: any = nil
	local boardId = "keepers"
	local scope: SocialBookView.Scope = "global"
	local boardCache: { [string]: { reply: any, at: number } } = {}
	local invitedAt: { [number]: number } = {}
	local busy: { [string]: boolean } = {}
	local actions: { GuiObject } = {} -- the section's actionable controls, in order
	local tabButtons: { [string]: Controls.Button } = {}
	local section: Frame
	local rebuild: () -> ()

	local layout = list(body, 12, false)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = body

	local function toast(kind: Pieces.ToastKind, text: string)
		Pieces.toast(hooks.root, kind, text)
	end

	local function track(button: Controls.Button): Controls.Button
		table.insert(actions, button.button)
		return button
	end

	local function nameOf(userId: number): string?
		return SocialNames.get(userId)
	end

	local function resolve(ids: { number })
		SocialNames.fetch(ids, function()
			if alive then
				rebuild()
			end
		end)
	end

	local function button(
		parent: Instance,
		text: string,
		style: Controls.Style,
		width: number,
		name: string,
		onClick: () -> (),
		order: number?
	): Controls.Button
		return track(Controls.button({
			parent = parent,
			text = text,
			style = style,
			small = true,
			size = UDim2.fromOffset(width, 44),
			name = name,
			order = order,
			onClick = onClick,
		}))
	end

	local function currentParty(): any
		local snapshot = known
		if snapshot and os.clock() - snapshot.at < KNOWN_SECONDS then
			return snapshot.party
		end
		local state = hooks.state()
		return if state then state.party else nil
	end

	local function otherPlayers(): { { userId: number, name: string? } }
		local out = {}
		for _, player in Players:GetPlayers() do
			if player ~= Session.player then
				table.insert(out, { userId = player.UserId, name = player.DisplayName })
			end
		end
		return out
	end

	-- A party answer: remember the party it carries, say it, redraw.
	local function partyAnswer(result: { ok: boolean, code: string?, data: any? }, done: string?)
		if result.ok then
			if typeof(result.data) == "table" then
				SocialBook.setParty(result.data.party)
			end
			if done then
				toast("success", done)
			end
		else
			toast("error", SocialBookView.errorText(result.code))
		end
		hooks.refresh()
		if alive then
			rebuild()
		end
	end

	local function once(key: string, work: () -> ())
		if busy[key] then
			return
		end
		busy[key] = true
		work()
		busy[key] = false
	end

	-- Sections -----------------------------------------------------------------------------------

	local function friends()
		if friendsReply == nil and not busy.friendsFetch then
			busy.friendsFetch = true
			task.spawn(function()
				local reply = Session.request("social.friends", {})
				busy.friendsFetch = false
				if not alive then
					return
				end
				friendsReply = reply
				local ids = {}
				if reply.ok and typeof(reply.data) == "table" then
					for _, entry in (reply.data.friends or {}) :: { any } do
						table.insert(ids, entry.userId)
					end
				end
				resolve(ids)
				rebuild()
			end)
		end
		local view = SocialBookView.friends(friendsReply, nameOf)
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		header(section, LABELS.friendsHere, nextOrder())
		if view.state == "loading" then
			hooks.note(section, { icon = "eyes", line = view.note or "", order = nextOrder() })
		elseif view.state == "unavailable" then
			hooks.note(section, { icon = "bell", line = view.note or "", order = nextOrder() })
		elseif view.state == "empty" then
			hooks.note(section, { icon = "profile", line = view.note or "", order = nextOrder() })
		elseif view.state == "locked" then
			hooks.note(section, {
				icon = "lock",
				line = view.note or "",
				stamp = LABELS.locked,
				order = nextOrder(),
			})
		end
		for _, entry in view.rows do
			local row = slip(
				section,
				"Friend_" .. entry.userId,
				nextOrder(),
				if entry.canJoin then 120 else 0,
				"profile"
			)
			lines(row, entry.name, entry.marker)
			if entry.canJoin then
				local join: Controls.Button
				join = button(row.action, LABELS.join, "candle", 112, "Join", function()
					once("join", function()
						join.setEnabled(false)
						local result =
							Session.request("social.joinFriend", { friendUserId = entry.userId })
						if result.ok then
							toast("success", LABELS.joining)
						else
							toast("error", SocialBookView.errorText(result.code))
							friendsReply = nil -- the friend moved: ask again
							if alive then
								rebuild()
							end
						end
						if alive and join.holder.Parent then
							join.setEnabled(true)
						end
					end)
				end)
			end
		end
		if NativePromptController.inviteVisible() then
			-- Only while Roblox says this player may invite (CanSendGameInviteAsync).
			button(section, INVITE_FRIENDS, "paper", 180, "InviteFriends", function()
				NativePromptController.promptInvite()
			end, nextOrder())
		end
		button(section, LABELS.refresh, "quiet", 140, "Refresh", function()
			friendsReply = nil
			rebuild()
		end, nextOrder())
	end

	local function inviteUser(userId: number)
		once("invite", function()
			local result = Session.request("party.invite", { targetUserId = userId })
			if result.ok then
				invitedAt[userId] = Session.serverNow()
			end
			partyAnswer(result, if result.ok then LABELS.invited else nil)
		end)
	end

	local function party()
		local state = hooks.state()
		local now = Session.serverNow()
		local players = otherPlayers()
		local view = SocialBookView.party({
			party = currentParty(),
			myId = Session.player.UserId,
			players = players,
			invites = PartyInvites.live(),
			invitedAt = invitedAt,
			state = state,
			nameOf = nameOf,
			now = now,
		})
		local ids = { Session.player.UserId }
		for _, member in view.members do
			table.insert(ids, member.userId)
		end
		for _, invite in PartyInvites.live() do
			table.insert(ids, invite.fromUserId)
		end
		resolve(ids)
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		if not view.enabled then
			hooks.note(section, {
				icon = "lock",
				line = view.note or "",
				stamp = LABELS.locked,
				order = nextOrder(),
			})
			return
		end
		if #view.invites > 0 then
			header(section, LABELS.invitations, nextOrder())
			for _, invite in view.invites do
				local row = slip(section, "Invite_" .. invite.partyId, nextOrder(), 236, "bell")
				lines(row, invite.text, invite.expiry)
				button(row.action, LABELS.accept, "candle", 112, "Accept", function()
					once("answer", function()
						local result = PartyInvites.respond(invite.partyId, true)
						partyAnswer(result, if result.ok then LABELS.joinedParty else nil)
					end)
				end)
				button(row.action, LABELS.decline, "paper", 112, "Decline", function()
					once("answer", function()
						partyAnswer(PartyInvites.respond(invite.partyId, false), nil)
					end)
				end)
			end
		end
		header(section, LABELS.yourParty, nextOrder(), view.sizeText)
		line(section, view.status, nextOrder())
		for _, member in view.members do
			local wide = member.canKick or member.canTransfer
			local row = slip(
				section,
				"Member_" .. member.userId,
				nextOrder(),
				if wide then 236 else 0,
				if member.leader then "candle" else "profile"
			)
			lines(
				row,
				member.name,
				if member.leader
					then LABELS.leader
					elseif member.isYou then LABELS.you
					else LABELS.member
			)
			if member.canTransfer then
				button(row.action, LABELS.transfer, "paper", 124, "Transfer", function()
					once("manage", function()
						partyAnswer(
							Session.request("party.transfer", { targetUserId = member.userId }),
							LABELS.handedOver
						)
					end)
				end)
			end
			if member.canKick then
				button(row.action, LABELS.kick, "danger", 104, "Kick", function()
					once("manage", function()
						partyAnswer(
							Session.request("party.kick", { targetUserId = member.userId }),
							LABELS.removed
						)
					end)
				end)
			end
		end
		if view.canLeave then
			button(section, LABELS.leave, "paper", 180, "Leave", function()
				once("manage", function()
					partyAnswer(Session.request("party.leave", {}), LABELS.left)
				end)
			end, nextOrder())
		end
		header(section, LABELS.invitePlayers, nextOrder())
		if view.note then
			line(section, view.note, nextOrder())
		end
		if #view.candidates == 0 then
			hooks.note(section, {
				icon = "eyes",
				line = SocialBookView.here(players, Session.player.UserId).note or "",
				order = nextOrder(),
			})
		end
		for _, candidate in view.candidates do
			local row = slip(
				section,
				"Candidate_" .. candidate.userId,
				nextOrder(),
				if candidate.canInvite then 120 else 0,
				"profile"
			)
			lines(row, candidate.name, candidate.note)
			if candidate.canInvite then
				button(row.action, LABELS.invite, "candle", 112, "Invite", function()
					inviteUser(candidate.userId)
				end)
			end
		end
	end

	-- A public card: banner, nameplate, title and badge through Ink/Identity, then plain lines.
	local function cardView(userId: number, order: number)
		local view = SocialBookView.card(inspectReply, SocialBookView.nameFor(nameOf, userId))
		if view.state ~= "ready" then
			hooks.note(section, {
				icon = if view.state == "loading" then "eyes" else "bell",
				line = view.note or "",
				order = order,
			})
			return
		end
		local worn = view.identity
		local card = Instance.new("Frame")
		card.Name = "IdentityCard"
		card.BackgroundTransparency = 1
		card.Size = UDim2.new(1, -8, 0, 150)
		card.LayoutOrder = order
		card.Parent = section
		local banner = Identity.banner(
			card,
			if worn then worn.banner else nil,
			{ surface = "paper", name = "Banner" }
		)
		Identity.nameplate(banner.content, view.name, if worn then worn.nameplate else nil, {
			surface = "paper",
			size = UDim2.new(0.76, 0, 0, 54),
			position = UDim2.new(0.5, 0, 0, 16),
			anchor = Vector2.new(0.5, 0),
			name = "Nameplate",
			textSize = 26,
		})
		local title = Identity.title(banner.content, if worn then worn.title else nil, "paper", {
			size = 20,
			name = "Title",
			box = UDim2.new(0.62, 0, 0, 26),
			align = Enum.TextXAlignment.Left,
		})
		if title then
			title.Position = UDim2.new(0, 14, 1, -40)
			title.TextColor3 = Identity.textOn(banner.base)
		end
		if worn and worn.badge then
			Identity.badge(banner.content, worn.badge, {
				surface = "paper",
				size = 52,
				position = UDim2.new(1, -12, 1, -10),
				anchor = Vector2.new(1, 1),
				name = "Badge",
			})
		end
	end

	local function here()
		local view = SocialBookView.here(otherPlayers(), Session.player.UserId)
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		local target = inspect
		if target then
			-- One player's public card, with a way back to the list.
			button(section, LABELS.back, "quiet", 170, "Back", function()
				inspect = nil
				inspectReply = nil
				rebuild()
			end, nextOrder())
			cardView(target, nextOrder())
			local card = SocialBookView.card(inspectReply, SocialBookView.nameFor(nameOf, target))
			if card.state == "ready" then
				local facts = Instance.new("Frame")
				facts.Name = "Facts"
				facts.BackgroundTransparency = 1
				facts.Size = UDim2.new(1, -8, 0, 0)
				facts.AutomaticSize = Enum.AutomaticSize.Y
				facts.LayoutOrder = nextOrder()
				facts.Parent = section
				list(facts, 6, false)
				local factOrder = 0
				local function fact(text: string?)
					if text then
						factOrder += 1
						Type.label({
							parent = facts,
							text = text,
							role = Theme.type.body,
							color = Theme.text.onNight,
							wrap = true,
							order = factOrder,
						})
					end
				end
				fact(card.levelText)
				fact(if card.rankText then "Rank: " .. card.rankText else nil)
				fact(card.favorite)
				fact(card.candles)
				fact(if card.founder then "First Night founder" else nil)
				if #card.career > 0 then
					header(section, LABELS.careerHeading, nextOrder())
					for _, stat in card.career do
						local row = slip(section, "Stat_" .. stat.label, nextOrder(), 0, nil)
						lines(row, stat.value, stat.label)
					end
				end
				if #card.recent > 0 then
					header(section, LABELS.recentHeading, nextOrder())
					line(section, table.concat(card.recent, "  ·  "), nextOrder())
				end
				-- Invite from the card, when the party rules allow it right now.
				local partyView = SocialBookView.party({
					party = currentParty(),
					myId = Session.player.UserId,
					players = otherPlayers(),
					invites = {},
					invitedAt = invitedAt,
					state = hooks.state(),
					nameOf = nameOf,
					now = Session.serverNow(),
				})
				for _, candidate in partyView.candidates do
					if candidate.userId == target and candidate.canInvite then
						button(section, LABELS.inviteToParty, "candle", 200, "Invite", function()
							inviteUser(target)
						end, nextOrder())
					end
				end
			end
			return
		end
		header(section, LABELS.playersHere, nextOrder())
		if view.state == "empty" then
			hooks.note(section, { icon = "eyes", line = view.note or "", order = nextOrder() })
			return
		end
		for _, entry in view.rows do
			local row = slip(section, "Player_" .. entry.userId, nextOrder(), 120, "profile")
			lines(row, entry.name, nil)
			button(row.action, LABELS.inspect, "paper", 112, "View", function()
				inspect = entry.userId
				inspectReply = nil
				rebuild()
				task.spawn(function()
					local reply = Session.request("query.profile", { targetUserId = entry.userId })
					if alive and inspect == entry.userId then
						inspectReply = reply
						rebuild()
					end
				end)
			end)
		end
	end

	local function boards()
		local board = SocialBookView.board(boardId)
		local state = hooks.state()
		local payload = SocialBookView.request(board, scope, state)
		local key = board.id .. ":" .. scope
		local cached = boardCache[key]
		local now = os.clock()
		if payload and (not cached or now - cached.at > BOARD_FRESH) and not busy[key] then
			busy[key] = true
			task.spawn(function()
				local reply = Session.request("query.leaderboard", payload)
				busy[key] = false
				if not alive then
					return
				end
				boardCache[key] = { reply = reply, at = os.clock() }
				local ids = {}
				if reply.ok and typeof(reply.data) == "table" then
					for _, entry in (reply.data.rows or {}) :: { any } do
						table.insert(ids, entry.userId)
					end
				end
				resolve(ids)
				rebuild()
			end)
		end
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		-- Board and scope choosers.
		local chips = Instance.new("Frame")
		chips.Name = "Boards"
		chips.BackgroundTransparency = 1
		chips.Size = UDim2.new(1, -8, 0, 0)
		chips.AutomaticSize = Enum.AutomaticSize.Y
		chips.LayoutOrder = nextOrder()
		chips.Parent = section
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.333, -6, 0, 44)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = chips
		for index, entry in SocialBookView.BOARDS do
			track(Controls.button({
				parent = chips,
				text = entry.label,
				style = if entry.id == boardId then "candle" else "paper",
				small = true,
				size = UDim2.fromOffset(120, 44),
				order = index,
				name = "Board_" .. entry.id,
				onClick = function()
					boardId = entry.id
					rebuild()
				end,
			}))
		end
		local scopes = Instance.new("Frame")
		scopes.Name = "Scopes"
		scopes.BackgroundTransparency = 1
		scopes.Size = UDim2.new(1, -8, 0, 44)
		scopes.LayoutOrder = nextOrder()
		scopes.Parent = section
		list(scopes, 8, true)
		for _, entry in SocialBookView.SCOPES do
			button(
				scopes,
				entry.label,
				if entry.id == scope then "candle" else "quiet",
				130,
				"Scope_" .. entry.id,
				function()
					scope = entry.id :: SocialBookView.Scope
					rebuild()
				end
			)
		end
		button(scopes, LABELS.refresh, "quiet", 120, "Refresh", function()
			boardCache[key] = nil
			rebuild()
		end)
		header(section, board.label, nextOrder())
		line(section, board.blurb, nextOrder())
		local reply: any = if cached then cached.reply else nil
		if not payload then
			reply = "noSeason"
		end
		local age = if cached then now - cached.at else 0
		-- A stale board still shows (with its age) while the new one is on its way.
		local view =
			SocialBookView.leaderboard(reply, board, scope, nameOf, Session.player.UserId, age)
		if view.state ~= "ready" then
			local icon: Icons.Name = if view.state == "loading"
				then "eyes"
				elseif view.state == "unavailable" then "bell"
				elseif view.state == "noSeason" then "ranked"
				else "flame"
			hooks.note(section, { icon = icon, line = view.note or "", order = nextOrder() })
			return
		end
		if view.note then
			line(section, view.note, nextOrder())
		end
		for _, entry in view.rows do
			local row = slip(section, "Rank_" .. entry.rank, nextOrder(), 0, nil)
			if entry.isYou then
				row.shape.setEdge(Theme.state.focus, 3)
			end
			lines(
				row,
				string.format("%d.  %s", entry.rank, entry.name),
				if entry.valueText then entry.valueText elseif entry.isYou then LABELS.you else nil
			)
		end
		if scope == "global" and not view.you then
			line(section, "You're not on this board yet.", nextOrder())
		end
	end

	-- Frame ---------------------------------------------------------------------------------------

	local tabRow = Instance.new("Frame")
	tabRow.Name = "Tabs"
	tabRow.BackgroundTransparency = 1
	tabRow.Size = UDim2.new(1, -8, 0, 48)
	tabRow.LayoutOrder = 1
	tabRow.Parent = body
	local tabLayout = list(tabRow, 8, true)
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center

	section = Instance.new("Frame")
	section.Name = "Section"
	section.BackgroundTransparency = 1
	section.Size = UDim2.fromScale(1, 0)
	section.AutomaticSize = Enum.AutomaticSize.Y
	section.LayoutOrder = 2
	section.Parent = body
	list(section, 10, false).VerticalAlignment = Enum.VerticalAlignment.Top

	local function pick(id: SocialBookView.TabId)
		if tab ~= id then
			tab = id
			inspect = nil
			inspectReply = nil
			if id == "friends" then
				friendsReply = nil -- a fresh look every time the tab is opened
			end
		end
		rebuild()
	end

	function rebuild()
		if not alive or not section.Parent then
			return
		end
		for _, child in section:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		table.clear(actions)
		for _, entry in SocialBookView.TABS do
			local tabButton = tabButtons[entry.id]
			if tabButton then
				tabButton.setStyle(if entry.id == tab then "candle" else "paper")
			end
		end
		if tab == "friends" then
			friends()
		elseif tab == "party" then
			party()
		elseif tab == "here" then
			here()
		else
			boards()
		end
	end

	for index, entry in SocialBookView.TABS do
		tabButtons[entry.id] = Controls.button({
			parent = tabRow,
			text = entry.label,
			style = "paper",
			small = true,
			size = UDim2.new(0.25, -6, 0, 44),
			order = index,
			name = "Tab_" .. entry.id,
			onClick = function()
				pick(entry.id)
			end,
		})
	end

	-- The Party section redraws when the server tells us the party changed or an invitation came.
	active = function()
		if alive and tab == "party" then
			rebuild()
		end
	end
	local stopInvites = PartyInvites.onChange(function()
		if alive and tab == "party" then
			rebuild()
		end
	end)

	ContextActionService:BindActionAtPriority(
		TAB_KEYS,
		function(_, inputState: Enum.UserInputState, input: InputObject)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			pick(SocialBookView.step(tab, if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1))
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.ButtonL1,
		Enum.KeyCode.ButtonR1
	)
	local stopNative = NativePromptController.onChanged(function()
		if alive and tab == "friends" then
			rebuild()
		end
	end)
	task.spawn(NativePromptController.refreshInvite)
	holder.Destroying:Connect(function()
		alive = false
		active = nil
		stopNative()
		stopInvites()
		ContextActionService:UnbindAction(TAB_KEYS)
	end)

	-- Controller: the book's close seal, then the section (HUB-PANEL). Focus starts on the first
	-- tab; Down reaches the section's actions through the engine's own neighbour search.
	local start = Focus.apply("HUB-PANEL", { close = close, content = body })
	rebuild()
	if start then
		Focus.start(tabButtons[tab].button)
	end
end

return SocialBook
