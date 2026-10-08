--!strict
-- Character-framework spike settings. Throwaway: the values here are experiment switches,
-- not production constants.

return table.freeze({
	-- The frozen gameplay template is built from this description. These are the explicit
	-- values of HumanoidDescription.new(), which is what the greybox dummies used, so the
	-- greybox's measured tuning stays valid. T1 records what they produce.
	TEMPLATE_SCALES = table.freeze({
		HeightScale = 1,
		WidthScale = 1,
		DepthScale = 1,
		HeadScale = 1,
		BodyTypeScale = 0.3,
		ProportionScale = 1,
	}),

	-- workspace attribute "SkinMode" picks the experiment variant at runtime:
	--   "none"      no skin (gameplay body visible, the neutrality baseline)
	--   "V1server"  rigid visual parts welded to gameplay parts, built by the server
	--   "V1client"  rigid visual parts that follow gameplay parts, built by each client
	--   "V2server"  imported skinned mesh bound to bones in the gameplay parts, built by the server
	--   "V2client"  imported skinned mesh, built by each client
	DEFAULT_SKIN_MODE = "none",

	-- Name of the container that holds a server-built skin inside a character. Visual parts
	-- must never be direct children: the greybox Sim treats every direct BasePart child as a
	-- ragdoll limb.
	SKIN_CONTAINER = "Skin",
	CLIENT_SKIN_FOLDER = "ClientSkins",
	COSMETIC_GROUP = "SpikeCosmetic",
})
