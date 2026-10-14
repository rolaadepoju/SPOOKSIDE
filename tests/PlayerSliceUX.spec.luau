--!strict
-- Pure player-slice UX helpers (docs/ux/overnight-player-slice): server-deadline countdowns and
-- controller focus contracts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local Countdown = require(Shared.UX.Countdown)
local FocusGraph = require(Shared.UX.FocusGraph)

local function contains(list: { string }, fragment: string): boolean
	for _, item in list do
		if string.find(item, fragment, 1, true) then
			return true
		end
	end
	return false
end

local function decision(): FocusGraph.Screen
	return {
		id = "PM-40",
		initialFocus = "primary",
		nodes = {
			primary = { left = "secondary" },
			secondary = { right = "primary" },
		},
		back = { kind = "node", target = "secondary" },
	}
end

return {
	["secondsLeft rounds up, never goes negative and treats a missing deadline as passed"] = function()
		Expect.equal(Countdown.secondsLeft(110, 100), 10)
		Expect.equal(Countdown.secondsLeft(110, 100.2), 10, "a partial second still shows")
		Expect.equal(Countdown.secondsLeft(104.0000001, 100), 4, "server clock noise")
		Expect.equal(Countdown.secondsLeft(100, 100), 0)
		Expect.equal(Countdown.secondsLeft(100, 140), 0, "a late client snaps to zero")
		Expect.equal(Countdown.secondsLeft(nil, 100), 0)
	end,

	["elapsed counts whole seconds from a server timestamp"] = function()
		Expect.equal(Countdown.elapsed(100, 120.9), 20)
		Expect.equal(Countdown.elapsed(100, 99), 0)
		Expect.equal(Countdown.elapsed(nil, 50), 0)
	end,

	["clock shows minutes and seconds, and hours only past an hour"] = function()
		Expect.equal(Countdown.clock(0), "0:00")
		Expect.equal(Countdown.clock(7), "0:07")
		Expect.equal(Countdown.clock(130), "2:10")
		Expect.equal(Countdown.clock(840), "14:00")
		Expect.equal(Countdown.clock(3723), "1:02:03")
		Expect.equal(Countdown.clock(-5), "0:00")
		Expect.equal(Countdown.clock(9.9), "0:09", "fractions are floored")
	end,

	["duration uses units for long waits and the clock under a minute"] = function()
		Expect.equal(Countdown.duration(42), "0:42")
		Expect.equal(Countdown.duration(60), "1m")
		Expect.equal(Countdown.duration(12 * 60 + 59), "12m")
		Expect.equal(Countdown.duration(2 * 3600), "2h")
		Expect.equal(Countdown.duration(2 * 3600 + 15 * 60), "2h 15m")
		Expect.equal(Countdown.duration(3 * 86400 + 4 * 3600 + 59), "3d 4h")
		Expect.equal(Countdown.duration(86400), "1d")
	end,

	["isImminent switches at the threshold"] = function()
		Expect.falsy(Countdown.isImminent(110, 100, 5))
		Expect.truthy(Countdown.isImminent(105, 100, 5))
		Expect.truthy(Countdown.isImminent(nil, 100, 5))
	end,

	["a well-formed focus contract has no problems"] = function()
		Expect.deepEqual(FocusGraph.problems(decision()), {})
	end,

	["initial focus must exist"] = function()
		local screen = decision()
		screen.initialFocus = "ready"
		Expect.truthy(contains(FocusGraph.problems(screen), 'initial focus "ready"'))
	end,

	["links must point at real nodes and never at themselves"] = function()
		local screen = decision()
		screen.nodes.primary.up = "ghost"
		screen.nodes.secondary.down = "secondary"
		local problems = FocusGraph.problems(screen)
		Expect.truthy(contains(problems, 'unknown node "ghost"'))
		Expect.truthy(contains(problems, "links down to itself"))
	end,

	["an unreachable control is reported"] = function()
		local screen = decision()
		screen.nodes.details = { up = "primary" }
		Expect.truthy(contains(FocusGraph.problems(screen), '"details" cannot be reached'))
	end,

	["a one-way region is a focus trap"] = function()
		local screen = decision()
		screen.nodes.primary.down = "details"
		screen.nodes.details = {} -- reachable, but no way back out
		Expect.truthy(contains(FocusGraph.problems(screen), 'focus trap: node "details"'))
	end,

	["Back must be declared, and 'none' needs a reason and a server deadline"] = function()
		local screen = decision()
		screen.back = { kind = "close" }
		Expect.truthy(contains(FocusGraph.problems(screen), "Back close has no target"))

		screen.back = { kind = "node", target = "nowhere" }
		Expect.truthy(contains(FocusGraph.problems(screen), 'unknown node "nowhere"'))

		screen.back = { kind = "none" }
		local problems = FocusGraph.problems(screen)
		Expect.truthy(contains(problems, "no reason"))
		Expect.truthy(contains(problems, "not timed"))

		screen.back = { kind = "none", reason = "results advance on the server" }
		screen.timed = true
		Expect.deepEqual(FocusGraph.problems(screen), {})
	end,

	["a required choice or a base HUD may leave Back unbound without a timer"] = function()
		local screen = decision()
		screen.back = { kind = "none", reason = "the first pick is required" }
		Expect.truthy(contains(FocusGraph.problems(screen), "not timed"))
		screen.required = true
		Expect.deepEqual(FocusGraph.problems(screen), {})
		screen.required = nil
		screen.root = true
		Expect.deepEqual(FocusGraph.problems(screen), {})
	end,

	["a screen with no focusable nodes is rejected"] = function()
		local problems = FocusGraph.problems({
			id = "LD-01",
			initialFocus = "none",
			nodes = {},
			back = { kind = "none", reason = "loading" },
			timed = true,
		})
		Expect.truthy(contains(problems, "no focusable nodes"))
	end,

	["move follows links and stays put at an edge"] = function()
		local screen = decision()
		Expect.equal(FocusGraph.move(screen, "primary", "left"), "secondary")
		Expect.equal(FocusGraph.move(screen, "primary", "right"), "primary")
		Expect.equal(FocusGraph.move(screen, "lost", "up"), "primary", "unknown focus recovers")
	end,
}
