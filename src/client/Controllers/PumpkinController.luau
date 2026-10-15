--!strict
-- Starts the hero pumpkin presenter (Presentation/Objective/PumpkinPresenter): the Keep the
-- Pumpkin objective's look and its Lit Fuse on this client, in every place that runs Keep.
-- Presentation only: the server owns the body, the heat and the burst.

local Presentation = script.Parent.Parent:WaitForChild("Presentation")
local PumpkinPresenter =
	require(Presentation:WaitForChild("Objective"):WaitForChild("PumpkinPresenter"))

local PumpkinController = {}

function PumpkinController.start()
	PumpkinPresenter.start()
end

return PumpkinController
