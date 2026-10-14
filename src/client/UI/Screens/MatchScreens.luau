--!strict
-- The slice's match screens (NEXT_PLAYABLE_SLICE §6.1 steps 3–16), driven only by what the server
-- publishes: MatchState (Phase, PhaseEndsAt, Ready/Present, ScoreTarget, Carrier, Scores, Results),
-- this player's own result (PlayerGui.SpkData.Rewards) and the staging pushes. Requests go through the match remotes
-- (RequestLoadout, ReadyUp) and platform intents (casual.playAgain, hub.return); the server checks
-- every one. Map intro, countdown and outro stay with Presentation/Cinematic.
--
--   Waiting  → "Waiting for players"           Loadout → Monster + Attack select, READY, timer
--   Live     → Keep HUD (time, my score / target, top 3, carrying)
--   Ending   → TIME! / WINS! stamp             Podium → Top 3   Scoreboard → full board
--   Rewards  → my reward lines                  Closed → Play again / Back to Hub (Match), or the
--                                               next round countdown (Beginner, test places)
--
-- Pre-Figma runtime layout (Midnight Paper & Ink tokens); Figma P0-4, P0-6, P0-9, P0-10 replace it.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local AttackCatalog = require(Shared.Catalog:WaitForChild("AttackCatalog"))
local SliceViews = require(Shared:WaitForChild("UX"):WaitForChild("SliceViews"))
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local SettingsPanel = require(script.Parent.SettingsPanel)
local TravelCard = require(script.Parent.TravelCard)

local C = Theme.color

local MatchScreens = {}

local NEXT_ROUND_SECONDS = 20 -- mirrors MatchService.NEXT_ROUND_SECONDS (display only)

local gui: ScreenGui
local root: Frame
local folder: Folder
local role = ""
local layer: Frame? = nil
local hud: { [string]: any } = {}
local picked: string? = nil
local closedSeenAt = 0
local returnsAt: number? = nil
local quickShownFor: string? = nil -- Hub: the matchId whose quick loadout this joiner already saw

-- On a Hub the match screens belong to the players in its Casual round only (the server publishes
-- each player's CasualState); a social or queued player keeps the Hub shell. Elsewhere there is no
-- CasualState and everyone on the server is in the match.
local function casualState(): string?
	local value = Session.player:GetAttribute("CasualState")
	return if typeof(value) == "string" then value else nil
end

local function inRound(): boolean
	if role ~= "Hub" then
		return true
	end
	local casual = casualState()
	return casual == "loadout" or casual == "ready" or casual == "playing" or casual == "postmatch"
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

local function monsterName(id: string?): string
	local def = id and MonsterCatalog.get(id)
	return if def then def.displayName else "Monster"
end

local function ordinal(n: number): string
	local suffix = if n % 10 == 1 and n % 100 ~= 11
		then "st"
		elseif n % 10 == 2 and n % 100 ~= 12 then "nd"
		elseif n % 10 == 3 and n % 100 ~= 13 then "rd"
		else "th"
	return tostring(n) .. suffix
end

local function phaseLeft(): number
	local endsAt = folder:GetAttribute("PhaseEndsAt")
	if typeof(endsAt) ~= "number" or endsAt < 0 then
		return 0
	end
	return endsAt - Session.serverNow()
end

local function clearLayer()
	local current = layer
	layer = nil
	Kit.closeModal("loadout")
	table.clear(hud)
	if current then
		current:Destroy()
	end
end

local function newLayer(name: string): Frame
	clearLayer()
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	layer = frame
	return frame
end

-- Waiting --------------------------------------------------------------------------------------

local function waiting()
	local frame = newLayer("Waiting")
	local _, card = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(520, 120),
		position = UDim2.new(0.5, 0, 0, 120),
		anchor = Vector2.new(0.5, 0),
	})
	Kit.padding(card, 18)
	Kit.list(card, 6, false, Enum.HorizontalAlignment.Center)
	Kit.text({
		parent = card,
		text = "Waiting for players",
		size = Theme.size.headingM,
		font = Theme.font.display,
		align = Enum.TextXAlignment.Center,
		order = 1,
	})
	hud.count = Kit.text({
		parent = card,
		text = "",
		color = C.moon200,
		align = Enum.TextXAlignment.Center,
		order = 2,
	})
end

-- Loadout select -------------------------------------------------------------------------------

-- Marks a card as the current pick (display only).
local function highlight(monsterId: string)
	hud.shown = monsterId
	for _, card in hud.cards or {} do
		local selected = card.Name == monsterId
		local face = card:FindFirstChild("Face") :: Frame
		face.BackgroundColor3 = if selected then C.plum700 else C.plum800
		local stroke = face:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if selected then C.candle400 else C.bone100
		end
		card.Rotation = if selected then 0 else card:GetAttribute("Tilt") or 0
	end
end

-- The player picked a card: the server validates it, applies it and saves it as their preference.
local function choose(monsterId: string)
	local def = MonsterCatalog.get(monsterId)
	if not def then
		return
	end
	local ok = Session.invoke("RequestLoadout", {
		monster = def.id,
		attack = def.starterAttack or "",
		skin = def.defaultSkin or "",
	})
	if ok then
		picked = def.id
		highlight(def.id)
	end
end

local function loadoutSelect(quick: boolean)
	local frame = newLayer("Loadout")
	-- A blocking menu: gameplay input waits. B on the quick (join-in-progress) loadout jumps in
	-- with the current pick; the match loadout has its own timer and READY.
	Kit.openModal("loadout", if quick then clearLayer else nil, frame)
	local scrim = Instance.new("Frame")
	scrim.BackgroundColor3 = C.ink950
	scrim.BackgroundTransparency = 0.35
	scrim.Name = "Scrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = frame
	local title = Kit.text({
		parent = frame,
		text = if quick then "Jump in" else "Pick your monster",
		size = Theme.size.displayL,
		font = Theme.font.display,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 60),
		position = UDim2.new(0.5, 0, 0, 90),
		anchor = Vector2.new(0.5, 0),
	})
	hud.timer = Kit.text({
		parent = frame,
		text = "",
		size = Theme.size.numericM,
		font = Theme.font.uiBold,
		color = C.candle400,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(300, 36),
		position = UDim2.new(0.5, 0, 0, 156),
		anchor = Vector2.new(0.5, 0),
	})
	local row = Instance.new("Frame")
	row.Name = "Cards"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(920, 360)
	row.Position = UDim2.fromScale(0.5, 0.52)
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Parent = frame
	Kit.list(row, 20, true, Enum.HorizontalAlignment.Center)
	hud.cards = {}
	local character = Session.player.Character
	local current = picked or (character and character:GetAttribute("mon")) or nil
	for index, def in MonsterCatalog.playable() do
		local tilt = ({ -1.2, 0.8, -0.6, 1 })[index] or 0
		local holder, face =
			Kit.card({ parent = row, size = UDim2.fromOffset(200, 330), name = def.id })
		holder:SetAttribute("Tilt", tilt)
		holder.Rotation = tilt
		holder.LayoutOrder = index
		table.insert(hud.cards, holder)
		Kit.padding(face, 14)
		Kit.list(face, 6)
		Kit.text({
			parent = face,
			text = def.displayName,
			size = Theme.size.headingM,
			font = Theme.font.display,
			order = 1,
		})
		Kit.text({
			parent = face,
			text = def.title,
			size = Theme.size.caption,
			color = C.moon200,
			wrap = true,
			order = 2,
		})
		local attack = def.starterAttack and AttackCatalog.get(def.starterAttack)
		Kit.text({
			parent = face,
			text = if attack then attack.displayName else "",
			size = Theme.size.bodyM,
			font = Theme.font.uiBold,
			color = C.teal400,
			order = 3,
		})
		Kit.text({
			parent = face,
			text = if attack then attack.description else "",
			size = Theme.size.caption,
			color = C.bone300,
			wrap = true,
			order = 4,
		})
		Kit.button({
			parent = face,
			text = "Pick",
			size = UDim2.fromOffset(172, 44),
			order = 5,
			onClick = function()
				choose(def.id)
			end,
		})
	end
	-- Only shown: re-sending it would save the body's default monster as the player's choice and
	-- silently use up a new player's first pick (Beginner FTUE). The update loop keeps the
	-- highlight on the body's monster, so a pick made elsewhere (the first pick) shows here too.
	if typeof(current) == "string" then
		highlight(current)
	end
	local ready = Kit.button({
		parent = frame,
		text = if quick then "Jump in" else "Ready",
		kind = "primary",
		size = UDim2.fromOffset(280, 64),
		position = UDim2.new(0.5, 0, 1, -110),
		anchor = Vector2.new(0.5, 1),
		onClick = function()
			if quick then
				clearLayer()
				return
			end
			local ok = Session.invoke("ReadyUp")
			if ok then
				hud.readyButton.setText("Ready!")
				hud.readyButton.setEnabled(false)
			end
		end,
	})
	hud.readyButton = ready
	hud.readyCount = Kit.text({
		parent = frame,
		text = "",
		color = C.moon200,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(400, 26),
		position = UDim2.new(0.5, 0, 1, -76),
		anchor = Vector2.new(0.5, 0),
	})
	-- Phone in landscape (~550 px canvas): title and timer up, cards scaled into the space above
	-- READY, so nothing overlaps.
	local timer, count = hud.timer, hud.readyCount
	local shrink = Instance.new("UIScale")
	shrink.Parent = row
	Kit.whenCompact(root, frame, function(compact)
		title.Position = UDim2.new(0.5, 0, 0, if compact then 8 else 90)
		timer.Position = UDim2.new(0.5, 0, 0, if compact then 70 else 156)
		row.Position = UDim2.fromScale(0.5, if compact then 0.51 else 0.52)
		shrink.Scale = if compact then 0.72 else 1
		ready.holder.Position = UDim2.new(0.5, 0, 1, if compact then -40 else -110)
		count.Position = UDim2.new(0.5, 0, 1, if compact then -34 else -76)
	end)
	Kit.focus(ready.button)
end

-- Keep HUD -------------------------------------------------------------------------------------

local function keepHud()
	local frame = newLayer("KeepHud")
	local _, timerCard = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(150, 60),
		position = UDim2.new(0.5, 0, 0, 24),
		anchor = Vector2.new(0.5, 0),
	})
	hud.timer = Kit.text({
		parent = timerCard,
		text = "",
		size = Theme.size.numericL,
		font = Theme.font.uiBold,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
	})
	local _, scoreCard = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(420, 92),
		position = UDim2.new(0.5, 0, 1, -32),
		anchor = Vector2.new(0.5, 1),
	})
	Kit.padding(scoreCard, 12)
	Kit.list(scoreCard, 6)
	hud.mine = Kit.text({
		parent = scoreCard,
		text = "",
		size = Theme.size.bodyL,
		font = Theme.font.uiBold,
		order = -1,
	})
	hud.setBar = Kit.bar(scoreCard, UDim2.new(1, 0, 0, 14), C.candle400)
	hud.barFill = scoreCard:FindFirstChild("Fill", true)
	local _, board = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(280, 140),
		position = UDim2.new(1, -32, 0, 96),
		anchor = Vector2.new(1, 0),
	})
	Kit.padding(board, 12)
	Kit.list(board, 4)
	Kit.text({
		parent = board,
		text = "Top keepers",
		color = C.moon200,
		size = Theme.size.caption,
		order = 0,
	})
	hud.top = {}
	for index = 1, 3 do
		hud.top[index] =
			Kit.text({ parent = board, text = "", size = Theme.size.bodyM, order = index })
	end
	hud.carry = Kit.text({
		parent = frame,
		text = "You've got the pumpkin! Keep it!",
		size = Theme.size.headingS,
		font = Theme.font.uiBold,
		color = C.pumpkin500, -- the carrier marker (objective colour, §2.3)
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(600, 34),
		position = UDim2.new(0.5, 0, 1, -136),
		anchor = Vector2.new(0.5, 1),
	})
	hud.carry.Visible = false
end

local function updateKeepHud()
	local rows = Session.json(folder, "Scores") or {}
	local target = folder:GetAttribute("ScoreTarget")
	local carrier = folder:GetAttribute("Carrier")
	local view = SliceViews.keepHud(
		rows,
		Session.player.UserId,
		if typeof(target) == "number" then target else 45,
		if typeof(carrier) == "number" then carrier else 0
	)
	hud.mine.Text = string.format(
		"%.1f / %d%s",
		view.myScore,
		view.target,
		if view.myPlace then "   ·   " .. ordinal(view.myPlace) else ""
	)
	hud.setBar(view.myScore / math.max(1, view.target))
	if hud.barFill then
		hud.barFill.BackgroundColor3 = if view.carrying then C.pumpkin500 else C.candle400
	end
	hud.carry.Visible = view.carrying
	if view.carrying then
		-- The Lit Fuse in words for the carrier (the pumpkin itself glows; never a number).
		local fuse = 0
		for _, tagged in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
			local stage = tagged:GetAttribute("fuse")
			fuse = if typeof(stage) == "number" then stage else 0
		end
		hud.carry.Text = if fuse >= 3
			then "It's about to burst!"
			elseif fuse >= 2 then "It's heating up!"
			else "You've got the pumpkin! Keep it!"
	end
	for index = 1, 3 do
		local row = view.rows[index]
		hud.top[index].Text = if row
			then string.format("%d. %s  %.1f", index, nameOf(row.u), row.s)
			else ""
	end
end

-- Results ----------------------------------------------------------------------------------------

local function podium()
	local frame = newLayer("Podium")
	local results = Session.json(folder, "Results")
	Kit.text({
		parent = frame,
		text = "Top 3",
		size = Theme.size.displayL,
		font = Theme.font.display,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(600, 60),
		position = UDim2.new(0.5, 0, 0, 90),
		anchor = Vector2.new(0.5, 0),
	})
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(900, 260)
	row.Position = UDim2.fromScale(0.5, 0.45)
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Parent = frame
	Kit.list(row, 24, true, Enum.HorizontalAlignment.Center)
	local order = { 2, 1, 3 } -- the winner in the middle
	for slot, placement in order do
		local entry = results and results.top and results.top[placement]
		if entry then
			local holder, face = Kit.card({
				parent = row,
				size = UDim2.fromOffset(240, if placement == 1 then 240 else 200),
				fill = if placement == 1 then C.plum700 else C.plum800,
				border = if placement == 1 then C.candle400 else nil,
			})
			holder.LayoutOrder = slot
			Kit.padding(face, 14)
			Kit.list(face, 6, false, Enum.HorizontalAlignment.Center)
			Kit.text({
				parent = face,
				text = ordinal(placement),
				size = Theme.size.displayL,
				font = Theme.font.display,
				color = if placement == 1 then C.candle400 else C.bone100,
				align = Enum.TextXAlignment.Center,
				order = 1,
			})
			Kit.text({
				parent = face,
				text = nameOf(entry.userId),
				font = Theme.font.uiBold,
				align = Enum.TextXAlignment.Center,
				order = 2,
			})
			Kit.text({
				parent = face,
				text = monsterName(entry.monster),
				color = C.moon200,
				align = Enum.TextXAlignment.Center,
				order = 3,
			})
			Kit.text({
				parent = face,
				text = string.format("%.1f", entry.score),
				size = Theme.size.numericM,
				font = Theme.font.uiBold,
				align = Enum.TextXAlignment.Center,
				order = 4,
			})
		end
	end
end

local function scoreboard()
	local frame = newLayer("Scoreboard")
	local results = Session.json(folder, "Results")
	local _, card = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(720, math.min(560, Kit.canvasHeight(root) - 32)),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	Kit.padding(card, 22)
	Kit.list(card, 4)
	Kit.text({
		parent = card,
		text = "Scoreboard",
		size = Theme.size.headingM,
		font = Theme.font.display,
		order = 0,
	})
	-- Up to 16 rows; they scroll when the card is shorter than the board (phones).
	local rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.Size = UDim2.new(1, 0, 1, -48)
	rows.CanvasSize = UDim2.new()
	rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rows.ScrollingDirection = Enum.ScrollingDirection.Y
	rows.ScrollBarThickness = 6
	rows.ScrollBarImageColor3 = C.moon200
	rows.LayoutOrder = 1
	rows.Parent = card
	Kit.list(rows, 4).VerticalAlignment = Enum.VerticalAlignment.Top
	for index, row in results and results.board or {} do
		if index > 16 then
			break
		end
		Kit.text({
			parent = rows,
			text = string.format(
				"%s   %s   %s   %.1f%s",
				ordinal(row.placement),
				nameOf(row.userId),
				monsterName(row.monster),
				row.score,
				if row.left then "   (left)" else ""
			),
			size = Theme.size.bodyM,
			color = if row.userId == Session.player.UserId then C.candle400 else C.bone100,
			order = index,
		})
	end
end

local function rewards()
	local frame = newLayer("Rewards")
	local _, card = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(560, 320),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	Kit.padding(card, 24)
	Kit.list(card, 10)
	Kit.text({
		parent = card,
		text = "Rewards",
		size = Theme.size.headingM,
		font = Theme.font.display,
		order = 0,
	})
	hud.rewardLines = Instance.new("Frame")
	hud.rewardLines.BackgroundTransparency = 1
	hud.rewardLines.Size = UDim2.new(1, 0, 0, 220)
	hud.rewardLines.LayoutOrder = 1
	hud.rewardLines.Parent = card
	Kit.list(hud.rewardLines, 8)
	hud.rewardsShown = nil -- render at once ("Saving your rewards…" until the server sends them)
end

local function updateRewards()
	local key = Session.rawData("Rewards")
	if hud.rewardsShown == key or not hud.rewardLines then
		return
	end
	hud.rewardsShown = key
	for _, child in hud.rewardLines:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local view = nil
	if key ~= "" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(key)
		end)
		if
			ok
			and typeof(decoded) == "table"
			and decoded.matchId == folder:GetAttribute("MatchId")
		then
			view = decoded
		end
	end
	local placement = SliceViews.placementLine(view)
	if placement then
		Kit.text({
			parent = hud.rewardLines,
			text = placement,
			size = Theme.size.bodyL,
			font = Theme.font.uiBold,
			color = C.moon200,
			order = 0,
		})
	end
	for index, line in SliceViews.rewardLines(view) do
		Kit.text({
			parent = hud.rewardLines,
			text = line,
			size = Theme.size.numericM,
			font = Theme.font.uiBold,
			color = if string.sub(line, 1, 1) == "+" then C.candle400 else C.bone300,
			wrap = true,
			order = index,
		})
	end
end

local function postMatch()
	local frame = newLayer("PostMatch")
	local _, card = Kit.card({
		parent = frame,
		size = UDim2.fromOffset(560, 260),
		position = UDim2.new(0.5, 0, 1, -60),
		anchor = Vector2.new(0.5, 1),
	})
	Kit.padding(card, 22)
	Kit.list(card, 12, false, Enum.HorizontalAlignment.Center)
	hud.countdown = Kit.text({
		parent = card,
		text = "",
		color = C.moon200,
		align = Enum.TextXAlignment.Center,
		order = 3,
	})
	if role == "Hub" then
		-- Same server: Play Next queues this Hub's next game and goes back to the plaza while it
		-- forms; Back to Hub is social again. Neither ever travels.
		local again = Kit.button({
			parent = card,
			text = "Play next",
			name = "PlayNext",
			kind = "primary",
			size = UDim2.fromOffset(300, 64),
			order = 1,
			onClick = function()
				local result = Session.request("casual.playAgain", {})
				if not result.ok then
					hud.countdown.Text = SliceViews.errorText(result.code)
				end
			end,
		})
		Kit.button({
			parent = card,
			text = "Back to Hub",
			name = "BackToHub",
			size = UDim2.fromOffset(300, 52),
			order = 2,
			onClick = function()
				local result = Session.request("hub.return", {})
				if not result.ok then
					hud.countdown.Text = SliceViews.errorText(result.code)
				end
			end,
		})
		Kit.focus(again.button)
	elseif role == "Match" then
		local again = Kit.button({
			parent = card,
			text = "Play again",
			kind = "primary",
			size = UDim2.fromOffset(300, 64),
			order = 1,
			onClick = function()
				local result = Session.request("casual.playAgain", {})
				if result.ok then
					TravelCard.show("Finding your next match…")
				else
					hud.countdown.Text = SliceViews.errorText(result.code)
				end
			end,
		})
		Kit.button({
			parent = card,
			text = "Back to Spookside",
			size = UDim2.fromOffset(300, 52),
			order = 2,
			onClick = function()
				local result = Session.request("hub.return", {})
				if result.ok then
					TravelCard.show("Back to Spookside…")
				else
					hud.countdown.Text = SliceViews.errorText(result.code)
				end
			end,
		})
		Kit.focus(again.button)
	else
		Kit.text({
			parent = card,
			text = "Nice haunting!",
			size = Theme.size.headingM,
			font = Theme.font.display,
			align = Enum.TextXAlignment.Center,
			order = 1,
		})
	end
end

local function updateCountdown()
	if not hud.countdown then
		return
	end
	if role == "Hub" then
		local at = Session.player:GetAttribute("CasualDecideBy")
		hud.countdown.Text = if typeof(at) == "number"
			then "Back to the Hub in " .. SliceViews.clock(at - Session.serverNow())
			else ""
	elseif role == "Match" then
		local at = returnsAt
		hud.countdown.Text = if at
			then "Back to Spookside in " .. SliceViews.clock(at - Session.serverNow())
			else ""
	else
		hud.countdown.Text = "Next match in "
			.. SliceViews.clock(closedSeenAt + NEXT_ROUND_SECONDS - os.clock())
	end
end

-- Phase routing --------------------------------------------------------------------------------

local function render()
	if not inRound() then
		clearLayer()
		gui.Enabled = false
		return
	end
	gui.Enabled = true
	local phase: any = folder:GetAttribute("Phase")
	if role == "Hub" and casualState() == "playing" then
		-- A join-in-progress player picks once (quick loadout), then plays; never the full loadout.
		local joined = Session.player:GetAttribute("CasualJoiner")
		local matchId = folder:GetAttribute("MatchId")
		if joined ~= nil and joined == matchId and quickShownFor ~= matchId then
			quickShownFor = matchId
			loadoutSelect(true)
			return
		end
	end
	if phase == "Waiting" then
		waiting()
	elseif phase == "Loadout" then
		loadoutSelect(false)
	elseif phase == "Live" then
		keepHud()
	elseif phase == "Ending" then
		clearLayer()
		local completion = folder:GetAttribute("Completion")
		local rows = Session.json(folder, "Scores") or {}
		local leader = rows[1]
		Kit.stamp(
			root,
			if completion == "scoreTarget" and leader
				then string.upper(nameOf(leader.u)) .. " WINS!"
				else "TIME!",
			C.candle400,
			1.2
		)
	elseif phase == "Podium" then
		podium()
	elseif phase == "Scoreboard" then
		scoreboard()
	elseif phase == "Rewards" then
		rewards()
	elseif phase == "Closed" then
		closedSeenAt = os.clock()
		postMatch()
	else
		clearLayer() -- Locked, Loading, Intro, Countdown, Outro: the cinematic layer owns these
	end
end

function MatchScreens.start(placeRole: string)
	role = placeRole
	local found = Session.matchState(60)
	if not found then
		return
	end
	folder = found
	gui = Kit.screen("SpooksideMatch", 20)
	root = Kit.root(gui)
	Kit.button({
		parent = root,
		text = "Settings",
		size = UDim2.fromOffset(130, 44),
		position = UDim2.new(1, -24, 0, 24),
		anchor = Vector2.new(1, 0),
		onClick = function()
			SettingsPanel.open()
		end,
	})
	folder:GetAttributeChangedSignal("Phase"):Connect(render)
	folder:GetAttributeChangedSignal("MatchId"):Connect(function()
		picked = nil
		render()
	end)
	Session.on("staging", function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.stage == "postMatch" and typeof(data.returnsAt) == "number" then
			returnsAt = data.returnsAt
		elseif data.stage == "quickLoadout" and folder:GetAttribute("Phase") == "Live" then
			loadoutSelect(true)
		end
	end)
	TravelCard.listen()
	render()
	local accumulator = 0
	local lastCasual = casualState()
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		-- Read, not awaited: the Hub moves this player in and out of its round (CasualState).
		local casual = casualState()
		if casual ~= lastCasual then
			lastCasual = casual
			render()
		end
		if not inRound() then
			return
		end
		local phase: any = folder:GetAttribute("Phase")
		if phase == "Waiting" and hud.count then
			local present = folder:GetAttribute("Present")
			hud.count.Text =
				string.format("%d here", if typeof(present) == "number" then present else 1)
		elseif phase == "Loadout" and hud.timer then
			hud.timer.Text = SliceViews.clock(phaseLeft())
			local body = Session.player.Character
			local monster = body and body:GetAttribute("mon")
			if hud.cards and typeof(monster) == "string" and monster ~= hud.shown then
				highlight(monster)
			end
			local ready, present = folder:GetAttribute("Ready"), folder:GetAttribute("Present")
			if hud.readyCount and typeof(ready) == "number" and typeof(present) == "number" then
				hud.readyCount.Text = string.format("Ready %d/%d", ready, present)
			end
		elseif phase == "Live" then
			local current = layer
			if current == nil or current.Parent == nil then
				-- No screen up during Live (a join-in-progress player's "Jump in" closed the quick
				-- loadout): bring the Keep HUD back.
				render()
			elseif hud.mine then
				hud.timer.Text = SliceViews.clock(phaseLeft())
				updateKeepHud()
			end
		elseif phase == "Rewards" then
			updateRewards()
		elseif phase == "Closed" then
			updateCountdown()
		end
	end)
end

return MatchScreens
