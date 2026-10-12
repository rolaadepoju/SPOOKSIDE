--!strict
-- Validates the monster, attack and skin catalogs when the server boots, so an inconsistent
-- catalog edit stops the server loudly instead of reaching players.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatalogValidation = require(ReplicatedStorage.Shared.Catalog.CatalogValidation)

local CatalogSystem = {}

function CatalogSystem.init()
	CatalogValidation.assertValid()
end

return CatalogSystem
