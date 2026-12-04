-- CameraController : caméra de course qui suit la boule.
--
--   CameraController:Follow(part, getForward)   getForward() -> direction de la piste (unitaire)
--   CameraController:Reset()                     rend la caméra Roblox par défaut
--
-- On lisse le DÉCALAGE (derrière / au-dessus de la boule), pas la position absolue :
-- la caméra reste collée à la boule même à grande vitesse, et tourne en douceur.
-- Le champ de vision s'élargit avec la vitesse (sensation de vitesse).
-- Anti-collision : un rayon boule -> caméra ; s'il touche un objet solide (mur, relief, Terrain),
-- la caméra se place devant. Ignorés : boules, personnages, obstacles / zones de la piste
-- (dossiers Features) et tout ce qui n'a pas de collision (décor, habillages).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RunConfig = require(ReplicatedStorage.Shared.Config.RunConfig)
local SnowballConfig = require(ReplicatedStorage.Shared.Config.SnowballConfig)

local BIND_NAME = "SnowballRushCamera"
local cfg = RunConfig.Camera

local CameraController = {}

local target: BasePart? = nil
local getForward: (() -> Vector3)? = nil
local smoothOffset: Vector3? = nil
local smoothForward: Vector3? = nil
local bound = false
local allowedDistance: number? = nil -- distance boule -> caméra actuellement permise

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function refreshIgnoreList()
	local ignore = {}
	local snowballs = workspace:FindFirstChild("Snowballs")
	if snowballs then
		table.insert(ignore, snowballs)
	end
	-- coques de neige et personnages dans les boules (SnowballVisualController, locaux)
	local visuals = workspace:FindFirstChild("SR_ClientVisuals")
	if visuals then
		table.insert(ignore, visuals)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local tracks = workspace:FindFirstChild("Tracks")
	if tracks then
		for _, track in tracks:GetChildren() do
			local features = track:FindFirstChild("Features")
			if features then
				table.insert(ignore, features)
			end
		end
	end
	rayParams.FilterDescendantsInstances = ignore
end

-- Renvoie la distance maximale sans obstacle entre `from` et `from + offset`.
local function clearDistance(from: Vector3, offset: Vector3): number
	local hit = workspace:Raycast(from, offset, rayParams)
	if not hit then
		return offset.Magnitude
	end
	return math.max((hit.Position - from).Magnitude - cfg.CollisionPadding, cfg.MinDistance)
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not target or not target.Parent or not getForward then
		return
	end
	local alpha = 1 - math.exp(-cfg.Stiffness * dt)
	local forward = getForward()
	smoothForward = if smoothForward then smoothForward:Lerp(forward, alpha).Unit else forward
	local desiredOffset = -smoothForward * cfg.Distance + Vector3.yAxis * cfg.Height
	smoothOffset = if smoothOffset then smoothOffset:Lerp(desiredOffset, alpha) else desiredOffset

	local position = target.Position
	local wanted = smoothOffset.Magnitude
	local clear = clearDistance(position, smoothOffset)
	if not allowedDistance or clear < allowedDistance then
		allowedDistance = clear -- se rapprocher : immédiat (ne jamais voir à travers un mur)
	else
		-- s'éloigner : en douceur, sans dépasser l'espace libre
		local back = 1 - math.exp(-cfg.CollisionReturn * dt)
		allowedDistance = math.min(clear, allowedDistance + (wanted - allowedDistance) * back)
	end
	local offset = smoothOffset.Unit * math.min(wanted, allowedDistance :: number)
	camera.CFrame = CFrame.lookAt(position + offset, position + smoothForward * cfg.LookAhead)

	local speedRatio = math.clamp(target.AssemblyLinearVelocity.Magnitude / SnowballConfig.MaxSpeed, 0, 1)
	local fov = cfg.BaseFov + cfg.MaxFovBonus * speedRatio
	camera.FieldOfView += (fov - camera.FieldOfView) * alpha
end

function CameraController:Follow(part: BasePart, forwardFn: () -> Vector3)
	target = part
	getForward = forwardFn
	smoothOffset, smoothForward, allowedDistance = nil, nil, nil
	refreshIgnoreList()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	if not bound then
		RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, step)
		bound = true
	end
end

function CameraController:Reset()
	target, getForward = nil, nil
	if bound then
		RunService:UnbindFromRenderStep(BIND_NAME)
		bound = false
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = cfg.BaseFov
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

return CameraController
