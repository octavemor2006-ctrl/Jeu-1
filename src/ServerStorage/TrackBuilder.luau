-- TrackBuilder : génère une piste complète (sol, couloir de glace, bancs de neige, obstacles, boosts, décor)
-- Propriétaire : agent Beauté du monde.
-- CONTRAT (utilisé par PenguinGame) :
--   TrackBuilder.Build(mapCfg, slotX, userId, seed) -> folder, obstacles, boosts
--   La piste va de z = 0 vers -mapCfg.Length, centrée sur x = slotX, dessus de la glace à y = 1.
--   Les pièces détectables (dans obstacles / boosts) portent les attributs Kind ("Hit"/"Boost"),
--   Group (numéro) et Slow (Hit). Les maillages décoratifs des obstacles sont dans les mêmes dossiers
--   mais avec CanQuery = false et sans attribut : seules les « Hitbox » invisibles comptent.
-- Les modèles 3D (sapin, bonhomme de neige, igloo, cristal, rocher, pics, lampadaire, stand) sont
-- rangés dans script.Assets et clonés (une seule MeshPart chacun) pour garder peu de pièces par piste.

local TrackBuilder = {}

local Assets = script:FindFirstChild("Assets")

local SNOW = Color3.fromRGB(246, 250, 255)
local SNOW_SHADE = Color3.fromRGB(226, 238, 252)
local WOOD = Color3.fromRGB(150, 100, 62)
local PLANK = Color3.fromRGB(176, 122, 76)
local CYL = CFrame.Angles(0, math.pi / 2, 0) -- cylindre couché dans l'axe de la piste (Z)
-- Textures hiver (MaterialVariants dans MaterialService.TexturesHiver, agent Neige).
-- Le Snow (sol, bancs, chapeaux de neige) utilise déjà NeigeFraiche par défaut (SetBaseMaterialOverride).
local MV_ICE = "GlaceLisse" -- base Ice : couloir de glisse, barrières de glace
local MV_CRYSTAL = "GlaceCristal" -- base Glacier : poteaux, mur de fin

local function newPart(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function addText(part, face, text, pixelsPerStud, color, strokeColor)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = pixelsPerStud or 30
	sg.LightInfluence = 0
	sg.Brightness = 1.3
	sg.Parent = part
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = sg
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = l
	if strokeColor then
		local st = Instance.new("UIStroke")
		st.Color = strokeColor
		st.Thickness = 3
		st.Parent = l
	end
	return l
end

-- Clone un modèle de script.Assets ; pivot = bas du modèle. Renvoie le modèle ou nil.
local function cloneAsset(name, parent, cf, scale)
	local template = Assets and Assets:FindFirstChild(name)
	if not template then
		return nil
	end
	local m = template:Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local function pointLight(parent, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

-- La piste avance vers -Z. Le départ est en z = 0, centrée sur x = slotX.
function TrackBuilder.Build(mapCfg, slotX, userId, seed)
	local rng = Random.new(seed)
	local C = mapCfg.Colors
	local W, L = mapCfg.Width, mapCfg.Length
	local night = mapCfg.Glow == true
	local trim = C.Trim
	local bankColor = C.Bank or (night and Color3.fromRGB(150, 150, 200) or SNOW)

	local folder = Instance.new("Folder")
	folder.Name = tostring(userId)
	local obstacles = Instance.new("Folder")
	obstacles.Name = "Obstacles"
	obstacles.Parent = folder
	local boosts = Instance.new("Folder")
	boosts.Name = "Boosts"
	boosts.Parent = folder
	local deco = Instance.new("Folder")
	deco.Name = "Deco"
	deco.Parent = folder

	local groupId = 0
	local function nextGroup()
		groupId += 1
		return groupId
	end
	local function tag(part, kind, slow, gid)
		part:SetAttribute("Kind", kind)
		if slow then
			part:SetAttribute("Slow", slow)
		end
		part:SetAttribute("Group", gid)
	end
	local function hitbox(parent, size, cf, slow, gid, shape)
		local p = newPart(parent, {
			Name = "Hitbox", Size = size, CFrame = cf, Transparency = 1, CanQuery = true, CastShadow = false,
			Shape = shape or Enum.PartType.Block,
		})
		tag(p, "Hit", slow, gid)
		return p
	end

	-- Sol, couloir de glace, bancs de neige (segments de 1000 studs : taille max d'une part = 2048)
	local SEG = 1000
	local zTop = 80
	local segCount = math.ceil((L + 160) / SEG)
	for i = 0, segCount - 1 do
		local cz = zTop - (i + 0.5) * SEG
		local len = SEG + 1
		newPart(deco, { Name = "Ground", Size = Vector3.new(400, 2, len), CFrame = CFrame.new(slotX, -0.5, cz), Color = C.Ground, Material = Enum.Material[C.GroundMat] })
		newPart(deco, { Name = "Lane", Size = Vector3.new(W, 1, len), CFrame = CFrame.new(slotX, 0.5, cz), Color = C.Lane, Material = Enum.Material[C.LaneMat], MaterialVariant = (C.LaneMat == "Ice") and MV_ICE or "", Reflectance = C.LaneReflect or 0.2, CanCollide = true, CanQuery = true })
		for _, sx in ipairs({ -0.24, 0.24 }) do
			newPart(deco, { Name = "Sheen", Size = Vector3.new(2.2, 0.05, len), CFrame = CFrame.new(slotX + sx * W, 1.02, cz), Color = Color3.new(1, 1, 1), Material = Enum.Material.Glass, Transparency = 0.55, Reflectance = 0.3, CastShadow = false })
		end
		for _, side in ipairs({ -1, 1 }) do
			-- mur invisible (collision) + banc de neige arrondi + liseré lumineux
			newPart(deco, { Name = "Wall", Size = Vector3.new(2, 8, len), CFrame = CFrame.new(slotX + side * (W / 2 + 1), 4.5, cz), Transparency = 1, CanCollide = true, CanQuery = true, CastShadow = false })
			newPart(deco, { Name = "Bank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 7, 7), CFrame = CFrame.new(slotX + side * (W / 2 + 2.6), 0.6, cz) * CYL, Color = bankColor, Material = Enum.Material.Snow })
			newPart(deco, { Name = "BankOuter", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 13, 13), CFrame = CFrame.new(slotX + side * (W / 2 + 9.5), -2.2, cz) * CYL, Color = night and C.Ground:Lerp(bankColor, 0.5) or SNOW_SHADE, Material = Enum.Material.Snow, CastShadow = false })
			newPart(deco, { Name = "Trim", Size = Vector3.new(0.35, 0.35, len), CFrame = CFrame.new(slotX + side * (W / 2 - 0.7), 1.15, cz), Color = trim, Material = Enum.Material.Neon, CastShadow = false })
		end
	end

	-- Arche de départ ----------------------------------------------------------
	local archCol = night and Color3.fromRGB(120, 100, 220) or Color3.fromRGB(185, 232, 255)
	newPart(deco, { Name = "StartLine", Size = Vector3.new(W, 0.1, 2), CFrame = CFrame.new(slotX, 1.05, -2), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, CastShadow = false })
	for _, side in ipairs({ -1, 1 }) do
		local px = slotX + side * (W / 2 + 3)
		newPart(deco, { Name = "ArchPost", Size = Vector3.new(3.4, 20, 3.4), CFrame = CFrame.new(px, 10, -2), Color = archCol, Material = Enum.Material.Glacier, MaterialVariant = MV_CRYSTAL, CanCollide = true })
		newPart(deco, { Name = "ArchPostGlow", Size = Vector3.new(3.8, 0.5, 3.8), CFrame = CFrame.new(px, 2, -2), Color = trim, Material = Enum.Material.Neon, CastShadow = false })
		newPart(deco, { Name = "ArchCap", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 5, 5), CFrame = CFrame.new(px, 21, -2), Color = SNOW, Material = Enum.Material.Snow })
		cloneAsset("crystal", deco, CFrame.new(px, 22.5, -2) * CFrame.Angles(0, side * 0.5, 0), 0.5)
		cloneAsset("lamp", deco, CFrame.new(slotX + side * (W / 2 + 9), 0.5, 6), 1.3)
	end
	local beam = newPart(deco, { Name = "ArchBeam", Size = Vector3.new(W + 10, 5, 1.6), CFrame = CFrame.new(slotX, 18, -2), Color = Color3.fromRGB(35, 60, 120), Material = Enum.Material.SmoothPlastic })
	addText(beam, Enum.NormalId.Back, "DÉPART", 24, Color3.fromRGB(240, 250, 255), trim)
	addText(beam, Enum.NormalId.Front, "BONNE GLISSE !", 24, Color3.fromRGB(240, 250, 255), trim)
	newPart(deco, { Name = "ArchTrim", Size = Vector3.new(W + 10.4, 0.4, 1.8), CFrame = CFrame.new(slotX, 15.4, -2), Color = trim, Material = Enum.Material.Neon, CastShadow = false })
	newPart(deco, { Name = "ArchSnow", Size = Vector3.new(W + 10.6, 0.9, 2.2), CFrame = CFrame.new(slotX, 20.9, -2), Color = SNOW, Material = Enum.Material.Snow })

	-- Repères : ligne lumineuse tous les 250, banderole en bois tous les 500 ----
	for d = 250, L - 250, 250 do
		newPart(deco, { Name = "Marker", Size = Vector3.new(W, 0.08, 1), CFrame = CFrame.new(slotX, 1.04, -d), Color = trim, Material = Enum.Material.Neon, Transparency = 0.25, CastShadow = false })
		if d % 500 == 0 then
			for _, side in ipairs({ -1, 1 }) do
				newPart(deco, { Name = "SignPost", Size = Vector3.new(1.2, 16, 1.2), CFrame = CFrame.new(slotX + side * (W / 2 + 5), 8, -d), Color = WOOD, Material = Enum.Material.Wood })
			end
			local board = newPart(deco, { Name = "DistanceSign", Size = Vector3.new(W + 12, 3.6, 0.6), CFrame = CFrame.new(slotX, 14.2, -d), Color = PLANK, Material = Enum.Material.WoodPlanks })
			addText(board, Enum.NormalId.Back, d .. " m", 30, Color3.fromRGB(255, 248, 235), Color3.fromRGB(90, 55, 30))
			newPart(deco, { Name = "SignSnow", Size = Vector3.new(W + 12.4, 0.7, 1), CFrame = CFrame.new(slotX, 16.3, -d), Color = SNOW, Material = Enum.Material.Snow, CastShadow = false })
		end
	end

	-- Lampadaires le long de la piste (avec lumière la nuit)
	local lampSide = 1
	for d = 125, L - 60, 250 do
		lampSide = -lampSide
		local lamp = cloneAsset("lamp", deco, CFrame.new(slotX + lampSide * (W / 2 + 16), 0.4, -d) * CFrame.Angles(0, lampSide * math.pi / 2, 0), 1.4)
		if lamp and night then
			local att = Instance.new("Attachment")
			att.Position = Vector3.new(0, lamp.PrimaryPart.Size.Y * 0.32, 0)
			att.Parent = lamp.PrimaryPart
			pointLight(att, Color3.fromRGB(255, 200, 150), 22, 1.4)
		end
	end

	-- Arrivée : arche à la ligne d'arrivée + mur de fin -------------------------
	local finishZ = -(L - 14)
	local finish = newPart(deco, { Name = "FinishLine", Size = Vector3.new(W, 0.1, 4), CFrame = CFrame.new(slotX, 1.05, finishZ), Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic, CastShadow = false })
	do
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 8
		sg.Parent = finish
		local grid = Instance.new("UIGridLayout")
		grid.CellPadding = UDim2.new()
		local cols = math.floor(W / 2)
		grid.CellSize = UDim2.fromScale(1 / cols, 0.5)
		grid.Parent = sg
		for r = 0, 1 do
			for c = 0, cols - 1 do
				local f = Instance.new("Frame")
				f.BorderSizePixel = 0
				f.BackgroundColor3 = ((r + c) % 2 == 0) and Color3.fromRGB(25, 30, 45) or Color3.new(1, 1, 1)
				f.Parent = sg
			end
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		local px = slotX + side * (W / 2 + 3)
		newPart(deco, { Name = "FinishPost", Size = Vector3.new(3.4, 20, 3.4), CFrame = CFrame.new(px, 10, finishZ), Color = archCol, Material = Enum.Material.Glacier, MaterialVariant = MV_CRYSTAL })
		newPart(deco, { Name = "FinishCap", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 5, 5), CFrame = CFrame.new(px, 21, finishZ), Color = SNOW, Material = Enum.Material.Snow })
		cloneAsset("crystal", deco, CFrame.new(px, 22.5, finishZ), 0.5)
	end
	local fbeam = newPart(deco, { Name = "FinishBeam", Size = Vector3.new(W + 10, 5, 1.6), CFrame = CFrame.new(slotX, 18, finishZ), Color = Color3.fromRGB(255, 196, 70), Material = Enum.Material.SmoothPlastic })
	addText(fbeam, Enum.NormalId.Back, "🏁 ARRIVÉE 🏁", 24, Color3.new(1, 1, 1), Color3.fromRGB(170, 90, 20))
	newPart(deco, { Name = "FinishTrim", Size = Vector3.new(W + 10.4, 0.4, 1.8), CFrame = CFrame.new(slotX, 15.4, finishZ), Color = Color3.fromRGB(255, 230, 120), Material = Enum.Material.Neon, CastShadow = false })
	local endWall = newPart(deco, { Name = "EndWall", Size = Vector3.new(W + 4, 16, 4), CFrame = CFrame.new(slotX, 8.5, -L - 2), Color = archCol, Material = Enum.Material.Glacier, MaterialVariant = MV_CRYSTAL, CanCollide = true, CanQuery = true })
	addText(endWall, Enum.NormalId.Back, "BRAVO !", 20, Color3.new(1, 1, 1), trim)
	newPart(deco, { Name = "EndWallSnow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(W + 6, 5, 5), CFrame = CFrame.new(slotX, 16.5, -L - 2), Color = SNOW, Material = Enum.Material.Snow })

	-- Obstacles --------------------------------------------------------------
	local half = W / 2 - 3

	local function makeRock(x, z)
		local gid = nextGroup()
		local s = rng:NextNumber(1.05, 1.5)
		local cx = slotX + x
		local m = cloneAsset("boulder", obstacles, CFrame.new(cx, 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), s)
		if m then
			local size = m.PrimaryPart.Size
			hitbox(obstacles, Vector3.new(size.X * 0.85, size.Y * 0.85, size.Z * 0.85), CFrame.new(cx, 0.8 + size.Y * 0.45, z), 0.55, gid, Enum.PartType.Ball)
		else
			local d = rng:NextNumber(4, 7)
			local p = newPart(obstacles, { Name = "Rock", Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = CFrame.new(cx, 1 + d * 0.3, z), Color = C.Rock, Material = Enum.Material.Slate, CanQuery = true })
			tag(p, "Hit", 0.55, gid)
		end
	end

	local function makeSnowman(x, z)
		local gid = nextGroup()
		local s = rng:NextNumber(1.1, 1.3)
		local cx = slotX + x
		local m = cloneAsset("snowman", obstacles, CFrame.new(cx, 0.9, z) * CFrame.Angles(0, math.rad(rng:NextNumber(-25, 25)), 0), s)
		if m then
			hitbox(obstacles, Vector3.new(4.6 * s, 7.4 * s, 3.6 * s), CFrame.new(cx, 0.9 + 3.7 * s, z), 0.6, gid)
		else
			local y = 0.9
			for _, dia in ipairs({ 5.4, 3.8, 2.6 }) do
				local p = newPart(obstacles, { Name = "SnowBall", Shape = Enum.PartType.Ball, Size = Vector3.new(dia, dia, dia), CFrame = CFrame.new(cx, y + dia / 2, z), Color = SNOW, Material = Enum.Material.Snow, CanQuery = true })
				tag(p, "Hit", 0.6, gid)
				y += dia * 0.78
			end
		end
	end

	local function makeSpikes(x, z, glow)
		local gid = nextGroup()
		local cx = slotX + x
		local m
		if glow then
			local s = rng:NextNumber(0.6, 0.8)
			m = cloneAsset("crystal", obstacles, CFrame.new(cx, 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), s)
			if m then
				local core = newPart(obstacles, { Name = "Core", Size = Vector3.new(1.4, 9 * s, 1.4), CFrame = CFrame.new(cx, 1 + 4.5 * s, z) * CFrame.Angles(0, math.rad(45), 0), Color = C.Spike, Material = Enum.Material.Neon, Transparency = 0.3, CastShadow = false })
				if gid % 2 == 0 then
					pointLight(core, C.Spike, 16, 1.6)
				end
				hitbox(obstacles, Vector3.new(4.2 * s, 10 * s, 4.2 * s), CFrame.new(cx, 1 + 5 * s, z), 0.5, gid)
			end
		else
			local s = rng:NextNumber(1.1, 1.45)
			m = cloneAsset("spikes", obstacles, CFrame.new(cx, 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), s)
			if m then
				hitbox(obstacles, Vector3.new(4.2 * s, 6 * s, 4.2 * s), CFrame.new(cx, 0.8 + 3 * s, z), 0.5, gid)
			end
		end
		if not m then
			for i = 1, 3 do
				local h = (i == 1) and rng:NextNumber(8, 11) or rng:NextNumber(5, 7.5)
				local dx = (i == 1) and 0 or ((i == 2) and -1.8 or 1.8)
				local p = newPart(obstacles, { Name = "Spike", Size = Vector3.new(2.2, h, 2.2), CFrame = CFrame.new(cx + dx, 1 + h / 2 - 0.8, z), Color = C.Spike, Material = Enum.Material[C.SpikeMat], Transparency = 0.1, CanQuery = true })
				tag(p, "Hit", 0.5, gid)
			end
		end
	end

	local function makeBarrier(z, progress)
		local gid = nextGroup()
		local gapW = math.max(11, 15 - progress * 4)
		local limit = W / 2 - gapW / 2 - 3
		local gx = rng:NextNumber(-limit, limit)
		local leftEdge, rightEdge = -W / 2, W / 2
		local wl = (gx - gapW / 2) - leftEdge
		local wr = rightEdge - (gx + gapW / 2)
		local function block(w, cx)
			if w < 1 then
				return
			end
			local p = newPart(obstacles, { Name = "Barrier", Size = Vector3.new(w, 4.5, 2.4), CFrame = CFrame.new(slotX + cx, 1 + 2.25, z), Color = C.Barrier, Material = Enum.Material[C.BarrierMat], MaterialVariant = (C.BarrierMat == "Ice") and MV_ICE or "", Transparency = C.BarrierMat == "Glass" and 0.15 or 0, Reflectance = 0.1, CanQuery = true })
			tag(p, "Hit", 0.35, gid)
			newPart(obstacles, { Name = "BarrierSnow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(w + 0.4, 2.6, 2.6), CFrame = CFrame.new(slotX + cx, 5.6, z), Color = SNOW, Material = Enum.Material.Snow, CastShadow = false })
			newPart(obstacles, { Name = "BarrierGlow", Size = Vector3.new(w + 0.1, 0.4, 2.5), CFrame = CFrame.new(slotX + cx, 1.4, z), Color = trim, Material = Enum.Material.Neon, CastShadow = false })
		end
		block(wl, leftEdge + wl / 2)
		block(wr, rightEdge - wr / 2)
	end

	local function makeBoost(x, z)
		local gid = nextGroup()
		newPart(boosts, { Name = "BoostRim", Size = Vector3.new(9.2, 0.2, 15.2), CFrame = CFrame.new(slotX + x, 1.06, z), Color = Color3.new(1, 1, 1), Material = Enum.Material.Glass, Transparency = 0.35, CastShadow = false })
		local p = newPart(boosts, { Name = "BoostPad", Size = Vector3.new(8, 0.3, 14), CFrame = CFrame.new(slotX + x, 1.15, z), Color = C.Boost, Material = Enum.Material.Neon, CanQuery = true, CastShadow = false })
		tag(p, "Boost", nil, gid)
		local sg = Instance.new("SurfaceGui")
		sg.Name = "Chevrons"
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 24
		sg.LightInfluence = 0
		sg.Brightness = 2
		sg.Parent = p
		for i = 1, 3 do
			local l = Instance.new("TextLabel")
			l.Name = "Chevron" .. i
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1 / 3)
			l.Position = UDim2.fromScale(0, (i - 1) / 3)
			l.Text = "▲"
			l.TextScaled = true
			l.Font = Enum.Font.GothamBlack
			l.TextColor3 = Color3.new(1, 1, 1)
			-- phase : 1 = chevron le plus proche du joueur (s'allume en premier). Animé par WorldFXClient.
			l:SetAttribute("Chevron", 4 - i)
			l.Parent = sg
		end
	end

	local totalW = 0
	for _, t in ipairs(mapCfg.Types) do
		totalW += t[2]
	end
	local function pickType()
		local r = rng:NextNumber() * totalW
		for _, t in ipairs(mapCfg.Types) do
			r -= t[2]
			if r <= 0 then
				return t[1]
			end
		end
		return mapCfg.Types[1][1]
	end

	local count = 0
	local function placeObstacle(x, z)
		count += 1
		local t = pickType()
		if t == "rock" then
			makeRock(x, z)
		elseif t == "snowman" then
			makeSnowman(x, z)
		else
			makeSpikes(x, z, night)
		end
	end

	local z = -150 -- zone d'élan sans obstacle
	while z > -(L - 120) do
		local progress = (-z) / L
		z -= rng:NextNumber(mapCfg.GapMin, mapCfg.GapMax) * (1 - 0.3 * progress)
		local x = rng:NextNumber(-half, half)
		local roll = rng:NextNumber()
		if roll < mapCfg.BoostChance then
			makeBoost(x, z)
		elseif roll < mapCfg.BoostChance + mapCfg.BarrierChance * (0.4 + progress) then
			makeBarrier(z, progress)
		else
			placeObstacle(x, z)
			if rng:NextNumber() < 0.2 + progress * 0.3 then
				local sign = (rng:NextNumber() < 0.5) and -1 or 1
				local x2 = math.clamp(x + sign * rng:NextNumber(12, 22), -half, half)
				if math.abs(x2 - x) > 8 then
					placeObstacle(x2, z + rng:NextNumber(-6, 6))
				end
			end
		end
	end

	-- Décor des deux côtés ---------------------------------------------------------
	local function makePillar(x, zz, idx)
		local h = rng:NextNumber(14, 34)
		local col = Color3.fromHSV(rng:NextNumber(0.62, 0.85), 0.6, 1)
		local rot = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-8, 8)))
		local p = newPart(deco, { Name = "Pillar", Size = Vector3.new(rng:NextNumber(3, 6), h, rng:NextNumber(3, 6)), CFrame = CFrame.new(x, 0.5 + h / 2 - 1, zz) * rot, Color = col, Material = Enum.Material.Neon, Transparency = 0.2, CastShadow = false })
		if idx % 4 == 0 then
			pointLight(p, col, 30, 1.6)
		end
	end

	local function sceneryItem(x, zz, side, idx, far)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local base = CFrame.new(x, 0.3, zz)
		local r = rng:NextNumber()
		if far then
			cloneAsset(night and (r < 0.5 and "crystal" or "pine") or "pine", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(1.3, 2.4))
			return
		end
		if night then
			if r < 0.42 then
				local m = cloneAsset("crystal", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.8, 2.2))
				if m and idx % 4 == 1 then
					pointLight(m.PrimaryPart, C.Spike, 26, 1.4)
				end
			elseif r < 0.68 then
				makePillar(x, zz, idx)
			elseif r < 0.84 then
				cloneAsset("boulder", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(1.5, 3))
			else
				cloneAsset("pine", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.9, 1.6))
			end
		else
			if r < 0.6 then
				cloneAsset("pine", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.9, 1.8))
			elseif r < 0.74 then
				cloneAsset("boulder", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(1.5, 3))
			elseif r < 0.83 then
				-- igloo tourné vers la piste
				cloneAsset("igloo", deco, CFrame.new(x, 0, zz) * CFrame.Angles(0, side > 0 and -math.pi / 2 or math.pi / 2, 0), rng:NextNumber(0.9, 1.15))
			elseif r < 0.92 then
				cloneAsset("snowman", deco, base * CFrame.Angles(0, math.rad(rng:NextNumber(-30, 30)), 0), rng:NextNumber(1.2, 1.6))
			else
				cloneAsset("crystal", deco, base * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.7, 1.1))
			end
		end
	end

	local hasAssets = Assets ~= nil
	local zz = -rng:NextNumber(0, 60)
	local idx = 0
	while zz > -(L + 40) do
		for _, side in ipairs({ -1, 1 }) do
			local x = slotX + side * (W / 2 + rng:NextNumber(20, 85))
			local z2 = zz + rng:NextNumber(-30, 30)
			if hasAssets then
				sceneryItem(x, z2, side, idx, false)
				if rng:NextNumber() < 0.5 then
					sceneryItem(slotX + side * (W / 2 + rng:NextNumber(100, 180)), zz + rng:NextNumber(-50, 50), side, idx, true)
				end
			else
				makePillar(x, z2, idx)
			end
		end
		idx += 1
		zz -= (mapCfg.SceneryGap or 100)
	end

	return folder, obstacles, boosts
end

return TrackBuilder
