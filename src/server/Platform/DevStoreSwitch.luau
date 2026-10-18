--!strict
-- The DEV-ONLY override that forces the Curiosity Shop and Coin-pack receipts on even when the live
-- config switched them off (docs/architecture/LAUNCH_STORE.md, "Dev enablement"). Since the launch
-- build (2026-10-18) the three flags DEFAULT ON everywhere the platform runs, production included;
-- this switch only ever turns flags ON, so it can never keep a store dark. It sets three flags:
--
--   storePreview   the shop opens (Hub view `store.preview`)
--   launchStore    the `store.*` intents answer
--   launchReceipts Platform/ReceiptRouter binds MarketplaceService.ProcessReceipt for Coin packs
--
-- Where it can work (`allowed`), decided from the code-side environment, never from the client or
-- a live document:
--   * the PRIVATE DEV universe (PlaceConfig environment name "private-dev"). There it is on when
--     the environment sets `devStore = true` or Workspace attribute `DevStoreEnable` is true;
--   * Studio in a place that belongs to NO configured universe (GameId 0, environment nil), when
--     Workspace attribute `DevStoreEnable` is true.
-- Anywhere else it is impossible: a "production" environment (or any other name), a live server
-- of an unconfigured universe, even Studio opened on a production place. `apply` returns the
-- config untouched there, whatever the attribute says.
--
-- The result is read by PlatformServer.new BEFORE ProcessReceipt is bound (PlatformSystem binds
-- from `server.live.flags`), so the receipt handler is in place when the shop first opens.

local Flags = game:GetService("ReplicatedStorage").Shared.Flags
local FeatureFlags = require(Flags.FeatureFlags)
local LiveConfig = require(Flags.LiveConfig)

export type Request = {
	isStudio: boolean,
	environmentName: string?, -- PlaceConfig environment name; nil = no environment
	environmentDevStore: boolean?, -- the environment's own `devStore` field
	attribute: boolean, -- Workspace attribute DevStoreEnable == true
}

local DevStoreSwitch = {}

DevStoreSwitch.ATTRIBUTE = "DevStoreEnable"
DevStoreSwitch.PRIVATE_DEV = "private-dev"
DevStoreSwitch.FLAGS = table.freeze({ "storePreview", "launchStore", "launchReceipts" })

-- Whether this server is a place where the dev switch may exist at all.
function DevStoreSwitch.allowed(isStudio: boolean, environmentName: string?): boolean
	if environmentName == DevStoreSwitch.PRIVATE_DEV then
		return true
	end
	return isStudio and environmentName == nil
end

-- Whether the switch is ON for this request (allowed AND asked for).
function DevStoreSwitch.enabled(request: Request): boolean
	if not DevStoreSwitch.allowed(request.isStudio, request.environmentName) then
		return false
	end
	if request.attribute then
		return true
	end
	return request.environmentName == DevStoreSwitch.PRIVATE_DEV
		and request.environmentDevStore == true
end

-- The config with the three dev flags forced on, or `config` itself when the switch is off.
function DevStoreSwitch.apply(config: LiveConfig.Config, request: Request): LiveConfig.Config
	if not DevStoreSwitch.enabled(request) then
		return config
	end
	local flags: { [string]: any } = table.clone(config.flags)
	for _, name in DevStoreSwitch.FLAGS do
		flags[name] = true
	end
	local out = table.clone(config)
	out.flags = FeatureFlags.resolve(flags)
	return table.freeze(out)
end

return table.freeze(DevStoreSwitch)
