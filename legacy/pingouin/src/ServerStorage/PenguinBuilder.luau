-- PenguinBuilder : construit les pingouins-montures (couchés sur le ventre, tête vers -Z local)
-- Propriétaire : agent Monture. API :
--   PenguinBuilder.BuildForRarity(rarityId, cframe, opts?) -> Model
--      cframe        = centre du Root (bas du pingouin = cframe.Y - PenguinBuilder.GroundOffset)
--      opts.Static   = true : tout ancré, sans moteurs ni siège (exposition dans les bases / éclosions)
--      opts.Fur      = furId : fourrure (Config.Furs) appliquée par-dessus la couleur de rareté
--      opts.Scale    = nombre : échelle du modèle (1 par défaut)
--      opts.Grounded = true : cframe désigne le point au SOL sous le pingouin (pratique pour poser sur un socle)
--   PenguinBuilder.Build(furId, cframe) -> Model     (compat : pingouin commun + fourrure)
--   PenguinBuilder.ApplyFur(model, furId)
-- Contenu : Root (PrimaryPart invisible, collision), Attachment "Saddle" sur Root, Seat "RideSeat",
--   Slide (LinearVelocity), Upright (AlignOrientation), SnowAttachment.SnowFX, HitAttachment.HitFX
--   (ces 4 derniers absents en mode Static).
-- Apparence : si ServerStorage.PenguinModels[rarityId] existe (modèle 3D importé de Blender), ses MeshParts
--   sont clonées, alignées sur le Root (WorldPivot du modèle = centre du Root) et soudées (WeldConstraint).
--   Attribut "SaddleTop" du modèle = hauteur du dos (repère du Root) pour la selle et le siège.
--   Sinon : ancien pingouin en pièces (repli).
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Config = require(RS:WaitForChild("Config"))
local Rarities = require(RS:WaitForChild("PenguinRarities"))

local PenguinBuilder = {}
PenguinBuilder.RootSize = Vector3.new(4.6, 3.6, 7.6)
PenguinBuilder.GroundOffset = 1.8
PenguinBuilder.SaddleOffset = Vector3.new(0, 2.3, 0.5)

local ORANGE = Color3.fromRGB(255, 152, 40)
local ORANGE_DARK = Color3.fromRGB(235, 110, 30)
local BLACK = Color3.fromRGB(18, 18, 26)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 190, 30)
local LEATHER = Color3.fromRGB(150, 96, 62)
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"

local LOOKS = {
	commun     = { Body = Color3.fromRGB(38, 42, 58),   Belly = Color3.fromRGB(250, 251, 255), Blanket = Color3.fromRGB(110, 190, 255), Reflect = 0 },
	rare       = { Body = Color3.fromRGB(30, 82, 178),  Belly = Color3.fromRGB(232, 245, 255), Reflect = 0.2, Scarf = true, Light = Color3.fromRGB(110, 190, 255) },
	epique     = { Body = Color3.fromRGB(96, 46, 172),  Belly = Color3.fromRGB(242, 230, 255), Reflect = 0.12, Scarf = true, Sparkles = true },
	legendaire = { Body = Color3.fromRGB(245, 170, 20), Belly = Color3.fromRGB(255, 244, 205), Reflect = 0.1, Scarf = true, Crown = true, Aura = true, Light = Color3.fromRGB(255, 210, 90) },
	mythique   = { Body = Color3.fromRGB(230, 45, 135), Belly = Color3.fromRGB(255, 225, 240), Reflect = 0.12, Scarf = true, Flames = true, Light = Color3.fromRGB(255, 80, 170) },
	secret     = { Body = Color3.fromRGB(25, 220, 215), Belly = Color3.fromRGB(240, 255, 255), Reflect = 0.2, Scarf = true, Halo = true, Shell = true, Trail = true, Rainbow = true, Light = Color3.fromRGB(80, 255, 230) },
}
PenguinBuilder.Looks = LOOKS

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 120)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 190, 70)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 255, 110)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(90, 255, 160)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(80, 200, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 110, 255)),
})

local function addPart(ctx, name, kind, size, offset, color, material, shape, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or SMOOTH
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 3
	p.Massless = true
	if shape == "Sphere" then
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
	elseif shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	p:SetAttribute("Kind", kind)
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.CFrame = ctx.root.CFrame * offset
	if ctx.static then
		p.Anchored = true
	else
		p.Anchored = false
		local w = Instance.new("Weld")
		w.Part0 = ctx.root
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
	end
	p.Parent = ctx.model
	return p
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = parent
	return e
end

local function attachment(root, name, pos)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = root
	return a
end

local P = CFrame.new
local A = CFrame.Angles
local rad = math.rad

local OLD_BACK_TOP = 1.85 -- dessus du dos de l'ancien modèle en pièces (repère du Root)

-- Modèle 3D importé pour une rareté (ou nil -> repli sur l'ancien modèle en pièces)
local function getTemplate(rarityId)
	local folder = SS:FindFirstChild("PenguinModels")
	local t = folder and folder:FindFirstChild(rarityId)
	if t and t:IsA("Model") and t:FindFirstChildWhichIsA("BasePart") then
		return t
	end
	return nil
end

-- Clone les pièces visuelles du modèle importé, les aligne et les soude au Root
local function addTemplateParts(ctx, template)
	local clone = template:Clone()
	clone:PivotTo(ctx.root.CFrame)
	for _, p in ipairs(clone:GetChildren()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = true
			if ctx.static then
				p.Anchored = true
			else
				p.Anchored = false
				local w = Instance.new("WeldConstraint")
				w.Part0 = ctx.root
				w.Part1 = p
				w.Parent = p
			end
			p.Parent = ctx.model
		end
	end
	clone:Destroy()
	return template:GetAttribute("SaddleTop") or OLD_BACK_TOP
end

-- Points d'émission des flammes pour les modèles importés (repère du Root)
local TEMPLATE_FLAMES = {
	mythique = { { "FlameL", Vector3.new(-1.45, 2.7, -1.3) }, { "FlameR", Vector3.new(1.45, 2.7, -1.3) }, { "FlameTail", Vector3.new(3.5, -0.7, 4.8) } },
}

function PenguinBuilder.ApplyFur(model, furId)
	local fur = Config.FurById[furId]
	local root = model:FindFirstChild("Root")
	if root then
		for _, n in ipairs({ "FurFX", "FurLight" }) do
			local o = root:FindFirstChild(n)
			if o then o:Destroy() end
		end
	end
	local rarityId = model:GetAttribute("Rarity") or "commun"
	local look = LOOKS[rarityId] or LOOKS.commun
	-- "classic" (ou fourrure inconnue) = couleurs de la rareté
	local useFur = fur and fur.Id ~= "classic"
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			local kind = p:GetAttribute("Kind")
			if kind == "Skin" then
				-- modèle importé : la fourrure ne recolore que la pièce "Corps"
				if useFur then
					local mat = Enum.Material[fur.Material] or SMOOTH
					if mat == Enum.Material.ForceField then mat = Enum.Material.Glass end
					p.Color = fur.Body
					p.Material = mat
					p.Reflectance = 0
				else
					p.Color = p:GetAttribute("BaseColor") or p.Color
					local bm = p:GetAttribute("BaseMaterial")
					p.Material = (bm and Enum.Material[bm]) or SMOOTH
					p.Reflectance = p:GetAttribute("BaseReflectance") or 0
				end
			elseif kind == "Fur" then
				if useFur then
					p.Color = fur.Body
					p.Material = Enum.Material[fur.Material]
					p.Reflectance = 0
				else
					p.Color = look.Body
					p.Material = SMOOTH
					p.Reflectance = look.Reflect or 0
				end
			elseif kind == "Belly" then
				if useFur then
					p.Color = fur.Belly
					p.Material = Enum.Material[fur.BellyMaterial or fur.Material]
				else
					p.Color = look.Belly
					p.Material = SMOOTH
				end
			end
		end
	end
	model:SetAttribute("Fur", useFur and fur.Id or "classic")
	if root and useFur then
		if fur.Light then
			local l = Instance.new("PointLight")
			l.Name = "FurLight"
			l.Color = fur.Body
			l.Range = 16
			l.Brightness = 1.5
			l.Parent = root
		end
		if fur.Effect == "Stars" then
			emitter(root, {
				Name = "FurFX", Texture = SPARKLE_TEX, Rate = 22, LightEmission = 1,
				Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) }),
				Color = ColorSequence.new(Color3.fromRGB(150, 110, 255), Color3.fromRGB(90, 220, 255)),
			})
		end
	end
end

function PenguinBuilder.BuildForRarity(rarityId, cf, opts)
	opts = opts or {}
	local rarity = Rarities.RarityById[rarityId] or Rarities.RarityById.commun
	rarityId = rarity.Id
	local look = LOOKS[rarityId] or LOOKS.commun
	local static = opts.Static == true
	if opts.Grounded then
		cf = cf * P(0, PenguinBuilder.GroundOffset, 0)
	end

	local model = Instance.new("Model")
	model.Name = "Penguin"
	model:SetAttribute("Rarity", rarityId)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = PenguinBuilder.RootSize
	root.CFrame = cf
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = not static
	root.CanTouch = false
	root.CanQuery = true
	root.CastShadow = false
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 1, 1)
	if not static then
		root.CollisionGroup = "Penguins"
	end
	root:SetAttribute("Kind", "Root")
	root.Parent = model
	model.PrimaryPart = root

	local ctx = { model = model, root = root, static = static }
	local body, belly = look.Body, look.Belly
	local accent = look.Blanket or rarity.Color
	local template = getTemplate(rarityId)
	local backTop = OLD_BACK_TOP

	if template then
		-- Modèle 3D importé (Blender) ---------------------------------------------
		backTop = addTemplateParts(ctx, template)
		model:SetAttribute("Model3D", template.Name)
		local dy = backTop - OLD_BACK_TOP
		addPart(ctx, "SaddleSeat", "Saddle", Vector3.new(2.4, 0.6, 2.8), P(0, 2.0 + dy, 0.5), LEATHER, Enum.Material.Leather, "Sphere")
		addPart(ctx, "SaddleBack", "Saddle", Vector3.new(2.2, 0.95, 0.65), P(0, 2.3 + dy, 1.8) * A(rad(-15), 0, 0), LEATHER, Enum.Material.Leather, "Sphere")
		addPart(ctx, "Pommel", "Saddle", Vector3.new(0.7, 0.4, 0.4), P(0, 2.35 + dy, -0.75) * A(0, 0, rad(90)), GOLD, SMOOTH, "Cylinder", { Reflectance = 0.3 })
		addPart(ctx, "PommelTop", "Saddle", Vector3.new(0.55, 0.55, 0.55), P(0, 2.75 + dy, -0.75), GOLD, SMOOTH, "Ball", { Reflectance = 0.3 })
	else
	-- Corps (repli : ancien modèle en pièces) ----------------------------------
	addPart(ctx, "Body", "Fur", Vector3.new(4.8, 3.6, 7.4), P(0, 0.05, 0.3), body, SMOOTH, "Sphere")
	addPart(ctx, "Belly", "Belly", Vector3.new(4.2, 2.6, 7.0), P(0, -0.75, 0), belly, SMOOTH, "Sphere")
	addPart(ctx, "Head", "Fur", Vector3.new(3.5, 3.3, 3.4), P(0, 1.05, -3.7), body, SMOOTH, "Sphere")
	addPart(ctx, "Face", "Belly", Vector3.new(2.9, 2.5, 1.4), P(0, 0.85, -4.85), belly, SMOOTH, "Sphere")
	addPart(ctx, "Tail", "Fur", Vector3.new(1.8, 0.7, 1.4), P(0, 0.2, 3.9), body, SMOOTH, "Sphere")
	for _, s in ipairs({ -1, 1 }) do
		local n = (s < 0) and "L" or "R"
		addPart(ctx, "Flipper" .. n, "Fur", Vector3.new(0.55, 0.45, 3.6), P(s * 2.45, -0.3, -0.2) * A(0, rad(-s * 18), rad(s * 10)), body, SMOOTH, "Sphere")
		addPart(ctx, "Foot" .. n, "Static", Vector3.new(1.3, 0.45, 1.8), P(s * 1.0, -0.95, 4.0) * A(rad(-12), 0, 0), ORANGE, SMOOTH, "Sphere")
		-- yeux kawaii
		addPart(ctx, "Eye" .. n, "Static", Vector3.new(0.95, 1.15, 0.45), P(s * 0.68, 1.4, -5.3), WHITE, SMOOTH, "Sphere")
		addPart(ctx, "Pupil" .. n, "Static", Vector3.new(0.62, 0.8, 0.3), P(s * 0.66, 1.35, -5.48), BLACK, SMOOTH, "Sphere")
		addPart(ctx, "Shine" .. n, "Static", Vector3.new(0.22, 0.22, 0.12), P(s * 0.56, 1.6, -5.62), WHITE, NEON, "Sphere")
		addPart(ctx, "Cheek" .. n, "Static", Vector3.new(0.7, 0.4, 0.25), P(s * 1.15, 0.75, -5.3) * A(0, rad(s * 25), 0), Color3.fromRGB(255, 150, 175), SMOOTH, "Sphere", { Transparency = 0.15 })
	end
	addPart(ctx, "Beak", "Static", Vector3.new(1.2, 0.6, 1.5), P(0, 0.62, -5.75), ORANGE, SMOOTH, "Sphere")
	addPart(ctx, "BeakLow", "Static", Vector3.new(0.95, 0.35, 1.1), P(0, 0.36, -5.6), ORANGE_DARK, SMOOTH, "Sphere")

	-- Selle ------------------------------------------------------------------
	addPart(ctx, "Blanket", "Saddle", Vector3.new(0.25, 3.9, 3.9), P(0, 1.78, 0.5) * A(0, 0, rad(90)), accent, Enum.Material.Fabric, "Cylinder")
	addPart(ctx, "SaddleSeat", "Saddle", Vector3.new(2.6, 0.7, 3.0), P(0, 2.05, 0.5), LEATHER, Enum.Material.Leather, "Sphere")
	addPart(ctx, "SaddleBack", "Saddle", Vector3.new(2.4, 1.0, 0.7), P(0, 2.35, 1.85) * A(rad(-15), 0, 0), LEATHER, Enum.Material.Leather, "Sphere")
	addPart(ctx, "Pommel", "Saddle", Vector3.new(0.8, 0.45, 0.45), P(0, 2.45, -0.85) * A(0, 0, rad(90)), GOLD, SMOOTH, "Cylinder", { Reflectance = 0.3 })
	addPart(ctx, "PommelTop", "Saddle", Vector3.new(0.6, 0.6, 0.6), P(0, 2.9, -0.85), GOLD, SMOOTH, "Ball", { Reflectance = 0.3 })
	addPart(ctx, "SaddleGem", "Saddle", Vector3.new(0.5, 0.5, 0.5), P(0, 1.95, -1.4), accent, NEON, "Ball")
	for _, s in ipairs({ -1, 1 }) do
		local n = (s < 0) and "L" or "R"
		addPart(ctx, "Strap" .. n, "Saddle", Vector3.new(0.15, 1.9, 0.45), P(s * 2.05, 1.05, 0.5) * A(0, 0, rad(s * 28)), LEATHER, Enum.Material.Leather, nil)
		addPart(ctx, "Stirrup" .. n, "Saddle", Vector3.new(0.18, 0.75, 0.75), P(s * 2.55, 0.1, 0.5), GOLD, SMOOTH, "Cylinder", { Reflectance = 0.3 })
	end
	end -- fin du repli
	local saddleAtt = attachment(root, "Saddle", PenguinBuilder.SaddleOffset + Vector3.new(0, backTop - OLD_BACK_TOP, 0))
	saddleAtt:SetAttribute("Info", "Point d'assise du cavalier")

	-- Accessoires par rareté ---------------------------------------------------------
	if look.Scarf and not template then
		addPart(ctx, "Scarf", "Scarf", Vector3.new(0.95, 3.5, 3.5), P(0, 0.75, -2.3) * A(0, rad(90), 0), rarity.Color, Enum.Material.Fabric, "Cylinder")
		addPart(ctx, "ScarfStripe", "Scarf", Vector3.new(0.3, 3.55, 3.55), P(0, 0.75, -2.3) * A(0, rad(90), 0), WHITE, Enum.Material.Fabric, "Cylinder")
		addPart(ctx, "ScarfTail", "Scarf", Vector3.new(0.85, 0.18, 2.4), P(1.25, 2.1, -1.2) * A(rad(-18), rad(18), rad(-35)), rarity.Color, Enum.Material.Fabric, nil)
	end
	if look.Crown and not template then
		addPart(ctx, "CrownBase", "Crown", Vector3.new(0.7, 2.1, 2.1), P(0, 2.85, -3.75) * A(0, 0, rad(90)), GOLD, SMOOTH, "Cylinder", { Reflectance = 0.1 })
		for i = 0, 4 do
			local a = rad(i * 72)
			local x, z = math.sin(a) * 0.85, -3.75 - math.cos(a) * 0.85
			addPart(ctx, "CrownProng" .. i, "Crown", Vector3.new(0.3, 0.6, 0.3), P(x, 3.45, z), GOLD, SMOOTH, nil, { Reflectance = 0.1 })
			addPart(ctx, "CrownPearl" .. i, "Crown", Vector3.new(0.4, 0.4, 0.4), P(x, 3.85, z), Color3.fromRGB(255, 245, 220), SMOOTH, "Ball", { Reflectance = 0.2 })
		end
		addPart(ctx, "CrownGem", "Crown", Vector3.new(0.5, 0.5, 0.5), P(0, 2.85, -4.82), Color3.fromRGB(255, 60, 90), NEON, "Ball")
	end
	if look.Halo and not template then
		for i = 0, 9 do
			local a = rad(i * 36)
			addPart(ctx, "Halo" .. i, "Halo", Vector3.new(0.4, 0.4, 0.4), P(math.sin(a) * 1.15, 3.55, -3.7 + math.cos(a) * 1.15), Color3.fromRGB(120, 255, 235), NEON, "Ball")
		end
	end
	if look.Shell and not template then
		addPart(ctx, "Shell", "Shell", Vector3.new(5.5, 4.8, 11.4), P(0, 0.35, -0.9), Color3.fromRGB(80, 255, 230), Enum.Material.ForceField, "Sphere", { CastShadow = false })
	end
	if look.Light then
		local l = Instance.new("PointLight")
		l.Name = "RarityLight"
		l.Color = look.Light
		l.Range = 16
		l.Brightness = 1.6
		l.Parent = root
	end
	if look.Sparkles then
		emitter(root, {
			Name = "RarityFX", Texture = SPARKLE_TEX, Rate = 14, LightEmission = 1,
			Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.4, 1.4), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
			Color = ColorSequence.new(Color3.fromRGB(200, 140, 255), WHITE),
		})
	end
	if look.Aura then
		emitter(root, {
			Name = "RarityFX", Texture = SPARKLE_TEX, Rate = 18, LightEmission = 1,
			Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(0.6, 2), SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, 2, 0),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) }),
			Color = ColorSequence.new(Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 170, 40)),
		})
	end
	if look.Flames then
		local flames = { { "FlameL", Vector3.new(-0.9, 2.5, -3.8) }, { "FlameR", Vector3.new(0.9, 2.5, -3.8) }, { "FlameTail", Vector3.new(0, 0.9, 4.3) } }
		if template then flames = TEMPLATE_FLAMES[rarityId] or {} end
		for _, def in ipairs(flames) do
			local a = attachment(root, def[1], def[2])
			emitter(a, {
				Name = "RarityFX", Texture = FIRE_TEX, Rate = 28, LightEmission = 1,
				Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(12, 12),
				EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 4, 0),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0.15) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(Color3.fromRGB(255, 80, 190), Color3.fromRGB(255, 160, 90)),
			})
		end
	end
	if look.Rainbow then
		emitter(root, {
			Name = "RarityFX", Texture = SPARKLE_TEX, Rate = 16, LightEmission = 1,
			Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.5, 1.8), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) }),
			Color = RAINBOW,
		})
	end
	if look.Trail then
		local a0 = attachment(root, "TrailTop", Vector3.new(0, 1.4, 3.6))
		local a1 = attachment(root, "TrailBottom", Vector3.new(0, -1.0, 3.6))
		local t = Instance.new("Trail")
		t.Name = "RainbowTrail"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Color = RAINBOW
		t.LightEmission = 0.8
		t.Lifetime = 0.7
		t.MinLength = 0.1
		t.FaceCamera = true
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		t.Parent = root
	end

	-- Monture jouable : siège + moteurs + effets --------------------------------
	if not static then
		local seat = Instance.new("Seat")
		seat.Name = "RideSeat"
		seat.Size = Vector3.new(2, 0.3, 2)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.Massless = true
		local seatOffset = P(0, 2.05 + (backTop - OLD_BACK_TOP), 0.5)
		seat.CFrame = root.CFrame * seatOffset
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = seat
		w.C0 = seatOffset
		w.Parent = seat
		seat.Parent = model

		local att = attachment(root, "RootAttachment", Vector3.zero)
		local lv = Instance.new("LinearVelocity")
		lv.Name = "Slide"
		lv.Attachment0 = att
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
		lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
		lv.PlaneVelocity = Vector2.new(0, 0)
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.MaxForce = 1e7
		lv.Enabled = false
		lv.Parent = root

		local ao = Instance.new("AlignOrientation")
		ao.Name = "Upright"
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att
		ao.CFrame = CFrame.new()
		ao.RigidityEnabled = true
		ao.Enabled = false
		ao.Parent = root

		local snowAtt = attachment(root, "SnowAttachment", Vector3.new(0, -1.6, 3.4))
		emitter(snowAtt, {
			Name = "SnowFX", Texture = "rbxasset://textures/particles/smoke_main.dds", Enabled = false,
			Color = ColorSequence.new(WHITE),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 4.5) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.5, 0.9), Rate = 80, Speed = NumberRange.new(5, 12),
			SpreadAngle = Vector2.new(40, 25), EmissionDirection = Enum.NormalId.Back, Acceleration = Vector3.new(0, -8, 0),
		})
		for _, s in ipairs({ -1, 1 }) do
			local sideAtt = attachment(root, (s < 0) and "SprayL" or "SprayR", Vector3.new(s * 2.3, -1.5, -0.5))
			emitter(sideAtt, {
				Name = "SprayFX", Texture = SPARKLE_TEX, Enabled = false, LightEmission = 0.3,
				Color = ColorSequence.new(WHITE, Color3.fromRGB(190, 230, 255)),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) }),
				Lifetime = NumberRange.new(0.35, 0.6), Rate = 45, Speed = NumberRange.new(6, 12),
				SpreadAngle = Vector2.new(25, 25), EmissionDirection = (s < 0) and Enum.NormalId.Left or Enum.NormalId.Right,
				Acceleration = Vector3.new(0, -30, 0),
			})
		end

		local hitAtt = attachment(root, "HitAttachment", Vector3.new(0, 0.5, -3))
		emitter(hitAtt, {
			Name = "HitFX", Texture = SPARKLE_TEX, Rate = 0, LightEmission = 0.6,
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(18, 30), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) }),
			Color = ColorSequence.new(WHITE, Color3.fromRGB(120, 210, 255)),
		})
	end

	if opts.Fur then
		PenguinBuilder.ApplyFur(model, opts.Fur)
	else
		PenguinBuilder.ApplyFur(model, "classic")
	end
	if type(opts.Scale) == "number" and opts.Scale > 0 and opts.Scale ~= 1 then
		model:ScaleTo(opts.Scale)
	end
	return model
end

-- Compatibilité avec l'ancien appel
function PenguinBuilder.Build(furId, cf)
	return PenguinBuilder.BuildForRarity("commun", cf, { Fur = furId })
end

return PenguinBuilder
