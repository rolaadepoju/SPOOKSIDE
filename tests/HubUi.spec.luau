--!strict
-- The hybrid Hub's chrome and books (UX/HubViews), Settings rows (UX/SettingsView) and the
-- Feedback result: no sidebar (PLAY is the Gate Ticket with four index tabs, Settings and Rewards
-- are seals),
-- Ranked locked by the server's eligibility only, every book number the server's, every setting
-- row a real setting the game applies, and feedback "sent" only on a confirmed delivery.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local ControlSettings = require(Shared.Input.ControlSettings)
local HubViews = require(Shared.UX.HubViews)
local SettingsView = require(Shared.UX.SettingsView)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local SliceViews = require(Shared.UX.SliceViews)

local function hubState(extra: { [string]: any }?): { [string]: any }
	local state: { [string]: any } = {
		profile = {
			level = 7,
			xp = 260,
			xpToNext = 520,
			coins = 1240,
			card = { career = { matches = 31, wins = 4, top3 = 12, possessionHours = 0.42 } },
		},
		ranked = {
			eligible = false,
			failed = { "level", "casualMatches" },
			-- The shape Platform/HubState sends (RankedEligibility progress).
			level = { current = 7, target = 10 },
			casualMatches = { current = 6, target = 10 },
		},
		rewards = {
			daily = { enabled = true, claimable = true, nextReward = { coins = 60 } },
			playtime = {
				secondsToday = 900,
				milestones = {
					{
						id = "m10",
						seconds = 600,
						rewards = { coins = 45 },
						reached = true,
						claimed = true,
					},
					{
						id = "m25",
						seconds = 1500,
						rewards = { coins = 40 },
						reached = false,
						claimed = false,
					},
				},
			},
		},
		mastery = { { monster = "werewolf", level = 4 } },
		actions = {
			["reward.daily"] = { enabled = true },
			["reward.playtime"] = { enabled = false, code = "REWARD_NOT_READY" },
		},
	}
	for key, value in extra or {} do
		state[key] = value
	end
	return state
end

return {
	["the Hub has no sidebar: PLAY is the ticket, four index tabs ride on it, Settings and Rewards are seals"] = function()
		local tabs = HubViews.tabs(hubState())
		Expect.equal(#tabs, HubViews.MAX_TABS)
		local ids = {}
		for _, tab in tabs do
			table.insert(ids, tab.id)
		end
		-- PLAY (the ticket) · LOCKER · SHOP · MASTERY · PROFILE, in that order.
		Expect.deepEqual(ids, { "locker", "shop", "mastery", "profile" })
		Expect.deepEqual(HubViews.NAV, { "play", "locker", "shop", "mastery", "profile" })
		Expect.equal(HubViews.bookFor("shop"), "store")
		Expect.equal(HubViews.bookFor("locker"), "locker")
		for _, tab in HubViews.tabs(hubState()) do
			Expect.falsy(
				tab.id == "rewards" or tab.id == "ranked",
				"Rewards and Ranked left the tab row"
			)
		end
		-- The focus contract is the ticket's: PLAY first, tabs above it moving left/right, the seals
		-- by the corner. No vertical menu column.
		local hub = SliceFocusMaps.get("HUB-01") :: any
		Expect.equal(hub.initialFocus, "play")
		Expect.equal(hub.nodes.play.up, "locker")
		Expect.equal(hub.nodes.locker.right, "shop")
		Expect.equal(hub.nodes.shop.right, "mastery")
		Expect.equal(hub.nodes.mastery.right, "profile")
		Expect.equal(hub.nodes.profile.left, "mastery")
		Expect.equal(hub.nodes.profile.right, nil, "Profile ends the row")
		Expect.equal(hub.nodes.locker.left, "rewards", "the seals sit left of the tab row")
		Expect.equal(hub.nodes.rewards.left, "settings")
		Expect.equal(hub.nodes.settings.right, "rewards")
		for _, tab in { "locker", "shop", "mastery", "profile", "rewards", "settings" } do
			Expect.equal(hub.nodes[tab].down, "play", tab .. " returns to PLAY")
			Expect.equal(hub.nodes[tab].up, nil, tab .. " is a row, not a column")
		end
		Expect.equal(hub.back.kind, "none")
		Expect.deepEqual(SliceFocusMaps.problems(), {})
	end,

	["THE YARD has the same four tabs; its PLAY card is Casual only"] = function()
		local tabs = HubViews.tabs(hubState(), true)
		local ids = {}
		for _, tab in tabs do
			table.insert(ids, tab.id)
		end
		Expect.deepEqual(ids, { "locker", "shop", "mastery", "profile" })
		Expect.deepEqual(HubViews.tabOrder(true), ids)
		Expect.deepEqual(HubViews.tabOrder(false), ids)
		Expect.equal(#HubViews.tabOrder(false), HubViews.MAX_TABS)
		local yard = SliceFocusMaps.get("HUB-01-YARD") :: any
		Expect.equal(yard.initialFocus, "play")
		Expect.equal(yard.nodes.play.up, "locker")
		Expect.equal(yard.nodes.profile.right, nil, "Profile ends the row")
		Expect.equal(yard.nodes.ranked, nil, "no Ranked node")
		for _, tab in { "locker", "shop", "mastery", "profile" } do
			Expect.equal(yard.nodes[tab].down, "play", tab .. " returns to PLAY")
		end
		Expect.deepEqual(SliceFocusMaps.problems(), {})
		local modes = HubViews.modes(hubState({ customs = { enabled = true } }), true)
		Expect.equal(#modes, 1)
		Expect.equal(modes[1].id, "casual")
	end,

	["the Shop tab follows the server's store flag and says why it is shut"] = function()
		local open = HubViews.tabs(hubState({ store = { preview = true } }))[2]
		Expect.equal(open.id, "shop")
		Expect.falsy(open.locked)
		Expect.equal(open.note, nil)
		local shut = HubViews.tabs(hubState({ store = { preview = false } }))[2]
		Expect.truthy(shut.locked, "shut: locked, never a dead click")
		Expect.equal(shut.flag, "Shut")
		Expect.truthy(shut.note ~= nil and #shut.note > 0, "a plain reason for the toast")
		Expect.falsy(
			HubViews.tabs(nil)[2].locked,
			"before the first Hub view the answer is on its way"
		)
		Expect.equal(HubViews.tabs(hubState())[2].locked, true, "no store block at all is shut")
	end,

	["PLAY's mode card: Casual always, Ranked with its lock and reason, Custom only when on"] = function()
		local modes = HubViews.modes(hubState())
		Expect.equal(#modes, 2)
		Expect.equal(modes[1].id, "casual")
		Expect.falsy(modes[1].locked)
		Expect.equal(modes[2].id, "ranked")
		Expect.truthy(modes[2].locked, "the server has not opened Ranked")
		Expect.equal(modes[2].reason, "Opens at Lv 10")
		local withCustom = HubViews.modes(hubState({ customs = { enabled = true } }))
		Expect.equal(#withCustom, 3)
		Expect.equal(withCustom[3].id, "custom")
		local off = HubViews.modes(hubState({ customs = { enabled = false } }))
		Expect.equal(#off, 2, "Custom is hidden while Custom Matches are off")
		local eligible = HubViews.modes(
			hubState({ ranked = { eligible = true, failed = {} }, customs = { enabled = true } })
		)
		Expect.falsy(eligible[2].locked)
		Expect.equal(eligible[2].reason, nil)
		local focus = SliceFocusMaps.get("HUB-MODE") :: any
		Expect.equal(focus.initialFocus, "casual")
		Expect.equal(focus.back.kind, "close")
	end,

	["Rewards seal carries the dot only when the server says a claim is open"] = function()
		Expect.truthy(HubViews.rewardsDot(hubState()))
		Expect.falsy(HubViews.rewardsDot(hubState({
			actions = {
				["reward.daily"] = { enabled = false, code = "REWARD_NOT_READY" },
				["reward.playtime"] = { enabled = false, code = "REWARD_NOT_READY" },
			},
		})))
		Expect.truthy(HubViews.rewardsDot(hubState({
			actions = {},
			quests = { { complete = true, claimed = false } },
		})))
		Expect.falsy(HubViews.rewardsDot(nil))
		for _, tab in HubViews.tabs(hubState()) do
			Expect.falsy(tab.dot, tab.id .. " tab carries no dot")
		end
	end,

	["Ranked stays locked by the server's eligibility; the client cannot unlock it"] = function()
		local ranked = HubViews.ranked(hubState())
		Expect.truthy(ranked.locked)
		Expect.equal(ranked.flag, "Lv 10")
		Expect.equal(ranked.lines[1].text, "Reach Level 10 · you're Level 7")
		Expect.falsy(ranked.lines[1].done)
		Expect.truthy(ranked.lines[2].done, "tutorial is not in the failed list")
		Expect.equal(ranked.lines[3].text, "Play 10 Spookside matches · 6/10")
		-- The target follows live config, and every line ticked but still locked (Ranked switched
		-- off) says so instead of asking for more ticks.
		local tuned = HubViews.ranked({
			ranked = {
				failed = { "level" },
				level = { current = 3, target = 8 },
				casualMatches = { current = 20, target = 15 },
			},
		})
		Expect.equal(tuned.flag, "Lv 8")
		Expect.equal(tuned.lines[1].text, "Reach Level 8 · you're Level 3")
		Expect.equal(tuned.lines[3].text, "Play 15 Spookside matches · 15/15")
		local off = HubViews.ranked({ ranked = { failed = { "rankedDisabled" } } })
		Expect.truthy(off.locked)
		Expect.equal(off.note, "Ranked isn't open in this test yet.")
		-- A bare number reads as the current value too.
		local bare =
			HubViews.ranked({ ranked = { failed = { "level" }, level = 4, casualMatches = 12 } })
		Expect.equal(bare.lines[1].text, "Reach Level 10 · you're Level 4")
		Expect.equal(bare.lines[3].text, "Play 10 Spookside matches · 10/10")
		-- No data, malformed data or a client-side level: still locked.
		Expect.truthy(HubViews.ranked(nil).locked)
		Expect.truthy(HubViews.ranked({ ranked = "eligible" }).locked)
		Expect.truthy(HubViews.ranked({ ranked = { level = 50, failed = {} } }).locked)
		-- Only the server's own verdict opens it, and then it says Ranked isn't open in this test.
		local open = HubViews.ranked(hubState({ ranked = { eligible = true, failed = {} } }))
		Expect.falsy(open.locked)
		Expect.equal(open.note, "Ranked isn't open in this test yet.")
		Expect.falsy(
			HubViews.modes(hubState({ ranked = { eligible = true, failed = {} } }))[2].locked
		)
	end,

	["Rewards book: real tiles, claims only where the server allows, honest when off"] = function()
		local view = HubViews.rewards(hubState())
		Expect.equal(#view.tiles, 3)
		Expect.equal(view.tiles[1].amount, "+60 Coins")
		Expect.equal(view.tiles[1].state, "claim")
		Expect.equal(view.tiles[1].intent, "reward.daily")
		Expect.equal(view.tiles[2].state, "claimed")
		Expect.equal(view.tiles[3].state, "later")
		Expect.equal(view.tiles[3].intent, nil)
		Expect.equal(view.tiles[3].note, "10:00 to go")
		local off = HubViews.rewards(hubState({
			rewards = { daily = { enabled = false } },
			actions = { ["reward.playtime"] = { enabled = false, code = "FEATURE_DISABLED" } },
		}))
		Expect.equal(#off.tiles, 0)
		Expect.equal(off.note, "Rewards aren't on in this test yet.")
	end,

	["Pumpkin held reads in seconds, minutes, then hours"] = function()
		Expect.equal(HubViews.heldTime(0), "0 s")
		Expect.equal(HubViews.heldTime(45 / 3600), "45 s")
		Expect.equal(HubViews.heldTime(0.03), "1 min") -- 108 s, the live profile that read "0.03 h"
		Expect.equal(HubViews.heldTime(59.9 / 60), "59 min")
		Expect.equal(HubViews.heldTime(3.42), "3.4 h")
		Expect.equal(HubViews.heldTime(-1), "0 s")
	end,

	["Profile book shows only numbers the server keeps"] = function()
		local view = HubViews.profile(hubState())
		local labels = {}
		for _, stat in view.stats do
			labels[stat.label] = stat.value
		end
		Expect.equal(labels.Level, "7")
		Expect.equal(labels.Coins, "1240")
		Expect.equal(labels.Matches, "31")
		Expect.equal(labels["Pumpkin held"], "25 min")
		Expect.equal(labels.Steals, nil) -- not tracked on the profile: never invented
		Expect.equal(view.mastery[1].label, "Werewolf")
		local corner = HubViews.corner(hubState()) :: HubViews.Corner
		Expect.equal(corner.xpFraction, 0.5)
		Expect.equal(HubViews.corner(nil), nil)
	end,

	["Settings rows are real settings: every key in the saved schema, in its range"] = function()
		local defaults: { [string]: any } = ControlSettings.defaults() :: any
		for _, row in SettingsView.ROWS do
			Expect.truthy(defaults[row.key] ~= nil, row.key .. " is a saved setting")
			if row.min then
				-- Stepping past either end stays inside what the server would keep.
				local low = SettingsView.step(row, row.min, -1)
				local high = SettingsView.step(row, row.max, 1)
				local clean: { [string]: any } =
					ControlSettings.sanitize({ [row.key] = low }) :: any
				Expect.equal(clean[row.key], low, row.key .. " low")
				clean = ControlSettings.sanitize({ [row.key] = high }) :: any
				Expect.equal(clean[row.key], high, row.key .. " high")
			end
		end
		local keys = {}
		for _, row in SettingsView.rows(false) do
			keys[row.key] = true
		end
		for _, required in
			{
				"MasterVolume",
				"MusicVolume",
				"SfxVolume",
				"AmbienceVolume",
				"UiVolume",
				"ReducedMotion",
				"ReducedCameraMotion",
				"CameraShake",
				"ReducedFlash",
				"UIScale",
			}
		do
			Expect.truthy(keys[required], required)
		end
		Expect.falsy(keys.MobileButtonSize, "touch-only row stays off non-touch devices")
		local row = SettingsView.ROWS[1]
		Expect.equal(SettingsView.step(row, 0.8, 1), 0.9)
		Expect.equal(SettingsView.format(row, 0.8), "80%")
		local toggle = SettingsView.ROWS[6]
		Expect.equal(SettingsView.step(toggle, false, 1), true)
		Expect.equal(SettingsView.format(toggle, true), "On")
		local scale = SettingsView.ROWS[10]
		Expect.equal(SettingsView.step(scale, 1.4, 1), 1.4)
		Expect.equal(SettingsView.step(scale, 0.8, -1), 0.8)
		Expect.equal(SettingsView.values(nil).MusicVolume, 0.8)
		-- Settings is a timed-free menu with DONE first and B saving like DONE.
		local st = SliceFocusMaps.get("ST-01") :: any
		Expect.equal(st.initialFocus, "done")
		Expect.equal(st.back.kind, "close")
	end,

	["Feedback reads sent only when the server confirms delivery"] = function()
		local text, sent =
			SliceViews.feedbackResult({ ok = true, data = { reportId = "SPK-FB-ABC234" } })
		Expect.truthy(sent)
		Expect.truthy(string.find(text, "SPK-FB-ABC234", 1, true))
		Expect.falsy(select(2, SliceViews.feedbackResult({ ok = true, data = {} })))
		Expect.falsy(
			select(2, SliceViews.feedbackResult({ ok = false, code = "FEEDBACK_UNAVAILABLE" }))
		)
		Expect.falsy(select(2, SliceViews.feedbackResult(nil)))
		Expect.equal(#SliceViews.FEEDBACK_CATEGORIES, 6)
		Expect.equal(SliceViews.FEEDBACK_MAX_CHARACTERS, 750)
		Expect.truthy(string.find(SliceViews.FEEDBACK_PRIVACY, "personal details", 1, true))
	end,
}
