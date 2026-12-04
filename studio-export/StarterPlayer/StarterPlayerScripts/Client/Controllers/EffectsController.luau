-- EffectsController : effets visuels purement décoratifs (aucune influence sur le jeu).
--
--   EffectsController:ObstacleBurst(part)   éclats + neige à l'endroit d'un obstacle brisé
--   Neige qui tombe : un seul émetteur (boîte au-dessus de la caméra) qui suit la caméra.
--
-- Bris d'obstacle :
--   * le propriétaire de la boule appelle ObstacleBurst lui-même (SnowballController), sans attendre le serveur ;
--   * les AUTRES joueurs reçoivent le remote ObstacleHit du serveur. Pour eux l'obstacle ne disparaît pas
--     (la piste est partagée : il doit rester solide pour leur propre boule), seul l'effet est joué.
-- Mobile : peu de particules, émetteurs réutilisés (aucune création à chaque choc).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Modules.Remotes)

local SHARD_COUNT = 18
local PUFF_COUNT = 10
local MAX_DISTANCE = 400 -- au-delà, l'effet n'est pas joué (invisible de toute façon)
local SNOW_RATE = 45 -- flocons par seconde (mobile : rester bas)
local SNOW_BOX = Vector3.new(90, 1, 160) -- zone d'apparition au-dessus et devant la caméra

local EffectsController = {}

local anchor: Attachment
local shards: ParticleEmitter
local puff: ParticleEmitter

local function makeEmitters()
	anchor = Instance.new("Attachment")
	anchor.Name = "SR_Effects"
	anchor.Parent = workspace.Terrain

	shards = Instance.new("ParticleEmitter")
	shards.Name = "Shards"
	shards.Enabled = false
	shards.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	shards.Lifetime = NumberRange.new(0.5, 0.9)
	shards.Speed = NumberRange.new(18, 34)
	shards.SpreadAngle = Vector2.new(70, 70)
	shards.Acceleration = Vector3.new(0, -60, 0)
	shards.Drag = 1.5
	shards.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.8), NumberSequenceKeypoint.new(1, 0.6) })
	shards.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	shards.Rotation = NumberRange.new(0, 360)
	shards.RotSpeed = NumberRange.new(-200, 200)
	shards.LightEmission = 0.7
	shards.EmissionDirection = Enum.NormalId.Top
	shards.Parent = anchor

	puff = Instance.new("ParticleEmitter")
	puff.Name = "Puff"
	puff.Enabled = false
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Color = ColorSequence.new(Color3.fromRGB(244, 250, 255))
	puff.Lifetime = NumberRange.new(0.6, 1.0)
	puff.Speed = NumberRange.new(6, 12)
	puff.SpreadAngle = Vector2.new(180, 180)
	puff.Drag = 3
	puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 11) })
	puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) })
	puff.Parent = anchor
end

-- Couleur des éclats : celle de l'habillage de l'obstacle (bloc de glace bleu, rocher gris...).
local function burstColor(part: BasePart): Color3
	local visual = part:FindFirstChild("Visual")
	if visual then
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") and not d.Name:find("Snow") then
				return d.Color
			end
		end
	end
	return part.Color
end

function EffectsController:ObstacleBurst(part: BasePart)
	if not anchor or not part or not part.Parent then
		return
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - part.Position).Magnitude > MAX_DISTANCE then
		return
	end
	anchor.WorldPosition = part.Position
	shards.Color = ColorSequence.new(burstColor(part))
	shards:Emit(SHARD_COUNT)
	puff:Emit(PUFF_COUNT)
end

local function makeSnowfall()
	local box = Instance.new("Part")
	box.Name = "SR_Snowfall"
	box.Size = SNOW_BOX
	box.Transparency = 1
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.Parent = workspace.CurrentCamera -- local au joueur, jamais répliqué
	local flakes = Instance.new("ParticleEmitter")
	flakes.Name = "Flakes"
	flakes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	flakes.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	flakes.LightEmission = 0.3
	flakes.Rate = SNOW_RATE
	flakes.Lifetime = NumberRange.new(5, 7)
	flakes.Speed = NumberRange.new(14, 20)
	flakes.EmissionDirection = Enum.NormalId.Bottom
	flakes.Shape = Enum.ParticleEmitterShape.Box
	flakes.Size = NumberSequence.new(0.8)
	flakes.Rotation = NumberRange.new(0, 360)
	flakes.RotSpeed = NumberRange.new(-60, 60)
	flakes.Acceleration = Vector3.new(2, 0, 0)
	flakes.Parent = box
	-- La zone d'apparition est placée DEVANT la caméra, d'autant plus loin qu'elle va vite :
	-- les flocons tombent (~1,5 s) pendant que la caméra les rejoint.
	local lastPos: Vector3? = nil
	local speed = 0
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if camera then
			local cf = camera.CFrame
			if lastPos and dt > 0 then
				speed += (math.min((cf.Position - lastPos).Magnitude / dt, 250) - speed) * math.min(1, dt * 3)
			end
			lastPos = cf.Position
			local flat = cf.LookVector * Vector3.new(1, 0, 1)
			flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
			local ahead = flat * (25 + speed * 1.4)
			local at = cf.Position + ahead + Vector3.new(0, 22, 0)
			box.CFrame = CFrame.lookAt(at, at + flat) -- la longueur (Z) de la zone suit le regard
		end
	end)
end

function EffectsController:Init()
	makeEmitters()
	makeSnowfall()
	local localId = Players.LocalPlayer.UserId
	;(Remotes.Get("ObstacleHit") :: RemoteEvent).OnClientEvent:Connect(function(part, userId)
		if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
			return
		end
		if userId == localId then
			return -- déjà joué localement au moment du choc
		end
		EffectsController:ObstacleBurst(part)
	end)
end

return EffectsController
