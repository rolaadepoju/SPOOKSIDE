--!strict
-- DEV ONLY: `/spk test-pass` and `/spk test-pass-off` (Systems/DevInspectorSystem). They open and
-- close a QA window for the launch pass (Midnight Mail) on THIS SERVER ONLY, so the Pass Book can
-- be checked in the published DEV universe, where live config has no pass window.
--
--   * The window lives in memory on the platform server's environment (`env.devPassWindow`), set
--     only here. It is never written to live config or any DataStore, so it cannot survive a server
--     restart and no other server sees it.
--   * PlatformServer.refreshPass honours it: while set it WINS over live config (a periodic config
--     refresh neither drops nor half-keeps it) until `/spk test-pass-off` removes it; the pass then
--     follows live config again (no pass in production and in the dev universe by default).
--   * Refused unless Studio or the platform environment is exactly "private-dev". Production can
--     never open it: its environment is "production" (or none), and the `/spk` system itself is
--     disabled there (Systems/DevInspectorSystem), so this is a second, independent guard.
--   * Premium prompts stay closed inside the window (no purchase path); premium for QA comes from
--     `/spk test-pass-premium` (Profile/DevPassProfile).
--   * The window starts WINDOW_BEFORE_SECONDS ago and ends WINDOW_AFTER_SECONDS from now.

local PassCatalog = require(game:GetService("ReplicatedStorage").Shared.Seasons.PassCatalog)
local PlatformServer = require(script.Parent.PlatformServer)

export type Access = { studio: boolean, environmentName: string? }

export type Action = "open" | "close"

export type Result = { ok: boolean, code: string, summary: string }

local DevPassWindow = {}

DevPassWindow.COMMANDS = table.freeze({
	["test-pass"] = "open",
	["test-pass-off"] = "close",
} :: { [string]: Action })

DevPassWindow.ENVIRONMENT = "private-dev"
DevPassWindow.WINDOW_BEFORE_SECONDS = 3600 -- starts 1 hour ago
DevPassWindow.WINDOW_AFTER_SECONDS = 7 * 86400 -- ends 7 days from now

DevPassWindow.REASONS = table.freeze({
	notDevEnvironment = "only in Studio or the private dev environment",
	noPlatform = "the platform is inert on this server",
})

-- Why the window may not be opened here; nil when it may.
function DevPassWindow.refusal(access: Access): string?
	if access.studio then
		return nil
	end
	if access.environmentName ~= DevPassWindow.ENVIRONMENT then
		return "notDevEnvironment"
	end
	return nil
end

function DevPassWindow.isOpen(server: PlatformServer.Server): boolean
	return server.env.devPassWindow ~= nil
end

function DevPassWindow.open(
	server: PlatformServer.Server?,
	access: Access,
	log: ((line: string) -> ())?
): Result
	local say = log or function(_line: string) end
	local refused = DevPassWindow.refusal(access)
	if refused then
		say("[DevTest] test-pass refused (" .. refused .. "); nothing changed")
		return {
			ok = false,
			code = refused,
			summary = "TEST PASS REFUSED: " .. DevPassWindow.REASONS[refused] .. ".",
		}
	end
	if server == nil then
		say("[DevTest] test-pass refused (noPlatform); nothing changed")
		return {
			ok = false,
			code = "noPlatform",
			summary = "TEST PASS REFUSED: " .. DevPassWindow.REASONS.noPlatform .. ".",
		}
	end
	local now = server.ctx.clock.now()
	server.env.devPassWindow = {
		startsAt = now - DevPassWindow.WINDOW_BEFORE_SECONDS,
		endsAt = now + DevPassWindow.WINDOW_AFTER_SECONDS,
	}
	PlatformServer.refreshPass(server)
	say("[DevTest] test-pass: QA window open for midnight_mail on this server only (memory)")
	return {
		ok = true,
		code = "opened",
		summary = "TEST PASS OPEN (this server only, until /spk test-pass-off or restart): "
			.. PassCatalog.MIDNIGHT_MAIL.displayName
			.. ". REOPEN THE PASS BOOK.",
	}
end

function DevPassWindow.close(
	server: PlatformServer.Server?,
	access: Access,
	log: ((line: string) -> ())?
): Result
	local say = log or function(_line: string) end
	local refused = DevPassWindow.refusal(access)
	if refused then
		say("[DevTest] test-pass-off refused (" .. refused .. "); nothing changed")
		return {
			ok = false,
			code = refused,
			summary = "TEST PASS REFUSED: " .. DevPassWindow.REASONS[refused] .. ".",
		}
	end
	if server == nil then
		return {
			ok = false,
			code = "noPlatform",
			summary = "TEST PASS REFUSED: " .. DevPassWindow.REASONS.noPlatform .. ".",
		}
	end
	if server.env.devPassWindow == nil then
		return { ok = true, code = "unchanged", summary = "TEST PASS: no QA window was open." }
	end
	server.env.devPassWindow = nil
	-- Back to live config: drop what the window installed, then let refreshPass reinstate whatever
	-- the owner's window says (nothing when none is scheduled).
	server.env.currentPass = nil
	server.env.passDef = nil
	server.env.passSalesOpen = false
	PlatformServer.refreshPass(server)
	say("[DevTest] test-pass-off: QA window removed; pass follows live config again")
	return {
		ok = true,
		code = "closed",
		summary = "TEST PASS OFF: back to live config.",
	}
end

function DevPassWindow.run(
	server: PlatformServer.Server?,
	access: Access,
	action: Action,
	log: ((line: string) -> ())?
): Result
	if action == "open" then
		return DevPassWindow.open(server, access, log)
	end
	return DevPassWindow.close(server, access, log)
end

return table.freeze(DevPassWindow)
