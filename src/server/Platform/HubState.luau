--!strict
-- The Main Hub's state and action layer: ONE versioned view model per player that the final
-- Figma screens render (query.hub), plus which actions are available right now and, when not,
-- the client code explaining why. Engine-free; built only from server state (the loaded profile,
-- live config, this server's parties and queue, the cached Current Game snapshot). It never reads
-- a store per player and never includes ledger keys, MMR, access codes or other players' data.
--
-- Sections map to the Hub screens in docs/ux/SCREEN_STATE_CONTRACTS.md and the contract table in
-- docs/architecture/HUB_AND_BEGINNER.md. Bump VERSION when a field changes meaning or is removed
-- (adding a field is compatible).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local CosmeticInventory = require(Shared.Meta.CosmeticInventory)
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local DailyRewards = require(Shared.Meta.DailyRewards)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Loadout = require(Shared.Catalog.Loadout)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local HubPointer = require(Shared.Onboarding.HubPointer)
local WhatsNew = require(Shared.Onboarding.WhatsNew)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local Onboarding = require(Shared.Meta.Onboarding)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local CurrentGame = require(Shared.Platform.CurrentGame)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local ProfileCard = require(Shared.Meta.ProfileCard)
local Progression = require(Shared.Profile.Progression)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local RetentionStatus = require(Shared.Meta.RetentionStatus)
local RankedSummary = require(Shared.Ranked.RankedSummary)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local YardFlow = require(Shared.Maps.Yard.YardFlow)
local GamePassEntitlements = require(Shared.Entitlements.GamePassEntitlements)
local GamePassService = require(script.Parent.GamePassService)
local PartyHandlers = require(script.Parent.Handlers.PartyHandlers)
local PassHandlers = require(script.Parent.Handlers.PassHandlers)
local PlatformRuntime = require(script.Parent.PlatformRuntime)
local PlatformServer = require(script.Parent.PlatformServer)
local ReceiptRouter = require(script.Parent.ReceiptRouter)
local RoundGate = require(script.Parent.RoundGate)
local TeleportCoordinator = require(script.Parent.TeleportCoordinator)

type Server = PlatformServer.Server

local HubState = {}

HubState.VERSION = 2 -- 2: currentGame is THIS Hub server's round (CurrentGame.View), not an external listing

-- An action the Hub can offer. `code` is the ErrorCodes value the request would fail with now.
export type Action = { enabled: boolean, code: string? }

local function copy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in value do
		out[key] = copy(inner)
	end
	return out
end

local function action(code: string?): Action
	return { enabled = code == nil, code = code }
end

local function count(set: { [string]: any }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- The ids in a { [id]: true } set, sorted (a stable list for the client).
local function keys(set: { [string]: any }): { string }
	local out = {}
	for id, owned in set do
		if owned == true then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- Gates shared by every travel action, in the order the gateway and handlers apply them.
local function travelBlock(server: Server, userId: number, flag: string?): string?
	if server.live.flags.maintenance == true then
		return "MAINTENANCE"
	end
	if flag and not FeatureFlags.enabled(server.live.flags, flag) then
		return "FEATURE_DISABLED"
	end
	if TeleportCoordinator.isPending(server.coordinator, userId) then
		return "TELEPORT_IN_PROGRESS"
	end
	if server.queued[userId] then
		return "QUEUE_ALREADY_JOINED"
	end
	local party = PartyRegistry.partyOf(server.parties, userId)
	if party then
		if party.leaderUserId ~= userId then
			return "PARTY_NOT_LEADER"
		end
		if party.queueState ~= "idle" then
			return "PARTY_BUSY"
		end
	end
	return nil
end

-- PLAY's gates (casual.join on a Hub): everyone presses PLAY for themselves, since parties do not
-- travel into matches, so no party-leader rule. A pending teleport or a Ranked queue still blocks.
local function playBlock(server: Server, userId: number): string?
	if server.live.flags.maintenance == true then
		return "MAINTENANCE"
	end
	if TeleportCoordinator.isPending(server.coordinator, userId) then
		return "TELEPORT_IN_PROGRESS"
	end
	if server.queued[userId] then
		return "QUEUE_ALREADY_JOINED"
	end
	return nil
end

-- The Current Game: THIS Hub server's own Casual round (Ports.CasualHost, a CurrentGame.View).
-- Without a running host the Hub offers no Casual, and says so (never another server's game).
local function currentGame(server: Server, userId: number): { [string]: any }
	local host = server.casualHost
	if host then
		return host.view(userId)
	end
	return {
		v = CurrentGame.VERSION,
		participants = 0,
		capacity = 0,
		minPlayers = 0,
		admission = "unavailable",
		state = "social",
		queuedNext = false,
		ready = false,
		action = "unavailable",
		primary = "DISABLED",
		reason = CurrentGame.REASONS.CASUAL_UNAVAILABLE,
	}
end

-- The live party invitations addressed to `userId` (PartyRegistry.invites), soonest first. Only
-- what the invitee needs: which party, who asked, when it runs out.
local function pendingInvites(server: Server, userId: number, now: number): { { [string]: any } }
	local out = {}
	local mine = server.parties.invites[userId]
	if mine then
		for _, invitation in mine do
			if invitation.expiresAt > now and server.parties.parties[invitation.partyId] then
				table.insert(out, {
					partyId = invitation.partyId,
					fromUserId = invitation.fromUserId,
					expiresAt = invitation.expiresAt,
				})
			end
		end
	end
	table.sort(out, function(a, b)
		if a.expiresAt ~= b.expiresAt then
			return a.expiresAt < b.expiresAt
		end
		return a.partyId < b.partyId
	end)
	return out
end

local function playtimeView(profile: any, now: number)
	local data = profile.PlaytimeRewards
	local today = RewardClaim.day(now)
	local seconds = if data.Day == today then data.Seconds else 0
	local claimed = if data.Day == today then data.Claimed else {}
	local milestones = {}
	for _, milestone in PlaytimeRewards.MILESTONES do
		table.insert(milestones, {
			id = milestone.id,
			seconds = milestone.seconds,
			rewards = copy(milestone.rewards),
			reached = seconds >= milestone.seconds,
			claimed = claimed[milestone.id] == true,
		})
	end
	return { secondsToday = seconds, resetsAt = (today + 1) * 86400, milestones = milestones }
end

-- The loadout the Locker shows: the one the player actually plays with (MatchService resolves the
-- same way). A saved monster that is not playable here (a dev-gated or disabled monster) never
-- shows; its owned fallback does, exactly like the body.
local function effectiveLoadout(profile: any, disabled: { [string]: boolean }): { [string]: any }
	local saved = profile.Loadout
	local last: Loadout.Loadout? = if saved.Monster
			and saved.Attack
			and saved.Skin
		then { monster = saved.Monster, attack = saved.Attack, skin = saved.Skin }
		else nil
	local resolved = Loadout.resolve(nil, last, AttackUnlocks.ownership(profile), disabled)
	if not resolved then
		return copy(saved)
	end
	local out = copy(saved)
	out.Monster = resolved.monster
	out.Attack = resolved.attack
	out.Skin = resolved.skin
	return out
end

local function masteryView(profile: any)
	local list = {}
	for _, def in MonsterCatalog.playable() do
		local track = profile.MonsterMastery[def.id]
		local xp = if track then track.XP else 0
		local level = MonsterMastery.levelFor(xp)
		table.insert(list, {
			monster = def.id,
			level = level,
			candles = MonsterMastery.candlesFor(xp), -- 0..10, what the Locker shows
			xp = xp,
			nextLevelXp = MonsterMastery.LEVEL_XP[level], -- the next candle's threshold; nil at 10
			claimed = if track then copy(track.Claimed) else {},
		})
	end
	return list
end

-- The full Hub view for one player, or nil while their profile is not ready.
-- The Battle Pass book's section (UX/PassBookView reads it): BattlePass.progress plus the pass
-- identity, the owner's window (only when the live config gives dates), the claimed tiers per
-- track and, per tier, what a CLAIM would actually grant. A track cell is nil when the tier has no
-- reward there; `{ item?, coins?, pending? }` otherwise: `item` is a catalog id only when the claim
-- grants it (finished art), `pending` marks a manifest row whose item is not finished (it grants
-- nothing and its name is not sent, so the client shows an "art coming" plate and no claim).
local function claimedTiers(claimed: { [string]: boolean }?): { number }
	local out = {}
	if claimed then
		for key, flag in claimed do
			local tier = tonumber(key)
			if flag == true and tier then
				table.insert(out, tier)
			end
		end
	end
	table.sort(out)
	return out
end

local function passCell(rewards: any, rowItem: string?): any
	local item = if rewards and rewards.cosmetics then rewards.cosmetics[1] else nil
	local coins = if rewards and (rewards.coins or 0) > 0 then rewards.coins else nil
	local pending = rowItem ~= nil and item == nil
	if item == nil and coins == nil and not pending then
		return nil
	end
	return { item = item, coins = coins, pending = if pending then true else nil }
end

local function passBook(
	profile: any,
	pass: BattlePass.Pass,
	def: PassCatalog.Definition?,
	settings: any
): any
	local view: any = BattlePass.progress(profile, pass)
	local data = profile.BattlePass
	local mine = data.SeasonId == pass.seasonId
	view.id = if def then def.id else pass.id
	view.name = if def then def.displayName else nil
	if
		typeof(settings) == "table"
		and (settings.startsAt or 0) > 0
		and (settings.endsAt or 0) > 0
	then
		view.startsAt = settings.startsAt
		view.endsAt = settings.endsAt
	end
	view.claimedFree = if mine then claimedTiers(data.ClaimedFree) else {}
	view.claimedPremium = if mine then claimedTiers(data.ClaimedPremium) else {}
	local tiers = {}
	for _, tier in pass.tiers do
		local row = if def then def.rows[tier.tier] else nil
		table.insert(tiers, {
			tier = tier.tier,
			xp = tier.xp,
			free = passCell(tier.free, if row then row.free else nil),
			premium = passCell(tier.premium, if row then row.premium else nil),
		})
	end
	view.tiers = tiers
	return view
end

function HubState.build(server: Server, userId: number): { [string]: any }?
	local ctx = server.ctx
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile then
		return nil
	end
	local now = ctx.clock.now()
	local live = server.live
	local facts = PlayerRouting.factsFromProfile(profile, readOnly)
	local graduation = PlayerRouting.graduationStatus(facts)
	local eligibility = RankedEligibility.check(profile, readOnly, live)
	local party = PartyRegistry.partyOf(server.parties, userId)
	local current = currentGame(server, userId)
	local pass = server.env.currentPass
	local daily = DailyRewards.status(profile, live, now)
	local rankedModes = PlatformRuntime.rankedModes(server)
	local queued = server.queued[userId]
	local catalog = server.env.cosmetics
	local premiumKey = PremiumRewards.keyFor("monthly", now)
	local groupId = live.settings.group.rolaworksGroupId

	local groupRewards = {}
	for _, reward in GroupRewards.REWARDS do
		table.insert(groupRewards, {
			id = reward.id,
			minRank = reward.minRank,
			rewards = copy(reward.rewards),
			claimed = RewardLedger.has(profile, GroupRewards.keyFor(reward.id)),
		})
	end

	local products = {}
	for productId, product in server.env.products do
		table.insert(products, { productId = productId, kind = product.kind })
	end
	table.sort(products, function(a, b)
		return a.productId < b.productId
	end)

	-- Actions: what pressing each Hub control would do right now.
	local readOnlyCode = if readOnly then "PROFILE_NOT_READY" else nil
	local yard = server.role == "Beginner"
	local casualCode = readOnlyCode
		or playBlock(server, userId)
		or (if yard then YardFlow.playBlock(graduation) else nil)
		or (if current.admission == "unavailable" then "QUEUE_MODE_UNAVAILABLE" else nil)
	local rankedCode = readOnlyCode
		or travelBlock(server, userId, "ranked")
		or (if #rankedModes == 0 then "QUEUE_MODE_UNAVAILABLE" else nil)
		or (if not eligibility.eligible then "QUEUE_NOT_ELIGIBLE" else nil)
		or (if party and #party.members > 1 then "QUEUE_PARTY_NOT_ALLOWED" else nil)
	local customsCode = readOnlyCode or travelBlock(server, userId, "customs")
	local function rewardCode(flag: string, claimable: boolean): string?
		if readOnly then
			return "PROFILE_NOT_READY"
		elseif not FeatureFlags.enabled(live.flags, flag) then
			return "FEATURE_DISABLED"
		elseif not claimable then
			return "REWARD_NOT_READY"
		end
		return nil
	end
	local playtime = playtimeView(profile, now)
	local playtimeClaimable = false
	for _, milestone in playtime.milestones do
		if milestone.reached and not milestone.claimed then
			playtimeClaimable = true
		end
	end

	return {
		version = HubState.VERSION,
		place = server.role,
		serverTime = now,
		readOnly = readOnly,
		profile = {
			level = profile.Progression.Level,
			xp = profile.Progression.XP,
			xpToNext = Progression.xpToNext(profile.Progression.Level),
			coins = profile.Wallet.Coins,
			card = ProfileCard.self(profile, catalog),
		},
		arrival = {
			graduation = graduation,
			graduationPending = graduation == "pending",
			onboarding = Onboarding.snapshot(profile, readOnly, live),
			-- The Hub first-visit pointer: true once, right after the graduation welcome.
			hubPointer = HubPointer.offer(profile, server.role, readOnly),
			-- What's New (Onboarding/WhatsNew): open once on the Yard or the Hub, reopenable.
			whatsNew = WhatsNew.offer(profile, server.role, readOnly),
		},
		currentGame = current,
		-- THE YARD (Beginner role; docs/architecture/THE_YARD.md): the same shell in its Yard
		-- variant. `firstVisit` (no Yard round played yet) wakes PLAY once on arrival.
		yard = if yard
			then {
				firstVisit = profile.Beginner.MatchesPlayed == 0,
				graduationLevel = PlayerRouting.GRADUATION_LEVEL,
			}
			else nil,
		-- Ranked: eligibility, then the player's own standing (Ranked/RankedSummary: visible rank,
		-- placements, progress through the division; never the raw rating) and the queue.
		ranked = {
			eligible = eligibility.eligible,
			failed = eligibility.failed,
			level = eligibility.level,
			casualMatches = eligibility.casualMatches,
			standing = RankedSummary.forProfile(profile, server.env.seasonId),
			rank = profile.Ranked.Rank,
			peakRank = profile.Ranked.PeakRank,
			seasonId = server.env.seasonId,
			modes = rankedModes,
			queue = if queued
				then { state = "searching", modeId = queued.modeId, since = queued.since }
				else { state = "idle" },
		},
		customs = { enabled = FeatureFlags.enabled(live.flags, "customs") },
		party = PartyHandlers.view(party),
		-- Invitations to join someone's party that are still alive (the Social book lists them; a
		-- `partyInvite` push shows the same one as a toast). Accepting is always the player's own.
		partyInvites = pendingInvites(server, userId, now),
		-- The Locker: the saved (equipped) loadout and the launch roster (owned, locked with the
		-- level each unlocks at, the open choice). Equipping is `loadout.save`.
		locker = {
			loadout = effectiveLoadout(profile, FeatureFlags.disabledSet(live.flags)),
			roster = MonsterRoster.view(profile, RoundGate.choiceBlock(server, userId) ~= nil),
			attacksOwned = count(profile.Inventory.Attacks),
			skinsOwned = count(profile.Inventory.Skins),
			skins = keys(profile.Inventory.Skins),
			cosmetics = CosmeticInventory.owned(profile, catalog),
			-- The emotes the Locker offers: equipped, owned and playable by the monster worn now
			-- (display only; `emote.play` re-checks everything).
			emotes = CosmeticLook.emoteList(
				profile,
				nil,
				GamePassEntitlements.limits(GamePassService.peek(server.passes, userId)).emoteSlots
			),
		},
		-- Game Passes (Entitlements/GamePassView): ownership from the server's cached Roblox
		-- check, slot limits, presets and showcase. Display only; every action re-checks.
		passes = PassHandlers.viewFor(server, userId, profile),
		shop = { open = #products > 0, products = products },
		-- The Curiosity Shop PROTOTYPE (docs/architecture/STORE_PROTOTYPE.md): a read-only preview
		-- behind `storePreview` (OFF by default). It never sells or grants anything.
		-- `coins`: the Coins tab (Robux Coin packs) shows only while BOTH launch flags are on, so
		-- a pack can never be offered where ProcessReceipt is not bound, AND only while this
		-- universe has at least one pack product configured (Economy/ProductIds; production sells
		-- nothing until the lead fills its ids).
		store = {
			preview = FeatureFlags.enabled(live.flags, "storePreview"),
			coins = live.flags.launchStore == true
				and next(ReceiptRouter.launchProducts(live.flags)) ~= nil,
		},
		battlePass = if pass and FeatureFlags.enabled(live.flags, "battlePass")
			then passBook(profile, pass, server.env.passDef, live.settings.battlePass)
			else nil,
		rewards = {
			daily = daily,
			playtime = playtime,
			premium = {
				enabled = FeatureFlags.enabled(live.flags, "premiumRewards"),
				monthlyClaimed = RewardLedger.has(profile, premiumKey),
				welcomeClaimed = RewardLedger.has(profile, PremiumRewards.keyFor("welcome", now)),
			},
			group = {
				enabled = FeatureFlags.enabled(live.flags, "groupRewards") and groupId ~= 0,
				configured = groupId ~= 0,
				rewards = groupRewards,
			},
		},
		quests = if FeatureFlags.enabled(live.flags, "challenges")
			then ChallengeService.view(copy(profile), userId, now)
			else {},
		-- Account level, the next level milestone, first-of-the-day bonuses and challenge resets
		-- (Meta/RetentionStatus; the Rewards book's RetentionPanel).
		retention = RetentionStatus.build(profile, now, live.flags),
		mastery = masteryView(profile),
		settings = copy(profile.Settings),
		actions = {
			["casual.join"] = action(casualCode),
			["loadout.save"] = action(readOnlyCode or RoundGate.lockerBlock(server, userId)),
			["emote.play"] = action(
				if not FeatureFlags.enabled(live.flags, "launchStore")
					then "FEATURE_DISABLED"
					else RoundGate.lockerBlock(server, userId)
			),
			["roster.choose"] = action(
				readOnlyCode
					or RoundGate.choiceBlock(server, userId)
					or (if MonsterRoster.pending(profile) then nil else "ROSTER_NO_CHOICE")
			),
			["ranked.queue"] = action(rankedCode),
			["ranked.cancel"] = action(if queued then nil else "QUEUE_NOT_JOINED"),
			["custom.create"] = action(customsCode),
			["custom.join"] = action(customsCode),
			["reward.daily"] = action(rewardCode("dailyRewards", daily.claimable)),
			["reward.playtime"] = action(rewardCode("playtimeRewards", playtimeClaimable)),
			["reward.battlePass"] = action(
				if pass then rewardCode("battlePass", true) else "FEATURE_DISABLED"
			),
			["graduation.complete"] = action(
				if graduation == "pending" and not readOnly then nil else "GRADUATION_NOT_PENDING"
			),
		},
	}
end

return table.freeze(HubState)
