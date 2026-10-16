--!strict
-- The physical monster unlock reveal (docs/art/vampire/vampire-production.md, "Unlock reveal").
-- When the server confirms that a monster is the player's (the `store.monsterUnlocked` push, or
-- the Shop calling `play` after its own purchase), the screen is handed to a small 3D room: the
-- camera takes over, a lock lets go, candles wake one by one, a heavy door opens on light, a
-- backlit silhouette steps into it, the camera pushes in, and the monster plays one trait of its
-- own. Then the title, the OWNED stamp and two actions. Nothing says "purchase" or "successful":
-- the door is the announcement.
--
--   Data       UX/MonsterUnlockView: one profile per monster (shared structure; the Vampire's own
--              values), the timeline for each mode, the first-view rule, the two actions.
--   Stage      Presentation/Unlock/UnlockStage: the room, in a ViewportFrame.
--   This file  the overlay (title in house lettering, the OWNED stamp, EQUIP / VIEW IN LOCKER and
--              CLOSE, SKIP), the schedule that runs the beats, input, teardown.
--
-- Modes: full; Reduced Motion (no camera travel, no travel at all: the stage is put in its end
-- state and only short fades remain); a Skip, which jumps to the same end state. Only the first
-- view of a monster plays (UX/MonsterUnlockView.plan); a repeat is skipped unless `force`.
--
-- Input: the pointer, touch and the controller all work. While it runs, gameplay input is paused
-- (Kit.openModal); B / Esc skips to the end, then closes. Controller focus lands on the primary
-- action when the actions arrive.
--
-- Teardown: `close` (and the viewport/gui leaving the tree) cancels the schedule, stops every
-- tween, animation track and the modal, and destroys the gui and the room.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local MonsterUnlockView = require(Shared:WaitForChild("UX"):WaitForChild("MonsterUnlockView"))
local SliceViews = require(Shared:WaitForChild("UX"):WaitForChild("SliceViews"))
local Presentation = script.Parent.Parent
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))
local PresentationSettings = require(Presentation:WaitForChild("PresentationSettings"))
local UnlockStage = require(script.Parent:WaitForChild("UnlockStage"))
local UI = Presentation.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Kit = require(UI:WaitForChild("Kit"))
local Session = require(UI:WaitForChild("Session"))
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink:WaitForChild("Controls"))
local Motion = require(Ink:WaitForChild("Motion"))
local Pieces = require(Ink:WaitForChild("Pieces"))
local Type = require(Ink:WaitForChild("Type"))

local MonsterUnlockReveal = {}

MonsterUnlockReveal.SCREEN = "SpooksideUnlock"
MonsterUnlockReveal.LAYER = 80 -- over toasts (70), under the Through the Gate wipe (90)
MonsterUnlockReveal.MODAL = "monsterUnlock"

export type Options = {
	force: boolean?, -- play even if this monster's reveal was already seen
	equipped: boolean?, -- the monster is already worn: the primary action is VIEW IN LOCKER
	onViewLocker: (() -> ())?, -- default: open the Hub Locker on this monster
	onEquipped: (() -> ())?, -- after loadout.save succeeded (refresh the caller's own views)
	onClosed: (() -> ())?,
}

local memory = MonsterUnlockView.newMemory()
local active: { skip: () -> (), close: () -> () }? = nil

function MonsterUnlockReveal.isPlaying(): boolean
	return memory.playing
end

-- Jumps the running reveal to its end state (the SKIP control, B during the sequence).
function MonsterUnlockReveal.skip()
	local current = active
	if current then
		current.skip()
	end
end

-- Closes the running reveal.
function MonsterUnlockReveal.close()
	local current = active
	if current then
		current.close()
	end
end

-- Forgets what was seen (tests, the Studio harness).
function MonsterUnlockReveal.reset()
	memory = MonsterUnlockView.newMemory()
end

local function cue(name: string?)
	if name then
		AudioPlayer.play(name)
	end
end

local function openLocker(monsterId: string)
	local ok, Books = pcall(function(): any
		return require(UI:WaitForChild("Screens"):WaitForChild("Hub"):WaitForChild("Books"))
	end)
	if ok and Books and typeof(Books.open) == "function" then
		Books.open("locker", monsterId)
	end
end

-- Plays the reveal for `monsterId`. Returns whether it started (false: unknown monster, already
-- seen, or another reveal is on screen).
function MonsterUnlockReveal.play(monsterId: string, opts: Options?): boolean
	local options: Options = opts or {}
	local profile = MonsterUnlockView.profile(monsterId)
	local def = MonsterCatalog.get(monsterId)
	if not profile or not def then
		return false
	end
	local reducedCamera = PresentationSettings.get().ReducedCameraMotion
	local reduced = Kit.reducedMotion()
	local plan = MonsterUnlockView.plan(memory, monsterId, reduced, options.force)
	if plan.action ~= "play" then
		return false
	end
	local mode: MonsterUnlockView.Mode = plan.mode or "full"
	MonsterUnlockView.begin(memory, monsterId)

	local alive = true
	local token = 0 -- bumped to cancel every scheduled beat
	local actionsReady = false
	local gui = Kit.screen(MonsterUnlockReveal.SCREEN, MonsterUnlockReveal.LAYER)
	local root = Kit.root(gui)

	-- Layers of the screen: the dark under everything, the 3D stage, a vignette over it, the
	-- cover for the hand-off, then the words.
	local dark = Kit.backdrop(root, 1) -- fades in over the Hub, then the room is shown
	dark.ZIndex = 1
	local stageHolder = Instance.new("Frame")
	stageHolder.Name = "Stage"
	stageHolder.BackgroundTransparency = 1
	stageHolder.Size = UDim2.fromScale(1, 1)
	stageHolder.ZIndex = 2
	stageHolder.Visible = false
	stageHolder.Parent = root
	local stage = UnlockStage.new({
		parent = stageHolder,
		profile = profile,
		reduced = mode == "reduced",
		flash = Motion.flashAllowed(),
		cameraMotion = mode == "full" and not reducedCamera,
		zIndex = 2,
	})

	-- Foreground: a letterbox of shadow top and bottom (it also keeps the words readable).
	local function shade(name: string, anchorY: number)
		local band = Instance.new("Frame")
		band.Name = name
		band.BackgroundColor3 = Theme.palette.deepMoon
		band.BorderSizePixel = 0
		band.AnchorPoint = Vector2.new(0.5, anchorY)
		band.Position = UDim2.fromScale(0.5, anchorY)
		band.Size = UDim2.fromScale(1, 0.34)
		band.ZIndex = 4
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = if anchorY == 0 then 90 else -90
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = band
		band.Parent = root
		return band
	end
	local shades = { shade("ShadeTop", 0), shade("ShadeBottom", 1) }
	for _, band in shades do
		band.Visible = false
	end
	-- The room appears (after the dark has covered the Hub).
	local function revealRoom()
		stageHolder.Visible = true
		for _, band in shades do
			band.Visible = true
		end
	end

	local cover = Instance.new("Frame")
	cover.Name = "Cover"
	cover.BackgroundColor3 = Theme.palette.deepMoon
	cover.BorderSizePixel = 0
	cover.Size = UDim2.new(1, 800, 1, 800)
	cover.AnchorPoint = Vector2.new(0.5, 0.5)
	cover.Position = UDim2.fromScale(0.5, 0.5)
	cover.BackgroundTransparency = 1
	cover.ZIndex = 20
	cover.Parent = root

	-- The title: the name in house lettering (the uploaded image when one is drawn, else the TEMP
	-- display face), the epithet under it.
	local titleGroup = Instance.new("CanvasGroup")
	titleGroup.Name = "Title"
	titleGroup.BackgroundTransparency = 1
	titleGroup.AnchorPoint = Vector2.new(0, 1)
	titleGroup.Position = UDim2.fromScale(0.06, 0.8)
	titleGroup.Size = UDim2.fromOffset(900, 170)
	titleGroup.GroupTransparency = 1
	titleGroup.ZIndex = 8
	titleGroup:SetAttribute("Title", profile.title)
	titleGroup.Parent = root
	local nameBox = UDim2.fromOffset(900, 100)
	local nameLabel = Type.lettering(profile.lettering or "", {
		parent = titleGroup,
		text = profile.name,
		role = Theme.type.display,
		color = Theme.palette.candleBright,
		box = nameBox,
		position = UDim2.fromOffset(0, 0),
		name = "Name",
		shadow = true,
	})
	nameLabel.ZIndex = 8
	local epithetLabel = Type.label({
		parent = titleGroup,
		text = "· " .. profile.epithet,
		role = Theme.type.screen,
		size = 30,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromOffset(900, 44),
		position = UDim2.fromOffset(6, 108),
		name = "Epithet",
		shadow = true,
	})
	epithetLabel.ZIndex = 8

	-- The OWNED stamp: pressed on beside the title, crooked, and it stays.
	local stampHolder = Instance.new("Frame")
	stampHolder.Name = "StampHolder"
	stampHolder.BackgroundTransparency = 1
	stampHolder.AnchorPoint = Vector2.new(1, 1)
	stampHolder.Position = UDim2.fromScale(0.94, 0.74)
	stampHolder.Size = UDim2.fromOffset(360, 110)
	stampHolder.ZIndex = 9
	stampHolder.Parent = root

	-- The two actions.
	local actionsGroup = Instance.new("CanvasGroup")
	actionsGroup.Name = "Actions"
	actionsGroup.BackgroundTransparency = 1
	actionsGroup.AnchorPoint = Vector2.new(0.5, 1)
	actionsGroup.Position = UDim2.fromScale(0.5, 0.95)
	actionsGroup.Size = UDim2.fromOffset(600, 72)
	actionsGroup.GroupTransparency = 1
	actionsGroup.Visible = false
	actionsGroup.ZIndex = 10
	actionsGroup.Parent = root
	Kit.list(actionsGroup, 20, true, Enum.HorizontalAlignment.Center)

	local teardown: () -> ()
	local closing = false
	local equipping = false
	local primaryMode = MonsterUnlockView.actions(options.equipped == true)[1].id
	local primary: Controls.Button
	local closeButton: Controls.Button

	local function close()
		if closing then
			return
		end
		closing = true
		teardown()
		local done = options.onClosed
		if done then
			done()
		end
	end

	local function onPrimary()
		if primaryMode == "locker" then
			close()
			local custom = options.onViewLocker
			if custom then
				custom()
			else
				openLocker(monsterId)
			end
			return
		end
		if equipping then
			return
		end
		equipping = true
		local result = Session.request("loadout.save", {
			monster = def.id,
			attack = def.starterAttack or "",
			skin = def.defaultSkin or "",
		})
		equipping = false
		if not alive then
			return
		end
		if result.ok then
			primaryMode = "locker"
			primary.setText(MonsterUnlockView.actions(true)[1].label)
			Pieces.toast(root, "success", def.displayName .. " equipped")
			local after = options.onEquipped
			if after then
				after()
			end
		else
			Pieces.toast(root, "error", SliceViews.errorText(result.code))
		end
	end

	local actionList = MonsterUnlockView.actions(options.equipped == true)
	primary = Controls.button({
		parent = actionsGroup,
		text = actionList[1].label,
		style = "candle",
		size = UDim2.fromOffset(300, 64),
		order = 1,
		glyph = "confirm",
		name = "Primary",
		onClick = onPrimary,
	})
	closeButton = Controls.button({
		parent = actionsGroup,
		text = actionList[2].label,
		style = "paper",
		size = UDim2.fromOffset(200, 56),
		order = 2,
		glyph = "back",
		name = "Close",
		onClick = close,
	})

	-- SKIP: always on screen until the actions arrive (a quiet control in the top corner).
	local skipButton = Controls.button({
		parent = root,
		text = MonsterUnlockView.SKIP_LABEL,
		style = "quiet",
		size = UDim2.fromOffset(150, 48),
		position = UDim2.new(1, -24, 0, 24),
		anchor = Vector2.new(1, 0),
		small = true,
		name = "Skip",
		onClick = function()
			MonsterUnlockReveal.skip()
		end,
	})
	skipButton.holder.ZIndex = 12

	-- Phone: smaller words and buttons, the title higher so it clears the thumbs.
	Kit.whenCompact(root, gui, function(compact: boolean)
		titleGroup.Size = if compact then UDim2.fromOffset(560, 110) else UDim2.fromOffset(900, 170)
		titleGroup.Position = if compact
			then UDim2.fromScale(0.04, 0.7)
			else UDim2.fromScale(0.06, 0.8)
		nameLabel.Size = if compact then UDim2.fromOffset(560, 62) else nameBox
		epithetLabel.Position = if compact
			then UDim2.fromOffset(4, 66)
			else UDim2.fromOffset(6, 108)
		epithetLabel.Size = if compact then UDim2.fromOffset(560, 32) else UDim2.fromOffset(900, 44)
		-- Phone (Studio iPhone review): the stamp's word overran the right edge at 0.97.
		stampHolder.Position = if compact
			then UDim2.fromScale(0.9, 0.62)
			else UDim2.fromScale(0.94, 0.74)
		stampHolder.Size = if compact then UDim2.fromOffset(200, 68) else UDim2.fromOffset(360, 110)
		actionsGroup.Size = if compact then UDim2.fromOffset(460, 56) else UDim2.fromOffset(600, 72)
		primary.holder.Size = if compact
			then UDim2.fromOffset(240, 52)
			else UDim2.fromOffset(300, 64)
		closeButton.holder.Size = if compact
			then UDim2.fromOffset(160, 48)
			else UDim2.fromOffset(200, 56)
		actionsGroup.Position = if compact
			then UDim2.fromScale(0.5, 0.94)
			else UDim2.fromScale(0.5, 0.95)
	end)

	-- The moments ------------------------------------------------------------------------------

	local function showTitle(seconds: number)
		Motion.fade(titleGroup, { GroupTransparency = 0 }, seconds)
	end

	local stamped = false
	local function showStamp()
		if stamped then
			return
		end
		stamped = true
		-- Kit.stamp fades itself after `seconds`; the reveal's stamp stays until it closes.
		local label = Kit.stamp(stampHolder, "OWNED", Theme.palette.candleBright, 3600)
		label.Rotation = -5
	end

	local function showActions(seconds: number)
		if actionsReady then
			return
		end
		actionsReady = true
		skipButton.holder.Visible = false
		actionsGroup.Visible = true
		Motion.fade(actionsGroup, { GroupTransparency = 0 }, seconds)
		task.defer(function()
			if alive then
				Kit.focus(primary.button)
			end
		end)
	end

	-- The end state, at once (Reduced Motion's path, and SKIP).
	local function finalState()
		token += 1
		if stage then
			stage.final()
		end
		cover.BackgroundTransparency = 1
		dark.BackgroundTransparency = 0
		revealRoom()
		titleGroup.GroupTransparency = 0
		showStamp()
		showActions(0)
	end

	local function at(seconds: number, fn: () -> ())
		local mine = token
		task.delay(seconds, function()
			if alive and mine == token then
				fn()
			end
		end)
	end

	local function schedule()
		local beats = MonsterUnlockView.timeline(profile, mode)
		local stageNow = stage
		for _, beat in beats do
			local id = beat.id
			if id == "handoff" then
				if mode == "full" then
					-- The Hub UI behind goes dark, then the room appears out of the dark.
					Motion.fade(dark, { BackgroundTransparency = 0 }, 0.3)
					at(0.3, function()
						cover.BackgroundTransparency = 0
						revealRoom()
						Motion.fade(cover, { BackgroundTransparency = 1 }, beat.seconds)
					end)
				end
			elseif id == "lockRelease" and mode == "full" then
				at(beat.at, function()
					cue(beat.cue)
					if stageNow then
						stageNow.releaseLock(beat.seconds)
					end
				end)
			elseif id == "candlesWake" and mode == "full" then
				for index = 1, profile.candles.count do
					at(beat.at + (index - 1) * profile.candles.interval, function()
						cue(beat.cue)
						if stageNow then
							stageNow.wakeCandle(index, 0.45)
						end
					end)
				end
			elseif id == "doorOpen" and mode == "full" then
				at(beat.at, function()
					cue(beat.cue)
					if stageNow then
						stageNow.openDoor(beat.seconds)
						stageNow.leak(beat.seconds)
					end
				end)
			elseif id == "silhouette" and mode == "full" then
				at(beat.at, function()
					cue(beat.cue)
					if stageNow then
						stageNow.enterFigure(
							profile.personality.entrance.seconds
								+ profile.personality.sleepyHold * 0.5
						)
					end
				end)
			elseif id == "cameraPush" and mode == "full" then
				at(beat.at, function()
					if stageNow then
						stageNow.pushCamera(profile.camera.pushSeconds)
					end
				end)
			elseif id == "personality" and mode == "full" then
				at(beat.at, function()
					if stageNow then
						stageNow.lightUp(1.4)
					end
				end)
				at(beat.at + profile.personality.flick.at, function()
					cue(MonsterUnlockView.CUES.flourish)
					if stageNow then
						stageNow.flourish()
						stageNow.batsStir(profile.personality.bats.seconds)
						stageNow.candlesLean(profile.personality.candleLean.seconds)
					end
				end)
			elseif id == "title" then
				at(beat.at, function()
					cue(beat.cue)
					showTitle(beat.seconds)
				end)
			elseif id == "ownedStamp" then
				at(beat.at, showStamp)
			elseif id == "actions" then
				at(beat.at, function()
					cue(beat.cue)
					showActions(beat.seconds)
				end)
			end
		end
	end

	-- Teardown: everything the reveal made, once (also when the gui is destroyed from outside).
	teardown = function()
		if not alive then
			return
		end
		alive = false
		token += 1
		Kit.closeModal(MonsterUnlockReveal.MODAL)
		if stage then
			stage.destroy()
		end
		active = nil
		MonsterUnlockView.finish(memory)
		if gui.Parent then
			gui:Destroy()
		end
		if
			GuiService.SelectedObject ~= nil and not GuiService.SelectedObject:IsDescendantOf(game)
		then
			GuiService.SelectedObject = nil
		end
	end
	gui.Destroying:Connect(function()
		if alive then
			closing = true
			teardown()
		end
	end)

	active = {
		skip = function()
			if actionsReady then
				return
			end
			finalState()
		end,
		close = close,
	}
	Kit.openModal(MonsterUnlockReveal.MODAL, function()
		if actionsReady then
			close()
		else
			finalState()
		end
	end, root)

	if mode == "reduced" then
		-- No travel: the room is in its end state, faded in over the Hub.
		if stage then
			stage.final()
		end
		revealRoom()
		Motion.fade(dark, { BackgroundTransparency = 0 }, MonsterUnlockView.REDUCED_FADE)
	end
	Kit.focus(skipButton.button)
	schedule()
	return true
end

return MonsterUnlockReveal
