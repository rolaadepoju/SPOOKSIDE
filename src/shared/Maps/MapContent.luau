--!strict
-- A map's runtime content (layout, environment, presentation, audio), found through its MapCatalog
-- entry's `content` folder name under Shared/Maps. Not a second registry: identity, status and
-- mode support stay in Catalog/MapCatalog; this only loads the data that entry points at.

local MapCatalog = require(script.Parent.Parent.Catalog.MapCatalog)
local MapLayout = require(script.Parent.MapLayout)
local MapSequences = require(script.Parent.MapSequences)

export type Content = {
	layout: MapLayout.Layout?,
	environment: { [string]: any }?,
	presentation: {
		strings: { [string]: string },
		sequences: { MapSequences.Sequence },
	}?,
	audio: { [string]: any }?,
	-- The Blender kit the map is built from (generated Kit.luau).
	kit: { [string]: { status: string, imported: boolean, triangles: number } }?,
	-- Visual set dressing, ground art and woods placed over the layout (Dressing.luau).
	dressing: { items: { any }, validate: (MapLayout.Layout) -> { string } }?,
}

local MapContent = {}

local cache: { [string]: Content } = {}

local function load(folder: any, name: string): any
	local module = folder:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		return (require :: any)(module)
	end
	return nil
end

-- The content for `mapId`, or nil when the map has none (dev maps, unknown ids).
function MapContent.get(mapId: string): Content?
	local cached = cache[mapId]
	if cached then
		return cached
	end
	local def = MapCatalog.get(mapId)
	local folderName = def and def.content
	local folder = folderName and script.Parent:FindFirstChild(folderName)
	if not folder then
		return nil
	end
	local content: Content = {
		layout = load(folder, "Layout"),
		environment = load(folder, "Environment"),
		presentation = load(folder, "Presentation"),
		audio = load(folder, "Audio"),
		kit = load(folder, "Kit"),
		dressing = load(folder, "Dressing"),
	}
	cache[mapId] = content
	return content
end

return table.freeze(MapContent)
