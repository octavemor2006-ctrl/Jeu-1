-- BaseBuilder : zone des bases au début de la piste (outil d'édition, pas chargé par Bootstrap).
--
-- Construit Workspace.BaseHub derrière la plateforme de départ, dans le style du Glacier :
--   * sol en damier à tenons (collision), entouré de parois en gradins (visuel) + murs invisibles (collision) ;
--   * 4 parcelles « BASE 1..4 » (attributs BaseIndex, Owner = 0) avec une cabane en briques et un panneau ;
--   * allée centrale, sapins cubes, sucres d'orge, un Père Noël avec ses cadeaux ;
--   * la zone EST le début de la course : le mur du fond de la plateforme de départ (StartBackWall)
--     est désactivé (attribut Unused, sans collision, invisible), la zone et la plateforme ne font qu'un.
--     La boule part toujours de BallSpawn (même distance, même équilibrage).
--     Barrière invisible « HubGate » (groupe de collision HubGate, cf. SnowballService) : les personnages
--     ne descendent pas la piste, les boules la traversent ;
--   * chaque parcelle a un SpawnPoint (invisible) : BaseService y fait apparaître son propriétaire ;
--   * la SpawnLocation, rendue invisible, est déplacée au centre de l'allée (repli au-delà de 4 joueurs).
--     Position d'origine gardée dans l'attribut OrigCFrame de la SpawnLocation.
-- Le fonctionnement des bases (attribution, animaux, revenus) est prévu au Sprint 6.
--
--   BaseBuilder.Build(track) -> counts
--   BaseBuilder.RestoreSpawn()   remet la SpawnLocation et le mur du fond du départ

local ServerScriptService = game:GetService("ServerScriptService")

local TrackDecorBuilder = require(ServerScriptService.Server.Builders.TrackDecorBuilder)
local S = TrackDecorBuilder.Shared

local HUB = {
	Size = Vector2.new(200, 200), -- largeur (X) et longueur (Z) du sol
	Plot = 64, -- côté d'une parcelle
	PlotX = 52, -- distance de l'allée au centre des parcelles
	PlotZ = { 50, 146 }, -- distance du bord du sol (côté piste) au centre des rangées
	WallHeight = 30, -- murs invisibles du tour
	Seed = 7,
	Floor = Color3.fromRGB(250, 252, 255),
	PlotFloor = Color3.fromRGB(232, 242, 252),
	Colors = {
		Color3.fromRGB(196, 40, 28), -- rouge
		Color3.fromRGB(13, 105, 172), -- bleu
		Color3.fromRGB(75, 151, 75), -- vert
		Color3.fromRGB(245, 205, 48), -- jaune
	},
}

local BaseBuilder = {}

local function solid(name: string, size: Vector3, cf: CFrame, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	S.studs(p, false)
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function invisibleWall(size: Vector3, cf: CFrame, parent: Instance)
	local p = Instance.new("Part")
	p.Name = "HubWall"
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
end

local function place(templateName: string, cf: CFrame, parent: Instance, height: number?): Model
	local model = S.prepare(S.getTemplate(templateName), height, true)
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

-- Cabane en briques : repère local, porte vers -Z (vers l'allée).
local function buildHut(model: Model, frame: CFrame, color: Color3)
	local B = S.BRICK
	local walls = S.localBrick(model, frame, "HutWalls", Vector3.new(16, 10, 12), CFrame.new(0, 5, 0), Color3.fromRGB(226, 236, 248))
	S.studs(walls, true)
	walls.CastShadow = true
	S.localBrick(model, frame, "HutDoor", Vector3.new(4, 7, 0.4), CFrame.new(0, 3.5, -6.1), B.Brown)
	for _, x in { -5, 5 } do
		S.localBrick(model, frame, "HutWindow", Vector3.new(3, 3, 0.4), CFrame.new(x, 6, -6.1), B.Cyan, 0.2)
	end
	-- toit en escalier, couleur de la base
	for i, w in { 20, 16, 11, 6 } do
		local roof = S.localBrick(model, frame, "HutRoof", Vector3.new(w, 2, 16), CFrame.new(0, 10 + (i - 0.5) * 2, 0), color)
		S.studs(roof, true)
		roof.CastShadow = true
	end
	local snow = S.localBrick(model, frame, "HutSnow", Vector3.new(6, 1, 16), CFrame.new(0, 18.5, 0), S.CANYON.Snow)
	S.studs(snow, false)
	S.localBrick(model, frame, "HutChimney", Vector3.new(2, 6, 2), CFrame.new(5, 17, 4), B.Brown)
	-- collision de la cabane (on ne traverse pas les murs)
	local hit = Instance.new("Part")
	hit.Name = "HutCollision"
	hit.Size = Vector3.new(16, 18, 12)
	hit.CFrame = frame * CFrame.new(0, 9, 0)
	hit.Anchored = true
	hit.Transparency = 1
	hit.CanTouch = false
	hit.Parent = model
end

local function buildSign(model: Model, frame: CFrame, text: string, color: Color3)
	local B = S.BRICK
	for _, x in { -3.5, 3.5 } do
		S.localBrick(model, frame, "SignPost", Vector3.new(1, 6, 1), CFrame.new(x, 3, 0.9), B.Brown) -- derrière le panneau (ne cache pas le texte)
	end
	local board = S.localBrick(model, frame, "SignBoard", Vector3.new(10, 3.5, 0.8), CFrame.new(0, 6.5, 0), color)
	board.CastShadow = true
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(27, 42, 53)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = board
	local snow = S.localBrick(model, frame, "SignSnow", Vector3.new(10.4, 0.6, 1.2), CFrame.new(0, 8.55, 0), S.CANYON.Snow)
	snow.Material = Enum.Material.SmoothPlastic
end

function BaseBuilder.Build(track: Model): { [string]: number }
	local surface = track:FindFirstChild("Surface") :: Instance
	local platform = surface:FindFirstChild("StartPlatform") :: BasePart
	local back = surface:FindFirstChild("StartBackWall") :: BasePart
	assert(platform and back, "[BaseBuilder] StartPlatform / StartBackWall introuvables")
	local rng = Random.new(HUB.Seed)
	local counts = { Plots = 0, Columns = 0, Tiles = 0, Trees = 0, Canes = 0 }

	-- Repère de la zone : origine au milieu du bord côté piste, au niveau du dessus de la plateforme,
	-- -Z (LookVector) = vers la piste, +Z = vers le fond de la zone.
	local topY = platform.Position.Y + platform.Size.Y / 2
	local toTrack = (platform.Position - back.Position) * Vector3.new(1, 0, 1)
	toTrack = toTrack.Unit
	-- bord de la zone collé au bord arrière de la plateforme : sol continu de la zone à la piste
	local edge = platform.Position - toTrack * (platform.Size.Z / 2)
	local hub = CFrame.lookAt(Vector3.new(edge.X, topY, edge.Z), Vector3.new(edge.X, topY, edge.Z) + toTrack)
	local W, L = HUB.Size.X, HUB.Size.Y
	local function at(x: number, y: number, z: number): CFrame
		return hub * CFrame.new(x, y, z) -- z > 0 = vers le fond
	end

	local old = workspace:FindFirstChild("BaseHub")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "BaseHub"

	-- Sol (collision) + damier
	local ground = Instance.new("Model")
	ground.Name = "Ground"
	solid("Floor", Vector3.new(W, 4, L), at(0, -2, L / 2), HUB.Floor, ground)
	local tile = S.CANYON.Tile
	local nx, nz = math.round(W / tile), math.round(L / tile)
	local tw, tl = W / nx, L / nz
	local onPlatform = math.round(platform.Size.Z / tl) -- rangées posées sur la plateforme de départ
	for i = 0, nx - 1 do
		for j = -onPlatform, nz - 1 do
			local inside = j >= 0 or math.abs(-W / 2 + (i + 0.5) * tw) < platform.Size.X / 2
			if inside and (i + j) % 2 == 0 then
				local t = S.localBrick(ground, hub, "SR_Floor_Tile", Vector3.new(tw, 0.1, tl),
					CFrame.new(-W / 2 + (i + 0.5) * tw, 0.05, (j + 0.5) * tl), S.CANYON.TileDark)
				S.studs(t, false)
				counts.Tiles += 1
			end
		end
	end
	ground.Parent = root

	-- Parois en gradins (visuel) + murs invisibles (collision)
	local walls = Instance.new("Model")
	walls.Name = "Walls"
	local outer = 0
	for _, tier in S.CANYON.Tiers do
		outer += tier.Depth
	end
	local function wall(center: Vector3, outward: Vector3, length: number)
		local f = CFrame.fromMatrix(hub:PointToWorldSpace(center), hub:VectorToWorldSpace(outward), Vector3.yAxis)
		counts.Columns += S.buildTierWall(walls, f, length, rng)
	end
	wall(Vector3.new(-W / 2, 0, L / 2), Vector3.new(-1, 0, 0), L) -- gauche
	wall(Vector3.new(W / 2, 0, L / 2), Vector3.new(1, 0, 0), L) -- droite
	wall(Vector3.new(0, 0, L), Vector3.new(0, 0, 1), W + 2 * outer) -- fond (couvre les coins)
	-- côté piste : de part et d'autre de la plateforme de départ
	local open = platform.Size.X / 2
	local side = W / 2 - open
	local covered = open + outer -- les gradins des murs du départ couvrent déjà jusque-là
	for _, s in { -1, 1 } do
		wall(Vector3.new(s * (covered + (W / 2 - covered) / 2), 0, 0), Vector3.new(0, 0, -1), W / 2 - covered)
	end
	local h = HUB.WallHeight
	invisibleWall(Vector3.new(2, h, L), at(-W / 2 - 1, h / 2, L / 2), walls)
	invisibleWall(Vector3.new(2, h, L), at(W / 2 + 1, h / 2, L / 2), walls)
	invisibleWall(Vector3.new(W + 4, h, 2), at(0, h / 2, L + 1), walls)
	for _, s in { -1, 1 } do
		invisibleWall(Vector3.new(side, h, 2), at(s * (open + side / 2), h / 2, -1), walls)
	end
	walls.Parent = root

	-- 4 parcelles
	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	local index = 0
	for _, pz in HUB.PlotZ do
		for _, s in { -1, 1 } do
			index += 1
			local color = HUB.Colors[index]
			local plot = Instance.new("Model")
			plot.Name = "Base" .. index
			plot:SetAttribute("BaseIndex", index)
			plot:SetAttribute("Owner", 0)
			local center = at(s * HUB.PlotX, 0, pz)
			local P = HUB.Plot
			local slab = solid("PlotFloor", Vector3.new(P, 1, P), center * CFrame.new(0, 0.5, 0), HUB.PlotFloor, plot)
			slab.CastShadow = false
			-- bordure de la couleur de la base (sans collision : on la franchit sans accrocher)
			for _, b in {
				{ Vector3.new(P, 1, 2), CFrame.new(0, 1.5, -P / 2 + 1) },
				{ Vector3.new(P, 1, 2), CFrame.new(0, 1.5, P / 2 - 1) },
				{ Vector3.new(2, 1, P - 4), CFrame.new(-P / 2 + 1, 1.5, 0) },
				{ Vector3.new(2, 1, P - 4), CFrame.new(P / 2 - 1, 1.5, 0) },
			} do
				local border = S.localBrick(plot, center, "PlotBorder", b[1], b[2], color)
				S.studs(border, false)
			end
			-- cabane au fond de la parcelle (côté mur), porte tournée vers l'allée
			local facing = CFrame.lookAt(Vector3.zero, Vector3.new(-s, 0, 0)) -- regarde vers l'allée
			local hutFrame = center * CFrame.new(s * 16, 1, 0) * facing
			buildHut(plot, hutFrame, color)
			-- panneau au bord de l'allée
			local signFrame = center * CFrame.new(-s * (P / 2 - 4), 1, -P / 2 + 8) * facing
			buildSign(plot, signFrame, "BASE " .. index, color)
			-- deux sapins cubes dans les coins du fond
			for _, dz in { -1, 1 } do
				place("SR_Deco_TreeCube", center * CFrame.new(s * (P / 2 - 6), 1, dz * (P / 2 - 7)), plot)
				counts.Trees += 1
			end
			-- point d'apparition du propriétaire (BaseService) : devant la cabane, tourné vers l'allée
			local spawnPoint = Instance.new("Part")
			spawnPoint.Name = "SpawnPoint"
			spawnPoint.Size = Vector3.new(4, 1, 4)
			spawnPoint.CFrame = center * CFrame.new(-s * 2, 1.5, 0) * facing
			spawnPoint.Anchored = true
			spawnPoint.CanCollide = false
			spawnPoint.CanQuery = false
			spawnPoint.CanTouch = false
			spawnPoint.Transparency = 1
			spawnPoint.Parent = plot
			plot.Parent = plots
			counts.Plots += 1
		end
	end
	plots.Parent = root

	-- Allée : sucres d'orge, Père Noël et cadeaux au fond
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	local z = 16
	while z < L - 20 do
		for _, s in { -1, 1 } do
			place("SR_Deco_CandyCane", at(s * 18, 0, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), decor)
			counts.Canes += 1
		end
		z += 24
	end
	local santaAt = at(0, 0, L - 14)
	place("SR_Deco_Santa", CFrame.lookAt(santaAt.Position, santaAt.Position + hub.LookVector), decor)
	for _, dx in { -5, 5 } do
		place("SR_Deco_Gift", at(dx, 0, L - 12) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), decor)
	end
	decor.Parent = root

	-- Départ ouvert sur la zone
	back:SetAttribute("Unused", true)
	back.CanCollide = false
	back.CanQuery = false
	back.Transparency = 1
	local gate = Instance.new("Part")
	gate.Name = "HubGate"
	gate.Size = Vector3.new(platform.Size.X, HUB.WallHeight, 1)
	gate.CFrame = at(0, HUB.WallHeight / 2, 1)
	gate.Anchored = true
	gate.Transparency = 1
	gate.CanTouch = false
	gate.CastShadow = false
	gate.CollisionGroup = "HubGate"
	gate.Parent = root

	-- Plaque de départ : y marcher lance la course (RunSessionService, RunConfig.StartPad)
	local pad = Instance.new("Part")
	pad.Name = "StartPad"
	-- (texte d'une SurfaceGui « Top » : il suit l'axe Z de la Part, d'où la rotation)
	pad.Size = Vector3.new(12, 0.3, 24)
	pad.CFrame = at(0, 0.15, 10) * CFrame.Angles(0, -math.pi / 2, 0)
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Color = S.BRICK.Cyan
	S.studs(pad, false)
	local padGui = Instance.new("SurfaceGui")
	padGui.Face = Enum.NormalId.Top
	padGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	padGui.PixelsPerStud = 20
	padGui.LightInfluence = 0
	local padText = Instance.new("TextLabel")
	padText.Size = UDim2.fromScale(1, 1)
	padText.BackgroundTransparency = 1
	padText.Text = "PLAY"
	padText.TextScaled = true
	padText.Font = Enum.Font.FredokaOne
	padText.TextColor3 = Color3.new(1, 1, 1)
	padText.Parent = padGui
	padGui.Parent = pad
	pad.Parent = root

	-- Arche « DÉPART » au-dessus de l'entrée de la piste, tournée vers la zone
	local arch = Instance.new("Model")
	arch.Name = "StartArch"
	local archFrame = at(0, 0, 2) * CFrame.Angles(0, math.pi, 0) -- avant (-Z) vers le fond de la zone
	local half = platform.Size.X / 2
	for _, x in { -half + 2, half - 2 } do
		local pillar = S.localBrick(arch, archFrame, "ArchPillar", Vector3.new(4, 24, 4), CFrame.new(x, 12, 0), Color3.fromRGB(196, 40, 28))
		S.studs(pillar, true)
		pillar.CastShadow = true
	end
	local beam = S.localBrick(arch, archFrame, "ArchBeam", Vector3.new(platform.Size.X, 6, 4), CFrame.new(0, 27, 0), Color3.fromRGB(196, 40, 28))
	S.studs(beam, true)
	beam.CastShadow = true
	local archGui = Instance.new("SurfaceGui")
	archGui.Face = Enum.NormalId.Front
	archGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	archGui.PixelsPerStud = 20
	archGui.LightInfluence = 0
	local archText = Instance.new("TextLabel")
	archText.Size = UDim2.fromScale(1, 1)
	archText.BackgroundTransparency = 1
	archText.Text = "START"
	archText.TextScaled = true
	archText.Font = Enum.Font.FredokaOne
	archText.TextColor3 = Color3.new(1, 1, 1)
	local archStroke = Instance.new("UIStroke")
	archStroke.Thickness = 4
	archStroke.Color = Color3.fromRGB(27, 42, 53)
	archStroke.Parent = archText
	archText.Parent = archGui
	archGui.Parent = beam
	local archSnow = S.localBrick(arch, archFrame, "ArchSnow", Vector3.new(platform.Size.X + 1, 1, 5), CFrame.new(0, 30.5, 0), S.CANYON.Snow)
	S.studs(archSnow, false)
	arch.Parent = root

	root.Parent = workspace

	-- Hub = SpawnLocation (TrackService:GetHubCFrame) : au milieu de l'allée, tourné vers la piste
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		if spawn:GetAttribute("OrigCFrame") == nil then
			spawn:SetAttribute("OrigCFrame", spawn.CFrame)
		end
		spawn.CFrame = at(0, spawn.Size.Y / 2, L * 0.55)
		-- invisible : on apparaît dans sa base (BaseService) ; elle ne sert que de repli
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn.CanQuery = false
		local decal = spawn:FindFirstChildOfClass("Decal")
		if decal then
			decal.Transparency = 1
		end
	end
	return counts
end

function BaseBuilder.RestoreSpawn()
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	local orig = spawn and spawn:GetAttribute("OrigCFrame")
	if spawn and orig then
		spawn.CFrame = orig
		spawn.Transparency = 0
		spawn.CanCollide = true
		spawn.CanQuery = true
		local decal = spawn:FindFirstChildOfClass("Decal")
		if decal then
			decal.Transparency = 0
		end
	end
	local back = workspace.Tracks.Glacier.Surface:FindFirstChild("StartBackWall")
	if back and back:GetAttribute("Unused") then
		back:SetAttribute("Unused", nil)
		back.CanCollide = true
		back.CanQuery = true
		back.Transparency = 0
	end
end

return BaseBuilder
