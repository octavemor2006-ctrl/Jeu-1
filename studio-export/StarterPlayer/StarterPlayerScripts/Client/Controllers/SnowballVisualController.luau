-- SnowballVisualController : apparence des boules de neige de TOUS les joueurs (client seulement, aucun effet sur le jeu).
--
-- La boule de collision (Diameter studs, simulée par son propriétaire) ne change pas. Par-dessus, chaque client affiche :
--   * une coque de neige posée au sol, plus grosse au départ, qui rétrécit avec la distance parcourue
--     et devient translucide (SnowballConfig.Look) : on découvre peu à peu le personnage à l'intérieur ;
--   * le personnage du joueur (copie locale de son avatar) qui court dans la boule, jambes plus rapides
--     quand la boule va vite ;
--   * au départ (boule encore ancrée, phase Preparing) : le personnage FABRIQUE sa boule — il la pousse
--     pendant qu'elle grossit, puis saute dedans (Look.BuildTime).
-- Le vrai personnage, qui attend immobile sur la plateforme pendant la course, est masqué localement.
-- L'animation est procédurale (Motor6D.Transform) : aucun asset d'animation à publier. R15 et R6.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SnowballConfig = require(Shared.Config.SnowballConfig)
local RunConfig = require(Shared.Config.RunConfig)
local TrackMath = require(Shared.Modules.TrackMath)

local LOOK = SnowballConfig.Look
local RADIUS = SnowballConfig.Diameter / 2
local UP = Vector3.yAxis
local SNOW = Color3.fromRGB(248, 251, 255)
local CYAN = Color3.fromRGB(4, 175, 236)
local BALL_GROUP = "Snowballs" -- groupe de collision des boules (SnowballService)

local SnowballVisualController = {}

local container: Folder
local axis = nil
local entries = {} -- [Model] = entry

local function getAxis()
	if axis then
		return axis
	end
	local tracks = workspace:FindFirstChild("Tracks")
	local track = tracks and tracks:FindFirstChild(RunConfig.TrackId)
	local path = track and track:FindFirstChild("Path")
	if path then
		axis = TrackMath.fromFolder(path)
	end
	return axis
end

local function localPart(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CollisionGroup = BALL_GROUP
	p.Parent = container
	return p
end

-- Le vrai personnage (immobile pendant la course) : masqué ou réaffiché, pour ce client uniquement.
local function setHidden(character: Model?, hidden: boolean)
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = if hidden then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
	end
end

-- Copie locale de l'avatar, sans scripts ni physique, articulations prêtes à être animées.
local function makeRider(player: Player)
	local character = player.Character
	if not character then
		return nil
	end
	local archivable = character.Archivable
	character.Archivable = true
	local ok, clone = pcall(character.Clone, character)
	character.Archivable = archivable
	if not ok or not clone then
		return nil
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Sound") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			-- Le Humanoid remet CanCollide sur le torse : le groupe des boules (qui ne se touchent pas
			-- entre elles, cf. SnowballService) garantit que la copie ne pousse jamais la boule.
			d.CollisionGroup = BALL_GROUP
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
	local humanoid = clone:FindFirstChildOfClass("Humanoid")
	local root = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		clone:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false
	humanoid.PlatformStand = true
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	root.Anchored = true
	root.Transparency = 1
	local joints = {}
	for _, d in clone:GetDescendants() do
		if d:IsA("Motor6D") then
			joints[(d.Name:gsub(" ", ""))] = d
		end
	end
	local r15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local height = if r15 and humanoid.HipHeight > 0 then humanoid.HipHeight + root.Size.Y / 2 else 3
	clone.Name = "Rider_" .. player.UserId
	clone.Parent = container
	return { Model = clone, Root = root, Joints = joints, R15 = r15, Height = height }
end

-- Pose : angles (radians) en avant (+) / en arrière (-) pour chaque membre.
local function pose(rider, p)
	local j = rider.Joints
	local function swing(name: string, angle: number, side: number)
		local motor = j[name]
		if motor then
			motor.Transform = if rider.R15 then CFrame.Angles(angle, 0, 0) else CFrame.Angles(0, 0, angle * side)
		end
	end
	if rider.R15 then
		swing("LeftHip", p.LeftLeg, 1)
		swing("RightHip", p.RightLeg, 1)
		swing("LeftKnee", -p.LeftKnee, 1)
		swing("RightKnee", -p.RightKnee, 1)
		swing("LeftShoulder", p.LeftArm, 1)
		swing("RightShoulder", p.RightArm, 1)
		swing("LeftElbow", p.Elbow, 1)
		swing("RightElbow", p.Elbow, 1)
		swing("Waist", -p.Lean * 0.5, 1)
		swing("Root", -p.Lean * 0.5, 1)
	else
		swing("LeftHip", -p.LeftLeg, 1)
		swing("RightHip", p.RightLeg, 1)
		swing("LeftShoulder", -p.LeftArm, 1)
		swing("RightShoulder", p.RightArm, 1)
		swing("RootJoint", 0, 1)
	end
end

local function runPose(phase: number, amplitude: number, lean: number)
	local s = math.sin(phase)
	return {
		LeftLeg = s * amplitude,
		RightLeg = -s * amplitude,
		LeftKnee = math.max(0, -math.cos(phase)) * amplitude * 1.2,
		RightKnee = math.max(0, math.cos(phase)) * amplitude * 1.2,
		LeftArm = -s * amplitude * 0.9,
		RightArm = s * amplitude * 0.9,
		Elbow = 0.9,
		Lean = lean,
	}
end

local function newEntry(model: Model)
	local ball = model:WaitForChild("Ball", 5) :: BasePart?
	if not ball or not model.Parent then
		return
	end
	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId") or 0)
	local shell = localPart("SR_SnowShell", Vector3.one * LOOK.StartDiameter, SNOW, Enum.PartType.Ball)
	shell.Material = Enum.Material.Snow
	shell.CastShadow = true
	local dots = {}
	for i = 1, 4 do
		dots[i] = localPart("SR_SnowShellDot", Vector3.one, CYAN)
	end
	local entry = {
		Model = model,
		Ball = ball,
		Owner = owner,
		Shell = shell,
		Dots = dots,
		Rider = if owner then makeRider(owner) else nil,
		Born = os.clock(),
		StartDistance = nil,
		MaxDistance = 0,
		Phase = 0,
		Heading = nil,
		Spin = 0,
	}
	if owner then
		setHidden(owner.Character, true)
	end
	entries[model] = entry
end

local function removeEntry(model: Model)
	local entry = entries[model]
	if not entry then
		return
	end
	entries[model] = nil
	entry.Shell:Destroy()
	for _, dot in entry.Dots do
		dot:Destroy()
	end
	if entry.Rider then
		entry.Rider.Model:Destroy()
	end
	if entry.Owner then
		setHidden(entry.Owner.Character, false)
	end
end

local DOT_DIRECTIONS = {
	Vector3.new(1, 0.3, 0).Unit,
	Vector3.new(-1, -0.2, 0.4).Unit,
	Vector3.new(0.2, 0.5, -1).Unit,
	Vector3.new(-0.3, -0.6, -0.8).Unit,
}

local function placeShell(entry, center: Vector3, rotation: CFrame, diameter: number, transparency: number)
	local cf = CFrame.new(center) * rotation
	entry.Shell.Size = Vector3.one * diameter
	entry.Shell.CFrame = cf
	entry.Shell.Transparency = transparency
	for i, dot in entry.Dots do
		dot.Size = Vector3.one * diameter * 0.13
		dot.CFrame = cf * CFrame.new(DOT_DIRECTIONS[i] * diameter * 0.44)
		dot.Transparency = math.min(1, transparency * 1.2)
	end
end

local function update(entry, dt: number)
	local ball = entry.Ball
	if not ball.Parent then
		return
	end
	-- serveur : l'habillage d'origine est remplacé par la coque locale
	local visual = entry.Model:FindFirstChild("Visual")
	if visual and not entry.VisualHidden then
		entry.VisualHidden = true
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			end
		end
	end
	local a = getAxis()
	local forward = Vector3.new(0, 0, -1)
	local distance = 0
	if a then
		local d, _, direction = a:Project(ball.Position)
		distance = d
		forward = (direction * Vector3.new(1, 0, 1)).Unit
	end
	entry.StartDistance = entry.StartDistance or distance
	local ground = ball.Position - UP * RADIUS
	local rider = entry.Rider
	local right = forward:Cross(UP)

	if not ball.Anchored then
		entry.Launched = true
	end
	if ball.Anchored and not entry.Launched then
		-- Fabrication de la boule, puis attente dans la boule pendant la jauge
		local age = os.clock() - entry.Born
		local build = LOOK.BuildTime
		local grow = math.clamp(age / (build * 0.72), 0, 1)
		local eased = 1 - (1 - grow) ^ 2
		local diameter = 1.5 + (LOOK.StartDiameter - 1.5) * eased
		entry.Spin = eased * 4
		placeShell(entry, ground + UP * (diameter / 2), CFrame.fromAxisAngle(right, -entry.Spin), diameter, 0)
		if rider then
			local behind = ground - forward * (diameter / 2 + 1.3) + UP * rider.Height
			local inside = ground + UP * (rider.Height + 0.3)
			local jump = math.clamp((age - build * 0.72) / (build * 0.28), 0, 1)
			local position = behind:Lerp(inside, jump) + UP * math.sin(math.pi * jump) * 4
			rider.Root.CFrame = CFrame.lookAt(position, position + forward)
			if jump <= 0 then
				-- pousse la boule : bras tendus, petits pas
				local p = runPose(age * 9, 0.45, 0.45)
				p.LeftArm, p.RightArm, p.Elbow = 1.45, 1.45, 0.15
				pose(rider, p)
			elseif jump < 1 then
				pose(rider, { LeftLeg = 0.9, RightLeg = 0.9, LeftKnee = 1.6, RightKnee = 1.6, LeftArm = 2.6, RightArm = 2.6, Elbow = 0.2, Lean = 0.2 })
			else
				pose(rider, runPose(0, 0, 0.1))
			end
		end
		return
	end

	-- Course : la coque rétrécit avec la distance parcourue et laisse voir le personnage
	entry.MaxDistance = math.max(entry.MaxDistance, distance - entry.StartDistance)
	local span = LOOK.StartDiameter - LOOK.MinDiameter
	local diameter = LOOK.MinDiameter + span * math.exp(-entry.MaxDistance / LOOK.ShrinkLength)
	local reveal = 1 - (diameter - LOOK.MinDiameter) / span
	placeShell(entry, ground + UP * (diameter / 2), ball.CFrame.Rotation, diameter, LOOK.MaxTransparency * reveal ^ 0.8)
	if rider then
		local velocity = ball.AssemblyLinearVelocity
		local flat = velocity * Vector3.new(1, 0, 1)
		local speed = velocity.Magnitude
		local target = if flat.Magnitude > 2 then flat.Unit else forward
		entry.Heading = if entry.Heading then entry.Heading:Lerp(target, math.min(1, dt * 8)).Unit else target
		local position = ground + UP * (rider.Height + 0.3)
		rider.Root.CFrame = CFrame.lookAt(position, position + entry.Heading)
		entry.Phase += speed * dt / LOOK.StrideLength * math.pi * 2
		local amplitude = math.clamp(speed / 35, 0.15, 1) * 0.95
		if ball.Anchored then
			amplitude = 0 -- arrivée / arrêt : la boule est figée par le serveur
		end
		pose(rider, runPose(entry.Phase, amplitude, math.clamp(speed / 120, 0.1, 0.4)))
	end
end

function SnowballVisualController:Start()
	container = Instance.new("Folder")
	container.Name = "SR_ClientVisuals" -- créé par ce client : jamais répliqué
	container.Parent = workspace
	local balls = workspace:WaitForChild("Snowballs")
	balls.ChildAdded:Connect(function(model)
		if model:IsA("Model") then
			task.spawn(newEntry, model)
		end
	end)
	balls.ChildRemoved:Connect(removeEntry)
	for _, model in balls:GetChildren() do
		if model:IsA("Model") then
			task.spawn(newEntry, model)
		end
	end
	RunService.PreRender:Connect(function(dt)
		for model, entry in entries do
			if not model.Parent then
				removeEntry(model)
			else
				update(entry, dt)
			end
		end
	end)
end

return SnowballVisualController
