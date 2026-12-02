-- EggClient : interface du système d'œufs (agent Œufs)
-- HUD "Tu portes", bouton Lâcher, bouclier, toasts, annonces, panneau de révélation, guide vers la base,
-- lissage du mouvement des œufs sur la rivière, tremblement des œufs prêts, filtrage des ProximityPrompts.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local PenguinRarities = require(RS:WaitForChild("PenguinRarities"))
local EggShared = require(RS:WaitForChild("EggAssets"):WaitForChild("EggShared"))
local remotes = RS:WaitForChild("Remotes"):WaitForChild("Eggs")
local Request = remotes:WaitForChild("Request")
local Notify = remotes:WaitForChild("Notify")

-- Thème hiver : charte commune ReplicatedStorage.UITheme (agent Interfaces)
local Theme = require(RS:WaitForChild("UITheme"))
local TC = Theme.Colors
local WHITE = Color3.new(1, 1, 1)
local NAVY = TC.Night
local NAVY2 = TC.Night2
local ICE = TC.Ice
local RED = TC.Holly
local GREEN = TC.Mint

----- Helpers UI -----
local new = Theme.new
local function corner(parent, r)
	return Theme.Corner(parent, r or 14)
end
local function stroke(parent, color, th)
	return new("UIStroke", { Color = color or WHITE, Thickness = th or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end
local function label(parent, text, size, color, props)
	local l = Theme.Title(parent, text, size, props)
	l.TextColor3 = color or WHITE
	return l
end
local function button(parent, text, size, variant, props, opts)
	props = props or {}
	props.TextSize = size
	return Theme.Button(parent, text, variant, props, opts)
end

----- ScreenGui -----
local gui = new("ScreenGui", { Name = "EggUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))
Theme.AutoScale(gui, 1280, 720, 0.55, 1.25)

-- Bandeau « Tu portes » : panneau givré enneigé
local carryFrame = Theme.Panel(gui, { Name = "Carry", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128), Size = UDim2.fromOffset(520, 64), Visible = false, Corner = 20, CapHeight = 14, Lumps = 6, Drips = 3, Seed = 5 })
local carryStroke = carryFrame:FindFirstChild("PanelStroke")
local carryDot = new("Frame", { Name = "EggDot", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 2), Size = UDim2.fromOffset(34, 42), BackgroundColor3 = WHITE, ZIndex = 2 }, carryFrame)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, carryDot)
stroke(carryDot, WHITE, 2)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(170, 185, 215)) }, carryDot)
local carryText = label(carryFrame, "Tu portes : …", 22, WHITE, {
	Name = "CarryText", Position = UDim2.fromOffset(60, 2), Size = UDim2.new(1, -200, 1, -4), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, ZIndex = 2,
})
new("UITextSizeConstraint", { MaxTextSize = 24 }, carryText)
local dropBtn = button(carryFrame, "Lâcher", 21, "danger", { Name = "DropButton", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 2), Size = UDim2.fromOffset(122, 44), ZIndex = 3 }, { CapHeight = 8 })
Theme.Pill(carryFrame, "⭐ Ramène l'œuf à ta base et marche sur une couveuse !", Color3.fromRGB(210, 238, 255), { Name = "Hint", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -14), Size = UDim2.fromOffset(0, 28) })

-- Bouton bouclier (à droite) + barre de recharge
local lockBtn = button(gui, "🔒 Verrouiller", 22, "primary", {
	Name = "LockButton", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(188, 58), Visible = false,
}, { CapHeight = 11, Drips = 2 })
local lockBar = Theme.ProgressBar(lockBtn, { Name = "Recharge", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 7), Size = UDim2.new(1, -24, 0, 9), Visible = false })
local lockSub = label(lockBtn, "Bouclier 30 s", 15, Color3.fromRGB(220, 240, 255), {
	Name = "Sub", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 19), Size = UDim2.fromOffset(188, 18),
})
Theme.Tooltip(lockBtn, "Protège les œufs de ta base pendant 30 s")

-- Annonce : bannière aurore
local announce = new("Frame", {
	Name = "Announce", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -130), Size = UDim2.fromOffset(700, 64),
	BackgroundColor3 = WHITE, BackgroundTransparency = 0.03, Visible = false, ZIndex = 5,
}, gui)
corner(announce, 22)
local announceStroke = stroke(announce, WHITE, 3)
local announceGrad = new("UIGradient", { Color = ColorSequence.new(NAVY2, NAVY) }, announce)
Theme.SnowCap(announce, { Height = 14, Inset = 22, Lumps = 6, Drips = 3, Seed = 9, ZOffset = 4 })
local auroraRibbon = new("Frame", { Name = "Aurora", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -40, 0, 5), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 6 }, announce)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, auroraRibbon)
local auroraGrad = new("UIGradient", { Color = Theme.AuroraSequence }, auroraRibbon)
local announceText = label(announce, "", 28, WHITE, { Name = "Text", Size = UDim2.new(1, -40, 1, -12), Position = UDim2.fromOffset(20, 2), TextScaled = true, ZIndex = 6 })
new("UITextSizeConstraint", { MaxTextSize = 30 }, announceText)

-- Flash d'alarme (bords rouges baie de houx)
local alarm = new("Frame", { Name = "Alarm", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, gui)
local alarmStroke = new("UIStroke", { Color = RED, Thickness = 18, Transparency = 1 }, alarm)

-- Panneau de révélation : rayons de la couleur de rareté + flocons
local reveal = Theme.Panel(gui, { Name = "Reveal", Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(500, 350), Visible = false, ZIndex = 20, Corner = 26, Icicles = 10, Seed = 21, StrokeThickness = 4 })
local revealStroke = reveal:FindFirstChild("PanelStroke")
local revealGrad = reveal:FindFirstChild("PanelGradient")
local revealScale = new("UIScale", { Scale = 1 }, reveal)
local rays = new("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 0 }, reveal)
local rayBars = {}
for i = 1, 8 do
	local bar = new("Frame", { Name = "Ray", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 300), BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = (i - 1) * 22.5, ZIndex = 0 }, rays)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1),
	}) }, bar)
	rayBars[i] = bar
end
local glow = new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(170, 170), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, ZIndex = 1 }, rays)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, glow)
Theme.Snowfall(reveal, { Count = 22, ZIndex = 1 })
label(reveal, "Tu as obtenu :", 26, Color3.fromRGB(210, 230, 255), { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 34), ZIndex = 22 })
local revealName = label(reveal, "", 44, WHITE, { Name = "RarityName", Position = UDim2.fromOffset(20, 80), Size = UDim2.new(1, -40, 0, 90), TextScaled = true, TextWrapped = false, ZIndex = 22 })
new("UITextSizeConstraint", { MaxTextSize = 54 }, revealName)
local revealStats = label(reveal, "", 20, WHITE, { Name = "Stats", Position = UDim2.fromOffset(20, 186), Size = UDim2.new(1, -40, 0, 56), ZIndex = 22, FontFace = Theme.Fonts.Bold })
local revealEgg = label(reveal, "", 16, Color3.fromRGB(190, 210, 240), { Name = "EggName", Position = UDim2.fromOffset(20, 240), Size = UDim2.new(1, -40, 0, 22), ZIndex = 22, FontFace = Theme.Fonts.Body })
local revealOk = button(reveal, "Super !", 26, "success", { Name = "OkButton", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(210, 52), ZIndex = 23 }, { CapHeight = 11, Drips = 2 })

----- Toasts (empilement commun UITheme : pas de chevauchement avec ceux de PenguinClient) -----
local function showToast(text: string, color: Color3?)
	Theme.Notify(text, color or ICE)
end

local function flashAlarm()
	alarm.Visible = true
	task.spawn(function()
		for _ = 1, 3 do
			alarmStroke.Transparency = 0.15
			TweenService:Create(alarmStroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			task.wait(0.45)
		end
		alarm.Visible = false
	end)
end

----- Annonces (bannière aurore) -----
local announceQueue = {}
local announcing = false
-- En haut normalement ; en bas pendant la glisse et l'écran de résultat, pour ne rien recouvrir
local function announceSlots()
	local st = player:GetAttribute("State")
	if st == "Sliding" or st == "Result" then
		return "bottom", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -22), UDim2.new(0.5, 0, 1, 130), UDim2.fromOffset(600, 54)
	end
	return "top", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 58), UDim2.new(0.5, 0, 0, -130), UDim2.fromOffset(700, 64)
end
local function runAnnounce()
	if announcing then return end
	announcing = true
	while #announceQueue > 0 do
		local a = table.remove(announceQueue, 1)
		announceText.Text = a.Text
		announceStroke.Color = a.Color:Lerp(WHITE, 0.3)
		announceGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, TC.Mint:Lerp(NAVY, 0.55)),
			ColorSequenceKeypoint.new(0.5, a.Color:Lerp(NAVY, 0.55)),
			ColorSequenceKeypoint.new(1, TC.Violet:Lerp(NAVY, 0.5)),
		})
		local mode, anchor, shown, hidden, size = announceSlots()
		announce.AnchorPoint = anchor
		announce.Size = size
		announce.Visible = true
		announce.Position = hidden
		TweenService:Create(announce, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = shown }):Play()
		local t0 = os.clock()
		while os.clock() - t0 < 4 do
			local e = os.clock() - t0
			announceGrad.Offset = Vector2.new(math.sin(e * 3) * 0.3, 0)
			auroraGrad.Offset = Vector2.new(math.sin(e * 2) * 0.4, 0)
			local m2, anchor2, shown2, _, size2 = announceSlots()
			if m2 ~= mode then
				mode = m2
				announce.AnchorPoint = anchor2
				announce.Size = size2
				announce.Position = shown2
			end
			task.wait()
		end
		local _, _, _, hidden2 = announceSlots()
		TweenService:Create(announce, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = hidden2 }):Play()
		task.wait(0.4)
	end
	announce.Visible = false
	announcing = false
end

----- Révélation -----
local revealToken = 0
local function closeReveal()
	revealToken += 1
	local tok = revealToken
	TweenService:Create(revealScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
	task.delay(0.22, function()
		if tok == revealToken then reveal.Visible = false end
	end)
end
revealOk.Activated:Connect(closeReveal)

local function pct(x: number): string
	return string.format("%d", math.floor(x * 100 + 0.5))
end

local function showReveal(rarityId: string, eggId: string)
	local r = PenguinRarities.RarityById[rarityId]
	local egg = PenguinRarities.EggById[eggId]
	if not r then return end
	revealToken += 1
	local tok = revealToken
	local upperName = string.upper(r.Name):gsub("é", "É"):gsub("è", "È")
	revealName.Text = "Pingouin " .. upperName .. " !"
	revealName.TextColor3 = r.Color:Lerp(WHITE, 0.15)
	if revealStroke then revealStroke.Color = r.Color:Lerp(WHITE, 0.2) end
	for _, bar in rayBars do
		bar.BackgroundColor3 = r.Color:Lerp(WHITE, 0.35)
	end
	glow.BackgroundColor3 = r.Color
	if revealGrad then
		revealGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, r.Color:Lerp(NAVY, 0.5)),
			ColorSequenceKeypoint.new(0.4, r.Color:Lerp(NAVY, 0.75)),
			ColorSequenceKeypoint.new(1, NAVY),
		})
	end
	revealStats.Text = string.format("⚡ Vitesse x%.2f   💨 Glisse +%s %%   💰 Argent +%s %%", r.Speed, pct(1 - r.Glide), pct(r.Money))
	revealEgg.Text = if egg then ("Éclos de ton " .. egg.Name .. " • il t'attend dans ta collection !") else ""
	reveal.Visible = true
	revealScale.Scale = 0.2
	TweenService:Create(revealScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	Theme.FlakeBurst(gui, 18 + r.Order * 8, { r.Color, r.Color:Lerp(WHITE, 0.5), WHITE, TC.Ice })
	task.spawn(function()
		local t0 = os.clock()
		while tok == revealToken and os.clock() - t0 < 7 do
			local e = os.clock() - t0
			for i, bar in rayBars do
				bar.Rotation = (i - 1) * 22.5 + e * 30
			end
			local s = 170 + math.sin(os.clock() * 4) * 18
			glow.Size = UDim2.fromOffset(s, s)
			task.wait()
		end
		if tok == revealToken then closeReveal() end
	end)
end

----- Réception des messages -----
Notify.OnClientEvent:Connect(function(kind, payload)
	if type(payload) ~= "table" then return end
	if kind == "Toast" then
		showToast(tostring(payload.Text), typeof(payload.Color) == "Color3" and payload.Color or nil)
		if payload.Kind == "Alarm" then flashAlarm() end
	elseif kind == "Announce" then
		table.insert(announceQueue, { Text = tostring(payload.Text), Color = typeof(payload.Color) == "Color3" and payload.Color or WHITE })
		task.spawn(runAnnounce)
	elseif kind == "Reveal" then
		task.delay(1.4, showReveal, payload.Rarity, payload.Egg)
	end
end)

----- Boutons -----
dropBtn.Activated:Connect(function()
	Request:FireServer("Drop")
end)
lockBtn.Activated:Connect(function()
	Request:FireServer("Lock")
end)

----- Guide vers la base -----
local guideBeam = nil
local guideAtt0 = nil
local guideAtt1 = nil
local baseMarker = nil

local function myBaseModel()
	local idx = player:GetAttribute("BaseIndex")
	if typeof(idx) ~= "number" or idx <= 0 then return nil end
	local hub = workspace:FindFirstChild("Hub")
	local bases = hub and hub:FindFirstChild("Bases")
	return bases and bases:FindFirstChild("Base" .. idx)
end

local function clearGuide()
	if guideBeam then guideBeam:Destroy() guideBeam = nil end
	if guideAtt0 then guideAtt0:Destroy() guideAtt0 = nil end
	if guideAtt1 then guideAtt1:Destroy() guideAtt1 = nil end
end

local function updateMarker()
	local base = myBaseModel()
	local g = base and base:FindFirstChild("Guide")
	if baseMarker and baseMarker.Parent ~= g then
		baseMarker:Destroy()
		baseMarker = nil
	end
	if g and not baseMarker then
		local col = EggShared.BaseColors[player:GetAttribute("BaseIndex")] or ICE
		baseMarker = new("BillboardGui", {
			Name = "MyBaseMarker", Size = UDim2.fromOffset(150, 44), StudsOffset = Vector3.new(0, 10, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 1000,
		}, g)
		-- plaque givrée avec un peu de neige dessus
		local plate = new("Frame", { Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.08, ZIndex = 1 }, baseMarker)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, plate)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 100, 165), Color3.fromRGB(12, 24, 54)) }, plate)
		new("UIStroke", { Color = col:Lerp(WHITE, 0.2), Thickness = 3 }, plate)
		local cap = new("Frame", { Name = "SnowCap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.03), Size = UDim2.fromScale(0.78, 0.22), BackgroundColor3 = TC.Snow, ZIndex = 3 }, plate)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, cap)
		local t = label(baseMarker, "⭐ Ta base", 26, col:Lerp(WHITE, 0.3), { Name = "Text", Position = UDim2.fromScale(0.06, 0.14), Size = UDim2.fromScale(0.88, 0.78), ZIndex = 2 })
		t.TextScaled = true
	end
end

local function updateGuide()
	local carrying = player:GetAttribute("CarryingEgg") == true
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local base = myBaseModel()
	local target = base and base:FindFirstChild("Guide")
	if baseMarker then
		local t = baseMarker:FindFirstChild("Text")
		if t then t.Text = if carrying then "⬇ Pose l'œuf ici !" else "⭐ Ta base" end
		baseMarker.Size = if carrying then UDim2.fromOffset(240, 60) else UDim2.fromOffset(150, 44)
	end
	if not (carrying and hrp and target) then
		clearGuide()
		return
	end
	if guideBeam and guideAtt0 and guideAtt0.Parent == hrp and guideAtt1 and guideAtt1.Parent == target then return end
	clearGuide()
	local col = EggShared.BaseColors[player:GetAttribute("BaseIndex")] or ICE
	guideAtt0 = new("Attachment", { Name = "EggGuide0", Position = Vector3.new(0, -2.4, 0) }, hrp)
	guideAtt1 = new("Attachment", { Name = "EggGuide1", Position = Vector3.new(0, -5, 0) }, target)
	guideBeam = new("Beam", {
		Name = "EggGuideBeam", Attachment0 = guideAtt0, Attachment1 = guideAtt1, FaceCamera = true,
		Width0 = 1.6, Width1 = 1.6, Texture = "rbxasset://textures/particles/sparkles_main.dds", TextureMode = Enum.TextureMode.Static,
		TextureLength = 3, TextureSpeed = -1.5, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(col:Lerp(WHITE, 0.4), col), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 0.1) }),
		Segments = 20,
	}, hrp)
end

----- État du joueur -> UI -----
local function refreshCarry()
	local carrying = player:GetAttribute("CarryingEgg") == true
	local egg = PenguinRarities.EggById[player:GetAttribute("CarryingEggId") or ""]
	local wasVisible = carryFrame.Visible
	carryFrame.Visible = carrying
	if carrying and egg then
		local stolen = player:GetAttribute("CarryingStolen") == true
		carryText.Text = (if stolen then "😈 Tu as volé : " else "Tu portes : ") .. egg.Name
		carryDot.BackgroundColor3 = egg.Color
		carryStroke.Color = egg.Color:Lerp(WHITE, 0.3)
		if not wasVisible then
			carryFrame.Position = UDim2.new(0.5, 0, 1, -100)
			TweenService:Create(carryFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 1, -128) }):Play()
		end
	end
	updateGuide()
end
player:GetAttributeChangedSignal("CarryingEgg"):Connect(refreshCarry)
player:GetAttributeChangedSignal("CarryingEggId"):Connect(refreshCarry)
player:GetAttributeChangedSignal("CarryingStolen"):Connect(refreshCarry)
player:GetAttributeChangedSignal("BaseIndex"):Connect(function()
	updateMarker()
	updateGuide()
end)
player.CharacterAdded:Connect(function()
	task.wait(0.5)
	updateGuide()
end)
refreshCarry()
updateMarker()

-- bouton bouclier : texte + recharge (et sécurité pour le guide)
task.spawn(function()
	while true do
		local idx = player:GetAttribute("BaseIndex")
		local inHub = player:GetAttribute("Zone") ~= "Track"
		lockBtn.Visible = typeof(idx) == "number" and idx > 0 and inHub
		if lockBtn.Visible then
			local t = workspace:GetServerTimeNow()
			local lockUntil = player:GetAttribute("LockUntil") or 0
			local readyAt = player:GetAttribute("LockReadyAt") or 0
			if t < lockUntil then
				lockBtn.Text = "🛡️ " .. EggShared.FormatTime(lockUntil - t)
				Theme.SetVariant(lockBtn, "success")
				lockSub.Text = "Base protégée"
				lockBar.Frame.Visible = true
				lockBar.Set((lockUntil - t) / (EggShared.LOCK_DURATION or 30))
			elseif t < readyAt then
				lockBtn.Text = "⏳ " .. EggShared.FormatTime(readyAt - t)
				Theme.SetVariant(lockBtn, "disabled")
				lockSub.Text = "Recharge du bouclier"
				local total = if (lockUntil > 0 and readyAt > lockUntil) then (readyAt - lockUntil) else (EggShared.LOCK_COOLDOWN or 60)
				lockBar.Frame.Visible = true
				lockBar.Set(1 - (readyAt - t) / math.max(1, total))
			else
				lockBtn.Text = "🔒 Verrouiller"
				Theme.SetVariant(lockBtn, "primary")
				lockSub.Text = "Bouclier 30 s"
				lockBar.Frame.Visible = false
			end
		end
		if not baseMarker then updateMarker() end
		if player:GetAttribute("CarryingEgg") == true and not guideBeam then updateGuide() end
		task.wait(0.25)
	end
end)

----- Filtrage des ProximityPrompts (local) -----
local function filterPrompts()
	local carrying = player:GetAttribute("CarryingEgg") == true
	local myBase = player:GetAttribute("BaseIndex") or 0
	local myId = player.UserId
	for _, p in CollectionService:GetTagged("EggPrompt") do
		if not p:IsA("ProximityPrompt") then continue end
		local kind = p:GetAttribute("Kind")
		local holder = p.Parent
		local enabled = true
		if kind == "River" or kind == "Loose" then
			enabled = not carrying
		elseif kind == "Steal" then
			local owner = holder and holder:GetAttribute("OwnerUserId")
			enabled = not carrying and owner ~= myId and myBase > 0
		elseif kind == "Hatch" then
			local owner = holder and holder:GetAttribute("OwnerUserId")
			enabled = owner == myId and holder:GetAttribute("Ready") == true
		elseif kind == "Place" then
			enabled = carrying and p:GetAttribute("BaseIndex") == myBase and holder ~= nil and holder:GetAttribute("Occupied") ~= true
		elseif kind == "Lock" then
			enabled = p:GetAttribute("BaseIndex") == myBase
		end
		if p.Enabled ~= enabled then p.Enabled = enabled end
	end
end
task.spawn(function()
	while true do
		local ok, err = pcall(filterPrompts)
		if not ok then warn("[EggClient] prompts :", err) end
		task.wait(0.2)
	end
end)

----- Mouvement fluide des œufs -----
RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	for _, root in CollectionService:GetTagged("RiverEgg") do
		if root:IsA("BasePart") and root.Anchored then
			local start = root:GetAttribute("RiverStart")
			if typeof(start) == "number" then
				root.CFrame = (EggShared.RiverEggCFrame(t - start))
			end
		end
	end
	local c = os.clock()
	for _, root in CollectionService:GetTagged("NestEgg") do
		if root:IsA("BasePart") and root.Anchored then
			local home = root:GetAttribute("Home")
			if typeof(home) == "CFrame" then
				if root:GetAttribute("Wobble") == true then
					local ready = root:GetAttribute("Ready") == true
					local amp = if ready then 0.12 else 0.07
					local phase = c * (if ready then 16 else 11)
					local burst = math.max(0, math.sin(c * 2.2))
					local hop = if ready then math.abs(math.sin(c * 3)) * 0.35 else 0
					root.CFrame = home * CFrame.new(0, hop, 0) * CFrame.Angles(math.sin(phase) * amp * burst, 0, math.cos(phase * 1.3) * amp * burst)
				else
					root.CFrame = home * CFrame.Angles(0, math.sin(c * 0.8) * 0.15, 0)
				end
			end
		end
	end
end)
