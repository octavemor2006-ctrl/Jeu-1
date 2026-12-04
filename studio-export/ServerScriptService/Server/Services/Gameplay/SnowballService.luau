-- SnowballService : création, lancement et arrêt des boules de neige.
--
-- Modèle physique (choisi après comparaison en playtest, voir docs/PROTOTYPE.md) :
--  * la boule est une vraie sphère physique qui roule ;
--  * au lancement, le SERVEUR lui donne sa vitesse puis transfère la possession réseau au
--    joueur, pour un contrôle sans latence ;
--  * le client applique, via la VectorForce "ControlForce", la direction, la résistance de la
--    neige et la traînée (Client.Controllers.SnowballController) ;
--  * le serveur surveille la vitesse (RunSessionService) et annule une course anormale.
--
-- API :
--   SnowballService:Spawn(player, surfaceCFrame) -> Model
--   SnowballService:GetBall(player) -> BasePart?
--   SnowballService:Launch(player, direction, speed) -> boolean
--   SnowballService:Freeze(player)
--   SnowballService:Destroy(player)

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SnowballConfig = require(ReplicatedStorage.Shared.Config.SnowballConfig)

local COLLISION_GROUP = "Snowballs"
local HUB_GATE_GROUP = "HubGate"

-- Habillage 3D (lot 1, docs/ASSETS.md) : mesh modélisé avec un diamètre de 1, soudé sur la sphère.
-- La sphère reste la seule pièce physique (collisions, masse) ; le mesh est sans masse ni collision.
local function getVisualTemplate(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Snowballs")
	local template = folder and folder:FindFirstChild(SnowballConfig.VisualTemplate)
	return if template and template:IsA("Model") then template else nil
end

local function attachVisual(ball: BasePart, model: Model)
	local template = getVisualTemplate()
	if not template then
		return -- pas d'habillage : la sphère reste visible
	end
	local visual = template:Clone()
	visual.Name = "Visual"
	visual:ScaleTo(SnowballConfig.Diameter)
	local box = visual:GetBoundingBox()
	visual.WorldPivot = CFrame.new(box.Position)
	visual:PivotTo(ball.CFrame)
	for _, part in visual:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CastShadow = part.Name == "SR_Snowball_Base"
			part.CollisionGroup = COLLISION_GROUP
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = ball
			weld.Part1 = part
			weld.Parent = part
		end
	end
	visual.Parent = model
	ball.Transparency = 1
end

local SnowballService = {}

local balls: { [Player]: Model } = {}
local container: Folder

function SnowballService:Init()
	PhysicsService:RegisterCollisionGroup(COLLISION_GROUP)
	-- Les boules de joueurs différents se traversent (piste partagée).
	PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, COLLISION_GROUP, false)
	-- Barrière du hub (Builders/BaseBuilder) : arrête les personnages, laisse passer les boules.
	if not PhysicsService:IsCollisionGroupRegistered(HUB_GATE_GROUP) then
		PhysicsService:RegisterCollisionGroup(HUB_GATE_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, HUB_GATE_GROUP, false)

	container = workspace:FindFirstChild("Snowballs") or Instance.new("Folder")
	container.Name = "Snowballs"
	container.Parent = workspace

	Players.PlayerRemoving:Connect(function(player)
		self:Destroy(player)
	end)
end

function SnowballService:Spawn(player: Player, surfaceCFrame: CFrame): Model
	self:Destroy(player)
	local radius = SnowballConfig.Diameter / 2

	local model = Instance.new("Model")
	model.Name = "Snowball_" .. player.UserId
	-- Toujours envoyée à son propriétaire, même loin du personnage (StreamingEnabled).
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:SetAttribute("OwnerUserId", player.UserId)

	local ball = Instance.new("Part")
	ball.Name = "Ball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * SnowballConfig.Diameter
	ball.Material = Enum.Material.Snow
	ball.Color = Color3.fromRGB(248, 251, 255)
	ball.CustomPhysicalProperties = PhysicalProperties.new(
		SnowballConfig.Density,
		SnowballConfig.Friction,
		SnowballConfig.Elasticity,
		1,
		1
	)
	ball.CollisionGroup = COLLISION_GROUP
	ball.CFrame = surfaceCFrame + surfaceCFrame.UpVector * (radius + 0.05)
	ball.Anchored = true

	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = ball

	local force = Instance.new("VectorForce")
	force.Name = "ControlForce"
	force.Attachment0 = center
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = ball

	ball.Parent = model
	model.PrimaryPart = ball
	attachVisual(ball, model)
	model.Parent = container
	pcall(function()
		model:AddPersistentPlayer(player)
	end)

	balls[player] = model
	return model
end

function SnowballService:GetBall(player: Player): BasePart?
	local model = balls[player]
	return if model and model.Parent then model.PrimaryPart else nil
end

function SnowballService:Launch(player: Player, direction: Vector3, speed: number): boolean
	local ball = self:GetBall(player)
	if not ball then
		return false
	end
	local radius = ball.Size.X / 2
	local right = direction:Cross(Vector3.yAxis).Unit
	ball.Anchored = false
	ball.AssemblyLinearVelocity = direction * speed
	-- Rotation de roulement sans glissement (v = ω × r).
	ball.AssemblyAngularVelocity = right * (-speed / radius)
	ball:SetNetworkOwner(player)
	return true
end

-- Immobilise la boule (fin de course). Ancrer rend la possession au serveur.
function SnowballService:Freeze(player: Player)
	local ball = self:GetBall(player)
	if ball then
		ball.AssemblyLinearVelocity = Vector3.zero
		ball.AssemblyAngularVelocity = Vector3.zero
		ball.Anchored = true
	end
end

function SnowballService:Destroy(player: Player)
	local model = balls[player]
	balls[player] = nil
	if model then
		model:Destroy()
	end
end

-- Vitesse au-delà de laquelle le serveur considère la boule comme suspecte.
function SnowballService:GetSpeedCap(launchSpeed: number): number
	return math.max(SnowballConfig.MaxSpeed, launchSpeed) * SnowballConfig.ServerSpeedTolerance
end

return SnowballService
