--!strict
-- DEV ONLY: puts the Vampire's DRAFT skin template where the presentation looks for it in a Studio
-- session of the private-dev Hub (docs/testing/POST_GRADUATION_LOOP_TEST.md).
--
-- default.project.json never mounts assets/skins_draft (a static check enforces it), and the Hub is
-- a published place, so the template is not in it. The tester inserts the draft template by hand
-- (Insert from file: assets/skins_draft/SS_Vampire_Default.rbxmx) into ServerStorage and names it
-- SS_Vampire_Default_FBX. At start this module, ONLY when the Vampire test gate is open
-- (Flags/DevTestGate: Studio, private-dev or unpublished, SS_VampireTest), clones it into
-- ReplicatedStorage.MonsterSkins, so clients can build the skin. A live server never runs it: the
-- gate is closed there, and nothing is cloned.

local DevVampireSkin = {}

DevVampireSkin.TEMPLATE = "SS_Vampire_Default_FBX"
DevVampireSkin.SOURCE_FOLDER = "ServerStorage"
-- The Vampire's cosmetic skin templates (Catalog/SkinTemplates names), cloned the same way when a
-- tester inserted them (assets/skins_draft/SS_Vampire_Skin_*.rbxmx); optional, never required.
DevVampireSkin.COSMETICS =
	table.freeze({ "SS_Vampire_Skin_Alt_FBX", "SS_Vampire_Skin_Premium_FBX" })

export type Deps = {
	gate: boolean, -- DevTestGate.vampireTest()
	studio: boolean,
	alreadyMounted: boolean, -- MonsterSkins already holds the template (production-test mount)
	sourceFound: boolean, -- ServerStorage holds the hand-inserted template
}

export type Plan = "install" | "alreadyMounted" | "gateClosed" | "notStudio" | "noSource"

-- What to do. Pure.
function DevVampireSkin.plan(deps: Deps): Plan
	if not deps.gate then
		return "gateClosed"
	end
	if not deps.studio then
		return "notStudio"
	end
	if deps.alreadyMounted then
		return "alreadyMounted"
	end
	if not deps.sourceFound then
		return "noSource"
	end
	return "install"
end

DevVampireSkin.MESSAGES = table.freeze({
	install = "Vampire draft skin cloned into ReplicatedStorage.MonsterSkins",
	alreadyMounted = "Vampire draft skin already mounted",
	noSource = "Vampire test gate is open but ServerStorage."
		.. DevVampireSkin.TEMPLATE
		.. " is missing: insert assets/skins_draft/SS_Vampire_Default.rbxmx there "
		.. "(docs/testing/POST_GRADUATION_LOOP_TEST.md)",
})

-- Engine side: runs the plan. Returns the plan taken (for logging and tests).
function DevVampireSkin.install(gate: boolean, studio: boolean): Plan
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local skins = ReplicatedStorage:FindFirstChild("MonsterSkins")
	local source = ServerStorage:FindFirstChild(DevVampireSkin.TEMPLATE)
	local plan: Plan = DevVampireSkin.plan({
		gate = gate,
		studio = studio,
		alreadyMounted = skins ~= nil and skins:FindFirstChild(DevVampireSkin.TEMPLATE) ~= nil,
		sourceFound = source ~= nil,
	})
	if plan == "install" and source then
		local folder = skins
		if not folder then
			local created = Instance.new("Folder")
			created.Name = "MonsterSkins"
			created.Parent = ReplicatedStorage
			folder = created
		end
		local copy = source:Clone()
		copy.Name = DevVampireSkin.TEMPLATE
		copy.Parent = folder
		for _, name in DevVampireSkin.COSMETICS do
			local cosmetic = ServerStorage:FindFirstChild(name)
			if cosmetic and not folder:FindFirstChild(name) then
				cosmetic:Clone().Parent = folder
				print("[DevVampireSkin] cosmetic template " .. name .. " cloned")
			end
		end
	end
	local message = (DevVampireSkin.MESSAGES :: { [string]: string })[plan]
	if message then
		print("[DevVampireSkin] " .. message)
	end
	return plan
end

return table.freeze(DevVampireSkin)
