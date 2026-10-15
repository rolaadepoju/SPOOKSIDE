--!strict
-- Starts THE YARD's presentation (Presentation/Cinematic/YardPresentation) on a Beginner place, or
-- in a Studio session that builds the Yard (workspace attribute DevYard). Presentation only: it
-- reads replicated state and never feeds gameplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cinematic = script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("Cinematic")
local YardPresentation = require(Cinematic:WaitForChild("YardPresentation"))

local YardController = {}

function YardController.start()
	if
		ReplicatedStorage:GetAttribute("PlaceRole") == "Beginner"
		or workspace:GetAttribute("DevYard") == true
	then
		YardPresentation.start()
	end
end

return YardController
