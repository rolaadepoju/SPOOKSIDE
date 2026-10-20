--!strict
-- FIRST NIGHT, the founder identity reward (Meta/FirstNight, Economy/RetentionRewardConfig
-- FIRST_NIGHT): earned by reaching Level 2 before launchAt + 60 days, granted once on the server,
-- persisted in the profile, shown as a title and badge, and never for sale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local FirstNight = require(Shared.Meta.FirstNight)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local Milestones = require(Shared.Meta.Milestones)
local ProfileCard = require(Shared.Meta.ProfileCard)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local PromoRewards = require(Shared.Entitlements.PromoRewards)
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)
local RetentionStatus = require(Shared.Meta.RetentionStatus)
local RetentionView = require(Shared.UX.RetentionView)
local FeatureFlags = require(Shared.Flags.FeatureFlags)

local DAY = 86400
local CONFIG = RetentionRewardConfig.FIRST_NIGHT
-- The window tests pin a launch moment (2026-10-24T00:00:00Z) the way live config would.
local LAUNCH = 1792800000
FirstNight.configureLaunch(LAUNCH)
local CLOSES = LAUNCH + 60 * DAY

local function atLevel(level: number): ProfileSchema.Profile
	local profile = ProfileSchema.default()
	profile.Progression.Level = level
	return profile
end

return {
	["the window is the public launch plus 60 days and the config is valid"] = function()
		Expect.deepEqual(FirstNight.validate(), {})
		-- The shipped default is NOT SET: the window stays open until the owner sets the launch.
		Expect.equal(CONFIG.launchAt, 0, "no placeholder launch date")
		FirstNight.configureLaunch(0)
		Expect.equal(FirstNight.closesAt(), math.huge)
		Expect.truthy(FirstNight.windowOpen(LAUNCH + 365 * DAY), "unset never expires")
		FirstNight.configureLaunch(LAUNCH)
		Expect.equal(os.date("!%Y-%m-%dT%H:%M:%SZ", LAUNCH), "2026-10-24T00:00:00Z")
		Expect.equal(CONFIG.windowDays, 60)
		Expect.equal(CONFIG.level, 2)
		Expect.equal(FirstNight.closesAt(), CLOSES)
		Expect.equal(os.date("!%Y-%m-%d", CLOSES), "2026-12-23")
		Expect.truthy(FirstNight.windowOpen(CLOSES - 1))
		Expect.falsy(FirstNight.windowOpen(CLOSES))
		Expect.equal(
			RetentionRewardConfig.STATUS.FIRST_NIGHT,
			"PLACEHOLDER",
			"launchAt is the owner's"
		)
	end,

	["reaching Level 2 inside the window grants it, before launch and on the last second"] = function()
		for _, now in { 0, LAUNCH - 30 * DAY, LAUNCH, LAUNCH + 10 * DAY, CLOSES - 1 } do
			local profile = atLevel(2)
			Expect.falsy(FirstNight.earned(profile))
			Expect.truthy(FirstNight.grantIfEarned(profile, now), "granted at " .. now)
			Expect.truthy(FirstNight.earned(profile))
			local entry = profile.Entitlements[FirstNight.KEY]
			Expect.equal(entry.At, now)
			Expect.equal(entry.Source, "milestone")
		end
	end,

	["Level 1 never grants it"] = function()
		local profile = atLevel(1)
		Expect.falsy(FirstNight.grantIfEarned(profile, LAUNCH))
		Expect.falsy(FirstNight.earned(profile))
		Expect.equal(next(profile.Entitlements), nil)
	end,

	["reaching Level 2 after the window does not grant it"] = function()
		for _, now in { CLOSES, CLOSES + 1, CLOSES + 365 * DAY } do
			local profile = atLevel(2)
			Expect.falsy(FirstNight.grantIfEarned(profile, now), "no grant at " .. now)
			Expect.falsy(FirstNight.earned(profile))
			-- Higher levels reached late do not earn it either.
			local high = atLevel(40)
			Expect.falsy(FirstNight.grantIfEarned(high, now))
			Expect.falsy(FirstNight.earned(high))
		end
		-- Through the milestone hook both server paths use: the late Level 2 pays its level
		-- milestone but not First Night.
		local late = atLevel(2)
		Milestones.grantReached(late, Milestones.DEFAULT, CLOSES + DAY)
		Expect.truthy(late.Entitlements["milestone:level_2"] ~= nil)
		Expect.falsy(FirstNight.earned(late))
	end,

	["a Level 2 paid inside the window still earns it when first seen after it closed"] = function()
		local profile = atLevel(2)
		profile.Entitlements["milestone:level_2"] =
			{ Source = "milestone", At = CLOSES - 5, Summary = "coins=10" }
		Expect.truthy(FirstNight.grantIfEarned(profile, CLOSES + 3 * DAY))
		Expect.truthy(FirstNight.earned(profile))
		-- Evidence from after the window does not count.
		local late = atLevel(2)
		late.Entitlements["milestone:level_2"] =
			{ Source = "milestone", At = CLOSES + 5, Summary = "coins=10" }
		Expect.falsy(FirstNight.grantIfEarned(late, CLOSES + 6))
	end,

	["it is granted exactly once and pays nothing"] = function()
		local profile = atLevel(2)
		Expect.truthy(FirstNight.grantIfEarned(profile, LAUNCH + 100))
		local coins, xp = profile.Wallet.Coins, profile.Progression.LifetimeXP
		local cosmetics = profile.Inventory.Cosmetics
		Expect.falsy(FirstNight.grantIfEarned(profile, LAUNCH + 200), "second call is a no-op")
		Expect.falsy(FirstNight.grantIfEarned(profile, LAUNCH + 90 * DAY))
		Expect.equal(
			profile.Entitlements[FirstNight.KEY].At,
			LAUNCH + 100,
			"the grant time is kept"
		)
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(coins, 0, "an identity reward, not Coins")
		Expect.equal(profile.Progression.LifetimeXP, xp)
		Expect.equal(next(cosmetics), nil, "no inventory item: no power, nothing to trade")
		-- The milestone hook is idempotent too.
		Milestones.grantReached(profile, Milestones.DEFAULT, LAUNCH + 300)
		Milestones.grantReached(profile, Milestones.DEFAULT, LAUNCH + 400)
		Expect.equal(profile.Entitlements[FirstNight.KEY].At, LAUNCH + 100)
	end,

	["the server grants it when a claim levels the account to 2"] = function()
		local hub = Fakes.platform({
			flags = { dailyRewards = true },
			clock = Fakes.clock(LAUNCH + 2 * DAY),
		})
		local profile = hub.join(1, function(p)
			p.Progression.Level = 1
			p.Progression.XP = Progression.xpToNext(1) - 10
			p.DailyRewards.Streak = 2 -- the next daily entry is 100 XP
		end)
		Expect.falsy(FirstNight.earned(profile))
		local claimed = hub.request(1, "reward.daily", {})
		Expect.truthy(claimed.ok, tostring(claimed.code))
		Expect.equal(profile.Progression.Level, 2)
		Expect.truthy(FirstNight.earned(profile), "granted on the server, with the level")
		Expect.deepEqual(ProfileMigrations.shapeProblems(profile :: any), {})
	end,

	["it survives a save and load, and the profile shape stays valid"] = function()
		local profile = atLevel(2)
		FirstNight.grantIfEarned(profile, LAUNCH + 5)
		local loaded = ProfileMigrations.load(profile)
		Expect.equal(loaded.profile.Version, ProfileSchema.VERSION)
		Expect.truthy(FirstNight.earned(loaded.profile))
		Expect.deepEqual(ProfileMigrations.shapeProblems(loaded.profile :: any), {})
		-- An old profile (before First Night existed) gains nothing from migration; it is earned
		-- by play when it next settles or claims.
		local old = ProfileSchema.default() :: any
		old.Version = 6
		old.Progression.Level = 3
		local migrated = ProfileMigrations.load(old).profile
		Expect.falsy(FirstNight.earned(migrated), "migration pays nothing")
		Expect.truthy(FirstNight.grantIfEarned(migrated, LAUNCH + 1), "the next hook grants it")
	end,

	["it is not for sale: no store item, crate, promo or code can grant it"] = function()
		for _, item in LaunchCatalog.DEFAULT.items do
			local text = string.lower(item.id .. " " .. item.displayName)
			local named = string.find(text, "first night", 1, true)
				or string.find(text, "first_night", 1, true)
				or string.find(text, "founder", 1, true)
			if named then
				-- The one First Night identity: earned by First Night only, never sold or rolled.
				Expect.equal(item.id, "title_first_night")
				Expect.deepEqual(item.acquisition, { "FIRST_NIGHT" })
				Expect.equal(item.coins, nil)
				Expect.equal(item.robux, nil)
				Expect.falsy(item.crateEligible)
			end
		end
		for _, campaign in PromoRewards.CAMPAIGNS do
			Expect.falsy(string.find(campaign.key, "founder:", 1, true), campaign.key)
			Expect.falsy(string.find(campaign.key, "first_night", 1, true), campaign.key)
		end
		Expect.truthy(string.match(FirstNight.KEY, "^founder:") ~= nil)
	end,

	["the profile card shows it as a founder tag, only when earned"] = function()
		local profile = atLevel(2)
		local before = ProfileCard.public(profile, CosmeticCatalog.DEFAULT)
		Expect.deepEqual(before.founder, {})
		FirstNight.grantIfEarned(profile, LAUNCH + 1)
		local after = ProfileCard.public(profile, CosmeticCatalog.DEFAULT)
		Expect.deepEqual(after.founder, { "first_night" })
		Expect.deepEqual(
			ProfileCard.self(profile, CosmeticCatalog.DEFAULT).founder,
			{ "first_night" }
		)
	end,

	["the Hub retention block and the Rewards list show earned, earnable and closed"] = function()
		local flags = FeatureFlags.resolve(nil)
		-- Level 1 inside the window: earnable, with the deadline.
		local fresh = ProfileSchema.default()
		local open = RetentionStatus.build(fresh, LAUNCH + DAY, flags)
		Expect.equal(open.firstNight.earned, false)
		Expect.equal(open.firstNight.open, true)
		Expect.equal(open.firstNight.closesAt, CLOSES)
		local view = RetentionView.build({ serverTime = LAUNCH + DAY, retention = open } :: any)
		local founder = view.sections[#view.sections]
		Expect.equal(founder.id, "founder")
		Expect.equal(founder.rows[1].title, "First Night")
		Expect.equal(founder.rows[1].state, "later")
		Expect.truthy(string.find(founder.rows[1].detail :: string, "Level 2 by Dec 23", 1, true))
		-- Earned: a done row, kept after the window closes.
		local earned = atLevel(2)
		FirstNight.grantIfEarned(earned, LAUNCH + DAY)
		for _, now in { LAUNCH + 2 * DAY, CLOSES + 30 * DAY } do
			local status = RetentionStatus.build(earned, now, flags)
			Expect.equal(status.firstNight.earned, true)
			local row = RetentionView.build({ serverTime = now, retention = status } :: any)
			local last = row.sections[#row.sections]
			Expect.equal(last.id, "founder")
			Expect.equal(last.rows[1].state, "done")
		end
		-- Closed and not earned: nothing to show.
		local closed = RetentionStatus.build(ProfileSchema.default(), CLOSES + DAY, flags)
		Expect.equal(closed.firstNight.open, false)
		local none = RetentionView.build({ serverTime = CLOSES + DAY, retention = closed } :: any)
		for _, section in none.sections do
			Expect.truthy(section.id ~= "founder")
		end
	end,

	["before the owner sets launch the founder row has no date and never errors (Studio crash 2026-10-20)"] = function()
		-- launchAt unset: the window is open-ended (closesAt = math.huge), which os.date cannot format.
		local retention = {
			level = 1,
			firstNight = {
				title = "First Night",
				open = true,
				earned = false,
				level = 2,
				closesAt = math.huge,
			},
		}
		local view = RetentionView.build({ serverTime = LAUNCH, retention = retention } :: any)
		local founder = view.sections[#view.sections]
		Expect.equal(founder.id, "founder")
		Expect.equal(founder.rows[1].detail, "Reach Level 2 for the founder title and badge")
	end,
}
