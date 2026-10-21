--!strict
-- The Battle Pass book (Screens/Hub/PassBook): every answer behind it, engine-free. It is built
-- from the Hub's `battlePass` section (Platform/HubState.passBook: progress, claimed tiers per
-- track and, per tier, what a CLAIM would actually grant) and, for the premium purchase, the
-- `pass` row of the server's `store.catalog` answer. Nothing here invents a reward, a date or a
-- price:
--   * an item is named only when the server says a claim grants it AND the shared catalog knows
--     it; a manifest row whose art is not finished arrives as `pending` and is a calm "Art coming"
--     plate with NO claim;
--   * dates are shown only when the server provides them (an unscheduled pass has no pass); the
--     season countdown reads the server's `endsAt` against server time (Session.serverNow), never
--     the player's own clock (`PassBookView.countdown`);
--   * premium is a BUY only when `pass.productId > 0` (the server zeroes it unless sales are open,
--     every premium row is finished and a product exists); otherwise "Not on sale yet";
--   * the purchase is confirmed only by the server's answer (`premiumOwned`), never by the prompt.
-- Claim All is a sequence of the same single claims, stopping at the first failure (`runClaims`).

local Catalog = script.Parent.Parent.Catalog
local LaunchCatalog = require(Catalog.LaunchCatalog)
local MonsterCatalog = require(Catalog.MonsterCatalog)
local SliceViews = require(script.Parent.SliceViews)

local PassBookView = {}

PassBookView.KICKER = "Battle Pass"
PassBookView.POLICY =
	"Looks only: a pass never changes a match. Rewards are not promised to stay exclusive forever; if one returns, we will say so."
PassBookView.ART_COMING = "Art coming"
PassBookView.ART_COMING_LINE =
	"This reward is still being finished. It cannot be claimed yet and nothing is held back."
PassBookView.NOT_ON_SALE = "Not on sale yet"
PassBookView.NOT_ON_SALE_LINE = "The premium track is a preview for now. The free track is yours."
PassBookView.OWNED_LINE =
	"Premium track unlocked. Its rewards are yours to claim as you reach them."
PassBookView.WAITING_LINE =
	"Waiting for Roblox to confirm. Your premium rewards appear here once it is saved."
PassBookView.BUY_LINE = "Unlocks the premium track for this pass. Looks only."
PassBookView.PREMIUM_LOCKED = "Premium"
PassBookView.ENTRY_TITLE = "Battle Pass"
PassBookView.ENTRY_BUTTON = "Open pass"
PassBookView.LOADING_LABEL = "Checking the shop"
-- One Claim All press sends at most this many claims (the reward bucket allows a burst of 12 and is
-- shared with the dailies); the rest are one more press away.
PassBookView.CLAIM_BATCH = 10

export type Track = "free" | "premium"
export type CellState = "pending" | "locked" | "premiumLocked" | "claimable" | "claimed"
export type PreviewKind = "identity" | "skin" | "emote" | "anim" | "coins" | "plate"

export type Cell = {
	track: Track,
	tier: number,
	state: CellState,
	itemId: string?,
	title: string, -- the reward's name ("Art coming" for an unfinished row)
	kindLabel: string?, -- "Skin", "Title" ...
	monsterName: string?,
	coins: number?,
	note: string?, -- a quiet second line ("+100 Coins", "Reach tier 5", "Premium")
	preview: PreviewKind,
	identityKind: string?, -- title | nameplate | banner | badge (Ink/Identity.preview)
	style: string?, -- the IdentityStyles key
	monsterId: string?,
	clipRole: string?, -- idle | select | ready | result (the hero preview clip)
	canClaim: boolean,
}

export type Tier = {
	tier: number,
	xp: number,
	reached: boolean,
	current: boolean,
	free: Cell?,
	premium: Cell?,
}

export type Claim = { tier: number, track: Track }

export type PremiumPlate = {
	state: "owned" | "buy" | "waiting" | "notOnSale" | "loading",
	label: string,
	line: string,
	priceText: string?,
	productId: number,
	canBuy: boolean,
}

export type View = {
	available: boolean,
	name: string,
	tier: number,
	maxTier: number,
	xp: number,
	fraction: number,
	progressText: string,
	complete: boolean,
	nextText: string?,
	tiers: { Tier },
	premium: PremiumPlate,
	policy: string,
	window: string?, -- "Runs 21 Oct 2026 to 01 Dec 2026 (UTC)", only when the server gave dates
	endsAt: number?, -- the season end (UTC seconds) the countdown reads, only from the server
	claims: { Claim }, -- every claimable cell in tier order
	batch: { Claim }, -- what one Claim All press sends: the first CLAIM_BATCH of them
	claimAllLabel: string?,
	selected: Claim?, -- where the book opens: the first claimable, else the next reward
}

local KIND_LABEL: { [string]: string } = {
	skin = "Skin",
	emote = "Emote",
	title = "Title",
	nameplate = "Nameplate",
	banner = "Banner",
	badge = "Badge",
	stamp = "Stamp",
	readyAnim = "Ready animation",
	resultPose = "Result pose",
	selectAnim = "Select animation",
	socialIdle = "Idle",
	inkwork = "Inkwork",
	abilityVfx = "Effect",
}
local IDENTITY_KIND: { [string]: string } = {
	title = "title",
	nameplate = "nameplate",
	banner = "banner",
	badge = "badge",
	stamp = "badge",
}
local CLIP_ROLE: { [string]: string } = {
	readyAnim = "ready",
	resultPose = "result",
	selectAnim = "select",
	socialIdle = "idle",
}

local function group(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local grouped, n = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if n == 0 then
			return text
		end
	end
end

local function set(list: any): { [number]: boolean }
	local out: { [number]: boolean } = {}
	if typeof(list) == "table" then
		for _, tier in list do
			if typeof(tier) == "number" then
				out[tier] = true
			end
		end
	end
	return out
end

local function styleOf(item: LaunchCatalog.Item): string?
	local ref = item.previewRef
	if typeof(ref) ~= "string" then
		return nil
	end
	return string.match(ref, "^style:([%w_]+)$")
end

type Look = {
	title: string,
	itemId: string?,
	kindLabel: string?,
	monsterName: string?,
	preview: PreviewKind,
	identityKind: string?,
	style: string?,
	monsterId: string?,
	clipRole: string?,
}

-- The reward's look: what it is and how the book previews it.
local function describe(raw: any, items: { [string]: LaunchCatalog.Item }): Look
	local coins = if typeof(raw.coins) == "number" and raw.coins > 0 then raw.coins else nil
	local id = if typeof(raw.item) == "string" then raw.item else nil
	local item = if id then items[id] else nil
	if not item then
		if coins then
			return { title = group(coins) .. " Coins", kindLabel = "Coins", preview = "coins" }
		end
		return { title = PassBookView.ART_COMING, preview = "plate" }
	end
	local monster = if item.monsterId then MonsterCatalog.get(item.monsterId) else nil
	local identity = IDENTITY_KIND[item.kind]
	local preview: PreviewKind = "plate"
	if identity then
		preview = "identity"
	elseif item.kind == "skin" then
		preview = "skin"
	elseif item.kind == "emote" then
		preview = "emote"
	elseif CLIP_ROLE[item.kind] then
		preview = "anim"
	end
	return {
		title = item.displayName,
		itemId = item.id,
		kindLabel = KIND_LABEL[item.kind] or "Reward",
		monsterName = if monster then monster.displayName else nil,
		preview = preview,
		identityKind = identity,
		style = styleOf(item),
		monsterId = item.monsterId,
		clipRole = CLIP_ROLE[item.kind],
	}
end

local function noteFor(
	state: CellState,
	tier: number,
	itemId: string?,
	coins: number?,
	itemPending: boolean
): string?
	local isClaimed = state == "claimed"
	local isLocked = state == "locked"
	local isPremiumLocked = state == "premiumLocked"
	if itemId and coins then
		return "+" .. group(coins) .. " Coins"
	elseif coins and itemPending and not isClaimed then
		-- The Coins are real; the unfinished item grants nothing.
		return "Its item is still being finished"
	elseif isLocked then
		return "Reach tier " .. tier
	elseif isPremiumLocked then
		return PassBookView.PREMIUM_LOCKED
	end
	return nil
end

local function cell(
	raw: any,
	track: Track,
	tier: number,
	reached: boolean,
	claimed: { [number]: boolean },
	premiumOwned: boolean,
	items: { [string]: LaunchCatalog.Item }
): Cell?
	if typeof(raw) ~= "table" then
		return nil
	end
	local look = describe(raw, items)
	local itemId = look.itemId
	local coins: number? = if typeof(raw.coins) == "number" and raw.coins > 0
		then raw.coins
		else nil
	-- A reward the server will not grant (pending) or the catalog cannot name is never claimable.
	local grants = itemId ~= nil or coins ~= nil
	local state: CellState
	if claimed[tier] then
		state = "claimed"
	elseif not grants then
		state = "pending"
	elseif not reached then
		state = "locked"
	elseif track == "premium" and not premiumOwned then
		state = "premiumLocked"
	else
		state = "claimable"
	end
	local note = noteFor(state, tier, itemId, coins, raw.pending == true)
	return {
		track = track,
		tier = tier,
		state = state,
		itemId = itemId,
		title = look.title,
		kindLabel = look.kindLabel,
		monsterName = look.monsterName,
		coins = coins,
		note = note,
		preview = look.preview,
		identityKind = look.identityKind,
		style = look.style,
		monsterId = look.monsterId,
		clipRole = look.clipRole,
		canClaim = state == "claimable",
	}
end

local function premiumPlate(bp: any, pass: any, waiting: boolean, loading: boolean): PremiumPlate
	local owned = (typeof(bp) == "table" and bp.premiumOwned == true)
		or (typeof(pass) == "table" and pass.premiumOwned == true)
	if owned then
		return {
			state = "owned",
			label = "Premium unlocked",
			line = PassBookView.OWNED_LINE,
			productId = 0,
			canBuy = false,
		}
	end
	if loading and not waiting then
		return {
			state = "loading",
			label = PassBookView.LOADING_LABEL,
			line = "",
			productId = 0,
			canBuy = false,
		}
	end
	local productId = if typeof(pass) == "table" and typeof(pass.productId) == "number"
		then pass.productId
		else 0
	local price = if typeof(pass) == "table" and typeof(pass.premiumRobux) == "number"
		then pass.premiumRobux
		else 0
	if waiting then
		return {
			state = "waiting",
			label = "Waiting",
			line = PassBookView.WAITING_LINE,
			priceText = if price > 0 then group(price) else nil,
			productId = productId,
			canBuy = false,
		}
	end
	if productId > 0 and price > 0 then
		return {
			state = "buy",
			label = "Unlock premium",
			line = PassBookView.BUY_LINE,
			priceText = group(price),
			productId = productId,
			canBuy = true,
		}
	end
	return {
		state = "notOnSale",
		label = PassBookView.NOT_ON_SALE,
		line = PassBookView.NOT_ON_SALE_LINE,
		productId = 0,
		canBuy = false,
	}
end

local function validWindow(bp: any): boolean
	local s, e = bp.startsAt, bp.endsAt
	return typeof(s) == "number" and typeof(e) == "number" and s > 0 and e > s
end

local function windowText(bp: any): string?
	if not validWindow(bp) then
		return nil
	end
	return string.format(
		"Runs %s to %s (UTC)",
		tostring(os.date("!%d %b %Y", bp.startsAt)),
		tostring(os.date("!%d %b %Y", bp.endsAt))
	)
end

-- The season countdown from the server's end time and server time: days and hours while more
-- than a day is left ("Season ends in 40d 16h"), hours and minutes on the last day, minutes in
-- the last hour. Nil once the season is over (the pass then simply stops running).
function PassBookView.countdown(endsAt: number?, now: number): string?
	if typeof(endsAt) ~= "number" or endsAt <= 0 then
		return nil
	end
	local left = math.floor(endsAt - now)
	if left <= 0 then
		return nil
	end
	local days = left // 86400
	local hours = (left % 86400) // 3600
	local minutes = (left % 3600) // 60
	if days >= 1 then
		return string.format("Season ends in %dd %dh", days, hours)
	elseif hours >= 1 then
		return string.format("Season ends in %dh %dm", hours, minutes)
	elseif minutes >= 1 then
		return string.format("Season ends in %dm", minutes)
	end
	return "Season ends in under a minute"
end

local EMPTY_PREMIUM: PremiumPlate = {
	state = "notOnSale",
	label = PassBookView.NOT_ON_SALE,
	line = PassBookView.NOT_ON_SALE_LINE,
	productId = 0,
	canBuy = false,
}

export type Options = { waiting: boolean?, loading: boolean?, catalog: LaunchCatalog.Catalog? }

-- `state`: the Hub view (query.hub); `store`: the latest `store.catalog` answer, or nil while it
-- has not arrived (premium then reads "Not on sale yet", never a BUY); `o.waiting`: the premium
-- prompt finished and the server has not confirmed yet.
function PassBookView.build(
	state: any,
	store: any,
	o: {
		waiting: boolean?,
		loading: boolean?,
		catalog: LaunchCatalog.Catalog?,
	}?
): View
	local bp = if typeof(state) == "table" then state.battlePass else nil
	if typeof(bp) ~= "table" or typeof(bp.tiers) ~= "table" then
		return {
			available = false,
			name = "Battle Pass",
			tier = 0,
			maxTier = 0,
			xp = 0,
			fraction = 0,
			progressText = "",
			complete = false,
			tiers = {},
			premium = EMPTY_PREMIUM,
			policy = PassBookView.POLICY,
			claims = {},
			batch = {},
		}
	end
	local items = ((o and o.catalog) or LaunchCatalog.DEFAULT).byId
	local opts: Options = o or {}
	local pass = if typeof(store) == "table" then store.pass else nil
	local plate = premiumPlate(bp, pass, opts.waiting == true, opts.loading == true)
	local premiumOwned = plate.state == "owned"
	local claimedFree = set(bp.claimedFree)
	local claimedPremium = set(bp.claimedPremium)
	local tier = if typeof(bp.tier) == "number" then bp.tier else 0
	local xp = if typeof(bp.xp) == "number" then bp.xp else 0

	local tiers: { Tier } = {}
	local claims: { Claim } = {}
	for _, raw in bp.tiers do
		if typeof(raw) ~= "table" or typeof(raw.tier) ~= "number" then
			continue
		end
		local n = raw.tier
		local reached = n <= tier
		local free = cell(raw.free, "free", n, reached, claimedFree, premiumOwned, items)
		local premium =
			cell(raw.premium, "premium", n, reached, claimedPremium, premiumOwned, items)
		if free and free.canClaim then
			table.insert(claims, { tier = n, track = "free" })
		end
		if premium and premium.canClaim then
			table.insert(claims, { tier = n, track = "premium" })
		end
		table.insert(tiers, {
			tier = n,
			xp = if typeof(raw.xp) == "number" then raw.xp else 0,
			reached = reached,
			current = n == tier,
			free = free,
			premium = premium,
		})
	end
	table.sort(tiers, function(a, b)
		return a.tier < b.tier
	end)

	local batch: { Claim } = {}
	for index = 1, math.min(#claims, PassBookView.CLAIM_BATCH) do
		table.insert(batch, claims[index])
	end

	local maxTier = #tiers
	local base = 0
	for _, entry in tiers do
		if entry.tier == tier then
			base = entry.xp
		end
	end
	local nextXp = if typeof(bp.nextTierXp) == "number" then bp.nextTierXp else nil
	local complete = nextXp == nil and tier >= maxTier and maxTier > 0
	local fraction = 1
	local progressText = "Pass complete"
	if nextXp then
		local span = math.max(1, nextXp - base)
		fraction = math.clamp((xp - base) / span, 0, 1)
		progressText =
			string.format("%s / %s XP to tier %d", group(xp - base), group(span), tier + 1)
	end

	-- The next reward to look forward to: the first free reward above the current tier, else the
	-- first premium one (named only because the server says it grants).
	local nextText: string? = nil
	for _, entry in tiers do
		if entry.tier > tier then
			local pick = if entry.free and entry.free.state ~= "pending"
				then entry.free
				elseif entry.premium and entry.premium.state ~= "pending" then entry.premium
				else nil
			if pick then
				nextText = string.format("Next reward, tier %d: %s", entry.tier, pick.title)
				break
			end
		end
	end

	local selected: Claim? = claims[1]
	if not selected then
		for _, entry in tiers do
			if entry.tier > tier then
				local pick = entry.free or entry.premium
				if pick then
					selected = { tier = entry.tier, track = pick.track }
					break
				end
			end
		end
	end
	if not selected and tiers[1] then
		local first = tiers[1].free or tiers[1].premium
		selected = if first then { tier = first.tier, track = first.track } else nil
	end

	return {
		available = true,
		name = if typeof(bp.name) == "string" then bp.name else "Battle Pass",
		tier = tier,
		maxTier = maxTier,
		xp = xp,
		fraction = fraction,
		progressText = progressText,
		complete = complete,
		nextText = nextText,
		tiers = tiers,
		premium = plate,
		policy = PassBookView.POLICY,
		window = windowText(bp),
		endsAt = if validWindow(bp) then bp.endsAt else nil,
		claims = claims,
		batch = batch,
		claimAllLabel = if #claims > PassBookView.CLAIM_BATCH
			then string.format("Claim next %d (of %d)", PassBookView.CLAIM_BATCH, #claims)
			elseif #claims > 1 then string.format("Claim all (%d)", #claims)
			else nil,
		selected = selected,
	}
end

function PassBookView.find(view: View, pick: Claim?): Cell?
	if not pick then
		return nil
	end
	for _, entry in view.tiers do
		if entry.tier == pick.tier then
			return if pick.track == "free" then entry.free else entry.premium
		end
	end
	return nil
end

-- The Rewards book's door: nil when there is no pass (no window, flag off). With `now` (server
-- time) it carries the season countdown, the same one the Pass Book shows.
export type Entry = {
	title: string,
	line: string,
	button: string,
	ready: number,
	countdown: string?,
}

function PassBookView.entry(state: any, store: any?, now: number?): Entry?
	local view = PassBookView.build(state, store)
	if not view.available then
		return nil
	end
	local ready = #view.claims
	local parts = { string.format("Tier %d of %d", view.tier, view.maxTier) }
	if ready > 0 then
		table.insert(parts, if ready == 1 then "1 reward ready" else ready .. " rewards ready")
	end
	return {
		title = view.name,
		line = table.concat(parts, " · "),
		button = PassBookView.ENTRY_BUTTON,
		ready = ready,
		countdown = if now then PassBookView.countdown(view.endsAt, now) else nil,
	}
end

-- CLAIM ALL ---------------------------------------------------------------------------------------

export type Summary = {
	landed: { Claim },
	failed: Claim?,
	code: string?,
	skipped: number, -- claims never attempted because an earlier one failed
}

-- Sends each claim in order through `send` (the one-claim intent: ok, code). Stops at the FIRST
-- failure: nothing after it is attempted.
function PassBookView.runClaims(claims: { Claim }, send: (Claim) -> (boolean, string?)): Summary
	local landed: { Claim } = {}
	for index, claim in claims do
		local ok, code = send(claim)
		if not ok then
			return { landed = landed, failed = claim, code = code, skipped = #claims - index }
		end
		table.insert(landed, claim)
	end
	return { landed = landed, failed = nil, code = nil, skipped = 0 }
end

-- What landed, by name, for the summary line ("Tier 3, Wax Seal").
function PassBookView.landedLines(view: View, landed: { Claim }): { string }
	local lines: { string } = {}
	for _, claim in landed do
		local found = PassBookView.find(view, claim)
		local what = if found then found.title else (claim.track .. " reward")
		table.insert(lines, string.format("Tier %d, %s", claim.tier, what))
	end
	return lines
end

function PassBookView.summaryText(summary: Summary): string
	local count = #summary.landed
	local plural = if count == 1 then "1 reward" else count .. " rewards"
	if summary.failed then
		local why = SliceViews.errorText(summary.code)
		if count == 0 then
			return why
		end
		return string.format("Claimed %s, then stopped. %s", plural, why)
	end
	if count == 0 then
		return "Nothing to claim yet."
	end
	return string.format("Claimed %s.", plural)
end

return table.freeze(PassBookView)
