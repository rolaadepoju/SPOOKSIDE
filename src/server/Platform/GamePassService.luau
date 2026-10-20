--!strict
-- Server-side Game Pass ownership (Catalog/GamePassCatalog, docs/architecture/ECONOMY.md "Game
-- Passes"). The server asks Roblox through a PORT (Ports.GamePassPort, MarketplaceService:
-- UserOwnsGamePassAsync in Roblox, an in-memory fake in the specs) and never trusts a client claim
-- of ownership. Rules:
--   * a pass whose id is 0 in this universe (Economy/ProductIds.gamePasses) is not for sale: it is
--     never asked about and never owned;
--   * answers are cached per player for the session; the cache is refreshed for that player when
--     MarketplaceService.PromptGamePassPurchaseFinished fires (`refresh`) and dropped when the
--     player leaves (`forget`);
--   * a failed lookup is NOT cached and counts as not owned for that call (fail closed), retried
--     after RETRY_SECONDS;
--   * ownership only ever unlocks identity marks and slot counts (Entitlements/GamePassEntitlements).
--     Nothing under Gameplay/ reads it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local GamePassCatalog = require(Shared.Catalog.GamePassCatalog)
local GamePassEntitlements = require(Shared.Entitlements.GamePassEntitlements)
local ProductIds = require(Shared.Economy.ProductIds)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local Ports = require(script.Parent.Ports)

type Owned = GamePassEntitlements.Owned

type Entry = {
	owned: Owned,
	known: { [string]: boolean }, -- pass id -> a successful lookup was cached
	retryAt: number,
	loading: boolean,
	announced: { [string]: boolean },
}

export type Service = {
	port: Ports.GamePassPort?,
	idOf: (passId: string) -> number,
	now: () -> number,
	players: { [number]: Entry },
	-- Called once per (player, pass) the first time ownership is confirmed this session.
	onOwned: ((userId: number, passId: string) -> ())?,
}

local GamePassService = {}

GamePassService.RETRY_SECONDS = 30

-- `idOf` maps a pass id to this universe's Game Pass id (default: Economy/ProductIds); `now` is a
-- clock in seconds. A nil port means the platform has no Roblox adapter: nothing is ever owned.
function GamePassService.new(
	port: Ports.GamePassPort?,
	idOf: ((string) -> number)?,
	now: (() -> number)?
): Service
	local universe = ProductIds.currentUniverse()
	return {
		port = port,
		idOf = idOf or function(passId: string): number
			local pass = GamePassCatalog.get(passId)
			return if pass then ProductIds.gamePass(universe, pass.productKey) else 0
		end,
		now = now or os.clock,
		players = {},
		onOwned = nil,
	}
end

local function entryOf(service: Service, userId: number): Entry
	local entry = service.players[userId]
	if not entry then
		entry = {
			owned = {},
			known = {},
			retryAt = -math.huge,
			loading = false,
			announced = {},
		}
		service.players[userId] = entry
	end
	return entry
end

-- Whether the pass can be bought/owned in this universe (a real Game Pass id).
function GamePassService.configured(service: Service, passId: string): boolean
	return service.idOf(passId) > 0
end

local function lookup(service: Service, userId: number, passId: string, entry: Entry): boolean
	local gamePassId = service.idOf(passId)
	local port = service.port
	if gamePassId <= 0 or not port then
		entry.owned[passId] = nil
		entry.known[passId] = true
		return false
	end
	local ok, owns = port.owns(userId, gamePassId)
	if not ok then
		entry.retryAt = service.now() + GamePassService.RETRY_SECONDS
		return false
	end
	entry.known[passId] = true
	if owns then
		entry.owned[passId] = true
	else
		entry.owned[passId] = nil
	end
	if owns and not entry.announced[passId] then
		entry.announced[passId] = true
		local listener = service.onOwned
		if listener then
			listener(userId, passId)
		end
	end
	return owns
end

-- Looks up every pass not yet known for this player (may yield). A failed lookup waits
-- RETRY_SECONDS before the next try.
function GamePassService.load(service: Service, userId: number)
	local entry = entryOf(service, userId)
	if entry.loading or service.now() < entry.retryAt then
		return
	end
	entry.loading = true
	for _, pass in GamePassCatalog.PASSES do
		if not entry.known[pass.id] then
			lookup(service, userId, pass.id, entry)
		end
	end
	entry.loading = false
end

-- The passes this player owns (a copy). Loads missing answers first (may yield once per session).
function GamePassService.owned(service: Service, userId: number): Owned
	GamePassService.load(service, userId)
	return table.clone(entryOf(service, userId).owned)
end

-- The passes already known to be owned, WITHOUT asking Roblox (never yields): for read-only
-- views built inside a synchronous state read. Empty until `load` ran for the player.
function GamePassService.peek(service: Service, userId: number): Owned
	local entry = service.players[userId]
	return if entry then table.clone(entry.owned) else {}
end

function GamePassService.has(service: Service, userId: number, passId: string): boolean
	return GamePassService.owned(service, userId)[passId] == true
end

function GamePassService.limits(service: Service, userId: number): GamePassEntitlements.Limits
	return GamePassEntitlements.limits(GamePassService.owned(service, userId))
end

-- The purchase prompt closed for this player (PromptGamePassPurchaseFinished): re-reads the pass
-- with that Game Pass id (every pass when `gamePassId` is nil). The prompt's own `wasPurchased`
-- flag is never trusted, only Roblox's answer. May yield.
function GamePassService.refresh(service: Service, userId: number, gamePassId: number?)
	local entry = entryOf(service, userId)
	for _, pass in GamePassCatalog.PASSES do
		local id = service.idOf(pass.id)
		if id > 0 and (gamePassId == nil or gamePassId == id) then
			lookup(service, userId, pass.id, entry)
		end
	end
end

function GamePassService.forget(service: Service, userId: number)
	service.players[userId] = nil
end

-- Grants the identity marks of every owned pass into the player's profile, once each (ledger key
-- `gamepass:<pass>:<item>`, source "gamepass"), then saves. Idempotent; a missing or read-only
-- profile is skipped (called again later). Returns how many pieces were newly granted.
function GamePassService.sync(ctx: Ports.Context, service: Service, userId: number): number
	local owned = GamePassService.owned(service, userId)
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile or readOnly then
		return 0
	end
	local granted = 0
	local ok = ctx.profiles.update(userId, function(live)
		for _, pass in GamePassCatalog.PASSES do
			if owned[pass.id] ~= true then
				continue
			end
			local items: { string } = pass.effects.identityItems or {}
			for _, itemId in items do
				local key = string.format("gamepass:%s:%s", pass.id, itemId)
				local result = RewardClaim.grant(
					live,
					key,
					"gamepass",
					{ cosmetics = { itemId } },
					ctx.clock.now()
				)
				if result.ok then
					granted += 1
				end
			end
		end
		return nil
	end)
	if ok and granted > 0 then
		ctx.profiles.commit(userId)
	end
	return granted
end

return table.freeze(GamePassService)
