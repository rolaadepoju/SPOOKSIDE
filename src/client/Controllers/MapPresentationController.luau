--!strict
-- Starts the map presentation (intro, countdown, outro, Top 3 hand-off) and ambient world motion
-- on this client. Both only read replicated state; neither can delay the match.

local Cinematic = script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("Cinematic")
local Ambient = require(Cinematic:WaitForChild("Ambient"))
local MapPresentation = require(Cinematic:WaitForChild("MapPresentation"))

local MapPresentationController = {}

function MapPresentationController.start()
	Ambient.start()
	MapPresentation.start()
end

return MapPresentationController
