-- ObstacleService : comptage des obstacles touchés, calculé côté serveur.
--
-- Règle de jeu : la boule BRISE l'obstacle et perd une part de sa vitesse
-- (SnowballConfig.ObstacleSpeedLoss, ou l'attribut "SpeedLoss" de l'obstacle).
-- Le bris et la perte de vitesse sont appliqués par le client propriétaire de la boule
-- (SnowballController) ; le serveur borne la vitesse (RunSessionService).
-- Ici, on compte les obstacles touchés, en balayant le trajet de la boule entre deux
-- images serveur (sinon un obstacle peut être « sauté » à grande vitesse).
-- Les murs restent des collisions physiques normales.
-- Chaque choc est annoncé à TOUS les joueurs (remote ObstacleHit) pour l'effet de bris.
--
-- API :
--   ObstacleService:CheckHits(player, trackId, hitSet, fromPosition, toPosition, distance, ballRadius)
--     -> { { Part, SpeedLoss } }  nouveaux chocs
--   ObstacleService:GetSpeedLoss(part) -> 0..1
--   ObstacleService:GetGap(part, fromPosition, toPosition, ballRadius) -> distance centre de la boule / obstacle
--     (0 = le centre est passé dans l'obstacle ; sert à distinguer un choc franc d'un frôlement)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrackMath = require(ReplicatedStorage.Shared.Modules.TrackMath)
local SnowballConfig = require(ReplicatedStorage.Shared.Config.SnowballConfig)
local Remotes = require(ReplicatedStorage.Shared.Modules.Remotes)

local ObstacleService = {}

local SEARCH_WINDOW = 30 -- studs le long de la piste autour de la boule
local CONTACT_MARGIN = 0.75

local TrackService
local hitRemote: RemoteEvent
local obstaclesByTrack: { [string]: { { Part: BasePart, Distance: number } } } = {}

function ObstacleService:Init(services)
	TrackService = services.TrackService
	hitRemote = Remotes.Get("ObstacleHit") :: RemoteEvent
end

function ObstacleService:GetGap(part: BasePart, fromPosition: Vector3, toPosition: Vector3, ballRadius: number): number
	return TrackMath.SweepGap(part, fromPosition, toPosition, ballRadius)
end

function ObstacleService:GetSpeedLoss(part: BasePart): number
	local value = part:GetAttribute("SpeedLoss")
	return math.clamp(if type(value) == "number" then value else SnowballConfig.ObstacleSpeedLoss, 0, 1)
end

function ObstacleService:Start()
	for id, track in TrackService:GetAll() do
		local list = {}
		for _, part in track.Features:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("Kind") == "Obstacle" then
				local distance = part:GetAttribute("Distance") or track.Axis:Project(part.Position)
				table.insert(list, { Part = part, Distance = distance })
			end
		end
		obstaclesByTrack[id] = list
	end
end

function ObstacleService:CheckHits(
	player: Player,
	trackId: string,
	hitSet: { [BasePart]: boolean },
	fromPosition: Vector3,
	toPosition: Vector3,
	distance: number,
	ballRadius: number
)
	local hits = {}
	local list = obstaclesByTrack[trackId]
	if not list then
		return hits
	end
	for _, obstacle in list do
		if not hitSet[obstacle.Part] and math.abs(obstacle.Distance - distance) < SEARCH_WINDOW then
			local gap = TrackMath.SweepGap(obstacle.Part, fromPosition, toPosition, ballRadius)
			if gap <= ballRadius + CONTACT_MARGIN then
				hitSet[obstacle.Part] = true
				table.insert(hits, {
					Part = obstacle.Part,
					SpeedLoss = self:GetSpeedLoss(obstacle.Part),
				})
				hitRemote:FireAllClients(obstacle.Part, player.UserId)
			end
		end
	end
	return hits
end

return ObstacleService
