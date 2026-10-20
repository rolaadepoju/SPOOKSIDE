--!strict
-- The Hub first-visit pointer after graduation (docs/ux/FTUE_AND_BEGINNER.md §7 GRAD-05, HUB_UX
-- §5/§6; gap ledger 2026-10-20 §8 item 8). A short, calm, skippable sequence of three pointers
-- (PLAY, Locker and Shop, Rewards) shown once, on the first Hub visit after the graduation
-- welcome. Pure server-side rules over ProfileSchema.Onboarding.HubPointerVersionSeen; the client
-- only displays what query.hub offers (UX/HubPointerView) and reports "done" or "skipped".
--
--   offer      whether to show it right now: a Hub server, a graduated player (the welcome book has
--              been completed, so a pending graduation never shows it), not read-only (it could
--              not be saved, so it would repeat every visit) and the saved revision is below
--              CURRENT_VERSION.
--   markSeen   the one write: records CURRENT_VERSION. Monotonic and idempotent, so a double tap,
--              a reconnect or a second server can never show it twice.
--
-- Existing players: migration 8 marks every profile that had already graduated as having seen
-- revision 1, so only players who graduate after this shipped get the pointer. Raising
-- CURRENT_VERSION offers a revised pointer to everyone below it (including those graduates), so
-- raise it only on purpose.

local ProfileSchema = require(script.Parent.Parent.Profile.ProfileSchema)

type Profile = ProfileSchema.Profile

local HubPointer = {}

HubPointer.CURRENT_VERSION = 1

export type Facts = {
	role: string, -- the place role ("Hub", "Beginner", ...)
	graduated: boolean, -- Beginner.Graduated (the graduation sequence has been completed)
	readOnly: boolean,
	seenVersion: number, -- Onboarding.HubPointerVersionSeen
}

function HubPointer.factsFromProfile(profile: Profile, role: string, readOnly: boolean): Facts
	return {
		role = role,
		graduated = profile.Beginner.Graduated,
		readOnly = readOnly,
		seenVersion = profile.Onboarding.HubPointerVersionSeen,
	}
end

function HubPointer.eligible(facts: Facts): boolean
	return facts.role == "Hub"
		and facts.graduated
		and not facts.readOnly
		and facts.seenVersion < HubPointer.CURRENT_VERSION
end

export type Offer = {
	show: boolean,
	version: number,
}

-- What query.hub tells the client (`arrival.hubPointer`).
function HubPointer.offer(profile: Profile, role: string, readOnly: boolean): Offer
	return {
		show = HubPointer.eligible(HubPointer.factsFromProfile(profile, role, readOnly)),
		version = HubPointer.CURRENT_VERSION,
	}
end

-- Records the pointer as finished or skipped. Returns true when this call changed the profile;
-- false (nothing written) when it was already recorded.
function HubPointer.markSeen(profile: Profile): boolean
	local onboarding = profile.Onboarding
	if onboarding.HubPointerVersionSeen >= HubPointer.CURRENT_VERSION then
		return false
	end
	onboarding.HubPointerVersionSeen = HubPointer.CURRENT_VERSION
	return true
end

return table.freeze(HubPointer)
