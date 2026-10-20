--!strict
-- The client's current UI route (UX/UiRoute decides, from server facts only): this place's role,
-- this player's CasualState on a Hub, MatchState.Phase, plus the two local presentation choices
-- (monster select tucked away, a Top 3 skipped ahead). The Hub chrome and the match screens both
-- follow it, so they are never up together. Event-driven: attribute changes, no polling.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiRoute =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("UiRoute"))
local Session = require(script.Parent.Session)

local Router = {}

local role = ""
local folder: Folder? = nil
local selectHidden = false
local skippedTo: UiRoute.MatchView? = nil
local quickShownFor: string? = nil
local quickPending = false -- a Match server's staging push asked for the quick select
local listeners: { (UiRoute.Route, UiRoute.Facts) -> () } = {}
local last = ""

local function attr(target: Instance?, name: string): any
	return if target then target:GetAttribute(name) else nil
end

function Router.facts(): UiRoute.Facts
	local casual = Session.player:GetAttribute("CasualState")
	local phase = attr(folder, "Phase")
	local matchId = attr(folder, "MatchId")
	local joiner = Session.player:GetAttribute("CasualJoiner")
	local quick = false
	local social = UiRoute.socialHost(role) -- the Hub and THE YARD
	if social and casual == "playing" and joiner ~= nil and joiner == matchId then
		quick = quickShownFor ~= matchId
	elseif not social then
		quick = quickPending
	end
	return {
		role = role,
		casual = if typeof(casual) == "string" then casual else nil,
		phase = if typeof(phase) == "string" then phase else nil,
		quickLoadout = quick,
		selectHidden = selectHidden,
		skippedTo = skippedTo,
		spectating = Session.player:GetAttribute("Spectating") == true,
	}
end

function Router.route(): UiRoute.Route
	return UiRoute.route(Router.facts())
end

local function key(route: UiRoute.Route, facts: UiRoute.Facts): string
	return table.concat({
		tostring(route.hubChrome),
		route.match,
		tostring(facts.phase),
		tostring(facts.casual),
		tostring(facts.spectating),
		tostring(attr(folder, "MatchId")),
	}, "|")
end

-- Re-evaluates the route and tells every listener when it changed.
function Router.update(force: boolean?)
	local facts = Router.facts()
	local route = UiRoute.route(facts)
	local now = key(route, facts)
	if now == last and not force then
		return
	end
	last = now
	for _, listener in listeners do
		task.spawn(listener, route, facts)
	end
end

-- Calls `fn(route, facts)` now and on every change.
function Router.watch(fn: (UiRoute.Route, UiRoute.Facts) -> ())
	table.insert(listeners, fn)
	task.spawn(fn, Router.route(), Router.facts())
end

function Router.matchFolder(): Folder?
	return folder
end

-- Monster select tucked away (Back) or reopened (the ticket's READY), before the lock only.
function Router.setSelectHidden(hidden: boolean)
	selectHidden = hidden
	Router.update()
end

function Router.selectHidden(): boolean
	return selectHidden
end

-- The join-in-progress pick was made (or skipped): the quick select does not come back this round.
function Router.quickDone()
	quickShownFor = attr(folder, "MatchId")
	quickPending = false
	Router.update()
end

-- A Match server admitted this player after the lock (its staging push): pick once, then play.
function Router.requestQuick()
	quickPending = true
	Router.update()
end

-- A results screen skipped ahead locally (never past the server's Closed).
function Router.skipTo(view: UiRoute.MatchView?)
	skippedTo = view
	Router.update()
end

function Router.start(placeRole: string)
	role = placeRole
	local function onRound()
		-- A new round: local choices reset.
		selectHidden = false
		skippedTo = nil
		quickPending = false
		Router.update()
	end
	Session.player:GetAttributeChangedSignal("CasualState"):Connect(function()
		local casual = Session.player:GetAttribute("CasualState")
		if casual ~= "loadout" and casual ~= "ready" then
			selectHidden = false
		end
		Router.update()
	end)
	Session.player:GetAttributeChangedSignal("Spectating"):Connect(function()
		Router.update()
	end)
	Session.player:GetAttributeChangedSignal("CasualJoiner"):Connect(function()
		Router.update()
	end)
	task.spawn(function()
		local found = Session.matchState(if role == "Router" then nil else 60)
		if not found then
			return
		end
		folder = found
		found:GetAttributeChangedSignal("Phase"):Connect(function()
			local phase = found:GetAttribute("Phase")
			if phase ~= "Podium" and phase ~= "Scoreboard" and phase ~= "Rewards" then
				skippedTo = nil
			end
			Router.update()
		end)
		found:GetAttributeChangedSignal("MatchId"):Connect(onRound)
		Router.update(true)
	end)
	Router.update(true)
end

return Router
