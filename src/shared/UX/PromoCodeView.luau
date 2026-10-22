--!strict
-- The Codes panel's words (Screens/CodesPanel), engine-free. The client sends only what the player
-- typed (`reward.promo`); every answer here is read from the server's result, never assumed:
-- the reward shown on success is the one the server says it granted.

local PromoCodeView = {}

export type State = "redeemed" | "alreadyRedeemed" | "invalid" | "expired" | "notActive" | "retry"

export type Answer = {
	state: State,
	stamp: string, -- the short state word on the slip
	line: string, -- one sentence under it
	reward: string?, -- "+300 Coins" on success
	good: boolean,
}

PromoCodeView.TITLE = "Codes"
PromoCodeView.PLACEHOLDER = "Enter a code"
PromoCodeView.BUTTON = "Redeem"
PromoCodeView.MAX_LENGTH = 32

-- What the player typed, trimmed; nil when there is nothing to send.
function PromoCodeView.clean(text: string): string?
	local trimmed = string.match(text, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return nil
	end
	return string.sub(trimmed, 1, PromoCodeView.MAX_LENGTH)
end

local function rewardText(rewards: any): string?
	if typeof(rewards) ~= "table" then
		return nil
	end
	local parts = {}
	local coins = rewards.coins
	if typeof(coins) == "number" and coins > 0 then
		table.insert(parts, string.format("+%d Coins", coins))
	end
	local xp = rewards.xp
	if typeof(xp) == "number" and xp > 0 then
		table.insert(parts, string.format("+%d XP", xp))
	end
	return if #parts > 0 then table.concat(parts, " · ") else nil
end

-- The answer for a `reward.promo` result ({ ok, code, data }).
function PromoCodeView.answer(result: any): Answer
	if typeof(result) == "table" and result.ok == true then
		local data = result.data
		return {
			state = "redeemed",
			stamp = "Redeemed",
			line = "It's in your wallet.",
			reward = rewardText(if typeof(data) == "table" then data.rewards else nil),
			good = true,
		}
	end
	local code = if typeof(result) == "table" then result.code else nil
	if code == "REWARD_ALREADY_CLAIMED" then
		return {
			state = "alreadyRedeemed",
			stamp = "Already redeemed",
			line = "This account has already used that code.",
			good = false,
		}
	elseif code == "PROMO_CODE_INVALID" or code == "REQUEST_INVALID" then
		return {
			state = "invalid",
			stamp = "Invalid code",
			line = "Check the spelling and try again.",
			good = false,
		}
	elseif code == "PROMO_CODE_EXPIRED" then
		return {
			state = "expired",
			stamp = "Expired",
			line = "That code has ended.",
			good = false,
		}
	elseif code == "PROMO_CODE_NOT_ACTIVE" then
		return {
			state = "notActive",
			stamp = "Not active yet",
			line = "That code isn't open yet. Check back soon.",
			good = false,
		}
	end
	return {
		state = "retry",
		stamp = "Try again",
		line = "That didn't go through. Try again in a moment.",
		good = false,
	}
end

return table.freeze(PromoCodeView)
