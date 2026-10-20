--!strict
-- When Roblox's own growth prompts may be offered (pure; no engine calls, no clocks of its own).
-- The client controller (Controllers/NativePromptController) reads the engine facts, asks this
-- module "may I show it", and only then calls the engine. Every prompt here is Roblox's own UI and
-- costs the game nothing; none of them grants a reward by itself (membership rewards are still
-- claimed through the server, which re-checks).
--
--   Invite friends      shown only when SocialService:CanSendGameInviteAsync said yes.
--   Notifications       ExperienceNotificationService opt-in: automatic only after a finished
--                       match, once per session, never in the first minutes of a session, never
--                       mid-match; the Rewards book may offer it again after a cooldown. Never on
--                       first join.
--   Join the group      from the Membership tile, only while group rewards are live and the
--                       player is not a member.
--   Roblox Premium      from the Membership tile, only for players who are not Premium.
--   Favorite            no engine API exists for prompting a player to favorite an experience
--                       (AvatarEditorService:PromptSetFavorite is for avatar items), so there is
--                       no prompt; FAVORITE_API records that decision.

local NativePrompts = {}

NativePrompts.OPT_IN_COOLDOWN = 1800 -- seconds between notification opt-in offers (session only)
NativePrompts.MIN_SESSION_SECONDS = 180 -- no automatic prompt this early in a session
NativePrompts.AFTER_MATCH_DELAY = 4 -- seconds of calm after the results before the opt-in shows
NativePrompts.DEBOUNCE = 3 -- seconds between presses of the same prompt button
NativePrompts.AUTO_OPT_IN_PER_SESSION = 1
NativePrompts.FAVORITE_API = false

export type State = {
	joinedAt: number,
	matchesFinished: number,
	lastOptInAt: number?,
	autoOptIns: number,
	pressedAt: { [string]: number },
}

export type OptInFacts = {
	canPrompt: boolean?, -- ExperienceNotificationService:CanPromptOptInAsync result (nil = unknown)
	inMatch: boolean?, -- in a round or its results
	busy: boolean?, -- another full-screen moment is up
}

export type GroupFacts = {
	enabled: boolean?, -- the Hub says group rewards are live
	groupId: number?,
	member: boolean?, -- nil = not known yet
	claimed: boolean?,
}

export type PremiumFacts = {
	enabled: boolean?, -- the Hub says premium rewards are live
	premium: boolean?, -- Player.MembershipType == Premium
	claimed: boolean?,
}

export type Action = "none" | "join" | "subscribe" | "claim"

function NativePrompts.newState(now: number): State
	return {
		joinedAt = now,
		matchesFinished = 0,
		lastOptInAt = nil,
		autoOptIns = 0,
		pressedAt = {},
	}
end

function NativePrompts.recordMatchFinished(state: State)
	state.matchesFinished += 1
end

function NativePrompts.recordOptIn(state: State, now: number, automatic: boolean)
	state.lastOptInAt = now
	if automatic then
		state.autoOptIns += 1
	end
end

local function cooledDown(state: State, now: number): boolean
	local last = state.lastOptInAt
	return last == nil or now - last >= NativePrompts.OPT_IN_COOLDOWN
end

-- The Invite friends control: shown only when the engine said the player can send invites.
function NativePrompts.inviteVisible(canInvite: boolean?): boolean
	return canInvite == true
end

-- The automatic notification opt-in: the earned moment is the calm after a finished match.
function NativePrompts.optInAutomatic(state: State, facts: OptInFacts, now: number): boolean
	return facts.canPrompt == true
		and facts.inMatch ~= true
		and facts.busy ~= true
		and state.matchesFinished >= 1
		and state.autoOptIns < NativePrompts.AUTO_OPT_IN_PER_SESSION
		and now - state.joinedAt >= NativePrompts.MIN_SESSION_SECONDS
		and cooledDown(state, now)
end

-- The Rewards book's notification control (the player asked for it): needs the engine's yes and
-- the cooldown, but not a finished match.
function NativePrompts.optInFromBook(state: State, facts: OptInFacts, now: number): boolean
	return facts.canPrompt == true and facts.inMatch ~= true and cooledDown(state, now)
end

-- What the Membership group tile offers: a Join prompt for a non-member, the existing server
-- CLAIM for a member (membership unknown yet keeps today's CLAIM), nothing when not live.
function NativePrompts.groupAction(facts: GroupFacts): Action
	local id = facts.groupId
	if facts.enabled ~= true or id == nil or id <= 0 or facts.claimed == true then
		return "none"
	end
	if facts.member == false then
		return "join"
	end
	return "claim"
end

-- The Premium tile: the Roblox Premium prompt for a non-Premium player, CLAIM for a Premium one.
function NativePrompts.premiumAction(facts: PremiumFacts): Action
	if facts.enabled ~= true or facts.claimed == true then
		return "none"
	end
	if facts.premium == true then
		return "claim"
	end
	return "subscribe"
end

-- One press per DEBOUNCE seconds per key (the engine prompts are not reentrant).
function NativePrompts.press(state: State, key: string, now: number): boolean
	local last = state.pressedAt[key]
	if last ~= nil and now - last < NativePrompts.DEBOUNCE then
		return false
	end
	state.pressedAt[key] = now
	return true
end

return table.freeze(NativePrompts)
