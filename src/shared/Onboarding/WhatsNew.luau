--!strict
-- What's New: the versioned launch/update panel on THE YARD and the Hub (Screens/Hub/WhatsNewBook
-- over UX/WhatsNewView). Pure server-side rules over ProfileSchema.Onboarding.AnnouncementsSeen;
-- the client only shows what query.hub offers and reports the dismissal.
--
--   CURRENT_ID  the announcement shown now. A later update or event gets a NEW id here (and new
--               content in UX/WhatsNewView); dismissals of earlier ids stay recorded, so nothing is
--               deleted and every player sees the new one once.
--   offer       whether to open it automatically right now: a Hub or Yard (Beginner) server, a
--               writable profile (a read-only one could not remember the dismissal, so it would
--               repeat every join), the First Knock finished (never during the tutorial or the
--               starter pick, which happen on the Tutorial place before the Yard) and, in the Hub,
--               the graduation welcome done. The client also waits for the Hub pointer.
--   markSeen    the one write: records CURRENT_ID with the server time. Idempotent; a stray or
--               repeated call (or an old id) changes nothing.
--
-- AnnouncementsSeen is optional (nil on every profile until its first dismissal), so no
-- migration is needed and a newer server can add ids without touching older records.

local ProfileSchema = require(script.Parent.Parent.Profile.ProfileSchema)

type Profile = ProfileSchema.Profile

local WhatsNew = {}

WhatsNew.CURRENT_ID = "launch_s1_2026"

-- The place roles that show it (THE YARD is the Beginner role).
WhatsNew.ROLES = table.freeze({ Hub = true, Beginner = true })

export type Facts = {
	role: string,
	readOnly: boolean,
	tutorialDone: boolean, -- the First Knock finished (or grandfathered past it)
	graduated: boolean, -- Beginner.Graduated: the Hub's graduation welcome has been completed
	seen: boolean, -- CURRENT_ID already dismissed
}

function WhatsNew.seen(profile: Profile, id: string): boolean
	local seen = profile.Onboarding.AnnouncementsSeen
	return seen ~= nil and seen[id] ~= nil
end

function WhatsNew.factsFromProfile(profile: Profile, role: string, readOnly: boolean): Facts
	local onboarding = profile.Onboarding
	return {
		role = role,
		readOnly = readOnly,
		tutorialDone = onboarding.TutorialVersionCompleted > 0 or onboarding.Grandfathered,
		graduated = profile.Beginner.Graduated,
		seen = WhatsNew.seen(profile, WhatsNew.CURRENT_ID),
	}
end

function WhatsNew.eligible(facts: Facts): boolean
	return WhatsNew.ROLES[facts.role] == true
		and not facts.readOnly
		and facts.tutorialDone
		and (facts.role ~= "Hub" or facts.graduated)
		and not facts.seen
end

export type Offer = {
	id: string,
	show: boolean, -- open automatically now
	available: boolean, -- may be reopened on this place (Settings → What's New)
}

-- What query.hub tells the client (`arrival.whatsNew`).
function WhatsNew.offer(profile: Profile, role: string, readOnly: boolean): Offer
	local facts = WhatsNew.factsFromProfile(profile, role, readOnly)
	return {
		id = WhatsNew.CURRENT_ID,
		show = WhatsNew.eligible(facts),
		available = WhatsNew.ROLES[role] == true and facts.tutorialDone,
	}
end

-- Records the dismissal of `id` at `now`. True when this call changed the profile.
function WhatsNew.markSeen(profile: Profile, id: string, now: number): boolean
	if id ~= WhatsNew.CURRENT_ID or WhatsNew.seen(profile, id) then
		return false
	end
	local onboarding = profile.Onboarding
	local seen = onboarding.AnnouncementsSeen or {}
	seen[id] = math.floor(now)
	onboarding.AnnouncementsSeen = seen
	return true
end

return table.freeze(WhatsNew)
