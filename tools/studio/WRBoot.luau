--!strict
-- Studio-session helper for the Werewolf preview (not synced by Rojo; paste into a ModuleScript
-- named ServerStorage.WRBoot through execute_luau). It optionally re-syncs spike sources from a
-- local file server, then returns a fresh WerewolfReview instance (a fresh clone every call, so
-- require never returns a stale cache).
--
-- File server: <Blender python> -I -m http.server 34880 --bind 127.0.0.1 --directory spikes/character
-- Studio blocks HTTP by default, so the sync turns HttpService.HttpEnabled on only for the fetch
-- and back off afterwards.
--
-- Usage: local WR = require(game.ServerStorage.WRBoot:Clone())({ "SkinV2", "SpikeMeshes/SS_Werewolf_Default/4" })
--   plain names sync CharSpike.<name> from shared/<name>.luau;
--   "SpikeMeshes/<folder>/<chunks>" syncs a chunked data module and its Chunk1..N children.
return function(files: { string }?)
	local Http = game:GetService("HttpService")
	local cs = game:GetService("ReplicatedStorage"):WaitForChild("CharSpike")
	if files and #files > 0 then
		Http.HttpEnabled = true
		local ok, err = pcall(function()
			local base = "http://127.0.0.1:34880/shared/"
			for _, path in files do
				local name, chunks = string.match(path, "^SpikeMeshes/([%w_]+)/(%d+)$")
				if name then
					local m = cs.SpikeMeshes:FindFirstChild(name) :: ModuleScript?
					if not m then
						local created = Instance.new("ModuleScript")
						created.Name = name
						created.Parent = cs.SpikeMeshes
						m = created
					end
					local module = m :: ModuleScript
					module.Source = Http:GetAsync(base .. "SpikeMeshes/" .. name .. "/init.luau")
					for _, child in module:GetChildren() do
						child:Destroy()
					end
					for i = 1, tonumber(chunks) :: number do
						local chunk = Instance.new("ModuleScript")
						chunk.Name = "Chunk" .. i
						chunk.Source = Http:GetAsync(
							base .. "SpikeMeshes/" .. name .. "/Chunk" .. i .. ".luau"
						)
						chunk.Parent = module
					end
				else
					local module = cs:FindFirstChild(path) :: ModuleScript?
					if not module then
						local created = Instance.new("ModuleScript")
						created.Name = path
						created.Parent = cs
						module = created
					end
					(module :: ModuleScript).Source = Http:GetAsync(base .. path .. ".luau")
				end
			end
		end)
		Http.HttpEnabled = false
		if not ok then
			error(err)
		end
	end
	local run = cs:FindFirstChild("Run")
	if run then
		run:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Run"
	for _, n in { "SpikeConfig", "SkinV2", "WerewolfReview", "SpikeMeshes" } do
		cs[n]:Clone().Parent = folder
	end
	folder.Parent = cs
	return (require :: any)(folder.WerewolfReview)
end
