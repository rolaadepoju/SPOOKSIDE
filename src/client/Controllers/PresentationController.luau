--!strict
-- Starts the production monster presentation (Presentation/MonsterPresentation) on this client.
-- Presentation reacts to replicated, authoritative state only; it never feeds gameplay.

local Presentation = script.Parent.Parent:WaitForChild("Presentation")
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))

local PresentationController = {}

function PresentationController.start()
	MonsterPresentation.start()
end

return PresentationController
