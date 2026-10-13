--!strict
-- Player report submissions (a lightweight in-game report to the developer; Roblox's own report
-- menu stays available and is the channel for platform-level abuse). The server builds the record
-- from what IT observed (place, server, match, phase) plus the reporter's category and short
-- note. Reports never reach other players, the reporter's identity is never shown to the target,
-- and nothing here acts automatically: storage and review are a moderator workflow.
--
-- Abuse controls: no self-reports; the target must be someone the server saw with the reporter
-- (same server now, or in the same match); one report per reporter, target and category per
-- cooldown; a daily cap per reporter.

export type Category =
	"cheating"
	| "harassment"
	| "inappropriate"
	| "griefing"
	| "teaming"
	| "other"

export type Report = {
	reportId: string,
	reporterUserId: number, -- stored for moderators only
	targetUserId: number,
	category: Category,
	note: string,
	at: number,
	placeRole: string,
	jobId: string,
	matchId: string?,
	matchType: string?,
	phase: string?,
}

export type Ledger = {
	recent: { [string]: number }, -- reporter|target|category → at
	daily: { [number]: { day: number, count: number } },
}

local CATEGORIES: { [string]: boolean } = {
	cheating = true,
	harassment = true,
	inappropriate = true,
	griefing = true,
	teaming = true,
	other = true,
}

local ReportPolicy = {}

ReportPolicy.COOLDOWN = 600 -- same reporter, target and category
ReportPolicy.DAILY_CAP = 20
ReportPolicy.NOTE_MAX = 200

function ReportPolicy.newLedger(): Ledger
	return { recent = {}, daily = {} }
end

function ReportPolicy.isCategory(value: unknown): boolean
	return typeof(value) == "string" and CATEGORIES[value] == true
end

-- Trims and bounds the free-text note (control characters removed). Moderator-only text.
function ReportPolicy.cleanNote(note: string?): string
	if typeof(note) ~= "string" then
		return ""
	end
	local cleaned = string.gsub(note, "%c", " ")
	cleaned = string.gsub(cleaned, "^%s+", "")
	cleaned = string.gsub(cleaned, "%s+$", "")
	if #cleaned > ReportPolicy.NOTE_MAX then
		cleaned = string.sub(cleaned, 1, ReportPolicy.NOTE_MAX)
	end
	return cleaned
end

-- Why this report is refused, or nil. `observed` says whether the server saw the target with the
-- reporter (same server or same match roster).
function ReportPolicy.check(
	ledger: Ledger,
	reporter: number,
	target: number,
	category: string,
	observed: boolean,
	now: number
): string?
	if reporter == target then
		return "self"
	end
	if not ReportPolicy.isCategory(category) then
		return "badCategory"
	end
	if not observed then
		return "notObserved"
	end
	local last = ledger.recent[reporter .. "|" .. target .. "|" .. category]
	if last and now - last < ReportPolicy.COOLDOWN then
		return "duplicate"
	end
	local day = math.floor(now / 86400)
	local tally = ledger.daily[reporter]
	if tally and tally.day == day and tally.count >= ReportPolicy.DAILY_CAP then
		return "dailyCap"
	end
	return nil
end

-- Records an accepted report in the abuse ledger.
function ReportPolicy.record(
	ledger: Ledger,
	reporter: number,
	target: number,
	category: string,
	now: number
)
	ledger.recent[reporter .. "|" .. target .. "|" .. category] = now
	local day = math.floor(now / 86400)
	local tally = ledger.daily[reporter]
	if not tally or tally.day ~= day then
		ledger.daily[reporter] = { day = day, count = 1 }
	else
		tally.count += 1
	end
end

return table.freeze(ReportPolicy)
