--!strict
-- The Curiosity Shop's daily FEATURED pick: pure and deterministic (docs/design/SHOP_PRESENTATION_V2.md).
-- Presentation only: the server still checks every price and ownership on the purchase intents.
--
-- The caller lists the real, sellable-in-this-place candidates in a FIXED order (Coin monsters,
-- then the buyable cosmetics, then one Coin pack) and says which the player owns. The pick starts
-- at `day mod #candidates` (UTC day number) and walks forward to the first candidate that is not
-- owned and can be bought. The same day gives the same pick; the next day starts one step later.
-- Owning something never reshuffles the other days, and an owned item is never featured while an
-- unowned one exists. When nothing qualifies the pick is nil and the caller keeps its static choice.
-- No discount, no timer and no scarcity claim exists here: the copy is "Featured today".

local ShopFeatured = {}

ShopFeatured.SECONDS_PER_DAY = 86400
ShopFeatured.TODAY_LINE = "Featured today"

export type Candidate = {
	key: string, -- a stable id: a monster id, an item id, or "pack:<id>"
	owned: boolean,
	purchasable: boolean, -- can be bought in this place right now (real, FINAL, a product exists)
}

-- The UTC day number of a unix time (Roblox's os.time / workspace:GetServerTimeNow are UTC).
function ShopFeatured.dayOf(unixSeconds: number): number
	return math.floor(unixSeconds / ShopFeatured.SECONDS_PER_DAY)
end

-- The index into `candidates` to feature on `day`, or nil when nothing qualifies.
function ShopFeatured.pick(candidates: { Candidate }, day: number): number?
	local count = #candidates
	if count == 0 then
		return nil
	end
	local start = math.floor(day) % count
	for step = 0, count - 1 do
		local index = (start + step) % count + 1
		local candidate = candidates[index]
		if candidate.purchasable and not candidate.owned then
			return index
		end
	end
	return nil
end

return ShopFeatured
