--!strict
-- Applies a map's lighting profile (Shared/Maps/<content>/Environment) on the server; Lighting and
-- its effects replicate to every client. Named children it creates are replaced, never stacked,
-- so applying twice is safe. Lighting.Technology is a place setting (map place project), not set
-- here.

local Lighting = game:GetService("Lighting")

local MapEnvironment = {}

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function child<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing :: any
	end
	if existing then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created :: any
end

function MapEnvironment.apply(environment: { [string]: any })
	for property, value in environment.lighting or {} do
		(Lighting :: any)[property] = if typeof(value) == "table" then color(value) else value
	end
	local atmosphere = environment.atmosphere
	if atmosphere then
		local a = child("Atmosphere", "MapAtmosphere") :: Atmosphere
		a.Density = atmosphere.Density
		a.Offset = atmosphere.Offset
		a.Color = color(atmosphere.Color)
		a.Decay = color(atmosphere.Decay)
		a.Glare = atmosphere.Glare
		a.Haze = atmosphere.Haze
	end
	local sky = environment.sky
	if sky then
		local s = child("Sky", "MapSky") :: Sky
		s.MoonAngularSize = sky.MoonAngularSize
		s.StarCount = sky.StarCount
		s.CelestialBodiesShown = sky.CelestialBodiesShown
	end
	local bloom = environment.bloom
	if bloom then
		local b = child("BloomEffect", "MapBloom") :: BloomEffect
		b.Intensity = bloom.Intensity
		b.Size = bloom.Size
		b.Threshold = bloom.Threshold
	end
	local grade = environment.grade
	if grade then
		local g = child("ColorCorrectionEffect", "MapGrade") :: ColorCorrectionEffect
		g.Saturation = grade.Saturation
		g.Contrast = grade.Contrast
		g.Brightness = grade.Brightness
		g.TintColor = color(grade.Tint)
	end
	print("[Map] lighting profile " .. tostring(environment.id))
end

-- A light configured from a profile entry (lantern pools, the objective light).
function MapEnvironment.light(spec: { [string]: any }, parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Color = color(spec.Color)
	light.Range = spec.Range
	light.Brightness = spec.Brightness
	light.Shadows = spec.Shadows == true
	light.Parent = parent
	return light
end

return MapEnvironment
