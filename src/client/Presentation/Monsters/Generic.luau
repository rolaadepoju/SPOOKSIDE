--!strict
-- The fallback presentation (PresentationRegistry.FALLBACK_KEY): no clips and no signature. A
-- skin, if the monster has one, follows the gameplay bones (the proven no-clip mode); the carrier
-- beacon and tether still mark the holder. Used for monsters whose presentation key is missing or
-- not registered yet, so an unknown or future monster never breaks the client.

local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

local controller = MonsterAnimBase.new({
	name = "generic",
	clips = {},
	runThreshold = 2,
	runReference = 12,
})

return table.freeze({ key = "generic", controller = controller, clips = {} })
