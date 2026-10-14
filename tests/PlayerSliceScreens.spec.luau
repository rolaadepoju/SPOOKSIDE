--!strict
-- Player-slice screen routing, the post-match decision and the controller focus contracts
-- (docs/ux/overnight-player-slice).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local MatchScreens = require(Shared.UX.MatchScreens)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local MatchTypes = require(Shared.Match.MatchTypes)

local function onMatch(phase: any, extra: { [string]: any }?): MatchScreens.Facts
	local facts: any = { place = "match", phase = phase, completion = "" }
	for key, value in extra or {} do
		facts[key] = value
	end
	return facts
end

return {
	["a fresh Casual match walks the slice screens in phase order"] = function()
		local expected: { [string]: string } = {
			Waiting = "LS-01",
			Loadout = "LS-01",
			Locked = "LS-05",
			Loading = "MT-01",
			Intro = "MT-01",
			Countdown = "MT-01",
			Live = "HUD-K",
			Ending = "PM-01",
			Outro = "PM-05",
			Podium = "PM-10",
			Scoreboard = "PM-20",
			Rewards = "PM-30",
			Closed = "PM-40",
		}
		for _, phase in MatchTypes.PHASES do
			Expect.equal(MatchScreens.screen(onMatch(phase)), expected[phase], phase)
		end
	end,

	["the phase wins over a staging push that lags behind it"] = function()
		local facts = onMatch("Locked", { stage = "loadoutSelect", flow = "casualFresh" })
		Expect.equal(MatchScreens.screen(facts), "LS-05")
	end,

	["a joiner sees the quick loadout, then plays without the shared transition"] = function()
		Expect.equal(MatchScreens.screen(onMatch("Live", { stage = "quickLoadout" })), "JIP-01")
		local joiner = onMatch("Intro", { joinedAfterLock = true, sinceArrival = 30 })
		Expect.equal(MatchScreens.screen(joiner), "HUD-K")
		local early = onMatch("Live", { joinedAfterLock = true, sinceArrival = 2 })
		Expect.equal(MatchScreens.screen(early), "JIP-01")
	end,

	["Ranked never shows a quick loadout"] = function()
		local facts = onMatch("Live", { flow = "ranked", joinedAfterLock = true, sinceArrival = 1 })
		Expect.equal(MatchScreens.screen(facts), "HUD-K")
	end,

	["a local skip moves results forward but never past Rewards or behind the server"] = function()
		Expect.equal(MatchScreens.screen(onMatch("Outro", { skippedTo = "PM-20" })), "PM-20")
		Expect.equal(MatchScreens.screen(onMatch("Scoreboard", { skippedTo = "PM-10" })), "PM-20")
		Expect.equal(MatchScreens.skipTarget("PM-01"), nil, "the Ending stamp is not skippable")
		Expect.equal(MatchScreens.skipTarget("PM-05"), "PM-10")
		Expect.equal(MatchScreens.skipTarget("PM-20"), "PM-30")
		Expect.equal(MatchScreens.skipTarget("PM-30"), nil, "Rewards waits for Closed")
		Expect.equal(MatchScreens.skipTarget("HUD-K"), nil)
	end,

	["Closed shows the decision, Beginner's own choice, graduation or the trip home"] = function()
		Expect.equal(MatchScreens.screen(onMatch("Closed")), "PM-40")
		Expect.equal(MatchScreens.screen({ place = "beginner", phase = "Closed" }), "BEG-04")
		local graduating =
			{ place = "beginner" :: any, phase = "Closed" :: any, graduationPending = true }
		Expect.equal(MatchScreens.screen(graduating), "GRAD-00")
		Expect.equal(MatchScreens.screen(onMatch("Closed", { stage = "returning" })), "LD-04")
	end,

	["an aborted match goes straight to the cancelled card"] = function()
		Expect.equal(MatchScreens.screen(onMatch("Closed", { completion = "aborted" })), "PM-37")
	end,

	["Casual Play Again is casual.playAgain through the Hub; there is no direct rematch"] = function()
		local decision = MatchScreens.decision({
			place = "match",
			flow = "casualFresh",
			options = { "returnHub" },
		})
		Expect.equal((decision.primary :: any).action, "casualPlayAgain")
		Expect.equal((decision.secondary :: any).action, "returnHub")
		Expect.falsy(decision.nextRound)
	end,

	["Ranked Play Again requeues from the Match server"] = function()
		local decision = MatchScreens.decision({
			place = "match",
			flow = "ranked",
			options = { "playAgain", "returnHub" },
		})
		Expect.equal((decision.primary :: any).action, "rankedPlayAgain")
		Expect.equal((decision.secondary :: any).action, "returnHub")
	end,

	["Custom offers only the way back"] = function()
		local decision = MatchScreens.decision({
			place = "match",
			flow = "custom",
			options = { "returnHub" },
		})
		Expect.equal((decision.primary :: any).action, "returnHub")
		Expect.equal(decision.secondary, nil)
	end,

	["no options means no buttons (unconfigured places publish none)"] = function()
		local decision = MatchScreens.decision({ place = "match", flow = "casualFresh" })
		Expect.equal(decision.primary, nil)
		Expect.equal(decision.secondary, nil)
	end,

	["Beginner asks nothing: the next round starts on the same server by itself"] = function()
		local decision = MatchScreens.decision({ place = "beginner" })
		Expect.truthy(decision.nextRound)
		Expect.equal(decision.primary, nil)
		Expect.equal(decision.secondary, nil)
	end,

	["graduation replaces every choice"] = function()
		local graduate = MatchScreens.decision({ place = "beginner", graduationPending = true })
		Expect.truthy(graduate.graduation)
		Expect.equal(graduate.primary, nil)
		Expect.equal(graduate.secondary, nil)
	end,

	["every slice focus contract is valid"] = function()
		local problems = SliceFocusMaps.problems()
		if #problems > 0 then
			error(table.concat(problems, "\n"))
		end
	end,

	["focus starts where the runtime screens put it (their primary button)"] = function()
		local function initial(id: string): string
			return (SliceFocusMaps.get(id) :: any).initialFocus
		end
		Expect.equal(initial("PM-40"), "primary")
		Expect.equal(initial("HUB-01"), "play")
		Expect.equal(initial("HUB-PANEL"), "close")
		Expect.equal(initial("GRAD-01"), "letsGo")
		Expect.equal(initial("FTUE-02"), "cards")
		Expect.equal(initial("LS-01"), "ready")
		Expect.equal(initial("JIP-01"), "jumpIn")
		Expect.equal(initial("ST-01"), "done")
		Expect.equal(SliceFocusMaps.get("nope"), nil)
	end,

	["Back never starts travel on the decision screen"] = function()
		local back = (SliceFocusMaps.get("PM-40") :: any).back
		Expect.equal(back.kind, "node")
		Expect.equal(back.target, "secondary")
	end,

	["contracts promise nothing the runtime does not do"] = function()
		-- No unready, no Play Again cancel window, no party-leader wait (parties do not travel
		-- into matches), and no Beginner post-match choice (the next round starts by itself).
		for _, id in { "LS-03", "HUB-11P", "PM-40-member", "BEG-04" } do
			Expect.equal(SliceFocusMaps.get(id), nil, id)
		end
		-- The first pick is required and nothing picks for the player: no timer bounds it.
		local first = SliceFocusMaps.get("FTUE-02") :: any
		Expect.truthy(first.required)
		Expect.falsy(first.timed)
		-- Every monster has one starter attack: the loadout has no attack choice.
		Expect.equal((SliceFocusMaps.get("LS-01") :: any).nodes.attack, nil)
		-- B on the quick loadout jumps in with the current pick.
		local jip = (SliceFocusMaps.get("JIP-01") :: any).back
		Expect.equal(jip.kind, "action")
		Expect.equal(jip.target, "jumpIn")
	end,
}
