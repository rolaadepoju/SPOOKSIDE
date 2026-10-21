--!strict
-- The Discord message for one validated feedback report (Platform/FeedbackPolicy.Report), sent by
-- Platform/Roblox/RobloxFeedback straight to the universe's SPOOKSIDEWEBHOOK secret. Pure: no
-- engine, no secret, nothing here ever sees the webhook URL. It mirrors the relay's fixed embed
-- (tools/feedback-relay/relay.mjs discordPayload): the player's text and a few short server values
-- are the only variable parts, each shown as literal text with mentions and code fences broken,
-- and mentions are disabled outright (allowed_mentions). Never included: IP addresses, cookies,
-- tokens, secrets, reserved-server access codes or anything private about the account; only the
-- username, display name and UserId the feedback design already shows a developer.

local FeedbackDiscord = {}

FeedbackDiscord.USERNAME = "SPOOKSIDE Feedback"

-- Embed colours per category (the relay's palette).
FeedbackDiscord.COLORS = table.freeze({
	bug = 0xEE7387,
	suggestion = 0x4FA3A5,
	feature = 0xF6C55E,
	balance = 0xE39A3B,
	uiux = 0xCFC6E8,
	other = 0xA8977D,
})

-- FeedbackPolicy.Context.environment as a developer reads it.
FeedbackDiscord.ENVIRONMENTS = table.freeze({
	["private-test"] = "DEV",
	production = "PRODUCTION",
	studio = "STUDIO",
})

local ZERO_WIDTH_SPACE = utf8.char(0x200B)

-- Breaks every Discord mention and anything that could close a code span or block.
function FeedbackDiscord.neutralize(text: string): string
	local out = string.gsub(text, "@", "@" .. ZERO_WIDTH_SPACE)
	out = string.gsub(out, "<([@#])", "<" .. ZERO_WIDTH_SPACE .. "%1")
	out = string.gsub(out, "`", "ˋ")
	return out
end

-- A short server value as a code span, or a dash when absent.
local function code(value: any, max: number?): string
	if value == nil or value == "" then
		return "—"
	end
	local text = tostring(value)
	local limit = max or 64
	if #text > limit then
		text = string.sub(text, 1, limit) .. "…"
	end
	return "`" .. FeedbackDiscord.neutralize(text) .. "`"
end

local function field(name: string, value: string, inline: boolean): { [string]: any }
	return { name = name, value = value, inline = inline }
end

-- The webhook body (JSON-encodable) for `report`. `report` is a FeedbackPolicy.Report.
function FeedbackDiscord.payload(report: { [string]: any }): { [string]: any }
	local context = report.context or {}
	local hints = report.hints or {}
	local submitted = math.floor(tonumber(context.submittedAt) or 0)
	local environment = FeedbackDiscord.ENVIRONMENTS[context.environment] or "UNKNOWN"
	local label = tostring(report.categoryLabel or report.category or "Other")
	local jobId = context.jobId
	local server = if typeof(jobId) == "string" and jobId ~= ""
		then code(string.sub(jobId, 1, 8))
		else "—"
	return {
		username = FeedbackDiscord.USERNAME,
		allowed_mentions = { parse = {} },
		embeds = {
			{
				title = string.format(
					"[%s] %s · %s",
					label,
					tostring(report.reportId),
					environment
				),
				color = FeedbackDiscord.COLORS[report.category] or FeedbackDiscord.COLORS.other,
				description = "```\n"
					.. FeedbackDiscord.neutralize(tostring(report.message or ""))
					.. "\n```",
				fields = {
					field("Category", label, true),
					field(
						"Player",
						string.format(
							"%s (%s) · %s",
							code(context.username),
							code(context.displayName),
							tostring(context.userId or "—")
						),
						true
					),
					field("Level", code(context.level), true),
					field("Environment", environment, true),
					field(
						"Place",
						string.format(
							"%s %s",
							code(context.placeRole),
							tostring(context.placeId or "—")
						),
						true
					),
					field("Build", code(context.build), true),
					field(
						"Mode · Map · Phase",
						string.format(
							"%s · %s · %s",
							code(context.modeId),
							code(context.mapId),
							code(context.phase)
						),
						true
					),
					field("Hub Casual", code(context.casualState), true),
					field(
						"Device (client-reported)",
						string.format("%s · %s", code(hints.input), code(hints.platform)),
						true
					),
					field(
						"Submitted (UTC)",
						if submitted > 0
							then string.format(
								"%s · <t:%d:R>",
								os.date("!%Y-%m-%d %H:%M:%S", submitted),
								submitted
							)
							else "—",
						true
					),
					field("Server", server, true),
				},
				footer = { text = tostring(report.reportId) },
			},
		},
	}
end

return table.freeze(FeedbackDiscord)
