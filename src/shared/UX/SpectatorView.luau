--!strict
-- The compact "Watching" bar (Midnight Paper & Ink): what it says and which controls it offers
-- on each input. Pure; Screens/Match/WatchBar draws it and Camera/SpectateTarget follows.

local SpectatorView = {}

export type Device = "keyboard" | "gamepad" | "touch"

export type View = {
	title: string,
	subtitle: string,
	canCycle: boolean,
	hint: string?, -- the cycle keys; nil on touch (the on-screen buttons are the affordance)
	showButtons: boolean, -- touch and mouse press the arrows
}

local HINTS: { [string]: string } = { keyboard = "Q  E", gamepad = "LB  RB" }

function SpectatorView.build(name: string?, count: number, device: Device): View
	return {
		title = "Watching",
		subtitle = if name then name else "Waiting for someone to follow",
		canCycle = count > 1,
		hint = if count > 1 then HINTS[device] else nil,
		showButtons = count > 1 and device ~= "gamepad",
	}
end

return table.freeze(SpectatorView)
