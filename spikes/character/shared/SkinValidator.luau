--!strict
-- SPOOKSIDE skin validator, Studio post-import stage. Spike version; a candidate for
-- promotion into production tooling once the import path is chosen.
--
-- validate(skinRoot, options) inspects a skin as it exists in Studio (imported or built) and
-- returns { passed: boolean, failures: { string }, warnings: { string }, stats: {...} }.
-- It never modifies the skin. SkinBuilder.sanitize/strip are the separate runtime safety net.
--
-- Numeric limits marked HYPOTHESIS are spike starting values, not locked budgets.

local SkinValidator = {}

local CONTRACT_BONES = {
	"HumanoidRootPart",
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}
local CONTRACT_SET: { [string]: boolean } = {}
for _, name in CONTRACT_BONES do
	CONTRACT_SET[name] = true
end

local GAMEPLAY_SOCKETS =
	{ SS_Carry = true, SS_Nameplate = true, SS_Telegraph = true, SS_Beacon = true }
local REQUIRED_SOCKETS = {
	"HatAttachment",
	"FaceFrontAttachment",
	"BodyBackAttachment",
	"SS_TrailTop",
	"SS_TrailBottom",
	"SS_VFX_Cast",
	"SS_VFX_Core",
}

-- Classes a skin may contain. Anything else is rejected.
local ALLOWED_CLASSES = {
	Model = true,
	Folder = true,
	MeshPart = true,
	Part = true,
	SurfaceAppearance = true,
	Bone = true,
	Attachment = true,
	WeldConstraint = true,
	Weld = true,
	Decal = true,
	Texture = true,
	-- The 3D Importer's own rig output (verified on the real Werewolf import, 2026-10-10):
	-- MeshParts on Motor6Ds to RootPart, an AnimationController, and InitialPoses CFrameValues.
	Motor6D = true,
	AnimationController = true,
	Animator = true,
	CFrameValue = true,
	ParticleEmitter = true,
	Trail = true,
	Beam = true,
	PointLight = true,
	SpotLight = true,
	Configuration = true,
}

-- Measured rig (art/rig/rig_reference.json).
local HULL_H = 5.4573
local HULL_W = 3.9453
local ROOT_ABOVE_GROUND = 3.1924
local BODY_WIDTH = 1.9914
local HULL_FRONT = -0.5803 -- root-space Z of the hull's front face (Roblox front is -Z)
local PUMPKIN_RADIUS = 1.25

-- HYPOTHESIS limits.
local MAX_TRIANGLES = 8000
local ENVELOPE_HEIGHT = 1.5 * HULL_H -- above the ground
local ENVELOPE_WIDTH = 1.6 * HULL_W
local FORWARD_REACH = 0.3 * HULL_W
local MIN_WIDTH = 0.9 * BODY_WIDTH
local CARRY_MARGIN = 0.5

export type Options = {
	rootCFrame: CFrame?, -- HumanoidRootPart CFrame at rest (defaults to identity)
	carryOffset: Vector3?, -- gameplay carry position in root space
	requireBones: boolean?, -- skinned skins must carry the contract bones
	requireSockets: boolean?,
}

export type Result = {
	passed: boolean,
	failures: { string },
	warnings: { string },
	stats: { [string]: any },
}

local function socketBase(name: string): string
	return if string.sub(name, -4) == "_Att" then string.sub(name, 1, -5) else name
end

function SkinValidator.validate(skinRoot: Instance, options: Options?): Result
	local opts = options or {}
	local rootCFrame = opts.rootCFrame or CFrame.identity
	local failures, warnings = {}, {}
	local function fail(code: string, detail: string)
		table.insert(failures, code .. " " .. detail)
	end

	local bones: { [string]: Bone } = {}
	local sockets: { [string]: boolean } = {}
	local triangles = 0
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	local parts: { BasePart } = {}

	for _, descendant in skinRoot:GetDescendants() do
		if not ALLOWED_CLASSES[descendant.ClassName] then
			fail("FORBIDDEN_CLASS", descendant.ClassName .. " " .. descendant:GetFullName())
		end
		if descendant:IsA("Bone") then
			bones[descendant.Name] = descendant
		elseif descendant:IsA("Attachment") then
			local base = socketBase(descendant.Name)
			sockets[base] = true
			if GAMEPLAY_SOCKETS[base] then
				fail("SOCKET_GAMEPLAY", base .. " is a gameplay socket; skins can't define it")
			end
		end
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
			if descendant.CanCollide then
				fail("PHYSICS_COLLIDE", descendant:GetFullName())
			end
			if descendant.CanTouch then
				fail("PHYSICS_TOUCH", descendant:GetFullName())
			end
			if descendant.CanQuery then
				fail("PHYSICS_QUERY", descendant:GetFullName())
			end
			if not descendant.Massless then
				fail("PHYSICS_MASS", descendant:GetFullName())
			end
			if descendant.Anchored then
				fail("PHYSICS_ANCHORED", descendant:GetFullName())
			end
			local tris = descendant:GetAttribute("triangles")
			if typeof(tris) == "number" then
				triangles += tris
			end
			-- Bounds from the part's oriented box, in root space. The importer's RootPart (the
			-- invisible 2 x 2 x 1 bone holder at the ground origin) is not visual geometry.
			local isImporterRoot = descendant.Name == "RootPart"
				and descendant:FindFirstChildOfClass("Bone") ~= nil
			local cf, size = rootCFrame:ToObjectSpace(descendant.CFrame), descendant.Size / 2
			if isImporterRoot then
				size = Vector3.zero
			end
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = cf * Vector3.new(sx * size.X, sy * size.Y, sz * size.Z)
						low = low:Min(p)
						high = high:Max(p)
					end
				end
			end
		end
	end

	if opts.requireBones then
		for _, name in CONTRACT_BONES do
			if not bones[name] then
				fail("BONE_MISSING", name)
			end
		end
	end
	for name, bone in bones do
		if not CONTRACT_SET[name] then
			if string.sub(name, 1, 2) ~= "X_" then
				fail("BONE_UNKNOWN", name)
			else
				local depth, cursor: Instance? = 0, bone
				while cursor and cursor:IsA("Bone") and string.sub(cursor.Name, 1, 2) == "X_" do
					depth += 1
					cursor = cursor.Parent
				end
				if depth > 3 then
					fail("XBONE_DEPTH", name)
				end
			end
		end
	end
	if opts.requireSockets then
		for _, name in REQUIRED_SOCKETS do
			if not sockets[name] then
				fail("SOCKET_MISSING", name)
			end
		end
	end

	local stats: { [string]: any } = { triangles = triangles, parts = #parts }
	if #parts > 0 then
		local top = high.Y + ROOT_ABOVE_GROUND
		local width = high.X - low.X
		stats.top = top
		stats.width = width
		if top > ENVELOPE_HEIGHT then
			fail("BOUNDS_HEIGHT", string.format("top %.2f > %.2f", top, ENVELOPE_HEIGHT))
		end
		if width > ENVELOPE_WIDTH then
			fail("BOUNDS_WIDTH", string.format("width %.2f > %.2f", width, ENVELOPE_WIDTH))
		end
		if width < MIN_WIDTH then
			fail("BOUNDS_TOO_THIN", string.format("width %.2f < %.2f", width, MIN_WIDTH))
		end
		if low.Z < HULL_FRONT - FORWARD_REACH then
			fail(
				"BOUNDS_REACH",
				string.format("front %.2f past %.2f", low.Z, HULL_FRONT - FORWARD_REACH)
			)
		end
		if low.Y + ROOT_ABOVE_GROUND < -0.25 then
			fail(
				"BOUNDS_GROUND",
				string.format("lowest %.2f below the ground", low.Y + ROOT_ABOVE_GROUND)
			)
		end
		if triangles > MAX_TRIANGLES then
			fail("BUDGET_TRIANGLES", string.format("%d > %d", triangles, MAX_TRIANGLES))
		end
		-- Carry clearance against part boxes (conservative: boxes are larger than the meshes).
		if opts.carryOffset then
			local center = opts.carryOffset
			local closest = math.huge
			for _, part in parts do
				local cf = rootCFrame:ToObjectSpace(part.CFrame)
				local localPoint = cf:PointToObjectSpace(center)
				local half = part.Size / 2
				local clamped = Vector3.new(
					math.clamp(localPoint.X, -half.X, half.X),
					math.clamp(localPoint.Y, -half.Y, half.Y),
					math.clamp(localPoint.Z, -half.Z, half.Z)
				)
				closest = math.min(closest, (localPoint - clamped).Magnitude)
			end
			stats.carryGap = closest - PUMPKIN_RADIUS
			if closest - PUMPKIN_RADIUS < CARRY_MARGIN then
				fail(
					"CARRY_CLEARANCE",
					string.format("gap %.2f < %.2f", closest - PUMPKIN_RADIUS, CARRY_MARGIN)
				)
			end
		end
	else
		table.insert(warnings, "NO_PARTS skin has no visual parts")
	end

	return { passed = #failures == 0, failures = failures, warnings = warnings, stats = stats }
end

return SkinValidator
