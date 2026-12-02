-- EggService : rivière d'œufs, bases, couvaison, vol, éclosion (agent Œufs)
-- Serveur autoritaire. Remotes : ReplicatedStorage.Remotes.Eggs.Request (client -> serveur : "Drop", "Lock")
--                                ReplicatedStorage.Remotes.Eggs.Notify  (serveur -> client : Toast / Reveal / Announce / Hatched)
-- Attributs joueur écrits ici : CarryingEgg (bool), CarryingEggId (string), BaseIndex (1..8), LockUntil, LockReadyAt (temps serveur)

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local PenguinRarities = require(RS:WaitForChild("PenguinRarities"))
local EggShared = require(RS:WaitForChild("EggAssets"):WaitForChild("EggShared"))
local PlayerData = require(SS:WaitForChild("PlayerData"))
local EggModels = require(SS:WaitForChild("EggSystem"):WaitForChild("EggModels"))
local okBuilder, PenguinBuilder = pcall(require, SS:WaitForChild("PenguinBuilder"))
if not okBuilder then PenguinBuilder = nil end

local remotesFolder = RS:WaitForChild("Remotes"):WaitForChild("Eggs")
local Request = remotesFolder:WaitForChild("Request") :: RemoteEvent
local Notify = remotesFolder:WaitForChild("Notify") :: RemoteEvent

local hub = workspace:WaitForChild("Hub")
local eggZone = hub:WaitForChild("EggZone")
local basesFolder = hub:WaitForChild("Bases")

local function runtimeFolder(name: string): Folder
	local f = eggZone:FindFirstChild(name)
	if f then f:Destroy() end
	local nf = Instance.new("Folder")
	nf.Name = name
	nf.Parent = eggZone
	return nf
end
local riverFolder = runtimeFolder("RiverEggs")
local carriedFolder = runtimeFolder("CarriedEggs")
local looseFolder = runtimeFolder("LooseEggs")

----- Constantes -----
local CARRY_OFFSET = CFrame.new(0, 4.7, 0)
local GRAB_DISTANCE = 18
local NEST_DISTANCE = 16
local LOOSE_LIFETIME = 40
local RECOVER_DISTANCE = 7
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 215, 90)
local GREEN = Color3.fromRGB(110, 255, 150)
local RED = Color3.fromRGB(255, 90, 100)
local NAVY = Color3.fromRGB(15, 30, 60)

----- État -----
local bases = {}        -- [index] = BaseState
local baseOf = {}       -- [Player] = BaseState
local carry = {}        -- [Player] = { EggId, Remaining, Model, From = {Player, Base, Nest}?, OrigSpeed, SetSpeed }
local riverEggs = {}    -- [Model] = { EggId, Start }
local looseEggs = {}    -- [Model] = { EggId, Remaining, Expire }
local joinedAt = {}     -- [Player] = os.clock()
local lastAction = {}   -- [Player] = os.clock() (anti-spam)
local charConns = {}    -- [Player] = { RBXScriptConnection }

local function now(): number
	return workspace:GetServerTimeNow()
end

local function toast(player: Player, text: string, color: Color3?, kind: string?)
	if player and player.Parent then
		Notify:FireClient(player, "Toast", { Text = text, Color = color or WHITE, Kind = kind })
	end
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	if not char then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function spam(player: Player, cd: number?): boolean
	local t = os.clock()
	if lastAction[player] and t - lastAction[player] < (cd or 0.3) then return true end
	lastAction[player] = t
	return false
end

local function inTrack(player: Player): boolean
	return player:GetAttribute("Zone") == "Track"
end

----- Billboards -----
local function makeInfo(root: BasePart, egg, mode: string): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "Info"
	bb.Size = UDim2.fromScale(6, 2)
	bb.StudsOffset = Vector3.new(0, 3.9, 0)
	bb.MaxDistance = if mode == "carry" then 90 else 70
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	-- Charte hiver (agent Interfaces) : plaque givrée nuit polaire, chapeau de neige, texte blanc contour marine, prix en or
	card.BackgroundColor3 = WHITE
	card.BackgroundTransparency = 0.08
	card.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = egg.Color:Lerp(WHITE, 0.3)
	stroke.Parent = card
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(66, 110, 176)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(28, 52, 104)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 21, 48)),
	})
	grad.Rotation = 90
	grad.Parent = card
	local cap = Instance.new("Frame")
	cap.Name = "SnowCap"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0.02)
	cap.Size = UDim2.fromScale(0.78, 0.15)
	cap.BackgroundColor3 = Color3.fromRGB(250, 253, 255)
	cap.BorderSizePixel = 0
	cap.ZIndex = 3
	cap.Parent = card
	local capCorner = Instance.new("UICorner")
	capCorner.CornerRadius = UDim.new(0.5, 0)
	capCorner.Parent = cap
	for k, x in { 0.22, 0.55, 0.8 } do
		local lump = Instance.new("Frame")
		lump.Name = "Lump"
		lump.AnchorPoint = Vector2.new(0.5, 0.5)
		lump.Position = UDim2.fromScale(x, 0.3)
		lump.Size = UDim2.fromScale(if k == 2 then 0.32 else 0.24, 1.3)
		lump.BackgroundColor3 = cap.BackgroundColor3
		lump.BorderSizePixel = 0
		lump.ZIndex = 3
		lump.Parent = cap
		capCorner:Clone().Parent = lump
	end
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.05, 0.1)
	title.Size = UDim2.fromScale(0.9, 0.4)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = egg.Color:Lerp(WHITE, 0.6)
	title.Text = egg.Name
	title.ZIndex = 2
	title.Parent = card
	local titleStroke = Instance.new("UIStroke")
	titleStroke.Color = Color3.fromRGB(8, 18, 42)
	titleStroke.Thickness = 2
	titleStroke.Parent = title
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.FredokaOne
	sub.TextScaled = true
	sub.TextColor3 = WHITE
	sub.ZIndex = 2
	sub.Parent = card
	local subStroke = titleStroke:Clone()
	subStroke.Parent = sub
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundColor3 = Color3.fromRGB(5, 15, 35)
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromScale(0.1, 0.78)
	bar.Size = UDim2.fromScale(0.8, 0.12)
	bar.Visible = false
	bar.ZIndex = 2
	bar.Parent = card
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.fromRGB(214, 236, 255)
	barStroke.Thickness = 1.5
	barStroke.Parent = bar
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = bar
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = egg.Color:Lerp(Color3.fromRGB(120, 230, 255), 0.4)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 2
	fill.Parent = bar
	local fillGrad = Instance.new("UIGradient")
	fillGrad.Color = ColorSequence.new(WHITE, Color3.fromRGB(170, 200, 235))
	fillGrad.Rotation = 90
	fillGrad.Parent = fill
	local fc = bc:Clone()
	fc.Parent = fill
	if mode == "river" then
		sub.Position = UDim2.fromScale(0.05, 0.5)
		sub.Size = UDim2.fromScale(0.9, 0.42)
		if egg.Price > 0 then
			sub.Text = "💰 " .. EggShared.FormatMoney(egg.Price)
			sub.TextColor3 = GOLD
			subStroke.Color = Color3.fromRGB(70, 35, 0)
		else
			sub.Text = "Gratuit"
			sub.TextColor3 = GREEN
		end
	elseif mode == "nest" then
		sub.Position = UDim2.fromScale(0.05, 0.46)
		sub.Size = UDim2.fromScale(0.9, 0.3)
		bar.Visible = true
	elseif mode == "loose" then
		sub.Position = UDim2.fromScale(0.05, 0.5)
		sub.Size = UDim2.fromScale(0.9, 0.42)
		sub.Text = "Ramasse-moi !"
		sub.TextColor3 = GREEN
	elseif mode == "carry" then
		sub.Position = UDim2.fromScale(0.05, 0.5)
		sub.Size = UDim2.fromScale(0.9, 0.42)
		sub.Text = ""
		bb.Size = UDim2.fromScale(4.6, 1.5)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
	end
	bb.Parent = root
	return bb
end

local function makePrompt(parent: Instance, action: string, object: string, hold: number, kind: string, dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = kind .. "Prompt"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = dist or 10
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p:SetAttribute("Kind", kind)
	CollectionService:AddTag(p, "EggPrompt")
	p.Parent = parent
	return p
end

----- Pingouins d'exposition -----
local function sanitizeModel(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		elseif d:IsA("Constraint") then
			d.Enabled = false
		elseif d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("ParticleEmitter") and (d.Name == "SnowFX" or d.Name == "HitFX") then
			d.Enabled = false
		end
	end
end

-- Construit un pingouin statique de la rareté donnée, posé sur "standOn" (point du sol), regardant "look"
local function buildPenguin(rarityId: string, standOn: Vector3, look: Vector3, scale: number?): Model?
	local cf = CFrame.lookAt(standOn, standOn + look)
	local model: Model? = nil
	local scaled = false
	if PenguinBuilder and type(PenguinBuilder.BuildForRarity) == "function" then
		local ok, res = pcall(PenguinBuilder.BuildForRarity, rarityId, cf, { Static = true, Scale = scale or 1 })
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			model = res
			scaled = true
		elseif not ok then
			warn("[EggService] BuildForRarity a échoué :", res)
		end
	end
	if not model and PenguinBuilder and type(PenguinBuilder.Build) == "function" then
		local ok, res = pcall(PenguinBuilder.Build, "classic", cf)
		if ok and typeof(res) == "Instance" then
			model = res
			local rarity = PenguinRarities.RarityById[rarityId]
			local root = res.PrimaryPart
			if rarity and root then
				local l = Instance.new("PointLight")
				l.Color = rarity.Color
				l.Range = 8
				l.Brightness = 1.5
				l.Parent = root
			end
		end
	end
	if not model then return nil end
	sanitizeModel(model)
	if scale and scale ~= 1 and not scaled then
		pcall(function() model:ScaleTo(model:GetScale() * scale) end)
	end
	-- poser le bas du modèle sur le point demandé
	local bbCf, size = model:GetBoundingBox()
	local bottom = Vector3.new(bbCf.X, bbCf.Y - size.Y / 2, bbCf.Z)
	model:PivotTo(model:GetPivot() + (standOn - bottom))
	return model
end

local function rarityTag(parent: BasePart, rarity, offsetY: number)
	local bb = Instance.new("BillboardGui")
	bb.Name = "RarityTag"
	bb.Size = UDim2.fromScale(4, 0.9)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.MaxDistance = 55
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = rarity.Name
	t.TextColor3 = rarity.Color:Lerp(WHITE, 0.2)
	t.ZIndex = 2
	t.Parent = bb
	local s = Instance.new("UIStroke")
	s.Thickness = 2.5
	s.Color = NAVY
	s.Parent = t
	-- pastille givrée derrière le nom de rareté (charte hiver)
	local pill = Instance.new("Frame")
	pill.Name = "Plate"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(0.86, 0.95)
	pill.BackgroundColor3 = NAVY
	pill.BackgroundTransparency = 0.35
	pill.BorderSizePixel = 0
	pill.ZIndex = 1
	pill.Parent = bb
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0.5, 0)
	pc.Parent = pill
	local ps = Instance.new("UIStroke")
	ps.Color = rarity.Color:Lerp(WHITE, 0.3)
	ps.Thickness = 2
	ps.Parent = pill
	bb.Parent = parent
	return bb
end

----- Bases -----
local function baseFront(base): Vector3
	return base.Model.Floor.CFrame.LookVector
end

local function setSign(base)
	local owner = base.Owner
	local text = if owner then ("Base de " .. owner.DisplayName) else "Base libre"
	for _, sg in base.Model.SignBoard:GetChildren() do
		local lbl = sg:FindFirstChild("Owner")
		if lbl then lbl.Text = text end
	end
	base.Model:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	base.Model:SetAttribute("OwnerName", if owner then owner.DisplayName else "")
end

local function saveEggs(base)
	local owner = base.Owner
	if not owner then return end
	local data = PlayerData.Get(owner)
	if not data then return end
	local list = {}
	for _, nest in base.Nests do
		local st = nest.Egg
		if st then
			table.insert(list, { Egg = st.EggId, Nest = nest.Index, Remaining = math.max(0, math.floor(st.Remaining + 0.5)) })
		end
	end
	data.Eggs = list
end

local function updateNestVisual(nest)
	local st = nest.Egg
	if not st or not st.Model or not st.Model.Parent then return end
	local egg = PenguinRarities.EggById[st.EggId]
	local root = st.Model.PrimaryPart
	local bb = root:FindFirstChild("Info")
	if not bb then return end
	local card = bb.Card
	local ready = st.Remaining <= 0
	local frac = 1 - math.clamp(st.Remaining / egg.HatchTime, 0, 1)
	card.Bar.Fill.Size = UDim2.fromScale(frac, 1)
	if ready then
		card.Sub.Text = "Prêt ! ✨"
		card.Sub.TextColor3 = GREEN
		card.Bar.Fill.BackgroundColor3 = GREEN
	else
		card.Sub.Text = "⏳ " .. EggShared.FormatTime(st.Remaining)
		card.Sub.TextColor3 = WHITE
	end
	if root:GetAttribute("Ready") ~= ready then
		root:SetAttribute("Ready", ready)
		if ready then
			local l = Instance.new("PointLight")
			l.Name = "ReadyGlow"
			l.Color = egg.Accent
			l.Range = 12
			l.Brightness = 2
			l.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Name = "ReadyFX"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Rate = 10
			e.Lifetime = NumberRange.new(0.8, 1.2)
			e.Speed = NumberRange.new(1, 3)
			e.SpreadAngle = Vector2.new(180, 180)
			e.LightEmission = 1
			e.Color = ColorSequence.new(GREEN, WHITE)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
			e.Parent = root
		end
	end
	local wobble = ready or st.Remaining <= math.max(5, egg.HatchTime * 0.12)
	if root:GetAttribute("Wobble") ~= wobble then root:SetAttribute("Wobble", wobble) end
end

local trySteal, tryHatch -- déclarées plus bas

local function placeEggInNest(base, nest, eggId: string, remaining: number)
	local egg = PenguinRarities.EggById[eggId]
	if not egg then return end
	local cf = nest.Pad.CFrame
	local model = EggModels.Build(eggId, cf)
	local root = model.PrimaryPart :: BasePart
	root:SetAttribute("Home", cf)
	root:SetAttribute("BaseIndex", base.Index)
	root:SetAttribute("NestIndex", nest.Index)
	root:SetAttribute("OwnerUserId", if base.Owner then base.Owner.UserId else 0)
	root:SetAttribute("Ready", false)
	CollectionService:AddTag(root, "NestEgg")
	makeInfo(root, egg, "nest")
	local steal = makePrompt(root, "Voler", egg.Name, 1.5, "Steal", 9)
	steal.Triggered:Connect(function(plr)
		trySteal(plr, base, nest)
	end)
	local hatchP = makePrompt(root, "Faire éclore", egg.Name, 0.4, "Hatch", 10)
	hatchP.KeyboardKeyCode = Enum.KeyCode.F
	hatchP.Triggered:Connect(function(plr)
		tryHatch(plr, base, nest)
	end)
	if egg.Order >= 4 then
		local l = root:FindFirstChild("Glow")
		if l then l.Range = 16 end
	end
	model.Parent = nest.Model
	nest.Egg = { EggId = eggId, Remaining = math.clamp(remaining, 0, egg.HatchTime), Model = model }
	nest.Pad:SetAttribute("Occupied", true)
	updateNestVisual(nest)
end

local function clearNest(nest)
	local st = nest.Egg
	nest.Egg = nil
	nest.Pad:SetAttribute("Occupied", nest.Busy == true)
	if st and st.Model then st.Model:Destroy() end
	return st
end

local function firstFreeNest(base, preferred: number?)
	if preferred then
		local n = base.Nests[preferred]
		if n and not n.Egg and not n.Busy then return n end
	end
	for _, n in base.Nests do
		if not n.Egg and not n.Busy then return n end
	end
	return nil
end

local function refreshDisplay(base, force: boolean?)
	local owner = base.Owner
	local key = if owner then tostring(owner:GetAttribute("Penguins") or "") else ""
	if key == base.DisplayKey and not force then return end
	base.DisplayKey = key
	base.DisplayFolder:ClearAllChildren()
	if not owner then return end
	local data = PlayerData.Get(owner)
	if not data then return end
	local list = table.clone(data.Penguins)
	table.sort(list, function(a, b)
		local ra = PenguinRarities.RarityById[a.Rarity]
		local rb = PenguinRarities.RarityById[b.Rarity]
		return (ra and ra.Order or 0) > (rb and rb.Order or 0)
	end)
	local front = baseFront(base)
	for i = 1, math.min(#base.Displays, #list) do
		local ped = base.Displays[i]
		local top = ped.Position + Vector3.new(0, ped.Size.X / 2, 0)
		local rarity = PenguinRarities.RarityById[list[i].Rarity]
		local m = buildPenguin(list[i].Rarity, top, front, 0.55)
		if m then
			m.Name = "Display" .. i
			if rarity and m.PrimaryPart then
				local _, size = m:GetBoundingBox()
				rarityTag(m.PrimaryPart, rarity, size.Y * 0.5 + 1.4)
			end
			m.Parent = base.DisplayFolder
		end
	end
end

local function setShield(base, on: boolean)
	local shield = base.Model:FindFirstChild("Shield")
	if not shield then return end
	TweenService:Create(shield, TweenInfo.new(0.6), { Transparency = if on then 0.15 else 1 }):Play()
	local btn = base.Model:FindFirstChild("LockButton")
	if btn then
		btn.Color = if on then Color3.fromRGB(120, 200, 255) else Color3.fromRGB(90, 255, 160)
	end
end

local function tryLock(player: Player)
	local base = baseOf[player]
	if not base then return end
	local t = now()
	if t < base.LockedUntil then
		toast(player, "🔒 Ta base est déjà protégée !", Color3.fromRGB(150, 220, 255))
		return
	end
	if t < base.CooldownUntil then
		toast(player, "⏳ Bouclier en recharge : " .. EggShared.FormatTime(base.CooldownUntil - t), Color3.fromRGB(255, 200, 120))
		return
	end
	base.LockedUntil = t + EggShared.LOCK_DURATION
	base.CooldownUntil = base.LockedUntil + EggShared.LOCK_COOLDOWN
	base.LockToken += 1
	local token = base.LockToken
	player:SetAttribute("LockUntil", base.LockedUntil)
	player:SetAttribute("LockReadyAt", base.CooldownUntil)
	base.Model:SetAttribute("LockedUntil", base.LockedUntil)
	setShield(base, true)
	toast(player, "🔒 Bouclier activé pour 30 s !", Color3.fromRGB(150, 220, 255))
	task.delay(EggShared.LOCK_DURATION, function()
		if base.LockToken == token then
			setShield(base, false)
			if base.Owner == player then
				toast(player, "Ton bouclier est tombé !", Color3.fromRGB(255, 200, 120))
			end
		end
	end)
end

----- Porter un œuf -----
local function restoreSpeed(player: Player, c)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and c.SetSpeed and math.abs(hum.WalkSpeed - c.SetSpeed) < 0.01 then
		hum.WalkSpeed = c.OrigSpeed
	end
end

-- retire l'œuf porté (sans décider où il va) et renvoie l'enregistrement
local function takeCarry(player: Player)
	local c = carry[player]
	if not c then return nil end
	carry[player] = nil
	if c.Model then c.Model:Destroy() end
	restoreSpeed(player, c)
	if player.Parent then
		player:SetAttribute("CarryingEgg", false)
		player:SetAttribute("CarryingEggId", "")
		player:SetAttribute("CarryingStolen", false)
	end
	return c
end

local function attachCarry(player: Player, eggId: string, remaining: number?, from): boolean
	local hrp = rootOf(player)
	if not hrp or carry[player] then return false end
	local egg = PenguinRarities.EggById[eggId]
	if not egg then return false end
	local model = EggModels.Build(eggId)
	local root = model.PrimaryPart :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	model:PivotTo(hrp.CFrame * CARRY_OFFSET)
	root.Anchored = false
	local w = Instance.new("Weld")
	w.Name = "CarryWeld"
	w.Part0 = hrp
	w.Part1 = root
	w.C0 = CARRY_OFFSET
	w.Parent = root
	local bb = makeInfo(root, egg, "carry")
	if from and from.Player then
		bb.Card.Sub.Text = "🚨 Volé !"
		bb.Card.Sub.TextColor3 = RED
	elseif remaining and remaining <= 0 then
		bb.Card.Sub.Text = "Prêt à éclore"
		bb.Card.Sub.TextColor3 = GREEN
	else
		bb.Card.Sub.Text = player.DisplayName
	end
	model.Name = "Carried_" .. player.UserId
	model.Parent = carriedFolder
	pcall(function() root:SetNetworkOwner(player) end)
	local c = { EggId = eggId, Remaining = remaining, Model = model, From = from }
	local hum = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
	if hum then
		c.OrigSpeed = hum.WalkSpeed
		c.SetSpeed = hum.WalkSpeed * EggShared.CARRY_SPEED_MULT
		hum.WalkSpeed = c.SetSpeed
	end
	carry[player] = c
	player:SetAttribute("CarryingEgg", true)
	player:SetAttribute("CarryingEggId", eggId)
	player:SetAttribute("CarryingStolen", from ~= nil and from.Player ~= nil)
	return true
end

----- Œufs lâchés au sol -----
local function grabLoose(player: Player, model: Model)
	local info = looseEggs[model]
	if not info or spam(player) then return end
	if carry[player] then toast(player, "Tu portes déjà un œuf !", RED) return end
	local hrp = rootOf(player)
	if not hrp or (hrp.Position - model:GetPivot().Position).Magnitude > GRAB_DISTANCE then return end
	looseEggs[model] = nil
	model:Destroy()
	if not attachCarry(player, info.EggId, info.Remaining, nil) then return end
end

local function spawnLoose(eggId: string, remaining: number?, pos: Vector3)
	local egg = PenguinRarities.EggById[eggId]
	if not egg then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { carriedFolder, riverFolder, looseFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then table.insert(exclude, p.Character) end
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -30, 0), params)
	local y = if hit then hit.Position.Y else 0
	local model = EggModels.Build(eggId, CFrame.new(pos.X, y + EggShared.EGG_HALF_HEIGHT, pos.Z))
	makeInfo(model.PrimaryPart, egg, "loose")
	local p = makePrompt(model.PrimaryPart, "Ramasser", egg.Name, 0, "Loose", 10)
	p.Triggered:Connect(function(plr) grabLoose(plr, model) end)
	model.Parent = looseFolder
	looseEggs[model] = { EggId = eggId, Remaining = remaining, Expire = os.clock() + LOOSE_LIFETIME }
end

-- Renvoie un œuf volé dans la base de son propriétaire. true si réussi.
local function returnToOwner(c): boolean
	local owner = c.From and c.From.Player
	if not owner or not owner.Parent then return false end
	local base = baseOf[owner]
	if not base then return false end
	local nest = firstFreeNest(base, if bases[c.From.Base] == base then c.From.Nest else nil)
	if not nest then return false end
	placeEggInNest(base, nest, c.EggId, c.Remaining or PenguinRarities.EggById[c.EggId].HatchTime)
	saveEggs(base)
	return true
end

-- mode : "drop" (bouton Lâcher), "death", "leave"
local function dropCarry(player: Player, mode: string)
	local c = carry[player]
	if not c then return end
	local pos = if c.Model and c.Model.PrimaryPart then c.Model.PrimaryPart.Position else Vector3.new(0, 0, 585)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hrp then pos = (hrp :: BasePart).Position + (hrp :: BasePart).CFrame.LookVector * 4 end
	takeCarry(player)
	local egg = PenguinRarities.EggById[c.EggId]
	if c.From and c.From.Player and c.From.Player ~= player and returnToOwner(c) then
		toast(c.From.Player, "🥚 Ton " .. egg.Name .. " est revenu dans ta base !", GREEN)
		if mode == "drop" then toast(player, "L'œuf est retourné chez son propriétaire.", WHITE) end
		return
	end
	if mode == "drop" then
		spawnLoose(c.EggId, c.Remaining, pos)
		toast(player, "Tu as lâché ton " .. egg.Name .. ".", WHITE)
	end
	-- mort / départ : un œuf venant de la rivière disparaît
end

----- Rivière -----
local function grabRiver(player: Player, model: Model)
	local info = riverEggs[model]
	if not info or spam(player) then return end
	if inTrack(player) then return end
	if carry[player] then toast(player, "Tu portes déjà un œuf ! Pose-le dans ta base.", RED) return end
	local hrp = rootOf(player)
	if not hrp then return end
	if (hrp.Position - model.PrimaryPart.Position).Magnitude > GRAB_DISTANCE then return end
	if not baseOf[player] then toast(player, "Aucune base libre pour l'instant…", RED) return end
	local egg = PenguinRarities.EggById[info.EggId]
	if egg.Price > 0 then
		if not PlayerData.TrySpend(player, egg.Price) then
			toast(player, "Pas assez d'argent ! Il te faut 💰 " .. EggShared.FormatMoney(egg.Price), RED)
			return
		end
	end
	riverEggs[model] = nil
	model:Destroy()
	if not attachCarry(player, info.EggId, nil, nil) then
		if egg.Price > 0 then PlayerData.AddMoney(player, egg.Price) end
		return
	end
	toast(player, "Ramène ton " .. egg.Name .. " dans ta base !", Color3.fromRGB(150, 230, 255))
end

local totalWeight = 0
for _, e in PenguinRarities.Eggs do totalWeight += e.SpawnWeight end
local spawnRng = Random.new()
local function rollEgg(): string
	local r = spawnRng:NextNumber() * totalWeight
	for _, e in PenguinRarities.Eggs do
		r -= e.SpawnWeight
		if r <= 0 then return e.Id end
	end
	return PenguinRarities.Eggs[1].Id
end

local function spawnRiverEgg(eggId: string)
	local egg = PenguinRarities.EggById[eggId]
	local start = now()
	local model = EggModels.Build(eggId, (EggShared.RiverEggCFrame(0)))
	local root = model.PrimaryPart :: BasePart
	root:SetAttribute("RiverStart", start)
	CollectionService:AddTag(root, "RiverEgg")
	makeInfo(root, egg, "river")
	local action = if egg.Price > 0 then ("Acheter " .. EggShared.FormatMoney(egg.Price) .. " 💰") else "Attraper"
	local p = makePrompt(root, action, egg.Name, if egg.Price > 0 then 0.3 else 0, "River", 12)
	p.Triggered:Connect(function(plr) grabRiver(plr, model) end)
	if egg.Order >= 4 then
		EggModels.AddSkyBeam(model)
		local msg = if egg.Id == "cosmique" then "🌌 Un Œuf Cosmique arrive sur la rivière !" else ("✨ Un " .. egg.Name .. " arrive sur la rivière !")
		Notify:FireAllClients("Announce", { Text = msg, Color = egg.Accent })
	end
	model.Parent = riverFolder
	riverEggs[model] = { EggId = eggId, Start = start }
end

----- Couveuses : poser, voler, éclore -----
local function tryPlace(player: Player, base, nest)
	local c = carry[player]
	if not c then return end
	if baseOf[player] ~= base then return end
	if nest.Egg or nest.Busy then return end
	local hrp = rootOf(player)
	if not hrp or (hrp.Position - nest.Pad.Position).Magnitude > NEST_DISTANCE then return end
	takeCarry(player)
	local egg = PenguinRarities.EggById[c.EggId]
	placeEggInNest(base, nest, c.EggId, c.Remaining or egg.HatchTime)
	saveEggs(base)
	if c.From and c.From.Player and c.From.Player ~= player then
		toast(player, "😈 Œuf volé ! Il est à toi maintenant.", GOLD, "Steal")
		toast(c.From.Player, "😢 " .. player.DisplayName .. " a caché ton " .. egg.Name .. " dans sa base !", RED)
	else
		local rem = c.Remaining or egg.HatchTime
		if rem <= 0 then
			toast(player, "Œuf posé ! Il est prêt à éclore ✨", GREEN)
		else
			toast(player, "Œuf posé ! Éclosion dans " .. EggShared.FormatTime(rem) .. " ⏳", GREEN)
		end
	end
end

trySteal = function(thief: Player, base, nest)
	if spam(thief, 0.5) then return end
	local st = nest.Egg
	local owner = base.Owner
	if not st or nest.Busy or not owner or owner == thief then return end
	if inTrack(thief) then return end
	if carry[thief] then toast(thief, "Tu portes déjà un œuf !", RED) return end
	if not baseOf[thief] then return end
	if now() < base.LockedUntil then
		toast(thief, "🔒 Cette base est protégée par un bouclier !", Color3.fromRGB(150, 220, 255))
		return
	end
	if os.clock() - (joinedAt[owner] or 0) < EggShared.HATCH_PROTECT_NEW then
		toast(thief, "🛡️ " .. owner.DisplayName .. " vient d'arriver, laisse-lui un peu de temps !", Color3.fromRGB(150, 220, 255))
		return
	end
	local hrp = rootOf(thief)
	if not hrp or (hrp.Position - nest.Pad.Position).Magnitude > NEST_DISTANCE then return end
	clearNest(nest)
	saveEggs(base)
	if not attachCarry(thief, st.EggId, st.Remaining, { Player = owner, Base = base.Index, Nest = nest.Index }) then
		placeEggInNest(base, nest, st.EggId, st.Remaining)
		saveEggs(base)
		return
	end
	local egg = PenguinRarities.EggById[st.EggId]
	toast(owner, "🚨 " .. thief.DisplayName .. " vole ton " .. egg.Name .. " ! Touche-le pour le récupérer !", RED, "Alarm")
	toast(thief, "Vite, ramène-le dans ta base avant d'être attrapé !", GOLD)
end

local function hatchFX(base, nest, model: Model, egg, rarity, player: Player)
	local root = model.PrimaryPart :: BasePart
	local home = nest.Pad.CFrame
	for _, d in root:GetChildren() do
		if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
	end
	CollectionService:RemoveTag(root, "NestEgg")
	-- l'œuf tremble de plus en plus fort
	local t0 = os.clock()
	while os.clock() - t0 < 1.3 and model.Parent do
		local k = (os.clock() - t0) / 1.3
		local a = math.sin(os.clock() * 40) * 0.25 * k
		root.CFrame = home * CFrame.new(0, k * 0.4, 0) * CFrame.Angles(a, 0, a * 0.6)
		RunService.Heartbeat:Wait()
	end
	if not model.Parent then nest.Busy = false return end
	local center = root.Position
	-- éclats de coquille
	for i = 1, 10 do
		local frag = Instance.new("WedgePart")
		frag.Size = Vector3.new(0.2, 0.9, 0.9)
		frag.Color = if i % 3 == 0 then egg.Accent else egg.Color
		frag.Material = Enum.Material.SmoothPlastic
		frag.CanQuery = false
		frag.CanTouch = false
		frag.CollisionGroup = "Default"
		local a = i / 10 * math.pi * 2
		frag.CFrame = CFrame.new(center + Vector3.new(math.cos(a), 0.5, math.sin(a))) * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
		frag.AssemblyLinearVelocity = Vector3.new(math.cos(a) * 14, 18 + math.random() * 8, math.sin(a) * 14)
		frag.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, 0)
		frag.Parent = workspace
		TweenService:Create(frag, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), { Transparency = 1 }):Play()
		Debris:AddItem(frag, 2.4)
	end
	model:Destroy()
	-- éclat de lumière
	local flash = Instance.new("Part")
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.new(1, 1, 1)
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Material = Enum.Material.Neon
	flash.Color = rarity.Color
	flash.Transparency = 0.1
	flash.Position = center
	flash.Parent = workspace
	local light = Instance.new("PointLight")
	light.Color = rarity.Color
	light.Range = 40
	light.Brightness = 10
	light.Parent = flash
	local att = Instance.new("Attachment")
	att.Parent = flash
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	burst.Rate = 0
	burst.Lifetime = NumberRange.new(1, 2)
	burst.Speed = NumberRange.new(14, 30)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Drag = 3
	burst.Acceleration = Vector3.new(0, -6, 0)
	burst.LightEmission = 1
	burst.Color = ColorSequence.new(rarity.Color, WHITE)
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	burst.Parent = att
	local confetti = Instance.new("ParticleEmitter")
	confetti.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
	confetti.Rate = 0
	confetti.Lifetime = NumberRange.new(1.5, 2.5)
	confetti.Speed = NumberRange.new(10, 22)
	confetti.SpreadAngle = Vector2.new(60, 60)
	confetti.EmissionDirection = Enum.NormalId.Top
	confetti.Acceleration = Vector3.new(0, -14, 0)
	confetti.RotSpeed = NumberRange.new(-200, 200)
	confetti.Rotation = NumberRange.new(0, 360)
	confetti.LightEmission = 0.4
	confetti.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 200)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(120, 220, 255)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(255, 230, 110)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 255, 170)),
	})
	confetti.Size = NumberSequence.new(0.5)
	confetti.Parent = att
	burst:Emit(70 + rarity.Order * 20)
	confetti:Emit(40 + rarity.Order * 15)
	TweenService:Create(flash, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(16, 16, 16), Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(2.5), { Brightness = 0 }):Play()
	Debris:AddItem(flash, 3)
	-- le pingouin apparaît
	local floorY = nest.Pad.Position.Y - EggShared.EGG_HALF_HEIGHT
	local standOn = Vector3.new(home.X, floorY, home.Z)
	local peng = buildPenguin(rarity.Id, standOn, baseFront(base), 0.85)
	if peng then
		peng.Name = "Hatched"
		local pivot = peng:GetPivot()
		local _, size = peng:GetBoundingBox()
		if peng.PrimaryPart then
			rarityTag(peng.PrimaryPart, rarity, size.Y * 0.5 + 2).Size = UDim2.fromScale(7, 1.6)
			local l = Instance.new("PointLight")
			l.Color = rarity.Color
			l.Range = 14
			l.Brightness = 3
			l.Parent = peng.PrimaryPart
		end
		peng.Parent = nest.Model
		local cv = Instance.new("CFrameValue")
		cv.Value = pivot * CFrame.new(0, -1.5, 0)
		peng:PivotTo(cv.Value)
		local conn = cv.Changed:Connect(function(v) if peng.Parent then peng:PivotTo(v) end end)
		TweenService:Create(cv, TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = pivot * CFrame.new(0, 1.2, 0) }):Play()
		task.wait(1)
		-- petite pirouette
		local spin0 = os.clock()
		while os.clock() - spin0 < 1 and peng.Parent do
			local k = (os.clock() - spin0)
			peng:PivotTo(pivot * CFrame.new(0, 1.2 + math.sin(k * math.pi) * 0.8, 0) * CFrame.Angles(0, k * math.pi * 2, 0))
			RunService.Heartbeat:Wait()
		end
		conn:Disconnect()
		cv:Destroy()
		task.wait(2.5)
		if peng.Parent then peng:Destroy() end
	else
		task.wait(2)
	end
	nest.Busy = false
	nest.Pad:SetAttribute("Occupied", nest.Egg ~= nil)
	refreshDisplay(base, true)
end

tryHatch = function(player: Player, base, nest)
	if spam(player, 0.5) then return end
	if base.Owner ~= player then return end
	local st = nest.Egg
	if not st or nest.Busy or st.Remaining > 0 then return end
	local hrp = rootOf(player)
	if not hrp or (hrp.Position - nest.Pad.Position).Magnitude > NEST_DISTANCE then return end
	local egg = PenguinRarities.EggById[st.EggId]
	nest.Busy = true
	nest.Egg = nil
	saveEggs(base)
	local rarityId = PenguinRarities.RollRarity(st.EggId)
	local rarity = PenguinRarities.RarityById[rarityId]
	local entry = PlayerData.AddPenguin(player, rarityId)
	if not entry then
		warn("[EggService] AddPenguin a échoué pour", player.Name)
	end
	base.DisplayKey = "" -- forcer la mise à jour après l'animation
	task.spawn(hatchFX, base, nest, st.Model, egg, rarity, player)
	Notify:FireClient(player, "Reveal", { Rarity = rarityId, Egg = st.EggId })
	if rarity.Order >= 4 then
		Notify:FireAllClients("Announce", {
			Text = "🌟 " .. player.DisplayName .. " a obtenu un Pingouin " .. string.upper(rarity.Name) .. " !",
			Color = rarity.Color,
		})
	end
end

----- Initialisation des bases -----
for _, model in basesFolder:GetChildren() do
	local idx = model:GetAttribute("Index")
	if typeof(idx) ~= "number" then continue end
	local base = {
		Index = idx, Model = model, Owner = nil, Nests = {}, Displays = {},
		LockedUntil = 0, CooldownUntil = 0, LockToken = 0, DisplayKey = "",
	}
	local df = model:FindFirstChild("DisplayModels")
	if df then df:Destroy() end
	df = Instance.new("Folder")
	df.Name = "DisplayModels"
	df.Parent = model
	base.DisplayFolder = df
	for _, nm in model.Nests:GetChildren() do
		local ni = nm:GetAttribute("Index")
		local pad = nm:FindFirstChild("Pad")
		if typeof(ni) == "number" and pad then
			local nest = { Index = ni, Model = nm, Pad = pad, Egg = nil, Busy = false }
			pad:SetAttribute("BaseIndex", idx)
			pad:SetAttribute("Occupied", false)
			local place = makePrompt(pad, "Poser l'œuf", "Couveuse", 0, "Place", 9)
			place:SetAttribute("BaseIndex", idx)
			place.Triggered:Connect(function(plr) tryPlace(plr, base, nest) end)
			pad.Touched:Connect(function(hit)
				local charModel = hit:FindFirstAncestorOfClass("Model")
				local plr = charModel and Players:GetPlayerFromCharacter(charModel)
				if plr and carry[plr] and baseOf[plr] == base then
					tryPlace(plr, base, nest)
				end
			end)
			base.Nests[ni] = nest
		end
	end
	for _, ped in model.Displays:GetChildren() do
		local di = ped:GetAttribute("Index")
		if typeof(di) == "number" then base.Displays[di] = ped end
	end
	local btn = model:FindFirstChild("LockButton")
	if btn then
		local lp = makePrompt(btn, "Verrouiller", "Bouclier 30 s", 0, "Lock", 9)
		lp:SetAttribute("BaseIndex", idx)
		lp.Triggered:Connect(function(plr)
			if baseOf[plr] == base and not spam(plr) then tryLock(plr) end
		end)
	end
	local shield = model:FindFirstChild("Shield")
	if shield then shield.Transparency = 1 end
	setSign(base)
	bases[idx] = base
end

----- Joueurs -----
local function onCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	local conns = charConns[player] or {}
	charConns[player] = conns
	table.insert(conns, (hum :: Humanoid).Died:Connect(function()
		dropCarry(player, "death")
	end))
end

local function onPlayerAdded(player: Player)
	joinedAt[player] = os.clock()
	player:SetAttribute("CarryingEgg", false)
	player:SetAttribute("CarryingEggId", "")
	player:SetAttribute("LockUntil", 0)
	player:SetAttribute("LockReadyAt", 0)
	player:SetAttribute("EggJoinTime", now())
	local base
	for i = 1, #bases do
		if bases[i] and not bases[i].Owner then base = bases[i] break end
	end
	if base then
		base.Owner = player
		base.LockedUntil = 0
		base.CooldownUntil = 0
		base.LockToken += 1
		base.DisplayKey = ""
		setShield(base, false)
		baseOf[player] = base
		player:SetAttribute("BaseIndex", base.Index)
		setSign(base)
	else
		player:SetAttribute("BaseIndex", 0)
	end
	if player.Character then task.spawn(onCharacter, player, player.Character) end
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	player.CharacterRemoving:Connect(function()
		dropCarry(player, "death")
		local conns = charConns[player]
		if conns then
			for _, c in conns do c:Disconnect() end
			charConns[player] = nil
		end
	end)
	-- restaurer les œufs sauvegardés
	local data = PlayerData.WaitFor(player, 30)
	if not data or not base or baseOf[player] ~= base then return end
	if type(data.Eggs) ~= "table" then data.Eggs = {} end
	for _, e in data.Eggs do
		if type(e) == "table" and type(e.Egg) == "string" and PenguinRarities.EggById[e.Egg] then
			local nestIdx = if type(e.Nest) == "number" then e.Nest else nil
			local nest = firstFreeNest(base, nestIdx)
			if nest then
				local rem = if type(e.Remaining) == "number" and e.Remaining == e.Remaining then e.Remaining else PenguinRarities.EggById[e.Egg].HatchTime
				placeEggInNest(base, nest, e.Egg, rem)
			end
		end
	end
	saveEggs(base)
	refreshDisplay(base, true)
end

local function onPlayerRemoving(player: Player)
	dropCarry(player, "leave")
	local base = baseOf[player]
	if base then
		saveEggs(base)
		for _, nest in base.Nests do
			clearNest(nest)
		end
		base.Owner = nil
		base.LockedUntil = 0
		base.CooldownUntil = 0
		base.LockToken += 1
		setShield(base, false)
		base.DisplayKey = ""
		base.DisplayFolder:ClearAllChildren()
		setSign(base)
		baseOf[player] = nil
	end
	-- les œufs de ce joueur portés par d'autres : ils les gardent
	for _, c in carry do
		if c.From and c.From.Player == player then c.From.Player = nil end
	end
	local conns = charConns[player]
	if conns then
		for _, c in conns do c:Disconnect() end
	end
	charConns[player] = nil
	joinedAt[player] = nil
	lastAction[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in Players:GetPlayers() do task.spawn(onPlayerAdded, p) end

PlayerData.Changed.Event:Connect(function(player)
	local base = baseOf[player]
	if base then refreshDisplay(base) end
end)

Request.OnServerEvent:Connect(function(player, action)
	if typeof(action) ~= "string" or spam(player, 0.4) then return end
	if action == "Drop" then
		dropCarry(player, "drop")
	elseif action == "Lock" then
		tryLock(player)
	end
end)

----- Boucles -----
-- rivière : apparition + déplacement (10 Hz côté serveur, le client lisse à chaque image)
task.spawn(function()
	local lastSpawn = 0
	while true do
		local t = now()
		local count = 0
		for model, info in riverEggs do
			if not model.Parent then
				riverEggs[model] = nil
				continue
			end
			local cf, done = EggShared.RiverEggCFrame(t - info.Start)
			if done then
				riverEggs[model] = nil
				model:Destroy()
			else
				model.PrimaryPart.CFrame = cf
				count += 1
			end
		end
		if count < EggShared.MAX_RIVER_EGGS and os.clock() - lastSpawn >= EggShared.SPAWN_INTERVAL then
			lastSpawn = os.clock()
			local ok, err = pcall(spawnRiverEgg, rollEgg())
			if not ok then warn("[EggService] spawn :", err) end
		end
		task.wait(0.1)
	end
end)

-- couvaison (1 Hz) + œufs au sol
task.spawn(function()
	local last = os.clock()
	while true do
		task.wait(1)
		local dt = os.clock() - last
		last = os.clock()
		for _, base in bases do
			if base.Owner then
				local changed = false
				for _, nest in base.Nests do
					local st = nest.Egg
					if st and st.Remaining > 0 then
						st.Remaining = math.max(0, st.Remaining - dt)
						changed = true
						updateNestVisual(nest)
						if st.Remaining <= 0 then
							local egg = PenguinRarities.EggById[st.EggId]
							toast(base.Owner, "✨ Ton " .. egg.Name .. " est prêt à éclore !", GREEN, "Ready")
						end
					end
				end
				if changed then saveEggs(base) end
			end
		end
		for model, info in looseEggs do
			if not model.Parent or os.clock() > info.Expire then
				looseEggs[model] = nil
				if model.Parent then model:Destroy() end
			end
		end
	end
end)

-- récupération : le propriétaire touche le voleur
task.spawn(function()
	while true do
		task.wait(0.2)
		local caught = {}
		local toPlace = {}
		for thief, c in carry do
			-- pose automatique : le porteur se tient sur une couveuse libre de SA base
			local myBase = baseOf[thief]
			local r = rootOf(thief)
			if myBase and r then
				for _, nest in myBase.Nests do
					if not nest.Egg and not nest.Busy then
						local d = r.Position - nest.Pad.Position
						if Vector2.new(d.X, d.Z).Magnitude <= 3.6 and d.Y < 5 then
							table.insert(toPlace, { thief, myBase, nest })
							break
						end
					end
				end
			end
		end
		for _, item in toPlace do
			tryPlace(item[1], item[2], item[3])
		end
		for thief, c in carry do
			local owner = c.From and c.From.Player
			if owner and owner ~= thief and owner.Parent then
				local a, b = rootOf(owner), rootOf(thief)
				if a and b and (a.Position - b.Position).Magnitude <= RECOVER_DISTANCE then
					table.insert(caught, { thief, c, owner })
				end
			end
		end
		for _, item in caught do
			local thief, c, owner = item[1], item[2], item[3]
			if carry[thief] == c then
				do
					takeCarry(thief)
					local egg = PenguinRarities.EggById[c.EggId]
					if returnToOwner(c) then
						toast(owner, "💪 Tu as récupéré ton " .. egg.Name .. " !", GREEN)
					else
						attachCarry(owner, c.EggId, c.Remaining, nil)
						toast(owner, "💪 Tu as récupéré ton " .. egg.Name .. " ! Ramène-le à ta base.", GREEN)
					end
					toast(thief, "😬 " .. owner.DisplayName .. " a repris son œuf !", RED)
				end
			end
		end
	end
end)
