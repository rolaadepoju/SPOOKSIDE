--!strict
-- Bat Burst effects (the Vampire; docs/art/vampire/vampire-design.md section 12.2 "Telegraph"):
-- presentation only, started from the authoritative hop stamps (bbHopAt), never from animation
-- markers, and gameplay never waits on it.
--
--   puff    a small flock of bat silhouettes (two wedge wings and a body each, plum with a teal
--           rim) bursts at the START point and lingers 0.5 s as a marker of where the hop began;
--   trail   three plum-to-teal ribbons: along the vault's parabola for hop 1 (as long as the
--           airtime), straight and curled for the hop 2 cut, 0.3 s (the S-curl
--           language of the other attacks);
--   glint   a thin candle-amber outline on the Vampire while the second hop is available.
--
-- Palette: moonlit plum, teal and the candle accent only. No cyan, red, magenta, yellow or
-- orange (those are other attacks' and the objective's signals), no white flash, no strobe, no
-- gore. The silhouettes are tiny effect props, not an authored character asset.

local RunService = game:GetService("RunService")

local BatBurstFx = {}

local PLUM = Color3.fromRGB(74, 47, 94)
local PLUM_DEEP = Color3.fromRGB(36, 23, 51)
local TEAL = Color3.fromRGB(46, 106, 117)
local CANDLE = Color3.fromRGB(242, 193, 78)

BatBurstFx.PUFF_SECONDS = 0.5 -- the start-point marker's life
BatBurstFx.TRAIL_SECONDS = 0.3 -- the line's life
BatBurstFx.BATS_HOP1 = 7
BatBurstFx.BATS_HOP2 = 4
local ARC_SEGMENTS = 6 -- beams per ribbon along the vault

export type Hop = {
	origin: Vector3, -- the gameplay root's position at the hop's start
	direction: Vector3, -- the locked horizontal direction
	reach: number, -- studs along the locked line (hop 1: HOP1_REACH; hop 2: speed x duration)
	apex: number, -- studs of the vault's height at mid-reach (hop 2: 0, a flat cut)
	airtime: number, -- seconds the trail should last along the arc
	second: boolean, -- hop 2: a smaller flare
	accent: Color3?, -- a mastered Bat Burst's candle edge (MasteryVfx): the ribbons' far end
}

local function flatUnit(v: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

local function fxPart(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	return part
end

local function wedge(name: string, size: Vector3, color: Color3): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	return part
end

-- One bat: a body blob and two wing wedges that flap about the body's centre.
type Bat = {
	body: Part,
	left: WedgePart,
	right: WedgePart,
	from: Vector3,
	to: Vector3,
	phase: number,
	scale: number,
}

local function newBat(parent: Instance, from: Vector3, to: Vector3, scale: number, phase: number)
	local body = fxPart("Body", Vector3.new(0.5, 0.45, 0.6) * scale, PLUM_DEEP)
	body.Shape = Enum.PartType.Ball
	local left = wedge("WingL", Vector3.new(0.08, 0.7, 1.3) * scale, PLUM)
	local right = wedge("WingR", Vector3.new(0.08, 0.7, 1.3) * scale, TEAL)
	body.Parent = parent
	left.Parent = parent
	right.Parent = parent
	return {
		body = body,
		left = left,
		right = right,
		from = from,
		to = to,
		phase = phase,
		scale = scale,
	}
end

local function poseBat(bat: Bat, position: Vector3, facing: Vector3, flap: number, fade: number)
	local base = CFrame.lookAt(position, position + facing)
	bat.body.CFrame = base
	local spread = math.rad(25 + 40 * flap)
	local offset = 0.62 * bat.scale
	bat.left.CFrame = base * CFrame.new(-offset, 0, 0) * CFrame.Angles(0, 0, spread)
	bat.right.CFrame = base * CFrame.new(offset, 0, 0) * CFrame.Angles(0, math.pi, -spread)
	for _, part in { bat.body, bat.left, bat.right } do
		part.Transparency = fade
	end
end

-- Plays one hop's effect. Everything is destroyed within PUFF_SECONDS.
function BatBurstFx.play(hop: Hop)
	local dir = flatUnit(hop.direction)
	local host = fxPart("SS_BatBurst", Vector3.one * 0.2, PLUM)
	host.Transparency = 1
	host.CFrame = CFrame.new(hop.origin)
	host.Parent = workspace

	-- The line: three curled ribbons along the locked direction.
	local lift = Vector3.new(0, -0.8, 0)
	-- Hop 1 is a vault: each ribbon is a short chain of beams along the same parabola the
	-- simulation flies (apex at mid-reach), so the trail follows the arc. Hop 2 (apex 0) is the
	-- straight low cut.
	local beams: { Beam } = {}
	local segments = if hop.apex > 0 then ARC_SEGMENTS else 1
	for _, k in { -1, 0, 1 } do
		local previous: Attachment? = nil
		for i = 0, segments do
			local u = i / segments
			local point = hop.origin
				+ lift
				+ dir * hop.reach * u
				+ Vector3.new(0, 4 * hop.apex * u * (1 - u) + 0.4 * k * u, 0)
			local joint = Instance.new("Attachment")
			joint.Parent = host
			joint.WorldPosition = point
			if previous then
				local beam = Instance.new("Beam")
				beam.Attachment0 = previous
				beam.Attachment1 = joint
				beam.Segments = if segments > 1 then 4 else 16
				beam.FaceCamera = true
				beam.LightEmission = 0.25
				beam.LightInfluence = 0.4
				local width = if hop.second then 0.5 else 0.8
				beam.Width0 = width * (1 - (i - 1) / segments * 0.85)
				beam.Width1 = width * (1 - i / segments * 0.85)
				if segments == 1 then
					beam.CurveSize0 = 1.6 * k
					beam.CurveSize1 = -1.2 * k
				end
				beam.Color = ColorSequence.new(PLUM, hop.accent or TEAL)
				beam.Parent = host
				table.insert(beams, beam)
			end
			previous = joint
		end
	end
	local trailSeconds = if hop.second
		then BatBurstFx.TRAIL_SECONDS
		else math.max(BatBurstFx.TRAIL_SECONDS, hop.airtime)

	-- The puff: the flock scatters from the start point and fades.
	local random = Random.new()
	local flock: { Bat } = {}
	local count = if hop.second then BatBurstFx.BATS_HOP2 else BatBurstFx.BATS_HOP1
	for _ = 1, count do
		local angle = random:NextNumber(0, math.pi * 2)
		local radius = random:NextNumber(1.5, 3.2) * (if hop.second then 0.7 else 1)
		local from = hop.origin + Vector3.new(0, random:NextNumber(-0.5, 1.2), 0)
		local to = from
			+ Vector3.new(
				math.cos(angle) * radius,
				random:NextNumber(0.8, 2),
				math.sin(angle) * radius
			)
			- dir * 0.6
		table.insert(
			flock,
			newBat(host, from, to, random:NextNumber(0.8, 1.15), random:NextNumber(0, math.pi))
		)
	end

	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local life = t / BatBurstFx.PUFF_SECONDS
		if life >= 1 then
			connection:Disconnect()
			host:Destroy()
			return
		end
		local out = 1 - (1 - math.min(t / 0.18, 1)) ^ 3 -- fast out, then drift
		for _, bat in flock do
			local position = bat.from:Lerp(bat.to, out)
			local facing = (bat.to - bat.from)
			poseBat(
				bat,
				position,
				if facing.Magnitude > 1e-3 then facing.Unit else dir,
				0.5 + 0.5 * math.sin(t * 30 + bat.phase),
				math.clamp((life - 0.45) / 0.55, 0, 1) -- fully visible, then a fade-out
			)
		end
		local trail = math.clamp(t / trailSeconds, 0, 1)
		for _, beam in beams do
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3 + 0.7 * trail),
				NumberSequenceKeypoint.new(1, 0.6 + 0.4 * trail),
			})
		end
	end)
end

-- A thin candle-amber outline on `skin` while the second hop is available. Returns cleanup.
function BatBurstFx.glint(skin: Instance, accent: Color3?): () -> ()
	local highlight = Instance.new("Highlight")
	highlight.Name = "SS_BatBurstReady"
	highlight.FillTransparency = 1
	highlight.OutlineColor = accent or CANDLE
	highlight.OutlineTransparency = 0.45
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = skin
	highlight.Parent = skin
	return function()
		highlight:Destroy()
	end
end

return BatBurstFx
