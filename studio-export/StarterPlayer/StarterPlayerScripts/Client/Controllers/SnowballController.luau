-- SnowballController : physique de la boule côté joueur (le client possède la boule en course).
--
-- À chaque pas de simulation (PreSimulation), calcule UNE force appliquée au centre de la boule
-- via sa VectorForce "ControlForce" (créée par le serveur) :
--   * direction latérale (et amortissement quand on lâche) ;
--   * résistance de la neige quand la boule touche le sol ;
--   * traînée de l'air ;
--   * accélérateurs et ralentisseurs de la piste ;
--   * limite de vitesse.
-- Obstacles : la boule les brise (collision coupée EN LOCAL, l'obstacle devient transparent)
-- et perd une part de sa vitesse via une impulsion (SnowballConfig.ObstacleSpeedLoss).
-- Les obstacles sont remis dans leur état d'origine au Detach.
-- La gravité, le roulement et les collisions restent gérés par le moteur physique de Roblox :
-- aucune téléportation, aucune vitesse imposée.
--
--   SnowballController:Attach(ball, axis, featuresFolder)
--   SnowballController:Detach()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SnowballConfig = require(ReplicatedStorage.Shared.Config.SnowballConfig)
local TrackMath = require(ReplicatedStorage.Shared.Modules.TrackMath)

local cfg = SnowballConfig

local SnowballController = {}

local Input, Effects
local connection: RBXScriptConnection? = nil
local broken: { [BasePart]: { CanCollide: boolean, Transparency: number } } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

-- Habillage 3D d'un obstacle (enfant "Visual", posé par studio_dress_track.luau) :
-- masqué localement quand l'obstacle est brisé, sans toucher à sa Transparency partagée.
local function setVisualFade(part: BasePart, fade: number)
	local visual = part:FindFirstChild("Visual")
	if visual then
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = fade
			end
		end
	end
end

function SnowballController:Init(controllers)
	Input = controllers.InputController
	Effects = controllers.EffectsController
end

function SnowballController:Attach(ball: BasePart, axis, featuresFolder: Instance)
	self:Detach()
	local force = ball:WaitForChild("ControlForce", 5) :: VectorForce?
	if not force then
		warn("[SnowballController] ControlForce introuvable")
		return
	end
	rayParams.FilterDescendantsInstances = { ball, Players.LocalPlayer.Character }
	overlapParams.FilterDescendantsInstances = { featuresFolder }
	local radius = ball.Size.X / 2

	local function breakObstacles(velocity: Vector3, speed: number, dt: number)
		local ahead = ball.Position + velocity * dt * cfg.ObstacleLookahead
		local reach = radius + cfg.ObstacleContactMargin
		local searchRadius = reach + speed * dt * cfg.ObstacleLookahead
		for _, part in workspace:GetPartBoundsInRadius(ball.Position, searchRadius, overlapParams) do
			if part:GetAttribute("Kind") == "Obstacle" and not broken[part] then
				if TrackMath.SweepGap(part, ball.Position, ahead, radius) <= reach then
					broken[part] = { CanCollide = part.CanCollide, Transparency = part.Transparency }
					part.CanCollide = false
					part.Transparency = math.max(part.Transparency, 0.85) -- reste invisible si elle est habillée
					setVisualFade(part, 0.85)
					if Effects then
						Effects:ObstacleBurst(part)
					end
					local loss = math.clamp(part:GetAttribute("SpeedLoss") or cfg.ObstacleSpeedLoss, 0, 1)
					ball:ApplyImpulse(-ball.AssemblyLinearVelocity * loss * ball.AssemblyMass)
					ball.AssemblyAngularVelocity *= 1 - loss
				end
			end
		end
	end

	connection = RunService.PreSimulation:Connect(function(dt)
		if not ball.Parent or ball.Anchored then
			return
		end
		breakObstacles(ball.AssemblyLinearVelocity, ball.AssemblyLinearVelocity.Magnitude, dt)
		local velocity = ball.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		local _, _, direction = axis:Project(ball.Position)
		local right = TrackMath.RightOf(direction)
		local grounded = workspace:Raycast(ball.Position, Vector3.new(0, -(radius + cfg.GroundCheckExtra), 0), rayParams) ~= nil

		local accel = Vector3.zero

		-- Direction latérale
		if grounded then
			local steer = Input:GetSteer()
			local lateralSpeed = velocity:Dot(right)
			if steer ~= 0 then
				if lateralSpeed * steer < cfg.MaxLateralSpeed then
					-- La direction ORIENTE la vitesse sans en ajouter (sinon zigzaguer empêche de s'arrêter) :
					-- braquage limité à basse vitesse, et la part de la force qui irait dans le sens
					-- du mouvement est retirée.
					local steerAccel = right * (steer * math.min(cfg.SteerAcceleration, speed * cfg.SteerTurnRate))
					if speed > 0.5 then
						local forward = velocity / speed
						local along = steerAccel:Dot(forward)
						if along > 0 then
							steerAccel -= forward * along
						end
					end
					accel += steerAccel
				end
			else
				accel -= right * (lateralSpeed * cfg.LateralDamping)
			end
		end

		-- Résistance de la neige et traînée
		if speed > 0.5 then
			local backward = -velocity / speed
			if grounded then
				accel += backward * math.min(cfg.Resistance, speed / dt)
			end
			accel += backward * (cfg.AirDrag * speed * speed)
		end

		-- Accélérateurs / ralentisseurs
		if grounded then
			for _, part in workspace:GetPartBoundsInRadius(ball.Position, radius + 0.5, overlapParams) do
				local kind = part:GetAttribute("Kind")
				if kind == "Boost" then
					accel += direction * cfg.BoostAcceleration
				elseif kind == "Slow" and speed > 0.5 then
					accel -= velocity / speed * math.min(cfg.SlowDeceleration, speed / dt)
				end
			end
		end

		-- Limite de vitesse (frein progressif au-delà de MaxSpeed)
		if speed > cfg.MaxSpeed then
			accel -= velocity / speed * ((speed - cfg.MaxSpeed) * 8)
		end

		force.Force = accel * ball.AssemblyMass
	end)
end

function SnowballController:Detach()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	for part, original in broken do
		part.CanCollide = original.CanCollide
		part.Transparency = original.Transparency
		setVisualFade(part, 0)
	end
	table.clear(broken)
end

return SnowballController
