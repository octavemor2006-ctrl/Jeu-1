--!strict
-- EggModels : fabrique les jolis œufs de pingouin (agent Œufs)
-- Build(eggId) -> Model avec PrimaryPart "Root" (ancré, invisible) ; toutes les autres pièces y sont soudées.

local RS = game:GetService("ReplicatedStorage")
local PenguinRarities = require(RS:WaitForChild("PenguinRarities"))

local EggModels = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- Style visuel par œuf
local STYLE = {
	banquise = { Shell = Enum.Material.SmoothPlastic, ShellTr = 0, Spots = 6, SpotMat = Enum.Material.SmoothPlastic, Band = true, BandMat = Enum.Material.SmoothPlastic, Core = false, Light = 0, Sparkles = 0 },
	givre = { Shell = Enum.Material.Ice, ShellTr = 0, Spots = 7, SpotMat = Enum.Material.Glass, Band = true, BandMat = Enum.Material.Neon, Core = false, Light = 0.8, Sparkles = 3 },
	cristal = { Shell = Enum.Material.Glass, ShellTr = 0.25, Spots = 5, SpotMat = Enum.Material.Neon, Band = true, BandMat = Enum.Material.Neon, Core = true, Light = 1.6, Sparkles = 8, Shards = true },
	aurore = { Shell = Enum.Material.Glass, ShellTr = 0.2, Spots = 6, SpotMat = Enum.Material.Neon, Band = true, BandMat = Enum.Material.Neon, Core = true, Light = 2.5, Sparkles = 14, Aurora = true },
	cosmique = { Shell = Enum.Material.Glass, ShellTr = 0.05, Spots = 10, SpotMat = Enum.Material.Neon, Band = false, Core = true, Light = 3, Sparkles = 18, Ring = true, Stars = true },
}

local function weldPart(root: BasePart, p: BasePart, parent: Instance)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	p.Parent = parent
end

local function ellipsoid(name: string, size: Vector3, color: Color3, mat: Enum.Material, tr: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Transparency = tr
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

-- rayon horizontal de la coque inférieure à la hauteur h (relatif au centre de l'œuf)
local LOWER_C, LOWER_A, LOWER_B = -0.3, 1.5, 1.6
local UPPER_C, UPPER_A, UPPER_B = 0.4, 1.2, 1.95
local function radiusAt(h: number): number
	local r1 = 0
	local t1 = (h - LOWER_C) / LOWER_B
	if math.abs(t1) < 1 then r1 = LOWER_A * math.sqrt(1 - t1 * t1) end
	local r2 = 0
	local t2 = (h - UPPER_C) / UPPER_B
	if math.abs(t2) < 1 then r2 = UPPER_A * math.sqrt(1 - t2 * t2) end
	return math.max(r1, r2)
end

function EggModels.Build(eggId: string, cf: CFrame?): Model
	local egg = PenguinRarities.EggById[eggId] or PenguinRarities.Eggs[1]
	local style = STYLE[egg.Id] or STYLE.banquise
	local rng = Random.new(egg.Order * 97)
	local model = Instance.new("Model")
	model.Name = "Egg_" .. egg.Id
	model:SetAttribute("EggId", egg.Id)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(2.6, 3.8, 2.6)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local lower = ellipsoid("ShellLow", Vector3.new(LOWER_A * 2, LOWER_B * 2, LOWER_A * 2), egg.Color, style.Shell, style.ShellTr)
	lower.CFrame = CFrame.new(0, LOWER_C, 0)
	weldPart(root, lower, model)
	local upper = ellipsoid("ShellHigh", Vector3.new(UPPER_A * 2, UPPER_B * 2, UPPER_A * 2), egg.Color, style.Shell, style.ShellTr)
	upper.CFrame = CFrame.new(0, UPPER_C, 0)
	weldPart(root, upper, model)
	if style.Shell == Enum.Material.Glass then
		lower.Reflectance = 0.15
		upper.Reflectance = 0.15
	end

	-- reflet brillant
	local shine = ellipsoid("Shine", Vector3.new(0.45, 0.9, 0.25), Color3.new(1, 1, 1), Enum.Material.Neon, 0.35)
	local sh = 1.1
	local sr = radiusAt(sh)
	shine.CFrame = CFrame.lookAt(Vector3.new(-sr * 0.62, sh, -sr * 0.78), Vector3.new(-sr * 1.62, sh + 0.3, -sr * 1.78))
	weldPart(root, shine, model)

	-- noyau lumineux visible à travers le verre
	if style.Core then
		local core = ellipsoid("Core", Vector3.new(1.6, 2.2, 1.6), egg.Accent, Enum.Material.Neon, 0.1)
		core.CFrame = CFrame.new(0, 0, 0)
		weldPart(root, core, model)
	end

	-- bande autour de l'œuf
	if style.Band then
		local h = -0.15
		local d = radiusAt(h) * 2 + 0.08
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Shape = Enum.PartType.Cylinder
		band.Size = Vector3.new(0.38, d, d)
		band.Color = egg.Accent
		band.Material = style.BandMat
		band.CFrame = CFrame.new(0, h, 0) * CFrame.Angles(0, 0, math.rad(90))
		weldPart(root, band, model)
		-- petits triangles en zigzag sur la bande
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local r = radiusAt(h + 0.35)
			local pos = Vector3.new(math.cos(a) * r, h + 0.35, math.sin(a) * r)
			local tri = Instance.new("WedgePart")
			tri.Name = "Zig"
			tri.Size = Vector3.new(0.12, 0.45, 0.55)
			tri.Color = egg.Accent
			tri.Material = style.BandMat
			tri.CFrame = CFrame.lookAt(pos, pos + Vector3.new(math.cos(a), 0, math.sin(a))) * CFrame.Angles(0, math.rad(90), 0)
			weldPart(root, tri, model)
		end
	end

	-- taches / étoiles
	for k = 1, style.Spots do
		local a = (k / style.Spots) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local h = if k % 2 == 0 then rng:NextNumber(0.6, 1.5) else rng:NextNumber(-1.3, -0.7)
		if style.Stars then h = rng:NextNumber(-1.4, 1.6) end
		local r = radiusAt(h) - 0.05
		local pos = Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
		local normal = Vector3.new(math.cos(a), (h - 0.1) * 0.35, math.sin(a)).Unit
		local s = if style.Stars then rng:NextNumber(0.22, 0.4) else rng:NextNumber(0.45, 0.8)
		local spot = ellipsoid("Spot", Vector3.new(s, s, 0.22), egg.Accent, style.SpotMat, 0)
		spot.CFrame = CFrame.lookAt(pos, pos + normal)
		weldPart(root, spot, model)
	end

	-- éclats de cristal sur le dessus
	if style.Shards then
		for k = 0, 2 do
			local a = k / 3 * math.pi * 2
			local shard = Instance.new("Part")
			shard.Name = "Shard"
			shard.Size = Vector3.new(0.3, 0.8, 0.3)
			shard.Color = egg.Accent
			shard.Material = Enum.Material.Neon
			shard.CFrame = CFrame.new(math.cos(a) * 0.4, 2.3, math.sin(a) * 0.45) * CFrame.Angles(math.sin(a) * 0.5, 0, -math.cos(a) * 0.5) * CFrame.Angles(0, math.rad(45), 0)
			weldPart(root, shard, model)
		end
	end

	-- anneau planétaire (cosmique)
	if style.Ring then
		local ring = Instance.new("Part")
		ring.Name = "Ring"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.12, 4.6, 4.6)
		ring.Color = egg.Accent
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.25
		ring.CFrame = CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(22), 0, 0)
		weldPart(root, ring, model)
		local inner = ring:Clone()
		inner.Name = "RingHole"
		inner.Size = Vector3.new(0.14, 3.7, 3.7)
		inner.Color = egg.Color
		inner.Transparency = 0
		inner.Material = Enum.Material.Glass
		for _, c in inner:GetChildren() do c:Destroy() end
		inner.CFrame = ring.CFrame
		weldPart(root, inner, model)
	end

	-- lumière + particules
	if style.Light > 0 then
		local l = Instance.new("PointLight")
		l.Name = "Glow"
		l.Color = egg.Accent
		l.Range = 8 + style.Light * 3
		l.Brightness = style.Light
		l.Shadows = false
		l.Parent = root
	end
	if style.Sparkles > 0 then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Sparkles"
		e.Texture = SPARKLE
		e.Rate = style.Sparkles
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Speed = NumberRange.new(0.6, 2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		if style.Aurora then
			e.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 255, 170)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 180, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 120, 220)),
			})
		else
			e.Color = ColorSequence.new(egg.Accent, Color3.new(1, 1, 1))
		end
		e.Parent = root
	end

	if cf then
		model:PivotTo(cf)
	end
	return model
end

-- Effet spectaculaire pour les œufs très rares (rayon de lumière céleste + halo)
function EggModels.AddSkyBeam(model: Model)
	local root = model.PrimaryPart :: BasePart
	local egg = PenguinRarities.EggById[model:GetAttribute("EggId") :: string]
	if not egg then return end
	local top = Instance.new("Attachment")
	top.Name = "BeamTop"
	top.Position = Vector3.new(0, 60, 0)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "BeamBottom"
	bottom.Position = Vector3.new(0, 1, 0)
	bottom.Parent = root
	local beam = Instance.new("Beam")
	beam.Name = "SkyBeam"
	beam.Attachment0 = bottom
	beam.Attachment1 = top
	beam.Width0 = 3.5
	beam.Width1 = 7
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	beam.TextureSpeed = 0.6
	beam.Color = ColorSequence.new(egg.Accent, egg.Color)
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	beam.Parent = root
	local halo = Instance.new("ParticleEmitter")
	halo.Name = "Halo"
	halo.Texture = SPARKLE
	halo.Rate = 30
	halo.Lifetime = NumberRange.new(1.5, 2.5)
	halo.Speed = NumberRange.new(3, 6)
	halo.Acceleration = Vector3.new(0, 4, 0)
	halo.SpreadAngle = Vector2.new(180, 180)
	halo.LightEmission = 1
	halo.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	halo.Color = ColorSequence.new(egg.Accent, egg.Color)
	halo.Parent = root
end

return EggModels
