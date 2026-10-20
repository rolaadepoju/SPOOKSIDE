--!strict
-- Who owns the camera and the pointer on a client (CROSS_PLATFORM_REQUIREMENTS.md §3). Pure: the
-- client (Controllers/CameraController) gathers the facts every frame and applies the decision;
-- every rule here is headless-tested (tests/Camera.spec.luau).
--
--   shoulder   SPOOKSIDE's gameplay camera: whenever the local body is a simulation actor. That is
--              The First Knock, the Beginner Yard, Casual Keep (a Match server and the Hub's own
--              round), Ranked and Custom. On a mouse it locks the cursor to the centre and the
--              mouse turns the camera; a gamepad's right stick and a drag on a touch screen turn
--              it the same way. Touch and gamepad never lock anything.
--   standard   Roblox's own camera with a free cursor: the Hub plaza (a social body) and places
--              without gameplay. Decided deliberately: the plaza is a social space full of pointer
--              UI (the Gate Ticket, the books, the portal), nothing in it is aimed, and its
--              gameplay actions are off, so a locked cursor would only get in the way.
--   cinematic  an authored sequence holds the camera (intro, outro): hands off, cursor free.
--   spectate   a public-match spectator (Shared/Match/Spectating): the shoulder rig follows
--              another player's body (Camera/SpectateTarget); look input turns it, the cursor
--              stays free for the Watching bar.
--
-- Over the shoulder, any blocking menu (UI/Kit's modal stack: Monster Select, the Hub books,
-- Settings, Feedback, Results/Postmatch, the tutorial reward sheet and gate notice, the first
-- pick), a results screen, a screen that asks for the pointer (The First Knock's CHOOSE), the
-- free-cursor key held, or the Roblox menu releases the cursor and freezes the look; the camera
-- keeps its framing and everything returns as it was when they close.
--
-- The body faces the camera's yaw while over the shoulder (shooter strafing, aim along the
-- crosshair): the engine's synced rotation input carries it, so prediction and the server agree.
-- It turns that off while the body's facing belongs to physics (ragdoll, hit-stop) or the server
-- is still placing a new body, whose spawn facing must stand.

local CameraPolicy = {}

export type Device = "keyboard" | "gamepad" | "touch"
export type Mode = "shoulder" | "standard" | "cinematic" | "spectate"

export type Facts = {
	actor: boolean, -- the local body is a simulation actor, not a Hub social body
	cinematic: boolean, -- an authored map sequence holds the camera
	route: string?, -- this client's UiRoute match view ("hud", "top3"...), nil without a match
	modal: boolean, -- a blocking menu is open (UI/Kit modal stack)
	pointer: boolean, -- a screen asked for the pointer, or the player holds the free-cursor key
	systemMenu: boolean, -- the Roblox menu is open
	device: Device, -- the input the player is using now (UX/InputGlyphs.mode)
	knocked: boolean, -- ragdolled or in hit-stop: the body's facing belongs to physics
	settling: boolean, -- a fresh body the server has not placed on its spawn yet
	spectating: boolean?, -- the server has this client watching a public match, not playing it
}

export type Decision = {
	mode: Mode,
	mouseLock: boolean, -- the cursor is locked to the centre (and hidden)
	look: boolean, -- look input (mouse, right stick, touch drag) turns the camera
	faceCamera: boolean, -- the body faces the camera's yaw
	reason: string,
}

-- Match views that are pointer screens even before (or without) a modal: monster select and
-- every results screen.
CameraPolicy.POINTER_VIEWS = table.freeze({
	select = true,
	quickSelect = true,
	top3 = true,
	scoreboard = true,
	rewards = true,
	choice = true,
} :: { [string]: boolean })

function CameraPolicy.decide(facts: Facts): Decision
	if facts.cinematic then
		return {
			mode = "cinematic",
			mouseLock = false,
			look = false,
			faceCamera = false,
			reason = "cinematic",
		}
	end
	if facts.spectating and not facts.actor then
		-- A spectator follows another player's body. The cursor stays free (the Watching bar's
		-- buttons are pressed with it); a menu or the Roblox menu freezes the look.
		local released = facts.systemMenu or facts.modal
		return {
			mode = "spectate",
			mouseLock = false,
			look = not released,
			faceCamera = false,
			reason = if released then "menu" else "spectate",
		}
	end
	if not facts.actor then
		return {
			mode = "standard",
			mouseLock = false,
			look = false,
			faceCamera = false,
			reason = "social",
		}
	end
	local reason = if facts.systemMenu
		then "systemMenu"
		elseif facts.modal then "menu"
		elseif facts.route ~= nil and CameraPolicy.POINTER_VIEWS[facts.route] then "results"
		elseif facts.pointer then "pointer"
		else "gameplay"
	local released = reason ~= "gameplay"
	return {
		mode = "shoulder",
		mouseLock = facts.device == "keyboard" and not released,
		look = not released,
		faceCamera = not facts.knocked and not facts.settling,
		reason = reason,
	}
end

-- True when the cursor locks again after being free (a menu closed, the Roblox menu shut, the
-- player let go of the free-cursor key): the first mouse deltas carry the jump back to the centre
-- and are dropped.
function CameraPolicy.relocked(previous: Decision?, current: Decision): boolean
	return current.mouseLock and not (previous ~= nil and previous.mouseLock)
end

-- True when the shoulder camera starts again (from the standard camera or a cinematic): it starts
-- behind the body, so the body never snaps round to an old camera direction.
function CameraPolicy.reseeds(previous: Decision?, current: Decision): boolean
	return (current.mode == "shoulder" or current.mode == "spectate")
		and (previous == nil or previous.mode ~= current.mode)
end

return table.freeze(CameraPolicy)
