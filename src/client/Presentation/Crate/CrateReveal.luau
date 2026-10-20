--!strict
-- The physical crate reveal (docs/design/CRATE_REVEAL.md): the wardrobe trunk. When the server has
-- opened a crate (`store.openCrate` answered, the cosmetic is already granted and saved), the
-- screen is handed to a small 3D room: the camera approaches a crooked trunk, its wax seal cracks,
-- the padlock drops, the lid heaves open on its hinge, amber light swells and the cosmetic rises out
-- of it. Then the name, one plain label, the OWNED stamp, the duplicate-protection words and two
-- actions. Nothing says "purchase", "success", a rarity or a casino word: the trunk is the
-- announcement.
--
--   Data       UX/CrateRevealView: the beats and timings for each mode, the first-view rule, the
--              label, the disclosure lines, EQUIP / CLOSE, the kit contract.
--   Stage      Presentation/Crate/CrateStage: the room, in a ViewportFrame (the Blender CrateKit when
--              it is imported, the TEMP greybox from CrateTempKit until then).
--   Crates     UX/CrateTypes: `input.crateType` picks the crate on the stage (the wardrobe trunk by
--              default, the curio and monster trunks, the paper & ink and seasonal parcels): its
--              header, its latch and lid cues, its hinge and latch curves and the item's archetype.
--              Presentation only: the item, its label and the disclosure are the same for every crate.
--   This file  the overlay (name in house type, the label, the disclosure, the OWNED stamp, EQUIP and
--              CLOSE, SKIP), the schedule that runs the beats, input, teardown.
--
-- Hook (the Shop's CRATES tab): after `store.openCrate` answers ok,
--   CrateReveal.play(root, { itemId = data.ref, item = <catalog row>, odds = <odds shown>,
--     replay = data.replay, monsterId = <worn monster> }, { onClosed = refresh })
-- `parent` is the GuiObject to overlay (the Shop's root); nil makes the reveal its own screen.
--
-- Modes: full; Reduced Motion (no camera travel, no travel at all: the stage is put in its end state
-- and only short fades remain, ready in well under a second); a Skip, which jumps to the same end
-- state. Only the first view of an item plays (UX/CrateRevealView.plan); a repeat is skipped unless
-- `force`.
--
-- Input: the pointer, touch and the controller all work. While it runs, gameplay input is paused
-- (Kit.openModal); B / Esc skips to the end, then closes. Controller focus lands on SKIP first, then
-- on the primary action when the actions arrive.
--
-- Teardown: `close` (and the host leaving the tree) cancels the schedule, stops every tween, and
-- destroys the overlay, the modal and the room.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrateRevealView = require(Shared:WaitForChild("UX"):WaitForChild("CrateRevealView"))
local CrateTypes = require(Shared:WaitForChild("UX"):WaitForChild("CrateTypes"))
local SliceViews = require(Shared:WaitForChild("UX"):WaitForChild("SliceViews"))
local Presentation = script.Parent.Parent
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))
local PresentationSettings = require(Presentation:WaitForChild("PresentationSettings"))
local CrateIdentityShowcase = require(script.Parent:WaitForChild("CrateIdentityShowcase"))
local CrateItemPreview = require(script.Parent:WaitForChild("CrateItemPreview"))
local CrateStage = require(script.Parent:WaitForChild("CrateStage"))
local UI = Presentation.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Kit = require(UI:WaitForChild("Kit"))
local Session = require(UI:WaitForChild("Session"))
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink:WaitForChild("Controls"))
local Motion = require(Ink:WaitForChild("Motion"))
local Pieces = require(Ink:WaitForChild("Pieces"))
local Type = require(Ink:WaitForChild("Type"))

local CrateReveal = {}

CrateReveal.SCREEN = "SpooksideCrate"
CrateReveal.LAYER = 80 -- over toasts (70), under the Through the Gate wipe (90)
CrateReveal.MODAL = "crateReveal"
CrateReveal.HOST_ZINDEX = 60 -- an overlay inside a caller's frame sits above its own content

export type Options = {
	force: boolean?, -- play even if this item's reveal was already seen
	-- EQUIP: given the `store.equip` request, answers (ok, errorCode). Default: the server intent.
	equip: ((request: CrateRevealView.EquipRequest) -> (boolean, string?))?,
	onEquipped: (() -> ())?, -- after the equip was accepted (refresh the caller's own views)
	onClosed: (() -> ())?,
	-- The item's own 3D preview (a Model built under the given parent); the TEMP card otherwise.
	itemPreview: ((parent: Instance) -> Model?)?,
}

local memory = CrateRevealView.newMemory()
local active: { skip: () -> (), close: () -> () }? = nil

function CrateReveal.isPlaying(): boolean
	return memory.playing
end

-- Jumps the running reveal to its end state (the SKIP control, B during the sequence).
function CrateReveal.skip()
	local current = active
	if current then
		current.skip()
	end
end

-- Closes the running reveal.
function CrateReveal.close()
	local current = active
	if current then
		current.close()
	end
end

-- Forgets what was seen (tests, the Studio harness).
function CrateReveal.reset()
	memory = CrateRevealView.newMemory()
end

local function cue(name: string?)
	if name then
		AudioPlayer.play(name)
	end
end

local function defaultEquip(request: CrateRevealView.EquipRequest): (boolean, string?)
	local payload: { [string]: any } = { slot = request.slot, itemId = request.itemId }
	if request.monsterId then
		payload.monsterId = request.monsterId
	end
	local result = Session.request("store.equip", payload)
	return result.ok == true, result.code
end

-- Plays the reveal for `input.itemId`. Returns whether it started (false: no item, already seen, or
-- another reveal is on screen).
function CrateReveal.play(parent: Instance?, input: CrateRevealView.Input, opts: Options?): boolean
	local options: Options = opts or {}
	local result = CrateRevealView.result(input)
	local reducedCamera = PresentationSettings.get().ReducedCameraMotion
	local reduced = Kit.reducedMotion()
	local plan = CrateRevealView.plan(memory, result.itemId, reduced, options.force)
	if plan.action ~= "play" then
		return false
	end
	local mode: CrateRevealView.Mode = plan.mode or "full"
	local isFull = (mode :: string) == "full" -- (a plain string compare: the old solver narrows `mode`)
	CrateRevealView.begin(memory, result.itemId)

	local alive = true
	local token = 0 -- bumped to cancel every scheduled beat
	local actionsReady = false

	-- The host: an overlay inside the caller's frame, or this reveal's own screen.
	local gui: ScreenGui? = nil
	local host: GuiObject
	local root: GuiObject
	if parent ~= nil and parent:IsA("GuiObject") then
		local overlay = Instance.new("Frame")
		overlay.Name = "CrateReveal"
		overlay.BackgroundTransparency = 1
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.ZIndex = CrateReveal.HOST_ZINDEX
		overlay.Parent = parent
		host, root = overlay, overlay
	else
		local made = Kit.screen(CrateReveal.SCREEN, CrateReveal.LAYER)
		gui = made
		root = Kit.root(made)
		host = root
	end

	-- Layers: the dark under everything, the 3D stage, a letterbox over it, the cover for the
	-- hand-off, then the words.
	local dark = Kit.backdrop(root, 1)
	dark.ZIndex = 1
	local stageHolder = Instance.new("Frame")
	stageHolder.Name = "Stage"
	stageHolder.BackgroundTransparency = 1
	stageHolder.Size = UDim2.fromScale(1, 1)
	stageHolder.ZIndex = 2
	stageHolder.Visible = false
	stageHolder.Parent = root
	local compact = Kit.compact(root)
	-- What the item looks like on the stage (Presentation/Crate/CrateItemPreview.plan): a monster
	-- in its skin or doing the emote (or its idle, honestly labelled), or the real identity
	-- treatment at readable size. The caller may hand its own builder instead.
	local item = input.item
	local previewInput: CrateItemPreview.Input = {
		itemId = result.itemId,
		kind = if item then item.kind else nil,
		monsterId = (if item then item.monsterId else nil) or input.monsterId,
		reduced = Kit.reducedMotion(),
	}
	local itemPlan = CrateItemPreview.plan(previewInput)
	local showcase: CrateIdentityShowcase.Showcase? = nil
	if options.itemPreview == nil and itemPlan.mode == "identity" and item then
		showcase = CrateIdentityShowcase.new({
			parent = root,
			zIndex = 6,
			reduced = mode == "reduced",
			compact = compact,
			item = {
				itemId = result.itemId,
				kind = item.kind :: string,
				name = item.displayName,
				previewRef = item.previewRef,
				monsterId = item.monsterId,
			},
		})
	end
	local stage = CrateStage.new({
		parent = stageHolder,
		reduced = mode == "reduced",
		flash = Motion.flashAllowed(),
		cameraMotion = isFull and not reducedCamera,
		compact = compact,
		zIndex = 2,
		itemPreview = options.itemPreview or CrateItemPreview.builder(previewInput),
		itemHidden = showcase ~= nil,
		crateType = input.crateType,
		itemKind = if item then item.kind else nil,
	})
	local previewNote: string? = if options.itemPreview == nil then itemPlan.note else nil
	-- The crate really on the stage (its own model, or the wardrobe trunk standing in for it).
	local crate = CrateTypes.get(if stage then stage.crateType else input.crateType)

	local function shade(name: string, anchorY: number)
		local band = Instance.new("Frame")
		band.Name = name
		band.BackgroundColor3 = Theme.palette.deepMoon
		band.BorderSizePixel = 0
		band.AnchorPoint = Vector2.new(0.5, anchorY)
		band.Position = UDim2.fromScale(0.5, anchorY)
		band.Size = UDim2.fromScale(1, 0.34)
		band.ZIndex = 4
		band.Visible = false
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

	-- The header: where the player is (a small kicker top-left).
	local header = Type.label({
		parent = root,
		text = crate.title,
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromOffset(520, 34),
		position = UDim2.fromOffset(40, 36),
		name = "Header",
		shadow = true,
	})
	header.ZIndex = 8
	header.TextTransparency = 1

	-- The words: the item's name, its one label, and the disclosure (plain text on this screen).
	local words = Instance.new("CanvasGroup")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.AnchorPoint = Vector2.new(0.5, 1)
	words.Position = UDim2.fromScale(0.5, 0.8)
	words.Size = UDim2.fromOffset(900, 270)
	words.GroupTransparency = 1
	words.ZIndex = 8
	words:SetAttribute("Label", result.label)
	words.Parent = root
	local nameLabel = Type.label({
		parent = words,
		text = result.name,
		role = Theme.type.display,
		size = 84,
		scaled = true,
		color = Theme.palette.candleBright,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 100),
		position = UDim2.fromOffset(0, 0),
		name = "Name",
		shadow = true,
	})
	nameLabel.ZIndex = 8
	local kindLabel = Type.label({
		parent = words,
		text = result.label,
		role = Theme.type.screen,
		size = 30,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 44),
		position = UDim2.fromOffset(0, 108),
		name = "Label",
		shadow = true,
	})
	kindLabel.ZIndex = 8
	local disclosureLabel = Type.label({
		parent = words,
		text = table.concat(result.disclosure, " "),
		role = Theme.type.caption,
		size = 20,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		wrap = true,
		box = UDim2.fromOffset(760, 60),
		position = UDim2.fromOffset(70, 158),
		name = "Disclosure",
		shadow = true,
	})
	disclosureLabel.ZIndex = 8
	-- The honest note about the preview ("this animation is not in the build yet": the monster
	-- stands in its idle pose). Nothing is faked; the words say what is on the stage.
	local noteLabel = Type.label({
		parent = words,
		text = previewNote or "",
		role = Theme.type.caption,
		size = 18,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		wrap = true,
		box = UDim2.fromOffset(760, 30),
		position = UDim2.fromOffset(70, 222),
		name = "PreviewNote",
		shadow = true,
	})
	noteLabel.ZIndex = 8
	noteLabel.Visible = previewNote ~= nil

	-- The OWNED stamp: pressed on beside the name, crooked, and it stays.
	local stampHolder = Instance.new("Frame")
	stampHolder.Name = "StampHolder"
	stampHolder.BackgroundTransparency = 1
	stampHolder.AnchorPoint = Vector2.new(1, 1)
	stampHolder.Position = UDim2.fromScale(0.94, 0.64)
	stampHolder.Size = UDim2.fromOffset(360, 110)
	stampHolder.ZIndex = 9
	stampHolder.Parent = root

	-- The actions.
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
	local equipped = result.equipped
	local canEquip = result.equip ~= nil
	local actionList = CrateRevealView.actions(canEquip, equipped)
	local primary: Controls.Button
	local closeButton: Controls.Button?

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
		local request = result.equip
		if not canEquip or equipped or equipping or request == nil then
			if not canEquip then
				close()
			end
			return
		end
		equipping = true
		local run: (CrateRevealView.EquipRequest) -> (boolean, string?) = options.equip
			or defaultEquip
		local ok, code = run(request)
		equipping = false
		if not alive then
			return
		end
		if ok then
			equipped = true
			local worn = CrateRevealView.actions(true, true)[1]
			primary.setText(worn.label)
			primary.setEnabled(false)
			Pieces.toast(root, "success", result.name .. " equipped")
			local after = options.onEquipped
			if after then
				after()
			end
		else
			Pieces.toast(root, "error", SliceViews.errorText(code or "UNKNOWN"))
		end
	end

	primary = Controls.button({
		parent = actionsGroup,
		text = actionList[1].label,
		style = "candle",
		size = UDim2.fromOffset(300, 64),
		order = 1,
		glyph = "confirm",
		name = "Primary",
		onClick = if canEquip then onPrimary else close,
	})
	primary.setEnabled(actionList[1].enabled)
	if actionList[2] then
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
	end

	-- SKIP: on screen until the actions arrive (a quiet control in the top corner).
	local skipButton = Controls.button({
		parent = root,
		text = CrateRevealView.SKIP_LABEL,
		style = "quiet",
		size = UDim2.fromOffset(150, 48),
		position = UDim2.new(1, -24, 0, 24),
		anchor = Vector2.new(1, 0),
		small = true,
		name = "Skip",
		onClick = function()
			CrateReveal.skip()
		end,
	})
	skipButton.holder.ZIndex = 12

	-- Phone: smaller words and buttons, the words higher so the thumbs clear them.
	Kit.whenCompact(root, host, function(isCompact: boolean)
		words.Size = if isCompact then UDim2.fromOffset(620, 230) else UDim2.fromOffset(900, 270)
		words.Position = if isCompact then UDim2.fromScale(0.5, 0.74) else UDim2.fromScale(0.5, 0.8)
		nameLabel.Size = if isCompact then UDim2.fromOffset(620, 64) else UDim2.fromOffset(900, 100)
		kindLabel.Position = if isCompact then UDim2.fromOffset(0, 70) else UDim2.fromOffset(0, 108)
		kindLabel.Size = if isCompact then UDim2.fromOffset(620, 34) else UDim2.fromOffset(900, 44)
		disclosureLabel.Position = if isCompact
			then UDim2.fromOffset(20, 110)
			else UDim2.fromOffset(70, 158)
		disclosureLabel.Size = if isCompact
			then UDim2.fromOffset(580, 56)
			else UDim2.fromOffset(760, 60)
		noteLabel.Position = if isCompact
			then UDim2.fromOffset(20, 170)
			else UDim2.fromOffset(70, 222)
		noteLabel.Size = if isCompact then UDim2.fromOffset(580, 28) else UDim2.fromOffset(760, 30)
		if showcase then
			showcase.setCompact(isCompact)
		end
		-- Phone (Studio iPhone review): at 0.97 the stamp's word ran off the right edge.
		stampHolder.Position = if isCompact
			then UDim2.fromScale(0.9, 0.42)
			else UDim2.fromScale(0.94, 0.64)
		stampHolder.Size = if isCompact
			then UDim2.fromOffset(200, 68)
			else UDim2.fromOffset(360, 110)
		actionsGroup.Size = if isCompact
			then UDim2.fromOffset(460, 56)
			else UDim2.fromOffset(600, 72)
		actionsGroup.Position = if isCompact
			then UDim2.fromScale(0.5, 0.94)
			else UDim2.fromScale(0.5, 0.95)
		primary.holder.Size = if isCompact
			then UDim2.fromOffset(240, 52)
			else UDim2.fromOffset(300, 64)
		local closeBtn = closeButton
		if closeBtn then
			closeBtn.holder.Size = if isCompact
				then UDim2.fromOffset(160, 48)
				else UDim2.fromOffset(200, 56)
		end
		if stage then
			stage.setCompact(isCompact)
		end
	end)

	-- The moments ------------------------------------------------------------------------------

	local function showWords(seconds: number)
		Motion.fade(words, { GroupTransparency = 0 }, seconds)
	end

	local stamped = false
	local function showStamp()
		if stamped then
			return
		end
		stamped = true
		-- Kit.stamp fades itself after `seconds`; the reveal's stamp stays until it closes.
		local label = Kit.stamp(stampHolder, result.stamp, Theme.palette.candleBright, 3600)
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
		if showcase then
			showcase.final()
		end
		cover.BackgroundTransparency = 1
		dark.BackgroundTransparency = 0
		revealRoom()
		header.TextTransparency = 0
		words.GroupTransparency = 0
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
		local beats = CrateTypes.timeline(crate, mode)
		local stageNow = stage
		for _, beat in beats do
			local id = beat.id
			if id == "approach" then
				if isFull then
					-- The UI behind goes dark, then the room appears out of the dark.
					Motion.fade(dark, { BackgroundTransparency = 0 }, 0.3)
					at(0.3, function()
						cover.BackgroundTransparency = 0
						revealRoom()
						Motion.fade(cover, { BackgroundTransparency = 1 }, beat.seconds)
						Motion.fade(header, { TextTransparency = 0 }, beat.seconds)
						if stageNow then
							stageNow.approach(beat.seconds + 0.3)
						end
					end)
				else
					Motion.fade(header, { TextTransparency = 0 }, beat.seconds)
				end
			elseif id == "sealCrack" and isFull then
				at(beat.at + 0.3, function()
					cue(beat.cue)
					if stageNow then
						stageNow.crackSeal(beat.seconds)
					end
				end)
			elseif id == "lockDrop" and isFull then
				at(beat.at + 0.3, function()
					cue(beat.cue)
					if stageNow then
						stageNow.releaseLatch(beat.seconds)
					end
				end)
			elseif id == "lidHeave" and isFull then
				at(beat.at + 0.3, function()
					cue(beat.cue)
					if stageNow then
						stageNow.heaveLid(beat.seconds)
					end
				end)
			elseif id == "glow" and isFull then
				at(beat.at + 0.3, function()
					cue(beat.cue)
					if stageNow then
						stageNow.swellGlow(beat.seconds)
					end
				end)
			elseif id == "stageCut" and isFull then
				-- A held breath between the lid and the item (silent: no cue is authored).
				at(beat.at + 0.3, function()
					cue(beat.cue)
					if stageNow then
						stageNow.stageCut(beat.seconds)
					end
				end)
			elseif id == "itemRises" and isFull then
				at(beat.at + 0.3, function()
					cue(beat.cue)
					if stageNow then
						stageNow.riseItem(beat.seconds)
					end
					if showcase then
						showcase.show(beat.seconds)
					end
				end)
			elseif id == "name" then
				at(beat.at + (if isFull then 0.3 else 0), function()
					cue(beat.cue)
					showWords(beat.seconds)
					if showcase and isFull then
						showcase.placement(beat.seconds + 0.2)
					end
				end)
			elseif id == "ownedStamp" then
				at(beat.at + (if isFull then 0.3 else 0), showStamp)
			elseif id == "actions" then
				at(beat.at + (if isFull then 0.3 else 0), function()
					cue(beat.cue)
					showActions(beat.seconds)
				end)
			end
		end
	end

	-- Teardown: everything the reveal made, once (also when the host is destroyed from outside).
	teardown = function()
		if not alive then
			return
		end
		alive = false
		token += 1
		Kit.closeModal(CrateReveal.MODAL)
		if showcase then
			showcase.destroy()
		end
		if stage then
			stage.destroy()
		end
		active = nil
		CrateRevealView.finish(memory)
		if host.Parent then
			if gui then
				gui:Destroy()
			else
				host:Destroy()
			end
		end
		if
			GuiService.SelectedObject ~= nil and not GuiService.SelectedObject:IsDescendantOf(game)
		then
			GuiService.SelectedObject = nil
		end
	end
	host.Destroying:Connect(function()
		if alive then
			closing = true
			teardown()
		end
	end)
	host.AncestryChanged:Connect(function()
		if alive and not host:IsDescendantOf(game) then
			closing = true
			teardown()
		end
	end)

	active = {
		skip = function()
			if not CrateRevealView.canSkip(actionsReady) then
				return
			end
			finalState()
		end,
		close = close,
	}
	Kit.openModal(CrateReveal.MODAL, function()
		if actionsReady then
			close()
		else
			finalState()
		end
	end, root)

	if mode == "reduced" then
		-- No travel: the open trunk is in its end state, faded in over the screen.
		if stage then
			stage.final()
		end
		if showcase then
			showcase.final()
		end
		revealRoom()
		Motion.fade(dark, { BackgroundTransparency = 0 }, CrateRevealView.REDUCED_FADE)
	end
	Kit.focus(skipButton.button)
	schedule()
	return true
end

return CrateReveal
