--!strict
-- Starts the map presentation (intro, countdown, outro, the Top 3 stage) and ambient world motion
-- on this client. Both only read replicated state; neither can delay the match.

local Cinematic = script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("Cinematic")
local Ambient = require(Cinematic:WaitForChild("Ambient"))
local MapPresentation = require(Cinematic:WaitForChild("MapPresentation"))
local Top3StagePresenter = require(Cinematic:WaitForChild("Top3StagePresenter"))

local MapPresentationController = {}

function MapPresentationController.start()
	Ambient.start()
	MapPresentation.onHandoff(function()
		Top3StagePresenter.ensure()
	end)
	MapPresentation.onHandoffEnd(Top3StagePresenter.clear)
	MapPresentation.start()
end

return MapPresentationController
