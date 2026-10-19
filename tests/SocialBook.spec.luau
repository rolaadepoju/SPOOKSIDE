--!strict
-- The Social book (UX/SocialBookView over social.friends, the Hub's party, query.profile and
-- query.leaderboard) and the Rewards book's Membership claims (UX/RetentionView): every state, the
-- copy rules (names never ids, calm refusals), the privacy of a public card, and the two read-only
-- server fields the book relies on (Hub `partyInvites`, query.profile `candles`).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ErrorCodes = require(Shared.Platform.ErrorCodes)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local HubState = require(Platform.HubState)
local LeaderboardPolicy = require(Shared.Leaderboards.LeaderboardPolicy)
local RetentionView = require(Shared.UX.RetentionView)
local SocialBookView = require(Shared.UX.SocialBookView)
local UiLayout = require(Shared.UX.UiLayout)

local NAMES: { [number]: string } = { [1] = "Mina", [2] = "Bram", [3] = "Ada", [4] = "Cleo" }
local function nameOf(userId: number): string?
	return NAMES[userId]
end

local function reply(data: any): any
	return { ok = true, data = data }
end

local function party(members: { number }, leader: number, queueState: string?): any
	return {
		partyId = "hub1-p1",
		leaderUserId = leader,
		members = members,
		queueState = queueState or "idle",
	}
end

local function partyView(over: { [string]: any }?): SocialBookView.Party
	local input: { [string]: any } = {
		party = nil,
		myId = 1,
		players = { { userId = 2, name = "Bram" }, { userId = 3, name = "Ada" } },
		invites = {},
		invitedAt = {},
		state = nil,
		nameOf = nameOf,
		now = 1000,
	}
	for key, value in over or {} do
		input[key] = value
	end
	return SocialBookView.party(input :: any)
end

local function hasText(value: any, needle: string): boolean
	if typeof(value) == "string" then
		return string.find(value, needle, 1, true) ~= nil
	elseif typeof(value) == "table" then
		for _, inner in value do
			if hasText(inner, needle) then
				return true
			end
		end
	end
	return false
end

return {
	["tabs step across the four sections and stop at the ends"] = function()
		Expect.equal(#SocialBookView.TABS, 4)
		Expect.equal(SocialBookView.step("friends", -1), "friends")
		Expect.equal(SocialBookView.step("friends", 1), "party")
		Expect.equal(SocialBookView.step("here", 1), "boards")
		Expect.equal(SocialBookView.step("boards", 1), "boards")
	end,

	["friends: loading, unavailable, locked, empty and ready"] = function()
		Expect.equal(SocialBookView.friends(nil, nameOf).state, "loading")
		local down = SocialBookView.friends({ ok = false, code = "SERVICE_UNAVAILABLE" }, nameOf)
		Expect.equal(down.state, "unavailable")
		Expect.truthy(down.note)
		Expect.equal(
			SocialBookView.friends(reply({ friends = {}, canJoin = true }), nameOf).state,
			"empty"
		)
		local locked = SocialBookView.friends(
			reply({ friends = { { userId = 2, sameServer = false } }, canJoin = false }),
			nameOf
		)
		Expect.equal(locked.state, "locked", "a player who belongs in the Yard sees a locked line")
		Expect.equal(locked.rows[1].canJoin, false, "and gets no JOIN")
		Expect.equal(locked.rows[1].name, "Bram")
	end,

	["friends: JOIN only for friends on another server; Same server is marked; names, never ids"] = function()
		local view = SocialBookView.friends(
			reply({
				friends = {
					{ userId = 3, sameServer = true },
					{ userId = 2, sameServer = false },
					{ userId = 99, sameServer = false },
				},
				canJoin = true,
			}),
			nameOf
		)
		Expect.equal(view.state, "ready")
		Expect.equal(#view.rows, 3)
		-- Friends you can walk to come first, the ones beside you after.
		Expect.equal(view.rows[1].name, "A neighbour", "an unresolved name reads as a neighbour")
		Expect.equal(view.rows[2].name, "Bram")
		Expect.equal(view.rows[3].name, "Ada")
		Expect.equal(view.rows[3].sameServer, true)
		Expect.equal(view.rows[3].marker, "Same server")
		Expect.equal(view.rows[3].canJoin, false, "no JOIN beside you")
		Expect.equal(view.rows[2].canJoin, true)
		Expect.falsy(hasText(view, "99"), "a user id is never copy")
	end,

	["every refusal the Social book can meet is a calm line, never a code"] = function()
		for _, code in
			{
				"FRIEND_JOIN_LOCKED",
				"FRIEND_NOT_FRIENDS",
				"FRIEND_NOT_IN_HUB",
				"FRIEND_SAME_SERVER",
				"FRIEND_JOIN_BUSY",
				"PARTY_FULL",
				"PARTY_INVITE_DUPLICATE",
				"PARTY_INVITE_MISSING",
				"PARTY_INVITE_EXPIRED",
				"PARTY_ALREADY_IN_PARTY",
				"PARTY_SELF",
				"PARTY_TARGET_UNAVAILABLE",
				"PARTY_NOT_MEMBER",
				"PARTY_NOT_LEADER",
				"PARTY_BUSY",
				"PROFILE_NOT_READY",
				"FEATURE_DISABLED",
				"RATE_LIMITED",
			}
		do
			local text = SocialBookView.errorText(code)
			Expect.truthy(#text > 0, code)
			Expect.falsy(string.find(text, "_", 1, true), code .. " leaks a code: " .. text)
		end
		-- Every FRIEND_ / PARTY_ code the server can answer has its own line.
		local fallback = SocialBookView.errorText("NO_SUCH_CODE")
		for _, code in ErrorCodes.CODES :: { string } do
			if string.sub(code, 1, 7) == "FRIEND_" or string.sub(code, 1, 6) == "PARTY_" then
				Expect.truthy(SocialBookView.errorText(code) ~= fallback, code .. " has no copy")
			end
		end
	end,

	["invitations: only live ones, one per party, soonest first; the toast carries the expiry"] = function()
		local live = SocialBookView.liveInvites({
			{
				{ partyId = "a", fromUserId = 2, expiresAt = 1050 },
				{ partyId = "gone", fromUserId = 3, expiresAt = 990 },
			},
			{
				{ partyId = "a", fromUserId = 2, expiresAt = 1060 }, -- a newer copy of the same
				{ partyId = "b", fromUserId = 3, expiresAt = 1020 },
				{ partyId = "bad", fromUserId = "x", expiresAt = 1100 },
			},
		}, 1000)
		Expect.equal(#live, 2)
		Expect.equal(live[1].partyId, "b")
		Expect.equal(live[2].expiresAt, 1060)
		local toast = SocialBookView.toast(live[1], nameOf, 1000)
		Expect.equal(toast.title, "Ada invites you to a party")
		Expect.equal(toast.detail, "Runs out in 0:20")
		Expect.equal(toast.secondsLeft, 20)
		Expect.equal(toast.accept, "Accept")
		Expect.equal(toast.decline, "Decline")
		Expect.equal(SocialBookView.toast(live[1], nameOf, 1100).secondsLeft, 0)
	end,

	["party: no party shows the invite list, no roster"] = function()
		local view = partyView()
		Expect.equal(view.inParty, false)
		Expect.equal(#view.members, 0)
		Expect.equal(view.canLeave, false)
		Expect.equal(#view.candidates, 2)
		Expect.equal(view.candidates[1].name, "Ada")
		Expect.equal(view.candidates[1].canInvite, true)
		Expect.equal(view.maxSize, 4)
	end,

	["party: the leader sees Remove and Make leader on others; a member sees neither"] = function()
		local mine = party({ 1, 2 }, 1)
		local lead = partyView({ party = mine })
		Expect.equal(lead.isLeader, true)
		Expect.equal(lead.sizeText, "2 / 4")
		Expect.equal(lead.members[1].leader, true)
		Expect.equal(lead.members[1].isYou, true)
		Expect.equal(lead.members[1].canKick, false, "you do not remove yourself")
		Expect.equal(lead.members[2].canKick, true)
		Expect.equal(lead.members[2].canTransfer, true)
		Expect.equal(lead.canLeave, true)
		local member = partyView({ party = party({ 1, 2 }, 2), myId = 1 })
		Expect.equal(member.isLeader, false)
		Expect.equal(member.members[1].name, "Bram", "the leader is listed first")
		Expect.equal(member.members[1].leader, true)
		for _, entry in member.members do
			Expect.equal(entry.canKick, false)
			Expect.equal(entry.canTransfer, false)
		end
		Expect.equal(member.candidates[1].canInvite, false, "only the leader invites")
		Expect.equal(member.note, "Only your party leader can invite.")
	end,

	["party: the size limit comes from the server's config and stops invitations"] = function()
		local state = { config = { settings = { ["party.maxSize"] = 2 }, flags = {} } }
		local full = partyView({ party = party({ 1, 2 }, 1), state = state })
		Expect.equal(full.maxSize, 2)
		Expect.equal(full.sizeText, "2 / 2")
		Expect.equal(full.note, "Your party is full (2).")
		for _, candidate in full.candidates do
			Expect.equal(candidate.canInvite, false)
		end
		Expect.equal(full.candidates[1].state, "full")
	end,

	["party: queue and readiness read clearly, and a busy party cannot be edited"] = function()
		local idle = partyView({ party = party({ 1, 2 }, 1) })
		Expect.truthy(hasText(idle.status, "press PLAY"))
		Expect.truthy(hasText(idle.status, "Ranked is solo"), "a party is told Ranked is solo")
		local queued = partyView({ party = party({ 1, 2 }, 1, "queued") })
		Expect.equal(queued.status, "Your party is in the queue.")
		Expect.equal(queued.members[2].canKick, false, "no edits mid-queue")
		Expect.equal(queued.candidates[1].canInvite, false)
		Expect.equal(
			partyView({ party = party({ 1, 2 }, 1, "teleporting") }).status,
			"Your party is on its way."
		)
		local waiting = partyView({ party = party({ 1, 2 }, 2) })
		Expect.truthy(hasText(waiting.status, "Your leader picks"))
		local alone = partyView({ party = party({ 1 }, 1) })
		Expect.truthy(hasText(alone.status, "Nobody joins until they accept"))
	end,

	["party: an invited player reads Invited for a while, then can be asked again"] = function()
		local mine = party({ 1, 2 }, 1)
		local soon = partyView({ party = mine, invitedAt = { [3] = 990 }, now = 1000 })
		local ada = soon.candidates[1]
		Expect.equal(ada.state, "invited")
		Expect.equal(ada.note, "Invited")
		Expect.equal(ada.canInvite, false)
		local later = partyView({
			party = mine,
			invitedAt = { [3] = 990 },
			now = 990 + SocialBookView.INVITE_HOLD,
		})
		Expect.equal(later.candidates[1].canInvite, true)
	end,

	["party: invitations to you list with expiry and vanish once you are in a party"] = function()
		local invites = { { partyId = "x", fromUserId = 2, expiresAt = 1042 } }
		local view = partyView({ invites = invites })
		Expect.equal(#view.invites, 1)
		Expect.equal(view.invites[1].text, "Bram invites you to a party")
		Expect.equal(view.invites[1].expiry, "Runs out in 0:42")
		local expired = partyView({ invites = invites, now = 1043 })
		Expect.equal(#expired.invites, 0)
		local joined = partyView({ invites = invites, party = party({ 1, 3 }, 3) })
		Expect.equal(#joined.invites, 0, "accepting would be refused, so it is not offered")
	end,

	["party: nothing in the view lets anyone enroll another player"] = function()
		-- The only member-adding action is the invitee's own ACCEPT; the view offers a leader
		-- invite (a request), and no 'add' of any kind.
		local view = partyView({ party = party({ 1, 2 }, 1) })
		for _, member in view.members do
			for key in member :: any do
				Expect.falsy(key == "canAdd" or key == "canEnroll", key)
			end
		end
		Expect.equal(SocialBookView.LABELS.invite, "Invite")
		Expect.equal(SocialBookView.LABELS.accept, "Accept")
	end,

	["party: parties switched off says so"] = function()
		local view = partyView({ state = { config = { flags = { parties = false } } } })
		Expect.equal(view.enabled, false)
		Expect.truthy(view.note)
		Expect.equal(view.candidates[1].canInvite, false)
	end,

	["players here: other players by name, nobody else, empty is a calm line"] = function()
		local view = SocialBookView.here({
			{ userId = 1, name = "Mina" },
			{ userId = 3, name = "Ada" },
			{ userId = 2, name = "Bram" },
			{ userId = 4, name = nil },
		}, 1)
		Expect.equal(view.state, "ready")
		Expect.equal(#view.rows, 3)
		Expect.equal(
			view.rows[1].name,
			"A neighbour",
			"alphabetical; an unresolved name reads as a neighbour"
		)
		Expect.equal(view.rows[2].name, "Ada")
		Expect.equal(view.rows[3].name, "Bram")
		local alone = SocialBookView.here({ { userId = 1, name = "Mina" } }, 1)
		Expect.equal(alone.state, "empty")
		Expect.equal(alone.note, "Nobody else is in this Hub yet.")
	end,

	["public card: level, rank, favourite, candles and identity; no wallet, rating or settings"] = function()
		local data = {
			candles = 14,
			card = {
				level = 12,
				rank = "Gold II",
				peakRank = "Gold III",
				favoriteMonster = "witch",
				identity = {
					title = { id = "title_x", name = "Lamplighter" },
					nameplate = { id = "np", name = "Neighbour", style = "rolaworks_neighbour" },
					banner = { id = "bn", name = "Moonglow", style = "premium_moonglow" },
				},
				founder = { "first_night" },
				career = { matches = 20, wins = 4, top3 = 9, possessionHours = 1.5 },
				recent = {
					{ placement = 1, monster = "witch" },
					{ placement = 5, monster = "ghost" },
				},
				-- Fields a public card must never carry; the view must not repeat them if it did.
				coins = 5000,
				mmr = 1873,
			},
		}
		local card = SocialBookView.card(reply(data), "Bram")
		Expect.equal(card.state, "ready")
		Expect.equal(card.levelText, "Level 12")
		Expect.equal(card.rankText, "Gold II")
		Expect.equal(card.candles, "14 candles lit")
		Expect.equal(card.title, "Lamplighter")
		Expect.equal(card.founder, true)
		Expect.truthy(card.identity and card.identity.banner and card.identity.banner.style)
		Expect.truthy(card.favorite and string.find(card.favorite, "Plays most", 1, true))
		Expect.equal(#card.career, 4)
		Expect.equal(card.recent[1], "1st · Witch")
		Expect.falsy(hasText(card, "5000"), "no wallet")
		Expect.falsy(hasText(card, "1873"), "no rating")
		Expect.equal((card :: any).coins, nil)
		Expect.equal((card :: any).mmr, nil)
		Expect.equal(
			SocialBookView.card(reply({ card = data.card, candles = 1 }), "B").candles,
			"1 candle lit"
		)
	end,

	["public card: loading, and a calm line when the book is not ready"] = function()
		Expect.equal(SocialBookView.card(nil, "Bram").state, "loading")
		local missing = SocialBookView.card({ ok = false, code = "PROFILE_NOT_READY" }, "Bram")
		Expect.equal(missing.state, "unavailable")
		Expect.equal(missing.note, SocialBookView.errorText("PROFILE_NOT_READY"))
		Expect.equal(SocialBookView.card(reply({}), "Bram").state, "unavailable")
	end,

	["boards: each one is a real board and a valid server query"] = function()
		local state = { ranked = { seasonId = "s1" } }
		Expect.equal(#SocialBookView.BOARDS, 5)
		for _, board in SocialBookView.BOARDS do
			for _, scope in { "global", "friends" } do
				local payload = SocialBookView.request(board, scope :: any, state)
				Expect.truthy(payload, board.id)
				local p = payload :: { [string]: any }
				Expect.truthy(
					LeaderboardPolicy.queryKey({
						boardId = p.boardId,
						window = p.window,
						scope = p.scope,
						modeId = nil,
						seasonId = p.seasonId,
					}, 1000),
					board.id .. " is not a board the server offers"
				)
			end
		end
	end,

	["boards: Ranked needs a season, and shows positions, never the rating"] = function()
		local ranked = SocialBookView.board("ranked")
		Expect.equal(SocialBookView.request(ranked, "global", { ranked = {} }), nil)
		Expect.equal(SocialBookView.request(ranked, "global", nil), nil)
		Expect.equal(
			SocialBookView.leaderboard("noSeason", ranked, "global", nameOf, 1).state,
			"noSeason"
		)
		local view = SocialBookView.leaderboard(
			reply({ rows = { { userId = 2, value = 1873 }, { userId = 1, value = 1500 } } }),
			ranked,
			"global",
			nameOf,
			1
		)
		Expect.equal(view.rows[1].valueText, nil)
		Expect.falsy(hasText(view, "1873"))
		Expect.equal(view.rows[2].isYou, true)
		Expect.equal(view.you and view.you.rank, 2)
	end,

	["boards: values read as wins, levels and held time; loading, unavailable, empty and stale"] = function()
		local keepers = SocialBookView.board("keepers")
		local rows = reply({ rows = { { userId = 2, value = 12 }, { userId = 3, value = 1 } } })
		local view = SocialBookView.leaderboard(rows, keepers, "global", nameOf, 9)
		Expect.equal(view.state, "ready")
		Expect.equal(view.rows[1].valueText, "12 wins")
		Expect.equal(view.rows[2].valueText, "1 win")
		Expect.equal(view.rows[1].rank, 1)
		Expect.equal(view.note, nil)
		Expect.equal(view.you, nil)
		Expect.equal(
			SocialBookView.leaderboard(rows, SocialBookView.board("level"), "global", nameOf, 9).rows[1].valueText,
			"Level 12"
		)
		Expect.equal(
			SocialBookView.leaderboard(
				reply({ rows = { { userId = 2, value = 5400 } } }),
				SocialBookView.board("held"),
				"global",
				nameOf,
				9
			).rows[1].valueText,
			"1.5 h"
		)
		Expect.equal(SocialBookView.leaderboard(nil, keepers, "global", nameOf, 9).state, "loading")
		Expect.equal(
			SocialBookView.leaderboard(
				{ ok = false, code = "SERVICE_UNAVAILABLE" },
				keepers,
				"global",
				nameOf,
				9
			).state,
			"unavailable"
		)
		local empty =
			SocialBookView.leaderboard(reply({ rows = {} }), keepers, "friends", nameOf, 9)
		Expect.equal(empty.state, "empty")
		Expect.equal(empty.note, "None of your friends are on this board yet.")
		Expect.equal(
			SocialBookView.leaderboard(reply({ rows = {} }), keepers, "global", nameOf, 9).state,
			"empty"
		)
		local stale = SocialBookView.leaderboard(rows, keepers, "global", nameOf, 9, 300)
		Expect.equal(stale.note, "Updated 5 min ago")
	end,

	["boards: a board never lists more than one page"] = function()
		local many = {}
		for i = 1, 60 do
			table.insert(many, { userId = 1000 + i, value = 100 - i })
		end
		local view = SocialBookView.leaderboard(
			reply({ rows = many }),
			SocialBookView.board("keepers"),
			"global",
			nameOf,
			1
		)
		Expect.equal(#view.rows, SocialBookView.BOARD_ROWS)
	end,

	["the Social seal fits every device and UI size: on canvas, touch-sized, clear of the rest"] = function()
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.2, 1.4 } do
				local canvas = UiLayout.canvasFor(device, setting)
				local label = string.format("%s @%.1f", device.name, setting)
				local layout = UiLayout.hub(canvas, 4)
				local seal = SocialBookView.sealRect(layout, canvas)
				Expect.truthy(seal.x >= 0 and seal.y >= 0, label .. " off the top-left")
				Expect.truthy(seal.x + seal.w <= canvas.w, label .. " off the right")
				Expect.truthy(seal.y + seal.h <= canvas.h, label .. " off the bottom")
				Expect.truthy(seal.w * canvas.s >= UiLayout.TOUCH_MIN - 0.01, label .. " too small")
				for name, other in
					{
						corner = layout.corner,
						settings = layout.seal,
						rewards = layout.rewards,
						ticket = layout.ticket,
					}
				do
					Expect.falsy(UiLayout.overlaps(seal, other), label .. " overlaps " .. name)
				end
				for index, tab in layout.tabs do
					Expect.falsy(UiLayout.overlaps(seal, tab), label .. " overlaps tab " .. index)
				end
				local reserved = UiLayout.reserved(canvas)
				for name, zone in reserved do
					if name == "thumbstick" or name == "jump" then
						Expect.falsy(UiLayout.overlaps(seal, zone), label .. " overlaps " .. name)
					end
				end
			end
		end
	end,

	["Membership claims: both tiles with the server's answer, claimed once, off when not offered"] = function()
		local state: { [string]: any } = {
			serverTime = 1000,
			retention = { level = 3, xp = 10, xpToNext = 100 },
			rewards = {
				premium = { enabled = true, monthlyClaimed = false, welcomeClaimed = false },
				group = {
					enabled = true,
					configured = true,
					rewards = { { id = "founding", minRank = 1, claimed = false } },
				},
			},
		}
		local function membership(): RetentionView.Section?
			for _, section in RetentionView.build(state).sections do
				if section.id == "membership" then
					return section
				end
			end
			return nil
		end
		local section = membership() :: RetentionView.Section
		Expect.truthy(section)
		Expect.equal(section.title, "Membership")
		Expect.equal(section.note, "Never Mastery, rating or the pass")
		Expect.equal(#section.rows, 2)
		local group, premium = section.rows[1], section.rows[2]
		Expect.equal(group.title, "Join RolaWorks for the Neighbour nameplate")
		Expect.equal(group.state, "claim")
		Expect.equal(group.intent, "reward.group")
		Expect.equal((group.payload :: any).rewardId, "founding")
		Expect.equal(group.detail, "Group members earn +10% Coins in public rounds.")
		Expect.equal(premium.title, "Roblox Premium: Moonglow Accent")
		Expect.equal(premium.intent, "reward.premium")
		Expect.equal((premium.payload :: any).kind, "welcome")
		Expect.equal(premium.detail, "Premium members earn +10% Account XP in public rounds.")
		-- Claimed: a stamp, no second claim.
		state.rewards.group.rewards[1].claimed = true
		state.rewards.premium.welcomeClaimed = true
		local done = membership() :: RetentionView.Section
		Expect.equal(done.rows[1].state, "claimed")
		Expect.equal(done.rows[1].intent, nil)
		Expect.equal(done.rows[2].state, "claimed")
		-- Not offered (flag off, or no group configured): no row, no section.
		state.rewards.group.enabled = false
		state.rewards.premium.enabled = false
		Expect.equal(membership(), nil)
		state.rewards.group.enabled = true
		Expect.equal((membership() :: RetentionView.Section).rows[1].id, RetentionView.GROUP_ROW)
		Expect.equal(#(membership() :: RetentionView.Section).rows, 1)
	end,

	["Membership claims: the server's refusal is a calm line for the right source"] = function()
		local group = RetentionView.GROUP_ROW
		local premium = RetentionView.PREMIUM_ROW
		Expect.truthy(
			hasText(RetentionView.claimError(group, "REWARD_NOT_ELIGIBLE"), "RolaWorks group")
		)
		Expect.truthy(hasText(RetentionView.claimError(premium, "REWARD_NOT_ELIGIBLE"), "Premium"))
		Expect.truthy(
			hasText(RetentionView.claimError(group, "REWARD_VERIFYING"), "Still checking")
		)
		Expect.truthy(
			hasText(RetentionView.claimError(premium, "REWARD_VERIFYING"), "Still checking")
		)
		Expect.equal(
			RetentionView.claimError(group, "GROUP_NOT_CONFIGURED"),
			"The group reward isn't open yet."
		)
		-- Rows without their own copy keep the shared claim lines.
		Expect.equal(
			RetentionView.claimError("daily", "REWARD_NOT_READY"),
			"Not ready to claim yet."
		)
		Expect.truthy(hasText(RetentionView.claimedText(group), "Neighbour nameplate"))
		Expect.truthy(hasText(RetentionView.claimedText(premium), "Moonglow Accent"))
		Expect.equal(RetentionView.claimedText("daily"), "Claimed")
	end,

	["flags: membership extras are on, promo codes stay off"] = function()
		Expect.equal(FeatureFlags.DEFAULTS.premiumRewards, true)
		Expect.equal(FeatureFlags.DEFAULTS.groupRewards, true)
		Expect.equal(FeatureFlags.DEFAULTS.promoRewards, false)
	end,

	["server: the Hub payload carries the live invitations addressed to the player, soonest first"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.join(2)
		hub.join(3)
		Expect.truthy(hub.request(2, "party.invite", { targetUserId = 1 }).ok)
		hub.ctx.clock.advance(5)
		Expect.truthy(hub.request(3, "party.invite", { targetUserId = 1 }).ok)
		local state = HubState.build(hub.server, 1) :: any
		Expect.equal(#state.partyInvites, 2)
		Expect.equal(state.partyInvites[1].fromUserId, 2)
		Expect.truthy(state.partyInvites[1].expiresAt < state.partyInvites[2].expiresAt)
		for _, invite in state.partyInvites do
			Expect.equal(typeof(invite.partyId), "string")
			Expect.equal(invite.toUserId, nil, "only what the invitee needs")
		end
		Expect.equal(#(HubState.build(hub.server, 2) :: any).partyInvites, 0, "not the sender's")
		-- Accepting is the invitee's own call; the invitation leaves the payload with it.
		local accepted = hub.request(1, "party.accept", { partyId = state.partyInvites[1].partyId })
		Expect.truthy(accepted.ok)
		Expect.equal(
			#(HubState.build(hub.server, 1) :: any).partyInvites,
			1,
			"the other still waits"
		)
		-- Run out: gone from the payload.
		hub.ctx.clock.advance(120)
		Expect.equal(#(HubState.build(hub.server, 1) :: any).partyInvites, 0)
	end,

	["server: query.profile adds the candles lit, and still no wallet to other players"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.join(2, function(p)
			p.Wallet.Coins = 777
			p.MonsterMastery.witch = { XP = 100000, Level = 1 } :: any
		end)
		local view = hub.request(1, "query.profile", { targetUserId = 2 })
		Expect.truthy(view.ok)
		Expect.equal(view.data.card.coins, nil)
		Expect.equal(typeof(view.data.candles), "number")
		Expect.truthy(view.data.candles > 0 and view.data.candles <= 10)
		Expect.equal(hub.request(1, "query.profile", { targetUserId = 1 }).data.candles, 0)
		local card = SocialBookView.card(view, "Bram")
		Expect.equal(card.state, "ready")
		Expect.truthy(card.candles and string.find(card.candles, "lit", 1, true))
	end,
}
