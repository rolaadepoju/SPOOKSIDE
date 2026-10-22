--!strict
-- Client UX reports (owner launch directive 2026-10-19: store visits, previews and pass views for
-- the purchase funnel). The ONLY client-to-analytics path, and deliberately narrow:
--   * an allowlist of events and of every dimension's values (low cardinality: a shelf, an item
--     KIND, never an item id, a price, a user-typed string or anything personal);
--   * its own rate-limit bucket, and a per-player dedupe so a held key cannot flood the queue;
--   * reports are telemetry only: nothing here grants, charges, unlocks or changes any state, and
--   purchases are counted from server facts (store_purchase, purchase_granted), never from these.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ErrorCodes = require(ReplicatedStorage.Shared.Platform.ErrorCodes)
local GamePassCatalog = require(ReplicatedStorage.Shared.Catalog.GamePassCatalog)
local LaunchCatalog = require(ReplicatedStorage.Shared.Catalog.LaunchCatalog)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local UxReportHandlers = {}

-- Event -> the allowed values of its one dimension.
UxReportHandlers.EVENTS = table.freeze({
	store_visit = table.freeze({
		"featured",
		"monsters",
		"cosmetics",
		"skins",
		"emotes",
		"animations",
		"tags",
		"flair",
		"crates",
		"coins",
		"bundles",
	}),
	store_preview = table.freeze({
		"monster",
		"skin",
		"emote",
		"animation",
		"title",
		"nameplate",
		"banner",
		"badge",
		"bundle",
		"crate",
		"pumpkin", -- a pumpkin skin (the objective's own cosmetic)
		"vfx", -- an ability effect cosmetic
	}),
	pass_view = table.freeze({ "book", "premium" }),
	promo_open = table.freeze({ "codes" }), -- the Rewards book's Codes panel opened
	-- Game Passes: the pass id only (Catalog/GamePassCatalog). Telemetry; ownership is the
	-- server's own fact (`gamepass_owned`, Platform/GamePassService).
	-- The crate counter: which crate of the lineup was looked at, and the Monster Trunk's monster.
	crate_view = table.freeze({ "curio", "monster", "parcel", "seasonal" }),
	crate_pick = table.freeze(LaunchCatalog.monsterIds()),
	gamepass_view = table.freeze(GamePassCatalog.ids()),
	gamepass_prompt = table.freeze(GamePassCatalog.ids()),
})

-- The same event+value from one player counts at most once in this window.
UxReportHandlers.DEDUPE_SECONDS = 5

local recent: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

function UxReportHandlers.report(
	server: Server,
	userId: number,
	event: string,
	value: string
): ErrorCodes.Result
	local allowed = UxReportHandlers.EVENTS[event]
	if not allowed or not table.find(allowed, value) then
		return ErrorCodes.fail("REQUEST_INVALID")
	end
	local book = recent[server]
	if not book then
		book = {}
		recent[server] = book
	end
	local key = userId .. ":" .. event .. ":" .. value
	local now = server.ctx.clock.now()
	if now - (book[key] or -math.huge) < UxReportHandlers.DEDUPE_SECONDS then
		return ErrorCodes.ok({ counted = false })
	end
	book[key] = now
	server.ctx.analytics.emit(event, { userId = userId, kind = value })
	return ErrorCodes.ok({ counted = true })
end

function UxReportHandlers.routes(): { [string]: any }
	return {
		["ux.report"] = {
			bucket = "ux",
			handler = function(server: Server, userId: number, payload)
				return UxReportHandlers.report(server, userId, payload.event, payload.value)
			end,
		},
	}
end

return table.freeze(UxReportHandlers)
