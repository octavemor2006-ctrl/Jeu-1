--!strict
-- TrackDecorBuilder : OUTIL D'ÉDITION qui construit le décor autour d'une piste.
-- Il n'est PAS chargé par Bootstrap : on le lance en mode Édition (barre de commande ou MCP),
-- le résultat est enregistré dans la place. Relancer remplace le décor précédent.
--
--   local B = require(game.ServerScriptService.Server.Builders.TrackDecorBuilder)
--   B.BuildTerrain(workspace.Tracks.Glacier)   -- relief (Terrain) sous et autour de la piste
--   B.BuildProps(workspace.Tracks.Glacier)     -- sapins, cristaux, bonshommes, panneaux de distance
--     (après BuildTerrain : les objets sont posés sur le Terrain). Modèles du lot 4 rangés dans
--     ServerStorage.Assets.Decor ; résultat dans Workspace.Decor.<piste> (remplacé à chaque appel).
--
-- Relief : la piste court sur une crête enneigée. Sous le sol de la piste, le Terrain reste
-- 3 studs plus bas que la surface (jamais de bosse sur la piste) ; à l'extérieur des murs il
-- remonte contre le mur puis descend vers une vallée, avec des sommets au loin, un sommet
-- derrière le départ et une colline après l'arrivée. Pentes raides = Glacier (falaises de glace),
-- le reste = Snow. Calculé à partir de l'axe de la piste (dossier Path) : marche pour toute piste.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local TrackMath = require(ReplicatedStorage.Shared.Modules.TrackMath)
local RunConfig = require(ReplicatedStorage.Shared.Config.RunConfig)

local TrackDecorBuilder = {}

-- Réglages du relief (studs)
local TERRAIN = {
	Voxel = 4,
	Chunk = 64, -- côté d'un bloc écrit d'un coup
	HalfWidth = 600, -- largeur du relief de chaque côté de l'axe
	MarginStart = 60, -- relief avant le début de l'axe
	MarginEnd = 120, -- relief après la fin de l'axe
	CoreHalf = 60, -- demi-largeur sous la piste (sol + murs + gradins du canyon)
	StartCoreHalf = 62, -- plateforme de départ plus large
	StartLength = 31, -- longueur de la plateforme derrière le premier point
	UnderTrack = 3, -- le Terrain reste à 3 studs sous la surface de la piste
	ShoulderRise = 2, -- contre les murs, à l'extérieur
	ShoulderSlope = 0.35, -- descente près de la piste
	FarSlope = 0.5, -- descente supplémentaire au-delà de 60 studs
	ValleyDepth = 140, -- fond de vallée sous la piste
	PeakHeight = 260, -- hauteur des sommets lointains
	Thickness = 24, -- épaisseur de la croûte de Terrain
	CliffGradient = 0.9, -- pente au-delà de laquelle on met de la glace
	-- Style briques : hauteurs arrondies à ce pas (terrasses). 0 = relief lisse.
	-- Jamais appliqué sous la piste ; arrondi vers le bas (le relief ne monte jamais plus haut).
	Step = 16,
}

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Hauteur du relief en (x, z). Renvoie la hauteur et vrai si on est sous le sol de la piste.
local function makeHeightFn(axis)
	local points = axis.Points
	local first, last = points[1], points[#points]
	local startDir = ((points[2] - first) * Vector3.new(1, 0, 1)).Unit
	local endDir = ((last - points[#points - 1]) * Vector3.new(1, 0, 1)).Unit
	return function(x: number, z: number): (number, boolean)
		local p = Vector3.new(x, first.Y, z)
		local _, lateral, _, closest = axis:Project(p)
		_, lateral, _, closest = axis:Project(Vector3.new(x, closest.Y, z))
		local base = closest.Y
		local a = math.abs(lateral)
		local flat = Vector3.new(x, 0, z)
		local before = (Vector3.new(first.X, 0, first.Z) - flat):Dot(startDir) -- > 0 : derrière le départ
		local after = (flat - Vector3.new(last.X, 0, last.Z)):Dot(endDir) -- > 0 : après l'arrivée
		if before > 0 then
			a = (flat - Vector3.new(first.X, 0, first.Z)):Cross(startDir).Magnitude
		elseif after > 0 then
			a = (flat - Vector3.new(last.X, 0, last.Z)):Cross(endDir).Magnitude
		end

		local core = if before > -TERRAIN.StartLength then TERRAIN.StartCoreHalf else TERRAIN.CoreHalf
		local onDeck = a <= core and before <= TERRAIN.StartLength and after <= 4
		if onDeck then
			return base - TERRAIN.UnderTrack, true
		end

		local s = math.max(0, a - core)
		local h = base + TERRAIN.ShoulderRise - s * TERRAIN.ShoulderSlope - math.max(0, s - 60) * TERRAIN.FarSlope
		-- bosses de neige (nulles contre les murs)
		h += math.noise(x / 90, z / 90) * 14 * smoothstep(s / 40)
		-- fond de vallée
		local floor = base - TERRAIN.ValleyDepth + math.noise(x / 200, z / 200, 3) * 20
		h = math.max(h, floor)
		-- sommets lointains
		local peak = math.max(0, math.noise(x / 260, z / 260, 7) + 0.25)
		h += peak * TERRAIN.PeakHeight * smoothstep((a - 220) / 180)
		-- sommet derrière le départ, colline après l'arrivée (bouchent les extrémités)
		if before > TERRAIN.StartLength then
			h = math.max(h, base + TERRAIN.ShoulderRise + (before - TERRAIN.StartLength) * 0.6 - a * 0.25)
		elseif after > 4 then
			h = math.max(h, base + TERRAIN.ShoulderRise + (after - 4) * 0.7 - a * 0.25)
		end
		if TERRAIN.Step > 0 then
			local q = math.floor(h / TERRAIN.Step) * TERRAIN.Step
			-- contre les murs, ne jamais descendre sous le dessous de la piste (pas de vide sous les murs)
			if s < 12 then
				q = math.max(q, math.min(h, base - TERRAIN.UnderTrack))
			end
			h = q
		end
		return h, false
	end
end

function TrackDecorBuilder.BuildTerrain(track: Model, onProgress: ((number) -> ())?)
	local axis = TrackMath.fromFolder(track:FindFirstChild("Path") :: Instance)
	local heightAt = makeHeightFn(axis)
	local terrain = workspace.Terrain
	local v = TERRAIN.Voxel

	-- Boîte englobante horizontale de l'axe + marges
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, p in axis.Points do
		minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
		minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
	end
	local margin = math.max(TERRAIN.MarginStart, TERRAIN.MarginEnd)
	local function snap(n: number, up: boolean): number
		local c = TERRAIN.Chunk
		return if up then math.ceil(n / c) * c else math.floor(n / c) * c
	end
	local x0, x1 = snap(minX - TERRAIN.HalfWidth, false), snap(maxX + TERRAIN.HalfWidth, true)
	local z0, z1 = snap(minZ - margin, false), snap(maxZ + margin, true)

	local chunksX, chunksZ = (x1 - x0) / TERRAIN.Chunk, (z1 - z0) / TERRAIN.Chunk
	local total, done = chunksX * chunksZ, 0
	local n = TERRAIN.Chunk / v

	for cz = 0, chunksZ - 1 do
		for cx = 0, chunksX - 1 do
			local ox, oz = x0 + cx * TERRAIN.Chunk, z0 + cz * TERRAIN.Chunk
			-- hauteurs des colonnes (centre de chaque voxel) + une ligne de plus pour la pente
			local heights, deck = {}, {}
			local lo, hi = math.huge, -math.huge
			for i = 0, n do
				heights[i], deck[i] = {}, {}
				for k = 0, n do
					local h, onDeck = heightAt(ox + (i + 0.5) * v, oz + (k + 0.5) * v)
					heights[i][k], deck[i][k] = h, onDeck
					if i < n and k < n then
						lo, hi = math.min(lo, h), math.max(hi, h)
					end
				end
			end
			local y0 = math.floor((lo - TERRAIN.Thickness) / v) * v
			local y1 = math.ceil(hi / v) * v + v
			local ny = (y1 - y0) / v
			local materials, occupancy = {}, {}
			for i = 1, n do
				materials[i], occupancy[i] = {}, {}
				for j = 1, ny do
					materials[i][j], occupancy[i][j] = {}, {}
				end
				for k = 1, n do
					local h = heights[i - 1][k - 1]
					local gradient = math.max(math.abs(heights[i][k - 1] - h), math.abs(heights[i - 1][k] - h)) / v
					local surface = if not deck[i - 1][k - 1] and gradient > TERRAIN.CliffGradient
						then Enum.Material.Glacier
						else Enum.Material.Snow
					for j = 1, ny do
						local bottom = y0 + (j - 1) * v
						local occ = math.clamp((h - bottom) / v, 0, 1)
						if bottom + v < h - TERRAIN.Thickness then
							occ = 0 -- creux sous la croûte (invisible, économise de la mémoire)
						end
						occupancy[i][j][k] = occ
						materials[i][j][k] = if occ > 0 then surface else Enum.Material.Air
					end
				end
			end
			local region = Region3.new(Vector3.new(ox, y0, oz), Vector3.new(ox + TERRAIN.Chunk, y1, oz + TERRAIN.Chunk))
			terrain:WriteVoxels(region, v, materials, occupancy)
			done += 1
			if onProgress then
				onProgress(done / total)
			end
			task.wait()
		end
	end
	return total
end

-- Réglages des accessoires
local PROPS = {
	Scatter = false, -- objets dispersés hors du canyon : coupés (cachés par le 3e gradin, demandé le 2026-12-03)
	Seed = 2026, -- même graine = même décor à chaque reconstruction
	Step = { 28, 60 }, -- écart (studs, le long de la piste) entre deux objets d'un même côté
	-- (doublé avec le canyon : ces objets sont surtout cachés par les murs ; budget de Parts mobile)
	Near = 72, -- distance minimale à l'axe (au-delà du 3e gradin du canyon)
	Far = 260,
	TreeHeights = { 12, 20, 30 }, -- le modèle fait 20 studs
	CrystalHeights = { 4, 10 }, -- le modèle fait 8 studs
	SnowmanChance = 0.04, -- seulement près de la piste (visible)
	CrystalChance = 0.22,
	MinNormalY = 0.8, -- pas d'objet sur une pente trop raide
	SignEvery = 100, -- mètres
	SignLateral = 33, -- sur le 1er gradin du canyon (face intérieure à ±30, gradin de 6) : Pères Noël, sucres d'orge
	SignBoardLateral = 40.5, -- panneaux de distance (10 de large) : sur le 2e gradin (36 à 46), sans toucher la roche
	SantaEvery = 150, -- mètres : un Père Noël debout sur un mur, côtés alternés
	-- Dossier des modèles dans ServerStorage.Assets : "DecorBrick" (style briques, BuildBrickTemplates)
	-- ou "Decor" (modèles Blender du lot 4, gardés).
	TemplateFolder = "DecorBrick",
}

-- Style briques : couleurs franches façon jouet de construction, plastique à tenons.
local BRICK = {
	Green = Color3.fromRGB(75, 151, 75),
	DarkGreen = Color3.fromRGB(40, 127, 71),
	Brown = Color3.fromRGB(105, 64, 40),
	White = Color3.fromRGB(242, 243, 243),
	Blue = Color3.fromRGB(13, 105, 172),
	Cyan = Color3.fromRGB(4, 175, 236),
	Orange = Color3.fromRGB(218, 133, 65),
	Black = Color3.fromRGB(27, 42, 53),
}

-- Une brique : coordonnées dans le repère du modèle (y = bas de la brique, avant = -Z).
local function brick(model: Model, name: string, size: Vector3, x: number, y: number, z: number, color: Color3, transparency: number?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(x, y + size.Y / 2, z)
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.Transparency = transparency or 0
	p.Anchored = true
	p.Parent = model
	return p
end

-- Crée (ou recrée) les 4 modèles du style briques dans ServerStorage.Assets.DecorBrick.
function TrackDecorBuilder.BuildBrickTemplates(): Folder
	local assets = ServerStorage:FindFirstChild("Assets") or Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ServerStorage
	local old = assets:FindFirstChild("DecorBrick")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DecorBrick"

	-- Sapin : tronc + 4 étages de briques vertes, chacun coiffé d'une plaque de neige (≈ 20 de haut)
	local tree = Instance.new("Model")
	tree.Name = "SR_Deco_Tree"
	brick(tree, "SR_Deco_Tree_Trunk", Vector3.new(2, 4, 2), 0, 0, 0, BRICK.Brown)
	local y = 4
	for i, w in { 12, 9, 6, 3 } do
		brick(tree, "SR_Deco_Tree_Leaves", Vector3.new(w, 3.2, w), 0, y, 0, if i % 2 == 1 then BRICK.Green else BRICK.DarkGreen)
		brick(tree, "SR_Deco_Tree_Snow", Vector3.new(math.max(1, w - 2), 0.8, math.max(1, w - 2)), 0, y + 3.2, 0, BRICK.White)
		y += 3.6
	end
	tree.Parent = folder

	-- Sucre d'orge : 7 cubes rouge / blanc + crosse (≈ 7 de haut)
	local cane = Instance.new("Model")
	cane.Name = "SR_Deco_CandyCane"
	local caneRed = Color3.fromRGB(196, 40, 28)
	for k = 0, 6 do
		brick(cane, "SR_Deco_Cane", Vector3.new(0.9, 0.9, 0.9), 0, k * 0.9, 0, if k % 2 == 0 then caneRed else BRICK.White)
	end
	brick(cane, "SR_Deco_Cane", Vector3.new(0.9, 0.9, 0.9), 0.9, 6.3, 0, BRICK.White)
	brick(cane, "SR_Deco_Cane", Vector3.new(0.9, 0.9, 0.9), 1.8, 6.3, 0, caneRed)
	brick(cane, "SR_Deco_Cane", Vector3.new(0.9, 0.9, 0.9), 1.8, 5.4, 0, BRICK.White)
	cane.Parent = folder

	-- Cadeau : boîte + ruban en croix + nœud (la couleur de la boîte change à la pose)
	local gift = Instance.new("Model")
	gift.Name = "SR_Deco_Gift"
	local ribbon = Color3.fromRGB(245, 205, 48)
	brick(gift, "SR_Deco_Gift_Box", Vector3.new(2.4, 2.2, 2.4), 0, 0, 0, caneRed)
	brick(gift, "SR_Deco_Gift_Ribbon", Vector3.new(2.5, 2.3, 0.5), 0, 0, 0, ribbon)
	brick(gift, "SR_Deco_Gift_Ribbon", Vector3.new(0.5, 2.3, 2.5), 0, 0, 0, ribbon)
	brick(gift, "SR_Deco_Gift_Ribbon", Vector3.new(1, 0.6, 1), 0, 2.3, 0, ribbon)
	gift.Parent = folder

	-- Arbre cube (bord du canyon) : tronc + 2 cubes de feuillage + neige (≈ 13 de haut)
	local cube = Instance.new("Model")
	cube.Name = "SR_Deco_TreeCube"
	brick(cube, "SR_Deco_Tree_Trunk", Vector3.new(1.6, 5, 1.6), 0, 0, 0, BRICK.Brown)
	brick(cube, "SR_Deco_Tree_Leaves", Vector3.new(7, 4.4, 7), 0, 4.2, 0, BRICK.Green)
	brick(cube, "SR_Deco_Tree_Leaves", Vector3.new(4.6, 3, 4.6), 0.6, 8.6, -0.4, BRICK.DarkGreen)
	brick(cube, "SR_Deco_Tree_Snow", Vector3.new(5, 0.8, 5), 0.6, 11.6, -0.4, BRICK.White)
	cube.Parent = folder

	-- Cristal : pile de briques translucides décalées (≈ 8 de haut)
	local crystal = Instance.new("Model")
	crystal.Name = "SR_Deco_Crystal"
	brick(crystal, "SR_Deco_Crystal", Vector3.new(4, 2.4, 4), 0, 0, 0, BRICK.Cyan, 0.25)
	brick(crystal, "SR_Deco_Crystal", Vector3.new(3, 2.4, 3), 0.5, 2.4, -0.5, BRICK.Cyan, 0.25)
	brick(crystal, "SR_Deco_Crystal", Vector3.new(2, 2, 2), -0.5, 4.8, 0, BRICK.Cyan, 0.25)
	brick(crystal, "SR_Deco_Crystal", Vector3.new(1, 1.2, 1), 0, 6.8, 0.5, BRICK.White, 0.1)
	crystal.Parent = folder

	-- Bonhomme de neige : 3 blocs, yeux, nez carotte (vers -Z), chapeau (≈ 11 de haut)
	local snowman = Instance.new("Model")
	snowman.Name = "SR_Deco_Snowman"
	brick(snowman, "SR_Deco_Snowman_Body", Vector3.new(5, 4, 5), 0, 0, 0, BRICK.White)
	brick(snowman, "SR_Deco_Snowman_Body", Vector3.new(4, 3, 4), 0, 4, 0, BRICK.White)
	brick(snowman, "SR_Deco_Snowman_Body", Vector3.new(3, 2.6, 3), 0, 7, 0, BRICK.White)
	brick(snowman, "SR_Deco_Snowman_Coal", Vector3.new(0.6, 0.6, 0.4), -0.7, 8.4, -1.6, BRICK.Black)
	brick(snowman, "SR_Deco_Snowman_Coal", Vector3.new(0.6, 0.6, 0.4), 0.7, 8.4, -1.6, BRICK.Black)
	brick(snowman, "SR_Deco_Snowman_Accent", Vector3.new(0.6, 0.6, 1.6), 0, 7.7, -2.2, BRICK.Orange)
	brick(snowman, "SR_Deco_Snowman_Accent", Vector3.new(4.4, 0.6, 1), 0, 6.4, -2.1, BRICK.Orange) -- écharpe
	brick(snowman, "SR_Deco_Snowman_Coal", Vector3.new(3.4, 0.4, 3.4), 0, 9.6, 0, BRICK.Black)
	brick(snowman, "SR_Deco_Snowman_Coal", Vector3.new(2.2, 1.6, 2.2), 0, 10, 0, BRICK.Black)
	snowman.Parent = folder

	-- Panneau : 2 poteaux derrière (+Z), planche bleue face à -Z, plaque de neige (≈ 13 de haut)
	local sign = Instance.new("Model")
	sign.Name = "SR_Deco_Sign"
	brick(sign, "SR_Deco_Sign_Posts", Vector3.new(1, 11, 1), -3.5, 0, 0.9, BRICK.Brown)
	brick(sign, "SR_Deco_Sign_Posts", Vector3.new(1, 11, 1), 3.5, 0, 0.9, BRICK.Brown)
	brick(sign, "SR_Deco_Sign_Board", Vector3.new(10, 5, 0.8), 0, 6, 0, BRICK.Blue)
	brick(sign, "SR_Deco_Sign_Snow", Vector3.new(10, 0.8, 1.6), 0, 11, 0.4, BRICK.White)
	sign.Parent = folder

	-- Père Noël : bottes, pantalon, veste rouge à ceinture, bras droit levé (salue), barbe, bonnet (≈ 13 de haut)
	local santa = Instance.new("Model")
	santa.Name = "SR_Deco_Santa"
	local red, skin, yellow = Color3.fromRGB(196, 40, 28), Color3.fromRGB(234, 184, 146), Color3.fromRGB(245, 205, 48)
	for _, x in { -0.9, 0.9 } do
		brick(santa, "SR_Deco_Santa_Boot", Vector3.new(1.4, 1, 1.8), x, 0, -0.2, BRICK.Black)
		brick(santa, "SR_Deco_Santa_Leg", Vector3.new(1.4, 2.4, 1.4), x, 1, 0, red)
	end
	brick(santa, "SR_Deco_Santa_Fur", Vector3.new(4.2, 0.5, 2.8), 0, 3.2, 0, BRICK.White)
	brick(santa, "SR_Deco_Santa_Body", Vector3.new(4, 3.6, 2.6), 0, 3.7, 0, red)
	brick(santa, "SR_Deco_Santa_Belt", Vector3.new(4.1, 0.6, 2.7), 0, 4.4, 0, BRICK.Black)
	brick(santa, "SR_Deco_Santa_Buckle", Vector3.new(1, 0.8, 0.2), 0, 4.3, -1.45, yellow)
	brick(santa, "SR_Deco_Santa_Arm", Vector3.new(1.1, 3.2, 1.2), -2.55, 4, 0, red)
	brick(santa, "SR_Deco_Santa_Glove", Vector3.new(1.1, 0.8, 1.2), -2.55, 3.2, 0, BRICK.Black)
	brick(santa, "SR_Deco_Santa_Arm", Vector3.new(1.1, 3.2, 1.2), 2.55, 6.4, 0, red) -- bras levé
	brick(santa, "SR_Deco_Santa_Glove", Vector3.new(1.1, 0.8, 1.2), 2.55, 9.6, 0, BRICK.Black)
	brick(santa, "SR_Deco_Santa_Head", Vector3.new(2.4, 2.2, 2.2), 0, 7.3, 0, skin)
	brick(santa, "SR_Deco_Santa_Beard", Vector3.new(2.6, 1.8, 0.6), 0, 6.6, -1.3, BRICK.White)
	brick(santa, "SR_Deco_Santa_Eye", Vector3.new(0.4, 0.4, 0.2), -0.5, 8.6, -1.15, BRICK.Black)
	brick(santa, "SR_Deco_Santa_Eye", Vector3.new(0.4, 0.4, 0.2), 0.5, 8.6, -1.15, BRICK.Black)
	brick(santa, "SR_Deco_Santa_Nose", Vector3.new(0.5, 0.5, 0.3), 0, 8.1, -1.25, Color3.fromRGB(255, 140, 140))
	brick(santa, "SR_Deco_Santa_Fur", Vector3.new(2.8, 0.6, 2.6), 0, 9.5, 0, BRICK.White)
	brick(santa, "SR_Deco_Santa_Hat", Vector3.new(2.2, 1.6, 2), 0, 10.1, 0, red)
	brick(santa, "SR_Deco_Santa_Hat", Vector3.new(1.2, 1, 1.2), 0.4, 11.7, 0.2, red)
	brick(santa, "SR_Deco_Santa_Fur", Vector3.new(0.8, 0.8, 0.8), 0.4, 12.7, 0.2, BRICK.White)
	santa.Parent = folder

	folder.Parent = assets
	return folder
end

local function getTemplate(name: string): Model
	local assets = ServerStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(PROPS.TemplateFolder)
	local template = folder and folder:FindFirstChild(name)
	assert(template and template:IsA("Model"), `Modèle manquant : ServerStorage.Assets.{PROPS.TemplateFolder}.{name}`)
	return template
end

-- Copie d'un modèle : pivot au centre du dessous, échelle, décor pur (aucune collision).
local function prepare(template: Model, height: number?, shadow: boolean): Model
	local model = template:Clone()
	local box, size = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
	if height then
		model:ScaleTo(height / size.Y)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = shadow
		end
	end
	return model
end

-- Point de l'axe à une distance donnée depuis le départ (prolongé avant / après).
local function frameAt(axis, distance: number): (Vector3, Vector3)
	local points, cumulative = axis.Points, axis.Cumulative
	local i = 1
	while i < #points - 1 and cumulative[i + 1] < distance do
		i += 1
	end
	local a, b = points[i], points[i + 1]
	local dir = (b - a).Unit
	return a + dir * (distance - cumulative[i]), dir
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

local function ground(position: Vector3): RaycastResult?
	return workspace:Raycast(position + Vector3.new(0, 600, 0), Vector3.new(0, -1200, 0), groundParams)
end

-- Haut des murs de la piste (rayon vers le bas sur le dossier Surface uniquement)
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include

local function wallTop(track: Model, position: Vector3): RaycastResult?
	local list = { track:FindFirstChild("Surface") :: Instance }
	local decor = workspace:FindFirstChild("Decor")
	local canyon = decor and decor:FindFirstChild(track.Name .. "Canyon")
	if canyon then
		table.insert(list, canyon) -- sommets des colonnes du canyon
	end
	wallParams.FilterDescendantsInstances = list
	return workspace:Raycast(position + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), wallParams)
end

local function makeSign(text: string): Model
	local sign = prepare(getTemplate("SR_Deco_Sign"), nil, true)
	local board: BasePart? = nil
	for _, d in sign:GetDescendants() do
		if d:IsA("BasePart") and d.Name:find("Board") then
			board = d
		end
	end
	assert(board, "SR_Deco_Sign : MeshPart *_Board introuvable")
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- face avant du modèle (-Y Blender = LookVector)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 600
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(20, 50, 90)
	stroke.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.12, 0)
	padding.PaddingBottom = UDim.new(0.12, 0)
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = board
	return sign
end

-- ── Piste en briques ──────────────────────────────────────────────────────────────────────────────
-- Les Parts de la piste (collisions, zones de détection) ne bougent pas : seul l'habillage change.
-- Retour aux meshes du lot 1 : assets/blender/glacier_kit/studio_dress_track.luau (recrée les "Visual")
-- et RestoreSurface (remet matériaux et couleurs d'origine).

local function decorPart(p: BasePart, shadow: boolean)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = shadow
end

-- Brique dans un repère local (centre de la brique), pour les habillages.
local function localBrick(model: Model, frame: CFrame, name: string, size: Vector3, offset: CFrame, color: Color3, transparency: number?, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = frame * offset
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	decorPart(p, false)
	p.Parent = model
	return p
end

local function downhillFrame(axis, part: BasePart): CFrame
	local _, _, direction = axis:Project(part.Position)
	local up = part.CFrame.UpVector
	local forward = (direction - up * direction:Dot(up)).Unit
	return CFrame.lookAt(part.Position, part.Position + forward, up)
end

local BRICK_FEATURES = {}

-- Bloc de glace : 2 briques de glace + plaque de neige, exactement le volume de la Part
function BRICK_FEATURES.IceBlock(model: Model, part: BasePart)
	local s = part.Size
	local base = part.CFrame * CFrame.new(0, -s.Y / 2, 0)
	local h1, h2, h3 = s.Y * 0.44, s.Y * 0.44, s.Y * 0.12
	localBrick(model, base, "SR_Obstacle_IceBlock", Vector3.new(s.X, h1, s.Z), CFrame.new(0, h1 / 2, 0), BRICK.Cyan, 0.1)
	localBrick(model, base, "SR_Obstacle_IceBlock", Vector3.new(s.X - 1, h2, s.Z), CFrame.new(0, h1 + h2 / 2, 0), BRICK.Blue, 0.1)
	localBrick(model, base, "SR_Obstacle_IceBlock_Snow", Vector3.new(s.X - 2, h3, s.Z - 1), CFrame.new(0, h1 + h2 + h3 / 2, 0), BRICK.White)
end

-- Rocher : « sphère » en blocs (cube + 3 barres en croix) inscrite dans la sphère de collision
function BRICK_FEATURES.Rock(model: Model, part: BasePart)
	local d = part.Size.X
	local c = part.CFrame
	local grey = Color3.fromRGB(99, 95, 98)
	localBrick(model, c, "SR_Obstacle_Rock", Vector3.new(d * 0.575, d * 0.575, d * 0.575), CFrame.new(), grey)
	localBrick(model, c, "SR_Obstacle_Rock", Vector3.new(d * 0.925, d * 0.375, d * 0.375), CFrame.new(), grey)
	localBrick(model, c, "SR_Obstacle_Rock", Vector3.new(d * 0.375, d * 0.925, d * 0.375), CFrame.new(), Color3.fromRGB(80, 77, 80))
	localBrick(model, c, "SR_Obstacle_Rock", Vector3.new(d * 0.375, d * 0.375, d * 0.925), CFrame.new(), grey)
	localBrick(model, c, "SR_Obstacle_Rock_Snow", Vector3.new(d * 0.45, d * 0.075, d * 0.45), CFrame.new(0, d * 0.5, 0), BRICK.White)
end

-- Accélérateur : plaque + 3 chevrons jaunes lumineux qui pointent vers le bas de la pente
function BRICK_FEATURES.Boost(model: Model, part: BasePart, axis)
	local s = part.Size
	local f = downhillFrame(axis, part) * CFrame.new(0, s.Y / 2, 0) -- LookVector = bas de la pente = -Z local
	localBrick(model, f, "SR_Boost_Pad_Frame", Vector3.new(s.X, 0.12, s.Z), CFrame.new(0, 0.06, 0), Color3.fromRGB(35, 35, 45))
	local yellow = Color3.fromRGB(255, 210, 63)
	local len = s.X * 0.5
	local angle = math.rad(35)
	for _, tipZ in { -s.Z * 0.3, 0, s.Z * 0.3 } do
		for _, side in { -1, 1 } do
			local dir = Vector3.new(side * math.cos(angle), 0, math.sin(angle)) -- depuis la pointe, vers l'arrière
			local center = Vector3.new(0, 0.18, tipZ - s.Z * 0.12) + dir * (len / 2)
			localBrick(model, f, "SR_Boost_Pad_Arrows", Vector3.new(len, 0.12, 1.6),
				CFrame.new(center) * CFrame.Angles(0, -side * angle, 0), yellow, 0, Enum.Material.Neon)
		end
	end
end

-- Ralentisseur : plaque de bouillasse + quelques « bulles » carrées
function BRICK_FEATURES.SlowZone(model: Model, part: BasePart, axis)
	local s = part.Size
	local f = downhillFrame(axis, part) * CFrame.new(0, s.Y / 2, 0)
	localBrick(model, f, "SR_Slow_Patch", Vector3.new(s.X, 0.12, s.Z), CFrame.new(0, 0.06, 0), Color3.fromRGB(122, 92, 122))
	local rng = Random.new(math.floor(part.Position.Z))
	for _ = 1, 6 do
		local x = rng:NextNumber(-s.X / 2 + 2, s.X / 2 - 2)
		local z = rng:NextNumber(-s.Z / 2 + 2, s.Z / 2 - 2)
		localBrick(model, f, "SR_Slow_Patch", Vector3.new(1.6, 0.12, 1.6), CFrame.new(x, 0.18, z), Color3.fromRGB(92, 66, 96))
	end
end

-- Remplace l'habillage ("Visual") de chaque élément de piste par sa version en briques.
function TrackDecorBuilder.DressTrackBricks(track: Model): number
	local axis = TrackMath.fromFolder(track:FindFirstChild("Path") :: Instance)
	local count = 0
	for _, part in (track:FindFirstChild("Features") :: Instance):GetChildren() do
		local build = if part:IsA("BasePart") then BRICK_FEATURES[part.Name] else nil
		if not build then
			continue
		end
		local old = part:FindFirstChild("Visual")
		if old then
			old:Destroy()
		end
		local visual = Instance.new("Model")
		visual.Name = "Visual"
		build(visual, part, axis)
		visual.Parent = part
		part.Transparency = 1
		count += 1
	end
	return count
end

-- Sol et murs : plastique aux couleurs franches. Matériau/couleur d'origine gardés en attributs.
local SURFACE_STYLE = {
	Slope = { Color = BRICK.White, Material = Enum.Material.Plastic },
	StartPlatform = { Color = BRICK.White, Material = Enum.Material.Plastic },
	Runout = { Color = BRICK.White, Material = Enum.Material.Plastic },
	Wall = { Color = BRICK.Blue, Material = Enum.Material.Plastic, Transparency = 0 },
	FinishLine = { Color = Color3.fromRGB(196, 40, 28), Material = Enum.Material.Neon },
}

local function surfaceStyle(name: string)
	if name:find("Wall") or name:find("Funnel") then
		return SURFACE_STYLE.Wall
	end
	for key, style in SURFACE_STYLE do
		if name:find(key) then
			return style
		end
	end
	return nil
end

function TrackDecorBuilder.StyleSurfaceBricks(track: Model): number
	local count = 0
	for _, p in (track:FindFirstChild("Surface") :: Instance):GetChildren() do
		local style = if p:IsA("BasePart") then surfaceStyle(p.Name) else nil
		if style then
			if p:GetAttribute("OrigMaterial") == nil then
				p:SetAttribute("OrigMaterial", p.Material.Name)
				p:SetAttribute("OrigColor", p.Color)
				p:SetAttribute("OrigTransparency", p.Transparency)
			end
			p.Material = style.Material
			p.Color = style.Color
			if style.Transparency then
				p.Transparency = style.Transparency
			end
			count += 1
		end
	end
	return count
end

-- ── Canyon en blocs et sol en damier ────────────────────────────────────────────────────
-- La piste court au fond d'un canyon : chaque mur devient une rangée de colonnes de roche de hauteurs
-- irrégulières, coiffées de neige qui déborde vers la piste. Le sol reçoit un damier.
-- Tout est HABILLAGE (aucune collision) : les murs d'origine restent la collision (rendus invisibles).
-- Résultat : Workspace.Decor.<piste>Canyon (remplacé à chaque appel). Retour : détruire ce dossier
-- et remettre la Transparency des murs (RestoreSurface).
local CANYON = {
	Column = 8, -- largeur d'une colonne le long du mur
	Depth = 6, -- épaisseur vers l'extérieur
	Jitter = { 0, 2, 4, 6 }, -- hauteur ajoutée au hasard (bord irrégulier)
	Cap = 2, -- épaisseur de la neige au sommet
	Tile = 10, -- côté d'une case du damier
	Below = 20, -- les colonnes descendent sous le sol de la piste (aucun vide visible)
	-- Gradins vers l'extérieur : un mur bas au bord de la piste, puis des murs plus larges et plus hauts.
	-- Height = hauteur au-dessus du sol de la piste (au hasard pour un bord irrégulier).
	Tiers = {
		{ Depth = 6, Height = { 14, 16, 18 }, Column = 8, Bands = true, Icicles = true, Details = true,
			Stone = { Color3.fromRGB(96, 118, 150), Color3.fromRGB(112, 136, 168) } },
		{ Depth = 10, Height = { 26, 30, 34 }, Column = 16, Bands = true, Icicles = false, Details = true,
			Stone = { Color3.fromRGB(120, 142, 174), Color3.fromRGB(134, 156, 188) } },
		{ Depth = 12, Height = { 40, 46, 52 }, Column = 16, Bands = false, Icicles = false, Details = false,
			Stone = { Color3.fromRGB(150, 170, 200), Color3.fromRGB(164, 184, 212) } },
	},
	Stone = { Color3.fromRGB(96, 118, 150), Color3.fromRGB(112, 136, 168) },
	StoneBase = Color3.fromRGB(78, 96, 126),
	Band = 8, -- hauteur d'un bloc de paroi
	IcicleChance = 0.35, -- part des colonnes avec des stalactites
	CrestDetail = 0.4, -- part des colonnes avec un caillou / tas de neige sur la crête
	Snow = Color3.fromRGB(242, 248, 255),
	TileDark = Color3.fromRGB(196, 224, 247),
}

-- Texture « Lego » : tenons (SurfaceType.Studs) sur le dessus, et sur les côtés pour les parois.
-- Matière Plastic : c'est celle qui affiche le mieux les tenons.
local function studs(part: BasePart, sides: boolean)
	part.Material = Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Studs
	if sides then
		part.FrontSurface = Enum.SurfaceType.Studs
		part.BackSurface = Enum.SurfaceType.Studs
		part.LeftSurface = Enum.SurfaceType.Studs
		part.RightSurface = Enum.SurfaceType.Studs
	end
end

-- Paroi en gradins (même style que le canyon) le long d'une ligne droite, pour d'autres zones (base…).
-- frame : position = pied de la face intérieure, au milieu ; RightVector = vers l'extérieur ;
-- la paroi s'étend sur `length` studs le long de l'axe Z du repère.
local function buildTierWall(model: Model, frame: CFrame, length: number, rng: Random): number
	local columns = 0
	local offset = 0
	for _, tier in CANYON.Tiers do
		local n = math.max(1, math.round(length / tier.Column))
		local w = length / n
		for i = 0, n - 1 do
			local t = -length / 2 + (i + 0.5) * w
			local h = tier.Height[rng:NextInteger(1, #tier.Height)]
			local x = offset + tier.Depth / 2
			local y, k = -CANYON.Below, 0
			while y < h - 0.01 do
				local bh = if k == 0 then math.min(CANYON.Below + CANYON.Band, h - y) else math.min(CANYON.Band, h - y)
				if not tier.Bands then
					bh = h - y
				end
				local shade = if k == 0 and tier.Bands then CANYON.StoneBase else tier.Stone[(i + k) % 2 + 1]
				local rock = localBrick(model, frame, "SR_Canyon_Rock", Vector3.new(tier.Depth, bh, w),
					CFrame.new(x, y + bh / 2, t), shade)
				rock.CastShadow = true
				studs(rock, true)
				y += bh
				k += 1
			end
			local cap = localBrick(model, frame, "SR_Canyon_Snow", Vector3.new(tier.Depth + 1, CANYON.Cap, w),
				CFrame.new(x - 0.5, h + CANYON.Cap / 2, t), CANYON.Snow)
			studs(cap, true)
			columns += 1
		end
		offset += tier.Depth
	end
	return columns
end

function TrackDecorBuilder.BuildCanyon(track: Model): { [string]: number }
	local axis = TrackMath.fromFolder(track:FindFirstChild("Path") :: Instance)
	local root = workspace:FindFirstChild("Decor") or Instance.new("Folder")
	root.Name = "Decor"
	root.Parent = workspace
	local old = root:FindFirstChild(track.Name .. "Canyon")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = track.Name .. "Canyon"
	local rng = Random.new(PROPS.Seed)
	local counts = { Columns = 0, Tiles = 0 }

	for _, p in (track:FindFirstChild("Surface") :: Instance):GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local s = p.Size
		local model = Instance.new("Model")
		model.Name = p.Name
		if (p.Name:find("Wall") or p.Name:find("Funnel")) and not p:GetAttribute("Unused") then
			local alongZ = s.Z >= s.X
			local length = if alongZ then s.Z else s.X
			local thick = if alongZ then s.X else s.Z
			-- côté intérieur = vers le point de l'axe le plus proche
			local _, _, _, closest = axis:Project(p.Position)
			local rel = p.CFrame:PointToObjectSpace(closest)
			local sign = if (if alongZ then rel.X else rel.Z) >= 0 then 1 else -1
			local inner = sign * thick / 2
			local foot = -s.Y / 2 -- pied du mur (niveau du sol de la piste)
			local offset = 0 -- distance déjà occupée vers l'extérieur par les gradins précédents
			for ti, tier in CANYON.Tiers do
				local n = math.max(1, math.round(length / tier.Column))
				local w = length / n
				for i = 0, n - 1 do
					local t = -length / 2 + (i + 0.5) * w
					local h = tier.Height[rng:NextInteger(1, #tier.Height)] -- hauteur au-dessus du sol de la piste
					local c = inner - sign * (offset + tier.Depth / 2)
					local function at(x: number, y: number, z: number): Vector3
						return if alongZ then Vector3.new(x, y, z) else Vector3.new(z, y, x)
					end
					local function dims(d: number, y: number, l: number): Vector3
						return if alongZ then Vector3.new(d, y, l) else Vector3.new(l, y, d)
					end
					-- colonne : blocs de Band studs en damier ; le premier descend sous le sol (aucun vide visible)
					local y, k = -CANYON.Below, 0
					while y < h - 0.01 do
						local bh = if k == 0 then math.min(CANYON.Below + CANYON.Band, h - y) else math.min(CANYON.Band, h - y)
						if not tier.Bands then
							bh = h - y -- gradins lointains : un seul bloc
						end
						local shade = if k == 0 and tier.Bands then CANYON.StoneBase else tier.Stone[(i + k) % 2 + 1]
						local rock = localBrick(model, p.CFrame, "SR_Canyon_Rock", dims(tier.Depth, bh, w),
							CFrame.new(at(c, foot + y + bh / 2, t)), shade)
						rock.CastShadow = true
						studs(rock, true)
						rock.CanQuery = true -- pour poser panneaux, arbres et Pères Noël dessus (toujours sans collision)
						y += bh
						k += 1
					end
					-- neige du sommet, qui déborde d'1 stud vers la piste
					local cc = c + sign * 0.5
					local cap = localBrick(model, p.CFrame, "SR_Canyon_Snow", dims(tier.Depth + 1, CANYON.Cap, w),
						CFrame.new(at(cc, foot + h + CANYON.Cap / 2, t)), CANYON.Snow)
					studs(cap, true)
					cap.CanQuery = true
					-- stalactites sous le rebord (premier gradin seulement, au-dessus de la boule)
					if tier.Icicles and rng:NextNumber() < CANYON.IcicleChance then
						for _ = 1, rng:NextInteger(1, 2) do
							local len = rng:NextNumber(1.5, 3.5)
							local off = rng:NextNumber(-w / 2 + 0.6, w / 2 - 0.6)
							local ix = c + sign * (tier.Depth / 2 + 0.5)
							localBrick(model, p.CFrame, "SR_Canyon_Icicle", Vector3.new(0.6, len, 0.6),
								CFrame.new(at(ix, foot + h - len / 2, t + off)), BRICK.Cyan, 0.2)
						end
					end
					-- petits détails sur la crête : tas de neige ou caillou
					local roll = rng:NextNumber()
					if tier.Details and roll < CANYON.CrestDetail then
						local pebble = roll < CANYON.CrestDetail / 2
						local dsize = if pebble then Vector3.new(1.4, 0.9, 1.2) else Vector3.new(2.4, 1.2, 2)
						local dx = c - sign * rng:NextNumber(0, tier.Depth / 2 - 1)
						local off = rng:NextNumber(-w / 2 + 1.5, w / 2 - 1.5)
						localBrick(model, p.CFrame, if pebble then "SR_Canyon_Pebble" else "SR_Canyon_SnowLump", dsize,
							CFrame.new(at(dx, foot + h + CANYON.Cap + dsize.Y / 2, t + off)),
							if pebble then Color3.fromRGB(128, 132, 140) else CANYON.Snow)
					end
					counts.Columns += 1
				end
				offset += tier.Depth
				local _ = ti
			end
			p.Transparency = 1
		elseif p.Name:find("Slope") or p.Name == "StartPlatform" or p.Name == "Runout" then
			local nx = math.max(1, math.round(s.X / CANYON.Tile))
			local nz = math.max(1, math.round(s.Z / CANYON.Tile))
			local tw, tl = s.X / nx, s.Z / nz
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					if (i + j) % 2 == 0 then
						local tile = localBrick(model, p.CFrame, "SR_Floor_Tile", Vector3.new(tw, 0.1, tl),
							CFrame.new(-s.X / 2 + (i + 0.5) * tw, s.Y / 2 + 0.05, -s.Z / 2 + (j + 0.5) * tl), CANYON.TileDark)
						studs(tile, false)
						counts.Tiles += 1
					end
				end
			end
			p.Color = Color3.fromRGB(250, 252, 255)
			-- tenons sur le dessus ; le frottement ne change pas (CustomPhysicalProperties fixées sur la piste)
			studs(p, false)
		else
			continue
		end
		model.Parent = folder
	end
	folder.Parent = root
	return counts
end

-- Boule ronde : vraie sphère blanche + 4 petits cubes cyan (on voit qu'elle roule). Diamètre 1,
-- mis à l'échelle par SnowballService.
function TrackDecorBuilder.BuildRoundSnowball(): Model
	local folder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Snowballs")
	local old = folder:FindFirstChild("SR_Snowball_Round")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "SR_Snowball_Round"
	local o = CFrame.new()
	local ball = localBrick(model, o, "SR_Snowball_Base", Vector3.one, o, Color3.fromRGB(250, 252, 255))
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.SmoothPlastic
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		localBrick(model, o, "SR_Snowball_Crystals", Vector3.one * 0.2, CFrame.new(dir * 0.41), BRICK.Cyan)
	end
	model.Parent = folder
	return model
end

-- Élargit la piste (piste droite le long de son axe) : sol et ligne d'arrivée à 2 × halfWidth, murs
-- décalés à ±(halfWidth + 1), aire d'arrivée et mur du fond suivent. Les raccords de départ (StartFunnel)
-- deviennent inutiles quand la piste a la largeur de la plateforme : ils sont désactivés (gardés,
-- attribut Unused). Les géométries d'origine sont gardées en attributs Base* (relançable sans cumul).
function TrackDecorBuilder.WidenTrack(track: Model, halfWidth: number): number
	local axis = TrackMath.fromFolder(track:FindFirstChild("Path") :: Instance)
	local count = 0
	local runoutHalf = halfWidth + 2
	for _, p in (track:FindFirstChild("Surface") :: Instance):GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p:GetAttribute("BaseSize") == nil then
			p:SetAttribute("BaseSize", p.Size)
			p:SetAttribute("BaseCFrame", p.CFrame)
		end
		local baseCF: CFrame = p:GetAttribute("BaseCFrame")
		local _, lateral, direction = axis:Project(baseCF.Position)
		local rightVec = TrackMath.RightOf(direction)
		local function shiftTo(target: number)
			local sign = if lateral >= 0 then 1 else -1
			local delta = sign * target - lateral
			p.CFrame = baseCF + rightVec * delta
			-- murs montés (RaiseWalls) : leur position d'origine suit le même décalage
			local orig = p:GetAttribute("OrigCFrame")
			if orig ~= nil then
				if p:GetAttribute("BaseOrigCFrame") == nil then
					p:SetAttribute("BaseOrigCFrame", orig)
				end
				local bo: CFrame = p:GetAttribute("BaseOrigCFrame")
				p:SetAttribute("OrigCFrame", bo + rightVec * delta)
			end
		end
		if p.Name:find("Slope") or p.Name == "FinishLine" then
			p.Size = Vector3.new(halfWidth * 2, p.Size.Y, p.Size.Z)
		elseif p.Name == "Runout" or p.Name == "EndWall" then
			p.Size = Vector3.new(runoutHalf * 2, p.Size.Y, p.Size.Z)
			-- mur du bout monté (RaiseWalls) : sa taille d'origine prend la nouvelle largeur
			local origSize = p:GetAttribute("OrigSize")
			if origSize ~= nil then
				p:SetAttribute("OrigSize", Vector3.new(runoutHalf * 2, origSize.Y, origSize.Z))
			end
		elseif p.Name == "Wall" then
			shiftTo(halfWidth + 1)
		elseif p.Name == "RunoutWall" then
			shiftTo(runoutHalf + 1)
		elseif p.Name == "StartFunnel" then
			local unused = halfWidth * 2 >= 60
			p:SetAttribute("Unused", unused)
			p.CanCollide = not unused
			p.CanQuery = not unused
			p.Transparency = if unused then 1 else 0
		else
			continue
		end
		count += 1
	end
	track:SetAttribute("HalfWidth", halfWidth)
	return count
end

-- Murs hauts (style « couloir », décor très simple) : le bas des murs ne bouge pas, ils montent.
-- Taille et position d'origine gardées en attributs (OrigSize, OrigCFrame) : relançable sans cumul.
function TrackDecorBuilder.RaiseWalls(track: Model, height: number): number
	local count = 0
	for _, p in (track:FindFirstChild("Surface") :: Instance):GetChildren() do
		if p:IsA("BasePart") and (p.Name:find("Wall") or p.Name:find("Funnel")) then
			if p:GetAttribute("OrigSize") == nil then
				p:SetAttribute("OrigSize", p.Size)
				p:SetAttribute("OrigCFrame", p.CFrame)
			end
			local size: Vector3 = p:GetAttribute("OrigSize")
			local cf: CFrame = p:GetAttribute("OrigCFrame")
			local h = math.max(height, size.Y)
			p.Size = Vector3.new(size.X, h, size.Z)
			p.CFrame = cf * CFrame.new(0, (h - size.Y) / 2, 0)
			count += 1
		end
	end
	return count
end

function TrackDecorBuilder.RestoreSurface(track: Model)
	for _, p in (track:FindFirstChild("Surface") :: Instance):GetChildren() do
		local mat = p:GetAttribute("OrigMaterial")
		if mat and p:IsA("BasePart") then
			p.Material = (Enum.Material :: any)[mat]
			p.Color = p:GetAttribute("OrigColor")
			p.Transparency = p:GetAttribute("OrigTransparency")
		end
		local size = p:GetAttribute("OrigSize")
		if size and p:IsA("BasePart") then
			p.Size = size
			p.CFrame = p:GetAttribute("OrigCFrame")
		end
	end
end

-- Boule en briques : cube + 3 barres en croix (repère de diamètre 1, mis à l'échelle par SnowballService),
-- inscrite dans la sphère (dépasse de 0,04 au plus). La barre bleue montre que la boule roule.
function TrackDecorBuilder.BuildBrickSnowball(): Model
	local folder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Snowballs")
	local old = folder:FindFirstChild("SR_Snowball_Brick")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "SR_Snowball_Brick"
	local o = CFrame.new()
	localBrick(model, o, "SR_Snowball_Base", Vector3.new(0.571, 0.571, 0.571), o, BRICK.White)
	localBrick(model, o, "SR_Snowball_Base", Vector3.new(0.971, 0.343, 0.343), o, BRICK.White)
	localBrick(model, o, "SR_Snowball_Base", Vector3.new(0.343, 0.971, 0.343), o, BRICK.White)
	localBrick(model, o, "SR_Snowball_Crystals", Vector3.new(0.343, 0.343, 0.971), o, BRICK.Cyan)
	model.Parent = folder
	return model
end

function TrackDecorBuilder.BuildProps(track: Model): { [string]: number }
	local axis = TrackMath.fromFolder(track:FindFirstChild("Path") :: Instance)
	local finish = (track:GetAttribute("FinishDistance") :: number?) or axis.Length
	local rng = Random.new(PROPS.Seed)

	local root = workspace:FindFirstChild("Decor") or Instance.new("Folder")
	root.Name = "Decor"
	root.Parent = workspace
	local old = root:FindFirstChild(track.Name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = track.Name

	local tree, crystal, snowman = getTemplate("SR_Deco_Tree"), getTemplate("SR_Deco_Crystal"), getTemplate("SR_Deco_Snowman")
	local counts = { Trees = 0, Crystals = 0, Snowmen = 0, Signs = 0, Santas = 0, Gifts = 0, Canes = 0 }

	-- Objets dispersés des deux côtés, du sommet de départ jusqu'après l'arrivée
	for _, side in { -1, 1 } do
		local distance = -40.0
		while PROPS.Scatter and distance < axis.Length + 100 do
			distance += rng:NextNumber(PROPS.Step[1], PROPS.Step[2])
			local center, dir = frameAt(axis, distance)
			local right = TrackMath.RightOf(dir)
			local lateral = PROPS.Near + (PROPS.Far - PROPS.Near) * rng:NextNumber() ^ 2 -- plus dense près de la piste
			local hit = ground(center + right * side * lateral)
			if not hit or hit.Normal.Y < PROPS.MinNormalY then
				continue
			end
			local roll = rng:NextNumber()
			local model: Model
			if lateral < 70 and roll < PROPS.SnowmanChance then
				model = prepare(snowman, nil, false)
				-- regarde vers la piste
				model:PivotTo(CFrame.lookAt(hit.Position, hit.Position - right * side * 10 + Vector3.new(0, 0, 0)))
				counts.Snowmen += 1
			elseif roll < PROPS.SnowmanChance + PROPS.CrystalChance then
				local h = rng:NextNumber(PROPS.CrystalHeights[1], PROPS.CrystalHeights[2])
				model = prepare(crystal, h, false)
				model:PivotTo(CFrame.new(hit.Position - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
				counts.Crystals += 1
			else
				local h = PROPS.TreeHeights[rng:NextInteger(1, #PROPS.TreeHeights)] * rng:NextNumber(0.9, 1.1)
				model = prepare(tree, h, h >= 20)
				model:PivotTo(CFrame.new(hit.Position - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
				counts.Trees += 1
			end
			model.Parent = folder
		end
	end

	-- Panneaux de distance (tous les 100 m), en alternant les côtés, tournés vers les joueurs qui arrivent
	local studsPerSign = PROPS.SignEvery / RunConfig.StudsToMeters
	local signSpots: { Vector3 } = {} -- pas d'arbre collé à un panneau
	local function placeSign(text: string, distance: number, side: number)
		local center, dir = frameAt(axis, distance)
		local right = TrackMath.RightOf(dir)
		local hit = wallTop(track, center + right * side * PROPS.SignBoardLateral)
		if not hit then
			return
		end
		table.insert(signSpots, hit.Position)
		local flatDir = (dir * Vector3.new(1, 0, 1)).Unit
		local sign = makeSign(text)
		sign:PivotTo(CFrame.lookAt(hit.Position, hit.Position - flatDir))
		sign.Parent = folder
		counts.Signs += 1
	end
	local index = 1
	while index * studsPerSign < finish - 20 do
		placeSign(`{index * PROPS.SignEvery} m`, index * studsPerSign, if index % 2 == 0 then -1 else 1)
		index += 1
	end
	placeSign("FINISH", finish, 1)
	placeSign("FINISH", finish, -1)

	-- Arbres en cubes au bord du canyon (sur les murs), côtés alternés
	local d = 20.0
	local flip = 1
	while d < finish do
		local center, dir = frameAt(axis, d)
		local right = TrackMath.RightOf(dir)
		local hit = wallTop(track, center + right * flip * (PROPS.SignLateral + 8)) -- 2e gradin
		if hit then
			for _, spot in signSpots do
				if (spot - hit.Position).Magnitude < 12 then
					hit = nil
					break
				end
			end
		end
		if hit then
			local h = rng:NextNumber(9, 15)
			local model = prepare(getTemplate("SR_Deco_TreeCube"), h, true)
			model:PivotTo(CFrame.new(hit.Position) * CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0))
			model.Parent = folder
			counts.Trees += 1
		end
		-- un sucre d'orge sur l'autre bord, une fois sur deux
		if rng:NextNumber() < 0.5 then
			local ch = wallTop(track, center - right * flip * (PROPS.SignLateral + 1))
			if ch then
				local caneModel = prepare(getTemplate("SR_Deco_CandyCane"), nil, false)
				caneModel:PivotTo(CFrame.new(ch.Position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
				caneModel.Parent = folder
				counts.Canes += 1
			end
		end
		flip = -flip
		d += rng:NextNumber(30, 50)
	end

	-- Pères Noël debout sur les murs, entre les panneaux, tournés vers les joueurs qui arrivent
	local santaTemplate = getTemplate("SR_Deco_Santa")
	local studsPerSanta = PROPS.SantaEvery / RunConfig.StudsToMeters
	local s = 1
	while (s - 0.5) * studsPerSanta < finish - 20 do
		local distance = (s - 0.5) * studsPerSanta
		local center, dir = frameAt(axis, distance)
		local right = TrackMath.RightOf(dir)
		local side = if s % 2 == 0 then 1 else -1
		local hit = wallTop(track, center + right * side * PROPS.SignLateral)
		if hit then
			local santa = prepare(santaTemplate, nil, true)
			local flatDir = (dir * Vector3.new(1, 0, 1)).Unit
			santa:PivotTo(CFrame.lookAt(hit.Position, hit.Position - flatDir))
			santa.Parent = folder
			counts.Santas += 1
			-- deux cadeaux à ses pieds, sur la crête
			for g, along in { -4, 4 } do
				local gh = wallTop(track, center + right * side * PROPS.SignLateral + dir * along)
				if gh then
					local box = prepare(getTemplate("SR_Deco_Gift"), nil, true)
					local colors = { Color3.fromRGB(40, 127, 71), Color3.fromRGB(13, 105, 172), Color3.fromRGB(196, 40, 28) }
					local body = box:FindFirstChild("SR_Deco_Gift_Box") :: BasePart
					body.Color = colors[(s + g) % #colors + 1]
					box:PivotTo(CFrame.new(gh.Position) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0))
					box.Parent = folder
					counts.Gifts += 1
				end
			end
		end
		s += 1
	end

	folder.Parent = root
	return counts
end

-- Outils partagés avec les autres constructeurs (Builders/BaseBuilder).
TrackDecorBuilder.Shared = {
	BRICK = BRICK,
	CANYON = CANYON,
	localBrick = localBrick,
	studs = studs,
	getTemplate = getTemplate,
	prepare = prepare,
	buildTierWall = buildTierWall,
}

return TrackDecorBuilder
