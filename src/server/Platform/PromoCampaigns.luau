--!strict
-- The promo codes this game honours (Entitlements/PromoRewards campaigns). SERVER ONLY: this
-- module lives under ServerScriptService, so no code, reward or date here ever reaches a client;
-- the client sends only the text a player typed (`reward.promo`).
--
-- MIDNIGHTMAIL (owner decision 2026-10-21): 300 Coins, once per account (ledger key
-- "promo:midnight_mail_launch"), from the public launch until the end of Season 1,
-- 2026-12-01T16:00:00Z (1 Dec 2026, 10:00 CST). "From the public launch" is the owner's launch
-- moment, the same live-config value First Night uses (`firstNight.launchAt`): while it is 0
-- (not launched) the code answers "not active yet". In the private DEV universe the launch
-- condition is waived so the code can be tested there; the end date still applies.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PromoRewards = require(ReplicatedStorage.Shared.Entitlements.PromoRewards)

local PromoCampaigns = {}

PromoCampaigns.MIDNIGHT_MAIL_ID = "midnight_mail_launch" -- the analytics code id
PromoCampaigns.MIDNIGHT_MAIL_ENDS = 1796140800 -- 2026-12-01T16:00:00Z
PromoCampaigns.DEV_ENVIRONMENT = "private-dev"

-- Ledger key -> the low-cardinality id analytics may carry for a known code.
PromoCampaigns.ANALYTICS_IDS = table.freeze({
	["promo:midnight_mail_launch"] = PromoCampaigns.MIDNIGHT_MAIL_ID,
})

-- The campaign list for a server: `launchAt` is live config `firstNight.launchAt` (UTC seconds, 0
-- = not launched); `environmentName` is the platform environment ("private-dev", "production",
-- or nil in Studio and specs).
function PromoCampaigns.build(launchAt: number, environmentName: string?): { PromoRewards.Campaign }
	local opensAt = if environmentName == PromoCampaigns.DEV_ENVIRONMENT
		then 0
		elseif launchAt > 0 then launchAt
		else math.huge
	return {
		{
			key = "promo:midnight_mail_launch",
			source = "code",
			rewards = { coins = 300 },
			code = "MIDNIGHTMAIL",
			opensAt = opensAt,
			-- Inclusive in PromoRewards (`now > closesAt` is closed), so the last valid second
			-- is one before the season end.
			closesAt = PromoCampaigns.MIDNIGHT_MAIL_ENDS - 1,
		},
	}
end

return table.freeze(PromoCampaigns)
