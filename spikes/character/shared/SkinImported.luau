--!strict
-- Character harness: which imported skin template an actor wears in the spike place, then the
-- production skin driver (src/client/Presentation/SkinRig, mounted at
-- ReplicatedStorage.Presentation). Only the harness template choice lives here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinRig = require(ReplicatedStorage:WaitForChild("Presentation"):WaitForChild("SkinRig"))

local SkinImported = {}

SkinImported.prepareTemplate = SkinRig.prepareTemplate
SkinImported.drive = SkinRig.drive
SkinImported.setPresentation = SkinRig.setPresentation
SkinImported.get = SkinRig.get
SkinImported.remove = SkinRig.remove

-- The imported template an actor wears, first match wins: the actor's own "SkinImport"
-- attribute, the workspace attribute "SkinImport_<monster>" (per monster, e.g. the Witch), the
-- workspace attribute "SkinImport", then placeholder A.
function SkinImported.templateFor(model: Model): string
	local own = model:GetAttribute("SkinImport")
	if typeof(own) == "string" then
		return own
	end
	local monster = model:GetAttribute("mon")
	local perMonster = if typeof(monster) == "string"
		then workspace:GetAttribute("SkinImport_" .. monster)
		else nil
	if typeof(perMonster) == "string" then
		return perMonster
	end
	local global = workspace:GetAttribute("SkinImport")
	return if typeof(global) == "string" then global else "SS_Placeholder_A_FBX"
end

-- Builds the harness template (ReplicatedStorage.SpikeAssets) through the production SkinRig.
function SkinImported.build(model: Model, parent: Instance): Model?
	local assets = ReplicatedStorage:FindFirstChild("SpikeAssets")
	local template = assets and assets:FindFirstChild(SkinImported.templateFor(model))
	if not template then
		return nil
	end
	return SkinRig.build(model, template, parent)
end

return SkinImported
