--!strict
-- Player feedback (Platform/FeedbackPolicy, Handlers/FeedbackHandlers): the client sends only a
-- category, a message and two untrusted hints; the server fills in every trusted fact, enforces the
-- cooldown and session cap, neutralises mentions and tells the player the truth about delivery.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local FeedbackPolicy = require(ServerScriptService.Server.Platform.FeedbackPolicy)
local Intents = require(ReplicatedStorage.Shared.Platform.Intents)
local SliceViews = require(ReplicatedStorage.Shared.UX.SliceViews)

local function submit(place: any, userId: number, payload: any)
	return place.request(userId, "feedback.submit", payload)
end

local function contains(text: string, fragment: string): boolean
	return string.find(text, fragment, 1, true) ~= nil
end

return {
	["every category a player can pick is delivered with a short report id"] = function()
		local hub = Fakes.platform()
		local clock = hub.ctx.clock
		hub.join(1)
		for _, category in FeedbackPolicy.CATEGORY_IDS do
			local result = submit(hub, 1, { category = category, message = "The " .. category })
			Expect.truthy(result.ok, category .. ": " .. tostring(result.code))
			Expect.truthy(string.match(result.data.reportId, "^SPK%-FB%-[A-Z2-9]+$"), category)
			clock.advance(FeedbackPolicy.COOLDOWN_SECONDS)
		end
		local delivered = hub.ctx.feedback.delivered
		Expect.equal(#delivered, 6)
		Expect.equal(delivered[1].categoryLabel, "Bug")
		Expect.equal(delivered[5].categoryLabel, "UI / UX")
	end,

	["the server fills in every trusted fact; the client cannot name or override them"] = function()
		local hub = Fakes.platform()
		hub.join(1, function(profile)
			profile.Progression.Level = 7
		end)
		local ok = submit(hub, 1, {
			category = "bug",
			message = "Pumpkin fell through the floor",
			input = "gamepad",
			platform = "console",
		})
		Expect.truthy(ok.ok, tostring(ok.code))
		local report = hub.ctx.feedback.delivered[1]
		Expect.equal(report.context.userId, 1)
		Expect.equal(report.context.username, "player1")
		Expect.equal(report.context.level, 7)
		Expect.equal(report.context.placeRole, "Hub")
		Expect.equal(report.context.build, "place v42")
		Expect.equal(report.hints.input, "gamepad", "a labelled, untrusted hint")
		-- Trusted fields cannot travel in the payload at all.
		hub.ctx.clock.advance(FeedbackPolicy.COOLDOWN_SECONDS)
		for _, field in { "userId", "placeId", "build", "modeId", "level", "environment" } do
			local refused =
				submit(hub, 1, { category = "bug", message = "spoof attempt", [field] = 2 })
			Expect.equal(refused.code, "REQUEST_INVALID", field)
		end
		Expect.equal(#hub.ctx.feedback.delivered, 1)
	end,

	["malformed reports are refused before anything is sent"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		Expect.equal(
			submit(hub, 1, { category = "rant", message = "hello" }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(submit(hub, 1, { category = "bug", message = 5 }).code, "REQUEST_INVALID")
		Expect.equal(submit(hub, 1, { category = "bug" }).code, "REQUEST_INVALID")
		Expect.equal(
			submit(hub, 1, { category = "bug", message = "   \n  " }).code,
			"FEEDBACK_EMPTY"
		)
		Expect.equal(
			submit(hub, 1, { category = "bug", message = string.rep("a", 751) }).code,
			"FEEDBACK_TOO_LONG"
		)
		Expect.equal(#hub.ctx.feedback.delivered, 0)
		-- The policy refuses the same shapes on its own.
		local context: any = { userId = 1 }
		Expect.equal(
			select(
				2,
				FeedbackPolicy.build({ category = "rant", message = "hi there" }, context, "x")
			),
			"FEEDBACK_INVALID"
		)
		Expect.equal(
			select(2, FeedbackPolicy.build({ category = "bug", message = {} }, context, "x")),
			"FEEDBACK_INVALID"
		)
	end,

	["one report per cooldown, a session cap, and retries cannot get around either"] = function()
		local hub = Fakes.platform()
		local clock = hub.ctx.clock
		hub.join(1)
		Expect.truthy(submit(hub, 1, { category = "bug", message = "first report" }).ok)
		local again = submit(hub, 1, { category = "bug", message = "second report" })
		Expect.equal(again.code, "FEEDBACK_COOLDOWN")
		Expect.truthy(again.data.retryIn > 0)
		clock.advance(FeedbackPolicy.COOLDOWN_SECONDS)
		Expect.truthy(submit(hub, 1, { category = "bug", message = "second report" }).ok)
		for _ = 3, FeedbackPolicy.SESSION_CAP do
			clock.advance(FeedbackPolicy.COOLDOWN_SECONDS)
			Expect.truthy(submit(hub, 1, { category = "other", message = "one more" }).ok)
		end
		clock.advance(FeedbackPolicy.COOLDOWN_SECONDS)
		Expect.equal(
			submit(hub, 1, { category = "other", message = "past the cap" }).code,
			"FEEDBACK_LIMIT"
		)
		-- Another player is unaffected.
		hub.join(2)
		Expect.truthy(submit(hub, 2, { category = "suggestion", message = "more lanterns" }).ok)
	end,

	["mentions can never ping anyone"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		submit(hub, 1, {
			category = "other",
			message = "@everyone look @here <@&12345> <@678> <#999> hi",
		})
		local message = hub.ctx.feedback.delivered[1].message
		Expect.falsy(contains(message, "@everyone"))
		Expect.falsy(contains(message, "@here"))
		Expect.falsy(contains(message, "<@&"))
		Expect.falsy(contains(message, "<@6"))
		Expect.falsy(contains(message, "<#"))
		Expect.truthy(contains(message, "everyone"), "the words stay readable")
	end,

	["a failed delivery is a failure, never 'received', and still counts toward the cooldown"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.ctx.feedback.down = true
		local failed = submit(hub, 1, { category = "bug", message = "relay is down" })
		Expect.falsy(failed.ok)
		Expect.equal(failed.code, "FEEDBACK_UNAVAILABLE")
		Expect.equal(
			submit(hub, 1, { category = "bug", message = "relay is down" }).code,
			"FEEDBACK_COOLDOWN"
		)
	end,

	["feedback grants nothing"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		local coins, xp = profile.Wallet.Coins, profile.Progression.XP
		Expect.truthy(submit(hub, 1, { category = "balance", message = "Witch too strong" }).ok)
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(profile.Progression.XP, xp)
	end,

	["sanitising trims, drops control characters and caps line breaks"] = function()
		local text =
			FeedbackPolicy.sanitize("  hi\0 there\r\nline\t2" .. string.rep("\n", 40) .. "end  ")
		Expect.truthy(text)
		local clean = text :: string
		Expect.falsy(contains(clean, "\0"))
		Expect.falsy(contains(clean, "\r"))
		Expect.falsy(contains(clean, "\t"))
		Expect.equal(string.sub(clean, 1, 2), "hi")
		Expect.equal(string.sub(clean, -3), "end")
		local _, breaks = string.gsub(clean, "\n", "")
		Expect.truthy(breaks <= FeedbackPolicy.MAX_LINE_BREAKS)
	end,
	["the panel, the intent schema and the policy agree on categories and length"] = function()
		local schema = Intents.SCHEMAS["feedback.submit"]
		Expect.equal(#SliceViews.FEEDBACK_CATEGORIES, #FeedbackPolicy.CATEGORY_IDS)
		for index, entry in SliceViews.FEEDBACK_CATEGORIES do
			Expect.equal(entry.id, FeedbackPolicy.CATEGORY_IDS[index])
			Expect.truthy(table.find(schema.category.values :: { string }, entry.id), entry.id)
		end
		Expect.equal(SliceViews.FEEDBACK_MAX_CHARACTERS, FeedbackPolicy.MAX_CHARACTERS)
		Expect.truthy(
			(schema.message.max :: number) >= FeedbackPolicy.MAX_CHARACTERS * 4,
			"the byte bound fits 750 multi-byte characters"
		)
	end,

	["the panel only says sent when the server confirmed delivery"] = function()
		local text, sent =
			SliceViews.feedbackResult({ ok = true, data = { reportId = "SPK-FB-ABC234" } })
		Expect.truthy(sent)
		Expect.truthy(contains(text, "SPK-FB-ABC234"))
		Expect.truthy(contains(text, "Thanks for helping improve SPOOKSIDE"))
		local failed, ok = SliceViews.feedbackResult({ ok = false, code = "FEEDBACK_UNAVAILABLE" })
		Expect.falsy(ok)
		Expect.equal(failed, "Couldn't send that right now. Try again in a bit.")
		local waiting = SliceViews.feedbackResult({
			ok = false,
			code = "FEEDBACK_COOLDOWN",
			data = { retryIn = 12.2 },
		})
		Expect.truthy(contains(waiting, "13 s"))
		Expect.falsy(select(2, SliceViews.feedbackResult(nil)))
		Expect.falsy(select(2, SliceViews.feedbackResult({ ok = true })), "no id, not sent")
		for _, code in
			{ "FEEDBACK_INVALID", "FEEDBACK_EMPTY", "FEEDBACK_TOO_LONG", "FEEDBACK_LIMIT" }
		do
			Expect.truthy(SliceViews.errorText(code) ~= SliceViews.errorText(nil), code)
		end
	end,

	["invisible characters cannot pad a report or reorder what a developer reads"] = function()
		local zwsp, rlo, bom = "\u{200B}", "\u{202E}", "\u{FEFF}"
		-- Only invisible characters: empty, refused before anything is sent (the relay would
		-- otherwise refuse it after the cooldown was spent).
		Expect.equal(
			select(2, FeedbackPolicy.sanitize(string.rep(zwsp, 10) .. bom .. "\u{00AD}")),
			"FEEDBACK_EMPTY"
		)
		Expect.equal(
			select(2, FeedbackPolicy.sanitize("a" .. zwsp .. zwsp .. "b")),
			"FEEDBACK_EMPTY"
		)
		local clean = FeedbackPolicy.sanitize("price " .. rlo .. "001$\u{2066}ok\u{2069}") :: string
		Expect.falsy(contains(clean, rlo))
		Expect.falsy(contains(clean, "\u{2066}"))
		Expect.equal(clean, "price 001$ok")
		-- Ordinary non-ASCII text (accents, emoji, the euro sign) is untouched.
		Expect.equal(FeedbackPolicy.sanitize("café 🎃 €5"), "café 🎃 €5")
	end,

	["a full-length, mention-heavy report still fits the relay's own limits"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local message = string.rep("<@", FeedbackPolicy.MAX_CHARACTERS // 2)
		Expect.truthy(submit(hub, 1, { category = "other", message = message }).ok)
		local delivered = hub.ctx.feedback.delivered[1].message
		-- The relay counts characters without the zero-width spaces the server added (1–750).
		local visible = utf8.len((string.gsub(delivered, "\u{200B}", ""))) :: number
		Expect.equal(visible, FeedbackPolicy.MAX_CHARACTERS)
		Expect.falsy(contains(delivered, "<@"))
	end,

	["a report carries exactly the fields the relay accepts"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		Expect.truthy(submit(hub, 1, { category = "bug", message = "shape check" }).ok)
		local report = hub.ctx.feedback.delivered[1]
		local relayFields: { [string]: boolean } = {
			reportId = true,
			category = true,
			categoryLabel = true,
			message = true,
			context = true,
			hints = true,
		}
		for key in report do
			Expect.truthy(relayFields[key], "unexpected report field " .. tostring(key))
		end
		Expect.truthy(string.match(report.reportId, "^SPK%-FB%-[A-HJKMNP-Z2-9]+$"))
		Expect.equal(#report.reportId, #"SPK-FB-" + 6)
	end,
}
