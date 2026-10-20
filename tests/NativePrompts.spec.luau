--!strict
-- UX/NativePrompts: when Roblox's own growth prompts may be offered (pure decisions).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local NativePrompts = require(ReplicatedStorage.Shared.UX.NativePrompts)

local function ready(): NativePrompts.State
	local state = NativePrompts.newState(0)
	NativePrompts.recordMatchFinished(state)
	return state
end

local LATE = NativePrompts.MIN_SESSION_SECONDS + 10

return {
	["invite shows only when the engine said yes"] = function()
		Expect.truthy(NativePrompts.inviteVisible(true))
		Expect.falsy(NativePrompts.inviteVisible(false))
		Expect.falsy(NativePrompts.inviteVisible(nil), "unknown fails closed")
	end,

	["the opt-in never shows on first join or before a finished match"] = function()
		local fresh = NativePrompts.newState(0)
		Expect.falsy(
			NativePrompts.optInAutomatic(fresh, { canPrompt = true }, LATE),
			"no match yet"
		)
		Expect.falsy(NativePrompts.optInAutomatic(ready(), { canPrompt = true }, 5), "too early")
		Expect.truthy(NativePrompts.optInAutomatic(ready(), { canPrompt = true }, LATE))
	end,

	["the opt-in needs the engine's yes and a calm moment"] = function()
		local state = ready()
		Expect.falsy(NativePrompts.optInAutomatic(state, { canPrompt = false }, LATE))
		Expect.falsy(NativePrompts.optInAutomatic(state, { canPrompt = nil }, LATE))
		Expect.falsy(
			NativePrompts.optInAutomatic(state, { canPrompt = true, inMatch = true }, LATE)
		)
		Expect.falsy(NativePrompts.optInAutomatic(state, { canPrompt = true, busy = true }, LATE))
	end,

	["the automatic opt-in is once per session"] = function()
		local state = ready()
		NativePrompts.recordOptIn(state, LATE, true)
		NativePrompts.recordMatchFinished(state)
		local much = LATE + NativePrompts.OPT_IN_COOLDOWN * 10
		Expect.falsy(NativePrompts.optInAutomatic(state, { canPrompt = true }, much))
	end,

	["the book offers the opt-in again only after the cooldown"] = function()
		local state = NativePrompts.newState(0)
		Expect.truthy(
			NativePrompts.optInFromBook(state, { canPrompt = true }, 1),
			"the player asked; no match needed"
		)
		NativePrompts.recordOptIn(state, 100, false)
		Expect.falsy(NativePrompts.optInFromBook(state, { canPrompt = true }, 101))
		Expect.truthy(
			NativePrompts.optInFromBook(
				state,
				{ canPrompt = true },
				100 + NativePrompts.OPT_IN_COOLDOWN
			)
		)
		Expect.falsy(NativePrompts.optInFromBook(state, { canPrompt = false }, 1e6))
		Expect.equal(state.autoOptIns, 0, "a book offer is not an automatic one")
	end,

	["the group tile offers Join to a non-member only while rewards are live"] = function()
		local live = { enabled = true, groupId = 446344096 }
		Expect.equal(
			NativePrompts.groupAction({ enabled = true, groupId = 446344096, member = false }),
			"join"
		)
		Expect.equal(
			NativePrompts.groupAction({ enabled = true, groupId = 446344096, member = true }),
			"claim"
		)
		Expect.equal(
			NativePrompts.groupAction({ enabled = live.enabled, groupId = live.groupId }),
			"claim",
			"unknown membership keeps the server CLAIM"
		)
		Expect.equal(
			NativePrompts.groupAction({ enabled = false, groupId = 446344096, member = false }),
			"none"
		)
		Expect.equal(
			NativePrompts.groupAction({ enabled = true, groupId = 0, member = false }),
			"none"
		)
		Expect.equal(
			NativePrompts.groupAction({ enabled = true, groupId = nil, member = false }),
			"none"
		)
		Expect.equal(
			NativePrompts.groupAction({
				enabled = true,
				groupId = 446344096,
				member = false,
				claimed = true,
			}),
			"none"
		)
	end,

	["the premium tile offers the Roblox prompt only to non-Premium players"] = function()
		Expect.equal(NativePrompts.premiumAction({ enabled = true, premium = false }), "subscribe")
		Expect.equal(NativePrompts.premiumAction({ enabled = true, premium = nil }), "subscribe")
		Expect.equal(NativePrompts.premiumAction({ enabled = true, premium = true }), "claim")
		Expect.equal(NativePrompts.premiumAction({ enabled = false, premium = false }), "none")
		Expect.equal(
			NativePrompts.premiumAction({ enabled = true, premium = false, claimed = true }),
			"none"
		)
	end,

	["a prompt button is debounced per key"] = function()
		local state = NativePrompts.newState(0)
		Expect.truthy(NativePrompts.press(state, "invite", 10))
		Expect.falsy(NativePrompts.press(state, "invite", 11))
		Expect.truthy(NativePrompts.press(state, "group", 11), "another key is independent")
		Expect.truthy(NativePrompts.press(state, "invite", 10 + NativePrompts.DEBOUNCE))
	end,

	["no favorite prompt is claimed without an engine API"] = function()
		Expect.equal(NativePrompts.FAVORITE_API, false)
	end,
}
