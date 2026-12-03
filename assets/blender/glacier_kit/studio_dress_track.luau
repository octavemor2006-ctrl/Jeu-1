--!strict
-- Snowball Rush — habille la piste Glacier avec les meshes du lot 1 (mode Édition, barre de commande Studio).
--
-- Prérequis : les 4 modèles importés (voir README.md) rangés dans ServerStorage.Assets.Track :
--   SR_Obstacle_IceBlock, SR_Obstacle_Rock, SR_Boost_Pad, SR_Slow_Patch
--
-- Ce que fait le script :
--   * pour chaque Part de Workspace.Tracks.Glacier.Features (IceBlock, Rock, Boost, SlowZone),
--     place une copie du mesh correspondant, à la taille et dans le sens de la Part ;
--   * le mesh est un HABILLAGE : ancré, sans collision, ni requête, ni contact ;
--   * la Part d'origine reste la collision / zone de détection : elle est seulement rendue invisible
--     (Transparency = 1). Rien n'est supprimé.
--   * relancer le script remplace les habillages précédents (enfants nommés "Visual").
-- Annulable avec Ctrl+Z.
--
-- Hypothèse vérifiée sur la piste du prototype : chaque Part est alignée sur la pente
-- (X = largeur, Y = haut, Z = longueur de la piste).

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local TrackMath = require(ReplicatedStorage.Shared.Modules.TrackMath)

local assets = ServerStorage:FindFirstChild("Assets")
local templates = assets and assets:FindFirstChild("Track")
assert(templates, "Ranger d'abord les modèles importés dans ServerStorage.Assets.Track")

local track = workspace.Tracks.Glacier
local axis = TrackMath.fromFolder(track.Path)

-- Nom de la Part de la piste → modèle + façon de le poser
local RULES = {
	IceBlock = { Template = "SR_Obstacle_IceBlock", Mode = "Base" }, -- posé au sol de la Part
	Rock = { Template = "SR_Obstacle_Rock", Mode = "Center" }, -- centré, mis à l'échelle de la sphère
	Boost = { Template = "SR_Boost_Pad", Mode = "Flat" }, -- mesh 1×1 étiré à la taille de la Part
	SlowZone = { Template = "SR_Slow_Patch", Mode = "Flat" },
}

local function makeVisual(meshPart: BasePart)
	meshPart.Anchored = true
	meshPart.CanCollide = false
	meshPart.CanQuery = false
	meshPart.CanTouch = false
	meshPart.Massless = true
	meshPart.CastShadow = false
end

-- Repère de la Part, orienté pour que le LookVector pointe vers le bas de la pente
-- (les chevrons de l'accélérateur doivent indiquer le sens de la course).
local function downhillFrame(part: BasePart): CFrame
	local _, _, direction = axis:Project(part.Position)
	local up = part.CFrame.UpVector
	local forward = (direction - up * direction:Dot(up)).Unit
	return CFrame.lookAt(part.Position, part.Position + forward, up)
end

local recording = ChangeHistoryService:TryBeginRecording("Habillage piste Glacier")
local count = 0

for _, part in track.Features:GetChildren() do
	local rule = if part:IsA("BasePart") then RULES[part.Name] else nil
	if not rule then
		continue
	end
	local template = templates:FindFirstChild(rule.Template)
	if not template or not template:IsA("Model") then
		warn("Modèle manquant : ServerStorage.Assets.Track." .. rule.Template)
		continue
	end
	local old = part:FindFirstChild("Visual")
	if old then
		old:Destroy()
	end

	local visual = template:Clone()
	visual.Name = "Visual"
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			makeVisual(d)
		end
	end

	-- On ne dépend pas du pivot choisi par l'importeur : on repart de la boîte englobante.
	local box, boxSize = visual:GetBoundingBox()
	visual.WorldPivot = CFrame.new(box.Position)

	if rule.Mode == "Base" then
		-- pivot au centre du dessous du mesh → centre du dessous de la Part
		visual.WorldPivot = CFrame.new(box.Position - Vector3.new(0, boxSize.Y / 2, 0))
		visual:PivotTo(part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0))
	elseif rule.Mode == "Center" then
		visual:ScaleTo(part.Size.X / math.max(boxSize.X, boxSize.Z))
		visual:PivotTo(part.CFrame)
	else
		-- Flat : étirer X (largeur) et Z (longueur) ; Y × 10 pour un relief de 0,1 à 0,2 stud.
		local pivot = visual:GetPivot()
		local scale = Vector3.new(part.Size.X / boxSize.X, 10, part.Size.Z / boxSize.Z)
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") then
				local offset = pivot:PointToObjectSpace(d.Position)
				d.Size *= scale
				d.Position = pivot:PointToWorldSpace(offset * scale)
			end
		end
		-- posé sur le dessus de la Part (la Part fait 0,2 stud d'épaisseur)
		visual.WorldPivot = pivot * CFrame.new(0, -boxSize.Y * 10 / 2, 0)
		-- Les chevrons du mesh v1 pointent vers +Z (arrière) : demi-tour pour qu'ils indiquent le bas de la pente.
		visual:PivotTo(downhillFrame(part) * CFrame.new(0, part.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0))
	end

	visual.Parent = part
	part.Transparency = 1
	count += 1
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(string.format("[Habillage] %d éléments habillés", count))
