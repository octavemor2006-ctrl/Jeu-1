--!strict
-- WorldFXClient : ambiance locale du monde (lumière, ciel, aurore boréale, neige, musique, vent,
-- flèches animées des boosts). Propriétaire : agent Beauté du monde.
-- Lit les attributs joueur « Zone » ("Hub" / "Track", absent = Hub) et « Map » (id de map).
-- Tous les réglages sont dans ReplicatedStorage.WorldStyle.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local styleModule = ReplicatedStorage:WaitForChild("WorldStyle") :: ModuleScript
local WorldStyle = require(styleModule) :: any
local skies = styleModule:WaitForChild("Skies", 10)
local player = Players.LocalPlayer

local HUB_AURORA_CENTER = Vector3.new(0, 0, 470) -- au-dessus de l'île (la hauteur vient du preset)
local TWEEN_INFO = TweenInfo.new(WorldStyle.TweenTime or 2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- Dossier local (créé côté client : rien n'est répliqué)
local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalWorldFX"
fxFolder.Parent = workspace

----------------------------------------------------------------------------
-- Effets de Lighting
----------------------------------------------------------------------------
local function getEffect(className: string, name: string): any
	local e = Lighting:FindFirstChild(name) or Lighting:WaitForChild(name, 3)
	if e and e.ClassName == className then
		return e
	end
	local created = Instance.new(className :: any)
	created.Name = name
	created.Parent = Lighting
	return created
end

local atmosphere = getEffect("Atmosphere", "Atmosphere")
local colorCorrection = getEffect("ColorCorrectionEffect", "WorldColor")
local bloom = getEffect("BloomEffect", "Bloom")
local sunRays = getEffect("SunRaysEffect", "SunRays")

local activeTweens: { Tween } = {}
local function tweenTo(obj: Instance, props: { [string]: any }, info: TweenInfo?)
	local ok, tween = pcall(function()
		return TweenService:Create(obj, info or TWEEN_INFO, props)
	end)
	if ok and tween then
		tween:Play()
		table.insert(activeTweens, tween)
	else
		warn("[WorldFX] Tween impossible sur " .. obj:GetFullName() .. " : " .. tostring(tween))
	end
end

local currentSky = ""
local function setSky(name: string)
	if name == currentSky or not skies then
		return
	end
	local template = skies:FindFirstChild(name)
	if not template then
		return
	end
	currentSky = name
	for _, child in Lighting:GetChildren() do
		if child:IsA("Sky") then
			child:Destroy()
		end
	end
	local sky = template:Clone()
	sky.Name = "Sky"
	sky.Parent = Lighting
end

----------------------------------------------------------------------------
-- Aurore boréale : rideaux de panneaux translucides (SurfaceGui + UIGradient) qui ondulent
----------------------------------------------------------------------------
local CURTAINS = 3
local SEGMENTS = 14
local PANEL_W, PANEL_H = 36, 90

type Panel = { part: BasePart, frames: { Frame }, grads: { UIGradient }, guis: { SurfaceGui }, c: number, j: number }
local panels: { Panel } = {}
local panelParts: { BasePart } = {}
local aurora = { alpha = 0, target = 0, follow = false, height = 190, brightness = 2 }

local auroraFolder = Instance.new("Folder")
auroraFolder.Name = "Aurora"
auroraFolder.Parent = fxFolder

for c = 1, CURTAINS do
	for j = 1, SEGMENTS do
		local p = Instance.new("Part")
		p.Name = "AuroraPanel"
		p.Size = Vector3.new(PANEL_W, PANEL_H, 0.2)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = CFrame.new(0, -500, 0)
		local entry: Panel = { part = p, frames = {}, grads = {}, guis = {}, c = c, j = j }
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face
			sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sg.PixelsPerStud = 1.5
			sg.LightInfluence = 0
			sg.Brightness = 2
			sg.Enabled = false
			sg.Parent = p
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.new(1, 1, 1)
			f.BackgroundTransparency = 1
			f.Parent = sg
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.5),
				NumberSequenceKeypoint.new(0.85, 0.08),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = f
			table.insert(entry.frames, f)
			table.insert(entry.grads, g)
			table.insert(entry.guis, sg)
		end
		p.Parent = auroraFolder
		table.insert(panels, entry)
		table.insert(panelParts, p)
	end
end

local function setAuroraColors(colors: { Color3 })
	local low, mid, high = colors[1], colors[2] or colors[1], colors[3] or colors[1]
	for _, entry in panels do
		-- léger décalage de teinte d'un rideau à l'autre
		local shift = (entry.c - 2) * 0.12
		local seq = ColorSequence.new({
			ColorSequenceKeypoint.new(0, high),
			ColorSequenceKeypoint.new(math.clamp(0.55 + shift, 0.2, 0.8), mid),
			ColorSequenceKeypoint.new(1, low),
		})
		for _, g in entry.grads do
			g.Color = seq
		end
	end
end

local auroraVisible = false
local function setAuroraVisible(v: boolean)
	if v == auroraVisible then
		return
	end
	auroraVisible = v
	for _, entry in panels do
		for _, sg in entry.guis do
			sg.Enabled = v
		end
	end
end

local cframes: { CFrame } = table.create(#panels)
local function updateAurora(dt: number, t: number)
	aurora.alpha += (aurora.target - aurora.alpha) * math.min(1, dt * 0.9)
	if aurora.alpha < 0.01 then
		setAuroraVisible(false)
		return
	end
	setAuroraVisible(true)
	local center: Vector3
	local cam = workspace.CurrentCamera
	if aurora.follow and cam then
		local cp = cam.CFrame.Position
		center = Vector3.new(cp.X, aurora.height, cp.Z - 420)
	else
		center = Vector3.new(HUB_AURORA_CENTER.X, aurora.height, HUB_AURORA_CENTER.Z)
	end
	for i, entry in panels do
		local c, j = entry.c, entry.j
		local x = (j - (SEGMENTS + 1) / 2) * PANEL_W * 0.9
		local a1 = x / 95 + t * 0.22 + c * 1.7
		local a2 = x / 38 - t * 0.35 + c
		local z = 30 * math.sin(a1) + 10 * math.sin(a2)
		local slope = 30 / 95 * math.cos(a1) + 10 / 38 * math.cos(a2)
		local yaw = math.atan(slope)
		local y = 10 * math.sin(x / 70 + t * 0.3 + c) + (c - 2) * 18
		cframes[i] = CFrame.new(center + Vector3.new(x + (c - 2) * 40, y, (c - 2) * 80 + z)) * CFrame.Angles(0, -yaw, 0)
		local shimmer = 0.7 + 0.3 * math.sin(t * 1.2 + j * 0.55 + c * 2.1)
		local transp = 1 - aurora.alpha * shimmer
		local offset = Vector2.new(0, 0.05 * math.sin(t * 0.8 + j * 0.45 + c))
		for k, f in entry.frames do
			f.BackgroundTransparency = transp
			entry.grads[k].Offset = offset
			entry.guis[k].Brightness = aurora.brightness
		end
	end
	workspace:BulkMoveTo(panelParts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

----------------------------------------------------------------------------
-- Neige qui tombe autour de la caméra
----------------------------------------------------------------------------
local snowPart = Instance.new("Part")
snowPart.Name = "SnowEmitter"
snowPart.Size = Vector3.new(170, 1, 170)
snowPart.Transparency = 1
snowPart.Anchored = true
snowPart.CanCollide = false
snowPart.CanQuery = false
snowPart.CanTouch = false
snowPart.CastShadow = false
snowPart.Parent = fxFolder

local snow = Instance.new("ParticleEmitter")
snow.Name = "Snow"
snow.Texture = "rbxasset://textures/particles/smoke_main.dds"
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Rate = 0
snow.Lifetime = NumberRange.new(6, 8)
snow.Speed = NumberRange.new(5, 8)
snow.SpreadAngle = Vector2.new(18, 18)
snow.Acceleration = Vector3.new(1.5, -0.6, 0.8)
snow.Drag = 0.2
snow.Rotation = NumberRange.new(0, 360)
snow.RotSpeed = NumberRange.new(-60, 60)
snow.LightInfluence = 0.4
snow.LightEmission = 0.3
snow.Size = NumberSequence.new(0.28)
snow.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.1, 0.15),
	NumberSequenceKeypoint.new(0.85, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
snow.Parent = snowPart

local function setSnow(cfg: any)
	snow.Color = ColorSequence.new(cfg.Color)
	snow.Size = NumberSequence.new(cfg.Size)
	snow.Speed = NumberRange.new(cfg.Speed * 0.75, cfg.Speed * 1.15)
	tweenTo(snow, { Rate = cfg.Rate })
end

----------------------------------------------------------------------------
-- Musique (fondu enchainé entre deux pistes) et vent
----------------------------------------------------------------------------
local function newSound(name: string): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.Looped = true
	s.Volume = 0
	s.Parent = SoundService
	return s
end
local musicA, musicB = newSound("WorldMusicA"), newSound("WorldMusicB")
local activeMusic = musicA
local windSound = newSound("WorldWind")
local AUDIO_FADE = TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local function setMusic(cfg: any)
	if activeMusic.SoundId == cfg.Id then
		TweenService:Create(activeMusic, AUDIO_FADE, { Volume = cfg.Volume }):Play()
		if not activeMusic.IsPlaying then
			activeMusic:Play()
		end
		return
	end
	local old = activeMusic
	local new = (activeMusic == musicA) and musicB or musicA
	new.SoundId = cfg.Id
	new.Volume = 0
	new:Play()
	TweenService:Create(new, AUDIO_FADE, { Volume = cfg.Volume }):Play()
	local fadeOut = TweenService:Create(old, AUDIO_FADE, { Volume = 0 })
	fadeOut.Completed:Once(function()
		if old ~= activeMusic then
			old:Stop()
		end
	end)
	fadeOut:Play()
	activeMusic = new
end

local function setWind(cfg: any)
	if windSound.SoundId ~= cfg.Id then
		windSound.SoundId = cfg.Id
	end
	if not windSound.IsPlaying then
		windSound:Play()
	end
	TweenService:Create(windSound, AUDIO_FADE, { Volume = cfg.Volume }):Play()
end

----------------------------------------------------------------------------
-- Application d'une ambiance
----------------------------------------------------------------------------
local currentKey = ""
local function applyStyle(force: boolean?)
	local zone = player:GetAttribute("Zone")
	local mapId = player:GetAttribute("Map")
	local key = WorldStyle.Key(zone, mapId)
	if key == currentKey and not force then
		return
	end
	currentKey = key
	local p = WorldStyle.Get(zone, mapId)
	for _, t in activeTweens do
		t:Cancel()
	end
	table.clear(activeTweens)

	tweenTo(Lighting, p.Lighting)
	tweenTo(atmosphere, p.Atmosphere)
	tweenTo(colorCorrection, p.ColorCorrection)
	tweenTo(bloom, p.Bloom)
	tweenTo(sunRays, p.SunRays)
	setSky(p.Sky)

	aurora.target = p.Aurora.Enabled and 1 or 0
	aurora.follow = p.Aurora.Follow
	aurora.height = p.Aurora.Height
	aurora.brightness = p.Aurora.Brightness
	setAuroraColors(p.Aurora.Colors)

	setSnow(p.Snow)
	setMusic(p.Music)
	setWind(p.Wind)
end

player:GetAttributeChangedSignal("Zone"):Connect(function()
	applyStyle(false)
end)
player:GetAttributeChangedSignal("Map"):Connect(function()
	applyStyle(false)
end)
applyStyle(true)

----------------------------------------------------------------------------
-- Flèches animées des boosts (uniquement sur la piste du joueur local)
----------------------------------------------------------------------------
local boostLabels: { { label: TextLabel, phase: number } } = {}
local lastScan = 0
local function scanBoosts()
	table.clear(boostLabels)
	local tracks = workspace:FindFirstChild("Tracks")
	local mine = tracks and tracks:FindFirstChild(tostring(player.UserId))
	local boosts = mine and mine:FindFirstChild("Boosts")
	if not boosts then
		return
	end
	for _, d in boosts:GetDescendants() do
		if d:IsA("TextLabel") and d:GetAttribute("Chevron") then
			table.insert(boostLabels, { label = d, phase = d:GetAttribute("Chevron") :: number })
		end
	end
end

----------------------------------------------------------------------------
-- Boucle principale
----------------------------------------------------------------------------
local clock = 0
local accum = 0
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local cam = workspace.CurrentCamera
	if cam then
		local cf = cam.CFrame
		local look = cf.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			flat = flat.Unit
		else
			flat = Vector3.zero
		end
		snowPart.CFrame = CFrame.new(cf.Position + flat * 45 + Vector3.new(0, 36, 0))
	end

	accum += dt
	if accum < 1 / 30 then
		return
	end
	local step = accum
	accum = 0
	updateAurora(step, clock)

	if currentKey ~= "Hub" then
		if clock - lastScan > 1.5 then
			lastScan = clock
			scanBoosts()
		end
		for _, b in boostLabels do
			if b.label.Parent then
				local wave = 0.5 + 0.5 * math.sin(clock * 9 - b.phase * 1.4)
				b.label.TextTransparency = 0.75 - 0.75 * wave
			end
		end
	elseif #boostLabels > 0 then
		table.clear(boostLabels)
	end
end)
