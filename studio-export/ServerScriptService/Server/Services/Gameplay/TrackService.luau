-- TrackService : lit les pistes construites dans Workspace.Tracks et expose leur géométrie.
--
-- Une piste = un Model dans Workspace.Tracks contenant :
--   Path      (Folder) Parts P01, P02... : l'axe de la piste (mesure de distance)
--   Surface   (Folder) sol, murs
--   Features  (Folder) obstacles / boosts / ralentisseurs (attribut Kind)
--   BallSpawn (Part)   point de départ de la boule (sur la surface)
--   Spectator (Part)   où le personnage attend pendant la course
--   Attributs : FinishDistance (studs), DisplayName, HalfWidth (demi-largeur du sol, studs)
--
-- API :
--   TrackService:Get(id) -> track?   { Id, Model, Axis, BallSpawn, Spectator, Features, FinishDistance, HalfWidth }
--   TrackService:GetAll() -> { [id]: track }
--   TrackService:GetHubCFrame() -> CFrame

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrackMath = require(ReplicatedStorage.Shared.Modules.TrackMath)

local TrackService = {}

local tracks = {}

function TrackService:Init()
	local folder = workspace:WaitForChild("Tracks", 10)
	assert(folder, "[TrackService] Workspace.Tracks introuvable")
	for _, model in folder:GetChildren() do
		local path = model:FindFirstChild("Path")
		local ballSpawn = model:FindFirstChild("BallSpawn")
		local spectator = model:FindFirstChild("Spectator")
		local features = model:FindFirstChild("Features")
		if not (path and ballSpawn and spectator and features) then
			warn(`[TrackService] piste {model.Name} incomplète, ignorée`)
			continue
		end
		local axis = TrackMath.fromFolder(path)
		tracks[model.Name] = {
			Id = model.Name,
			Model = model,
			Axis = axis,
			BallSpawn = ballSpawn.CFrame,
			Spectator = spectator.CFrame,
			Features = features,
			FinishDistance = model:GetAttribute("FinishDistance") or axis.Length,
			HalfWidth = model:GetAttribute("HalfWidth") or 22,
		}
	end
end

function TrackService:Get(id: string)
	return tracks[id]
end

function TrackService:GetAll()
	return tracks
end

function TrackService:GetHubCFrame(): CFrame
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	return if spawn then spawn.CFrame + Vector3.new(0, 4, 0) else CFrame.new(0, 10, 0)
end

return TrackService
