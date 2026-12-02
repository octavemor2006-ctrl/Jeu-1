-- PenguinClient : interface (hub + piste), barre de puissance, contrôles, caméra de glisse, sensations
-- Propriétaire : agent Monture. La lumière/ambiance est gérée par WorldFXClient (agent Beauté).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Config = require(RS:WaitForChild("Config"))
local Rarities = require(RS:WaitForChild("PenguinRarities"))
local Remotes = RS:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")
local ShopRemote = Remotes:WaitForChild("Shop")
local RunRemote = Remotes:WaitForChild("Run")
local FXRemote = Remotes:WaitForChild("FX")
local camera = Workspace.CurrentCamera

-- Thème hiver : charte commune ReplicatedStorage.UITheme (agent Interfaces) ---------------------
local Theme = require(RS:WaitForChild("UITheme"))
local TC = Theme.Colors
local NAVY = TC.Night
local NAVY2 = TC.Night2
local ICE = TC.Ice
local GOLD = TC.Gold
local GREEN = TC.Mint
local RED = TC.Holly
local GREY = TC.Disabled
local WHITE = Color3.new(1, 1, 1)
local SOFT = TC.Muted

local new = Theme.new
local function round(inst, r)
	Theme.Corner(inst, r or 12)
end
local function label(parent, text, size, color, props)
	return Theme.Label(parent, text, size, color, props)
end
local function button(parent, text, size, variant, props, opts)
	props = props or {}
	props.TextSize = size
	return Theme.Button(parent, text, variant, props, opts)
end
local function fmt(n)
	local s = tostring(math.floor(n or 0))
	local r = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	r = r:gsub("^ ", "")
	return r
end
local function getState()
	return player:GetAttribute("State") or "Loading"
end
local function getZone()
	return player:GetAttribute("Zone") or "Hub"
end
local function pct(x)
	return math.floor(x * 100 + 0.5)
end
local function rarityStats(r)
	local lines = {}
	if r.Speed > 1 then table.insert(lines, "⚡ +" .. pct(r.Speed - 1) .. " % vitesse") end
	if r.Glide < 1 then table.insert(lines, "🧊 +" .. pct(1 - r.Glide) .. " % glisse") end
	if r.Money > 0 then table.insert(lines, Config.CurrencyIcon .. " +" .. pct(r.Money) .. " % argent") end
	if #lines == 0 then return "Stats de base" end
	return table.concat(lines, "\n")
end

-- Interface -------------------------------------------------------------------------
local gui = new("ScreenGui", { Name = "PenguinUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5, IgnoreGuiInset = false }, player:WaitForChild("PlayerGui"))
Theme.AutoScale(gui, 1150, 680, 0.55, 1.15)

-- Argent : plaque de glace + pastilles map / monture
local moneyFrame = Theme.Plate(gui, { Name = "MoneyPlate", Position = UDim2.fromOffset(16, 18), Size = UDim2.fromOffset(236, 54) }, { Seed = 4, Lumps = 4 })
local coinIcon = new("Frame", { Name = "Coin", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = WHITE, ZIndex = 2 }, moneyFrame)
round(coinIcon, 19)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), Color3.fromRGB(220, 140, 25)) }, coinIcon)
new("UIStroke", { Color = Color3.fromRGB(255, 248, 210), Thickness = 2 }, coinIcon)
label(coinIcon, Config.CurrencyIcon, 22, WHITE, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
local moneyLabel = Theme.Title(moneyFrame, "0", 30, { Name = "Amount", Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -68, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, TextScaled = true, ZIndex = 2 })
new("UITextSizeConstraint", { MaxTextSize = 30 }, moneyLabel)
do
	local ts = moneyLabel:FindFirstChild("TextStroke")
	if ts then ts.Color = Color3.fromRGB(70, 35, 0) end
end
local infoStack = new("Frame", { Name = "InfoPills", Position = UDim2.fromOffset(18, 82), Size = UDim2.fromOffset(300, 60), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, infoStack)
local _, mapLabel = Theme.Pill(infoStack, "", WHITE, { Name = "MapPill", LayoutOrder = 1 })
local _, mountLabel = Theme.Pill(infoStack, "", WHITE, { Name = "MountPill", LayoutOrder = 2 })

-- Menu latéral : blocs de glace enneigés (hub + piste au repos)
local sideMenu = new("Frame", { Name = "SideMenu", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.5, 30), Size = UDim2.fromOffset(224, 290), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }, sideMenu)
local glideBtn = button(sideMenu, "🏁  Glisser !", 27, "success", { Name = "GlideButton", Size = UDim2.fromOffset(224, 68), LayoutOrder = 1 }, { CapHeight = 12, Drips = 2 })
local penguinsBtn = button(sideMenu, "🐧  Mes pingouins", 21, "violet", { Name = "PenguinsButton", Size = UDim2.fromOffset(224, 56), LayoutOrder = 2 }, { CapHeight = 10 })
local badge = new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = RED, Visible = false, ZIndex = 20 }, penguinsBtn)
round(badge, 13)
new("UIStroke", { Color = WHITE, Thickness = 2 }, badge)
Theme.Title(badge, "!", 18, { Size = UDim2.fromScale(1, 1), ZIndex = 21 })
local badgeScale = new("UIScale", {}, badge)
TweenService:Create(badgeScale, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 }):Play()
local shopBtn = button(sideMenu, "🛒  Boutique", 21, "primary", { Name = "ShopButton", Size = UDim2.fromOffset(224, 56), LayoutOrder = 3 }, { CapHeight = 10 })
local hubBtn = button(sideMenu, "🏠  Retour au hub", 19, "secondary", { Name = "HubButton", Size = UDim2.fromOffset(224, 50), LayoutOrder = 4 })
Theme.Tooltip(glideBtn, "Monte sur ton pingouin et file sur ta piste !")
Theme.Tooltip(penguinsBtn, "Ta collection de pingouins")
Theme.Tooltip(shopBtn, "Améliorations, fourrures et maps")

-- HUD de glisse : compteur de distance en haut
local hud = new("Frame", { Name = "SlideHud", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(400, 128), BackgroundTransparency = 1, Visible = false }, gui)
local distPlate = Theme.Plate(hud, { Name = "DistancePlate", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(250, 66) }, { Variant = "night", Seed = 8, Lumps = 4, CapHeight = 14 })
local distLabel = Theme.Title(distPlate, "0 m", 50, { Name = "Distance", Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), TextScaled = true, ZIndex = 2 })
new("UITextSizeConstraint", { MaxTextSize = 50 }, distLabel)
local speedLabel = label(hud, "", 19, ICE, { Name = "Speed", Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 22) })
local prog = Theme.ProgressBar(hud, { Name = "TrackProgress", Position = UDim2.fromOffset(24, 102), Size = UDim2.new(1, -48, 0, 14) })
local progBack, progFill = prog.Frame, prog.Fill
local recordTick = new("Frame", { Name = "RecordTick", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(4, 24), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 5 }, progBack)
label(recordTick, "🏆", 14, GOLD, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(24, 18) })
local steerHint, steerHintText = Theme.Pill(gui, "◀ ▶  /  A D  pour esquiver !", WHITE, { Name = "SteerHint", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(0, 38), Visible = false })
steerHintText.TextSize = 21

-- Barre de puissance : thermomètre de glace (froid → aurore)
local TUBE_W = 440
local powerFrame = new("Frame", { Name = "PowerGauge", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128), Size = UDim2.fromOffset(TUBE_W + 44, 60), BackgroundTransparency = 1, Visible = false }, gui)
local tube = new("Frame", { Name = "Tube", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 40, 0.5, 0), Size = UDim2.fromOffset(TUBE_W, 30), BackgroundColor3 = NAVY, BackgroundTransparency = 0.12, ZIndex = 2 }, powerFrame)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, tube)
new("UIStroke", { Color = WHITE, Thickness = 3 }, tube)
local powerClip = new("Frame", { Name = "Level", Size = UDim2.fromScale(0, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 }, tube)
local powerFill = new("Frame", { Name = "Fill", Size = UDim2.fromOffset(TUBE_W, 30), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, powerClip)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, powerFill)
new("UIGradient", { Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(160, 230, 255)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(80, 190, 255)),
	ColorSequenceKeypoint.new(0.65, Color3.fromRGB(90, 240, 190)),
	ColorSequenceKeypoint.new(0.85, Color3.fromRGB(170, 120, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 120, 220)),
}) }, powerFill)
local fillShine = new("Frame", { Name = "Shine", Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -20, 0, 8), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 4 }, powerFill)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fillShine)
for i = 1, 9 do
	new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(i / 10, 0, 1, -3), Size = UDim2.fromOffset(2, i == 5 and 12 or 7), BackgroundColor3 = WHITE, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 5 }, tube)
end
Theme.SnowCap(tube, { Height = 10, Inset = 18, Lumps = 4, Drips = 2, Seed = 12, ZOffset = 6 })
local bulb = new("Frame", { Name = "Bulb", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 30, 0.5, 0), Size = UDim2.fromOffset(58, 58), BackgroundColor3 = WHITE, ZIndex = 4 }, powerFrame)
round(bulb, 29)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(210, 248, 255), Color3.fromRGB(50, 150, 235)) }, bulb)
new("UIStroke", { Color = WHITE, Thickness = 3 }, bulb)
Theme.Title(bulb, "❄", 30, { Size = UDim2.fromScale(1, 1), ZIndex = 5 })
local marker = new("Frame", { Name = "Marker", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 46), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 7 }, tube)
round(marker, 4)
new("UIStroke", { Thickness = 2, Color = NAVY }, marker)
local powerText = Theme.Title(powerFrame, "PUISSANCE", 21, { Name = "PowerText", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 20, 0, -6), Size = UDim2.fromOffset(340, 26) })

-- Bouton principal
local mainBtn = button(gui, "", 26, "primary", { Name = "MainButton", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(340, 70), Visible = false }, { CapHeight = 13, Drips = 2 })

-- Boutons de direction (tactile / souris) : galets de glace
local steerL = button(gui, "◀", 48, "secondary", { Name = "SteerLeft", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -30), Size = UDim2.fromOffset(110, 110), BackgroundTransparency = 0.3, Visible = false }, { Corner = 55, CapInset = 26, CapHeight = 12, Drips = 2 })
local steerR = button(gui, "▶", 48, "secondary", { Name = "SteerRight", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -30), Size = UDim2.fromOffset(110, 110), BackgroundTransparency = 0.3, Visible = false }, { Corner = 55, CapInset = 26, CapHeight = 12, Drips = 2 })

-- Chargement
local loadingLabel = Theme.Title(gui, "❄  Chargement…", 32, { Name = "Loading", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 50) })

-- Message temporaire (empilement commun avec les œufs : UITheme.Notify)
local function toast(msg, good, color)
	Theme.Notify(msg, color or (good and GREEN or RED))
end

-- Flash plein écran (impact / boost / record)
local flashFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0 }, gui)
local function flash(color, alpha)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = alpha
	TweenService:Create(flashFrame, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
end

-- Lignes de vitesse
local speedLinesFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 }, gui)
local speedLines = {}
for i = 1, 26 do
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WHITE, BorderSizePixel = 0, BackgroundTransparency = 1, Size = UDim2.fromOffset(120, 2), ZIndex = 0 }, speedLinesFrame)
	speedLines[i] = { f = f, life = 0 }
end

-- Flocons (record) : remplacent les confettis
local function confetti(n)
	Theme.FlakeBurst(gui, n or 50)
end

-- Fondu de transition hub <-> piste : blanc neige
local fadeGui = new("ScreenGui", { Name = "PenguinFade", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50 }, player.PlayerGui)
local fadeFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, Active = false }, fadeGui)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 226, 250)), Rotation = 90 }, fadeFrame)
local fadeFlake = new("TextLabel", { BackgroundTransparency = 1, Text = "❄", TextSize = 90, FontFace = Theme.Fonts.Bold, TextColor3 = Color3.fromRGB(130, 195, 245), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -34), Size = UDim2.fromOffset(120, 110), TextTransparency = 1 }, fadeFrame)
local fadeText = new("TextLabel", { BackgroundTransparency = 1, Text = "🐧  En selle !", TextSize = 44, FontFace = Theme.Fonts.Title, TextColor3 = TC.Night2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 64), TextTransparency = 1 }, fadeFrame)
local fadeToken = 0
local function fade(on)
	fadeToken += 1
	local my = fadeToken
	local ti = TweenInfo.new(on and 0.35 or 0.55, Enum.EasingStyle.Quad)
	if on then
		fadeText.Text = (getZone() == "Track") and "❄️  Retour au hub…" or "🐧  En selle !"
	end
	TweenService:Create(fadeFrame, ti, { BackgroundTransparency = on and 0 or 1 }):Play()
	TweenService:Create(fadeText, ti, { TextTransparency = on and 0 or 1 }):Play()
	TweenService:Create(fadeFlake, ti, { TextTransparency = on and 0 or 1, Rotation = on and 30 or 0 }):Play()
	if on then
		task.delay(4, function()
			if fadeToken == my then fade(false) end -- sécurité
		end)
	end
end

-- Résultat de course : grand panneau givré -----------------------------------------------
local resultFrame = Theme.Panel(gui, { Name = "ResultPanel", Size = UDim2.fromOffset(500, 410), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 8, Icicles = 11, Seed = 11 })
Theme.Snowfall(resultFrame, { Count = 22 })
Theme.Title(resultFrame, "🏁  Glissade terminée !", 32, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 40), ZIndex = 9 })
local resDist = Theme.Title(resultFrame, "", 28, { Name = "Distance", Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 34), TextColor3 = TC.Frost, ZIndex = 9 })
local earnPlate = Theme.Plate(resultFrame, { Name = "EarnPlate", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), Size = UDim2.fromOffset(290, 58), ZIndex = 9 }, { Variant = "night", SnowCap = false })
local earnStroke = earnPlate:FindFirstChild("PlateStroke")
if earnStroke then earnStroke.Color = GOLD end
local resEarned = Theme.Title(earnPlate, "", 40, { Name = "Earned", Size = UDim2.fromScale(1, 1), TextColor3 = GOLD, ZIndex = 10 })
do
	local ts = resEarned:FindFirstChild("TextStroke")
	if ts then ts.Color = Color3.fromRGB(70, 35, 0) end
end
local resRarity = label(resultFrame, "", 19, WHITE, { Name = "Rarity", Position = UDim2.fromOffset(20, 176), Size = UDim2.new(1, -40, 0, 26), ZIndex = 9 })
local resDetails = label(resultFrame, "", 17, SOFT, { Name = "Details", Position = UDim2.fromOffset(30, 208), Size = UDim2.new(1, -60, 0, 110), FontFace = Theme.Fonts.Body, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 9 })
local replayBtn = button(resultFrame, "▶  Rejouer", 24, "success", { Name = "ReplayButton", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -22), Size = UDim2.new(0.5, -30, 0, 56), ZIndex = 9 })
local resHubBtn = button(resultFrame, "🏠  Retour au hub", 20, "primary", { Name = "ResultHubButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -22), Size = UDim2.new(0.5, -30, 0, 56), ZIndex = 9 })

local lastResult = nil
local function fillResult()
	local r = lastResult
	if not r then return end
	resDist.Text = "Distance : " .. fmt(r.distance) .. " m"
	resEarned.Text = "+ " .. fmt(r.earned) .. " " .. Config.CurrencyIcon
	local rar = Rarities.RarityById[r.rarityId or "commun"]
	if rar then
		resRarity.Text = "🐧 Pingouin " .. rar.Name .. (rar.Money > 0 and ("  •  +" .. pct(rar.Money) .. " % " .. Config.CurrencyIcon) or "") .. (rar.Speed > 1 and ("  •  +" .. pct(rar.Speed - 1) .. " % vitesse") or "")
		resRarity.TextColor3 = rar.Color
	else
		resRarity.Text = ""
	end
	local lines = {}
	if r.newRecord then table.insert(lines, "🏆 Nouveau record personnel !") else table.insert(lines, "Record : " .. fmt(r.best) .. " m") end
	if r.noHit then table.insert(lines, "✨ Sans collision : +" .. pct(Config.NoHitBonus) .. " %") end
	if r.furBonus and r.furBonus > 0 then table.insert(lines, "🧥 Bonus fourrure : +" .. pct(r.furBonus) .. " %") end
	if r.mapReward and r.mapReward ~= 1 then table.insert(lines, "🗺️ Récompense de la map : x" .. r.mapReward) end
	if r.reachedEnd then table.insert(lines, "🎉 Tu as atteint la ligne d'arrivée !") end
	if r.hits and r.hits > 0 then table.insert(lines, "Obstacles touchés : " .. r.hits) end
	resDetails.Text = table.concat(lines, "\n")
end
RunRemote.OnClientEvent:Connect(function(res)
	if typeof(res) ~= "table" then return end
	lastResult = res
	fillResult()
	if res.newRecord then
		task.delay(0.7, function() confetti(70) end)
	end
end)

-- Panneaux (boutique / pingouins) --------------------------------------------------------
local openPanel = nil -- nil | "shop" | "penguins"
local updateStateUI -- défini plus bas

local function makePanel(title, w, h, name)
	local f, close = Theme.Panel(gui, { Name = name, Size = UDim2.fromOffset(w, h), Title = title, Close = true, Visible = false, ZIndex = 10, Icicles = 12, Seed = w + h })
	Theme.Snowfall(f, { Count = 16 })
	return f, close
end

-- Boutique ------------------------------------------------------------------------------
local shopTab = "Upgrades"
local shopFrame, closeBtn = makePanel("🛒  Boutique", 770, 500, "ShopPanel")
local _, shopMoneyText = Theme.Pill(shopFrame, "", GOLD, { Name = "ShopMoney", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -76, 0, 22), Size = UDim2.fromOffset(0, 34), ZIndex = 11 })
shopMoneyText.TextSize = 20
shopMoneyText.FontFace = Theme.Fonts.Title
local tabButtons = {}
local tabDefs = { { "Upgrades", "💪 Améliorations" }, { "Furs", "🧥 Fourrures" }, { "Maps", "🗺️ Maps" } }
for i, def in ipairs(tabDefs) do
	tabButtons[def[1]] = Theme.Tab(shopFrame, def[2], { Name = "Tab" .. def[1], Position = UDim2.fromOffset(24 + (i - 1) * 204, 72), Size = UDim2.fromOffset(194, 44), TextSize = 19, ZIndex = 11 })
end
local shopList = new("ScrollingFrame", {
	Name = "ShopList", Position = UDim2.fromOffset(16, 128), Size = UDim2.new(1, -32, 1, -144), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = TC.Frost, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11,
}, shopFrame)
new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, shopList)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }, shopList)

local function parseSet(str)
	local set = {}
	for id in string.gmatch(str or "", "[^,]+") do
		set[id] = true
	end
	return set
end

local function shopAction(action, id)
	local ok, success, msg = pcall(function()
		return ShopRemote:InvokeServer(action, id)
	end)
	if not ok then
		toast("Erreur de connexion", false)
	else
		toast(msg or "", success)
	end
	return ok and success
end

-- Icônes de la boutique (tuiles de glace)
local function iconTile(parent, colorTop, colorBottom)
	local ic = new("Frame", { Name = "Icon", Size = UDim2.fromOffset(70, 70), Position = UDim2.fromOffset(20, 13), BackgroundColor3 = WHITE, ZIndex = 12 }, parent)
	round(ic, 16)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(colorTop, colorBottom) }, ic)
	new("UIStroke", { Color = WHITE, Thickness = 2.5, Transparency = 0.15 }, ic)
	local shine = new("Frame", { Name = "Shine", Position = UDim2.fromOffset(7, 5), Size = UDim2.new(1, -14, 0, 16), BackgroundColor3 = WHITE, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 12 }, ic)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shine)
	Theme.SnowCap(ic, { Height = 8, Inset = 10, Lumps = 2, Drips = 1, Seed = 2, ZOffset = 6 })
	return ic
end
local function emojiIcon(parent, emoji, colorTop, colorBottom)
	local ic = iconTile(parent, colorTop, colorBottom)
	label(ic, emoji, 38, WHITE, { Size = UDim2.fromScale(1, 1), ZIndex = 14 })
	return ic
end
-- Petit pingouin dessiné aux couleurs de la fourrure
local function furIcon(parent, fur)
	local ic = iconTile(parent, Color3.fromRGB(205, 238, 255), Color3.fromRGB(85, 145, 215))
	local body = new("Frame", { Name = "Body", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.fromOffset(40, 52), BackgroundColor3 = fur.Body, ZIndex = 13 }, ic)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, body)
	new("UIStroke", { Color = TC.Night, Thickness = 1.5, Transparency = 0.25 }, body)
	local belly = new("Frame", { Name = "Belly", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(26, 33), BackgroundColor3 = fur.Belly, ZIndex = 14 }, body)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, belly)
	for _, x in ipairs({ 13, 27 }) do
		local eye = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, 13), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = WHITE, ZIndex = 15 }, body)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, eye)
		local pupil = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.55, 0.55), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = TC.Night, ZIndex = 16 }, eye)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, pupil)
	end
	local beak = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20, 21), Size = UDim2.fromOffset(10, 6), BackgroundColor3 = Color3.fromRGB(255, 170, 40), ZIndex = 15 }, body)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, beak)
	if fur.Light or fur.Effect then
		label(ic, "✨", 18, WHITE, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 4), Size = UDim2.fromOffset(22, 22), ZIndex = 17 })
	end
	return ic
end

-- Carte givrée d'objet : icône, nom, description, niveaux/étiquettes, prix en or, état, bouton
local function addCard(order, accent, buildIcon, title, desc, opts)
	local card = Theme.Card(shopList, accent, { Size = UDim2.new(1, 0, 0, 96), LayoutOrder = order, ZIndex = 11 }, { HaloHeight = 1, HaloAlpha = opts.Highlight and 0.55 or 0.8 })
	local st = card:FindFirstChild("CardStroke")
	if opts.Highlight and st then
		st.Color = GOLD
		st.Thickness = 3.5
		st.Transparency = 0
		st:SetAttribute("BaseThickness", 3.5)
	end
	buildIcon(card)
	Theme.Title(card, title, 23, { Name = "ItemName", Position = UDim2.fromOffset(106, 9), Size = UDim2.new(1, -306, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
	label(card, desc, 15, SOFT, { Name = "Desc", Position = UDim2.fromOffset(106, 38), Size = UDim2.new(1, -306, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, FontFace = Theme.Fonts.Body, ZIndex = 12 })
	if opts.MaxLevel then
		-- niveaux en petites pastilles de glace
		local pips = new("Frame", { Name = "Levels", Position = UDim2.fromOffset(106, 76), Size = UDim2.new(1, -306, 0, 9), BackgroundTransparency = 1, ZIndex = 12 }, card)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, pips)
		for i = 1, opts.MaxLevel do
			local on = i <= (opts.Level or 0)
			local p = new("Frame", { Size = UDim2.fromOffset(20, 9), BackgroundColor3 = on and WHITE or NAVY, BackgroundTransparency = on and 0 or 0.25, ZIndex = 12, LayoutOrder = i }, pips)
			new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, p)
			new("UIStroke", { Color = TC.Frost, Thickness = 1, Transparency = 0.45 }, p)
			if on then new("UIGradient", { Color = ColorSequence.new(ICE, GREEN) }, p) end
		end
	elseif opts.Chips then
		local chips = new("Frame", { Name = "Chips", Position = UDim2.fromOffset(106, 72), Size = UDim2.new(1, -306, 0, 20), BackgroundTransparency = 1, ZIndex = 12 }, card)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, chips)
		for i, ch in ipairs(opts.Chips) do
			local _, l = Theme.Pill(chips, ch[1], ch[2] or WHITE, { Size = UDim2.fromOffset(0, 20), ZIndex = 12, LayoutOrder = i })
			l.TextSize = 13
		end
	end
	-- colonne de droite : prix en or (ou état) + bouton
	local tagText, tagColor = nil, nil
	if opts.Price then
		tagText, tagColor = Config.CurrencyIcon .. " " .. fmt(opts.Price), GOLD
	elseif opts.Status then
		tagText, tagColor = opts.Status, opts.StatusColor or GREEN
	end
	if tagText then
		local tag = new("Frame", { Name = opts.Price and "PriceTag" or "StatusTag", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 9), Size = UDim2.fromOffset(176, 28), BackgroundColor3 = NAVY, BackgroundTransparency = 0.3, ZIndex = 12 }, card)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, tag)
		new("UIStroke", { Color = tagColor, Thickness = 1.5, Transparency = 0.15 }, tag)
		local tl = Theme.Title(tag, tagText, 20, { Name = "Text", Size = UDim2.fromScale(1, 1), TextColor3 = tagColor, ZIndex = 13 })
		if opts.Price then
			local ts = tl:FindFirstChild("TextStroke")
			if ts then ts.Color = Color3.fromRGB(70, 35, 0) end
		end
	end
	local btn = Theme.Button(card, opts.BtnText, opts.Variant, { Name = "Action", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -9), Size = UDim2.fromOffset(176, 42), TextSize = 18, ZIndex = 12 }, { CapHeight = 8 })
	if opts.OnClick then
		btn.Activated:Connect(opts.OnClick)
	end
	return card
end

local function rebuildShop()
	for _, c in ipairs(shopList:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	for id, b in pairs(tabButtons) do
		Theme.SetTabActive(b, id == shopTab)
	end
	local money = player:GetAttribute("Money") or 0
	local cur = Config.CurrencyIcon
	shopMoneyText.Text = cur .. " " .. fmt(money)
	local function buyOpts(price, onClick, verb)
		local can = money >= price
		return { Price = price, BtnText = can and (verb or "Acheter") or ("Manque " .. fmt(price - money)), Variant = can and "success" or "disabled", OnClick = onClick }
	end

	if shopTab == "Upgrades" then
		local UP_COLORS = {
			Power = { Color3.fromRGB(255, 205, 130), Color3.fromRGB(225, 85, 60) },
			Glide = { Color3.fromRGB(120, 190, 255), Color3.fromRGB(35, 80, 185) },
		}
		for i, id in ipairs(Config.UpgradeOrder) do
			local u = Config.Upgrades[id]
			local lvl = player:GetAttribute(id) or 0
			local desc
			if id == "Power" then
				desc = string.format("Niveau %d/%d — vitesse max : %d → %d", lvl, u.Max, Config.LaunchSpeed(lvl), Config.LaunchSpeed(math.min(lvl + 1, u.Max)))
			else
				desc = string.format("Niveau %d/%d — %s", lvl, u.Max, u.Desc)
			end
			local cols = UP_COLORS[id] or { ICE, TC.IceDeep }
			local o
			if lvl >= u.Max then
				o = { Status = "⭐ Niveau max", StatusColor = GOLD, BtnText = "MAX", Variant = "gold", Highlight = true }
			else
				local cost = Config.UpgradeCost(id, lvl)
				o = buyOpts(cost, function()
					shopAction("BuyUpgrade", id)
				end)
			end
			o.Level, o.MaxLevel = lvl, u.Max
			addCard(i, (lvl >= u.Max) and GOLD or ICE, function(card) emojiIcon(card, u.Icon, cols[1], cols[2]) end, u.Name, desc, o)
		end
	elseif shopTab == "Furs" then
		local owned = parseSet(player:GetAttribute("OwnedFurs"))
		local equipped = player:GetAttribute("Fur")
		for i, f in ipairs(Config.Furs) do
			local chips = {}
			if f.Bonus > 0 then table.insert(chips, { "+" .. pct(f.Bonus) .. " % " .. cur, GOLD }) end
			if f.Light then table.insert(chips, { "✨ Brille", ICE }) end
			if #chips == 0 then chips = { { "Cosmétique", SOFT } } end
			local o
			if equipped == f.Id then
				o = { Status = "★ Équipée", StatusColor = GOLD, BtnText = "✔ Équipée", Variant = "owned", Highlight = true }
			elseif owned[f.Id] then
				o = { Status = "✔ Possédée", StatusColor = GREEN, BtnText = "Équiper", Variant = "primary", OnClick = function() shopAction("EquipFur", f.Id) end }
			else
				o = buyOpts(f.Price, function() shopAction("BuyFur", f.Id) end)
			end
			o.Chips = chips
			addCard(i, f.Body:Lerp(WHITE, 0.25), function(card) furIcon(card, f) end, f.Name, f.Desc, o)
		end
	else
		local owned = parseSet(player:GetAttribute("OwnedMaps"))
		local current = player:GetAttribute("Map")
		for i, mp in ipairs(Config.Maps) do
			local colors = mp.Colors or {}
			local top = (colors.Lane or ICE):Lerp(WHITE, 0.35)
			local bottom = colors.Trim or TC.IceDeep
			local chips = { { "Récompenses x" .. tostring(mp.Reward or 1), GOLD } }
			if mp.Length then table.insert(chips, { "📏 " .. fmt(mp.Length) .. " m", ICE }) end
			local o
			if current == mp.Id then
				o = { Status = "★ Sélectionnée", StatusColor = GOLD, BtnText = "✔ Sélectionnée", Variant = "owned", Highlight = true }
			elseif owned[mp.Id] then
				o = { Status = "✔ Débloquée", StatusColor = GREEN, BtnText = "Choisir", Variant = "primary", OnClick = function() shopAction("SelectMap", mp.Id) end }
			else
				o = buyOpts(mp.Price, function() shopAction("BuyMap", mp.Id) end, "Débloquer")
			end
			o.Chips = chips
			addCard(i, bottom:Lerp(WHITE, 0.2), function(card) emojiIcon(card, mp.Icon, top, bottom) end, mp.Name, mp.Desc, o)
		end
	end
end

-- Mes pingouins ----------------------------------------------------------------------------
local penguinsFrame, penguinsClose = makePanel("🐧  Mes pingouins", 730, 520, "PenguinsPanel")
label(penguinsFrame, "Fais éclore des œufs dans le hub pour trouver des pingouins plus rares et plus rapides !", 16, SOFT, { Position = UDim2.fromOffset(24, 60), Size = UDim2.new(1, -100, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Fonts.Body, ZIndex = 11 })
local penguinsList = new("ScrollingFrame", {
	Name = "PenguinsList", Position = UDim2.fromOffset(16, 92), Size = UDim2.new(1, -32, 1, -108), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = TC.Frost, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11,
}, penguinsFrame)
new("UIGridLayout", { CellSize = UDim2.fromOffset(208, 276), CellPadding = UDim2.fromOffset(14, 16), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, penguinsList)
new("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 10) }, penguinsList)
local spinning = {}

local function readPenguins()
	local raw = player:GetAttribute("Penguins")
	if type(raw) ~= "string" or raw == "" then return {} end
	local ok, list = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok or type(list) ~= "table" then return {} end
	return list
end

local function makePreview(parent, rarityId, locked, color)
	local tint = color or ICE
	local vf = new("ViewportFrame", {
		Name = "Preview", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 126),
		BackgroundColor3 = locked and Color3.fromRGB(26, 38, 72) or tint:Lerp(WHITE, 0.45),
		Ambient = Color3.fromRGB(175, 180, 200), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, 0.4), ZIndex = 12,
	}, parent)
	round(vf, 12)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 140, 190)), Rotation = 90 }, vf)
	new("UIStroke", { Color = locked and GREY or tint:Lerp(WHITE, 0.5), Thickness = 2, Transparency = 0.2 }, vf)
	local folder = RS:FindFirstChild("PenguinPreviews")
	local srcModel = folder and folder:FindFirstChild(rarityId)
	if srcModel then
		local m = srcModel:Clone()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Trail") then d:Destroy() end
		end
		m.Parent = vf
		local cam = new("Camera", { FieldOfView = 38 }, vf)
		-- cadrage automatique (s'adapte à la taille de chaque modèle de pingouin)
		local ok, bcf, bsize = pcall(function() return m:GetBoundingBox() end)
		if ok and bsize and bsize.Magnitude > 0 then
			local center = bcf.Position
			local radius = bsize.Magnitude / 2
			cam.CFrame = CFrame.lookAt(center + Vector3.new(9, 4.1, -11.2).Unit * radius * 2.15, center)
		else
			cam.CFrame = CFrame.lookAt(Vector3.new(9, 6, -12), Vector3.new(0, 1.9, -0.8))
		end
		vf.CurrentCamera = cam
		if not locked then
			table.insert(spinning, { model = m, base = m:GetPivot(), phase = math.random() * 6 })
		end
	end
	if locked then
		vf.ImageColor3 = Color3.fromRGB(40, 52, 92)
		Theme.Title(vf, "?", 56, { Size = UDim2.fromScale(1, 1), ZIndex = 13, TextColor3 = Color3.fromRGB(150, 175, 220) })
	end
	return vf
end

local function rebuildPenguins()
	table.clear(spinning)
	for _, c in ipairs(penguinsList:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local list = readPenguins()
	local counts, firstId = {}, {}
	for _, p in ipairs(list) do
		if type(p) == "table" and Rarities.RarityById[p.Rarity] then
			counts[p.Rarity] = (counts[p.Rarity] or 0) + 1
			firstId[p.Rarity] = firstId[p.Rarity] or p.Id
		end
	end
	local equippedId = player:GetAttribute("EquippedPenguin")
	local equippedRarity = player:GetAttribute("EquippedRarity")
	for _, p in ipairs(list) do
		if p.Id == equippedId then
			firstId[p.Rarity] = p.Id
		end
	end
	for _, r in ipairs(Rarities.Rarities) do
		local n = counts[r.Id] or 0
		local owned = n > 0
		-- triés par rareté : les plus rares possédés d'abord, puis les verrouillés
		local order = owned and (100 - r.Order) or (200 + r.Order)
		local isEq = owned and equippedRarity == r.Id
		local card = Theme.Card(penguinsList, owned and r.Color or GREY, { Name = "Penguin_" .. r.Id, LayoutOrder = order, ZIndex = 11 }, { Edge = false, HaloHeight = 0.8, HaloAlpha = owned and 0.45 or 0.88 })
		local cs = card:FindFirstChild("CardStroke")
		if cs then
			cs.Color = isEq and GOLD or (owned and r.Color or GREY)
			cs.Thickness = isEq and 4 or 2.5
			cs:SetAttribute("BaseThickness", cs.Thickness)
			cs.Transparency = owned and 0 or 0.5
		end
		makePreview(card, r.Id, not owned, r.Color)
		if owned then
			Theme.Pill(card, "×" .. n, WHITE, { Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(0, 24), ZIndex = 14 })
		end
		if isEq then
			local tag = Theme.Pill(card, "★ Monture", GOLD, { Name = "Equipped", Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(0, 24), ZIndex = 14, BackgroundColor3 = Color3.fromRGB(60, 40, 5) })
			local ts = tag:FindFirstChildOfClass("UIStroke")
			if ts then ts.Color = GOLD end
			Theme.SnowCap(card, { Height = 12, Inset = 18, Lumps = 4, Drips = 2, Seed = r.Order, ZOffset = 8 })
		end
		Theme.Title(card, owned and r.Name or "???", 24, { Name = "RarityName", Position = UDim2.fromOffset(8, 140), Size = UDim2.new(1, -16, 0, 28), ZIndex = 12, TextColor3 = owned and r.Color:Lerp(WHITE, 0.15) or GREY })
		label(card, owned and rarityStats(r) or ("Rareté " .. r.Name .. "\nPas encore obtenu"), 15, SOFT, { Name = "Stats", Position = UDim2.fromOffset(10, 170), Size = UDim2.new(1, -20, 0, 52), ZIndex = 12, FontFace = Theme.Fonts.Body, TextYAlignment = Enum.TextYAlignment.Top })
		local btnText, variant, onClick
		if not owned then
			btnText, variant = "🔒 Verrouillé", "disabled"
		elseif isEq then
			btnText, variant = "✔ Équipé", "owned"
		else
			btnText, variant = "Équiper", "success"
			local pid = firstId[r.Id]
			onClick = function()
				shopAction("EquipPenguin", pid)
			end
		end
		local b = Theme.Button(card, btnText, variant, { Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -28, 0, 42), TextSize = 19, ZIndex = 12 }, { CapHeight = 8 })
		if onClick then b.Activated:Connect(onClick) end
	end
end

local function setPanel(name)
	openPanel = name
	shopFrame.Visible = (name == "shop")
	penguinsFrame.Visible = (name == "penguins")
	if name == "shop" then
		rebuildShop()
		Theme.Pop(shopFrame)
	end
	if name == "penguins" then
		badge.Visible = false
		rebuildPenguins()
		Theme.Pop(penguinsFrame)
	end
	updateStateUI()
end
shopBtn.Activated:Connect(function() setPanel(openPanel == "shop" and nil or "shop") end)
penguinsBtn.Activated:Connect(function() setPanel(openPanel == "penguins" and nil or "penguins") end)
closeBtn.Activated:Connect(function() setPanel(nil) end)
penguinsClose.Activated:Connect(function() setPanel(nil) end)
for id, b in pairs(tabButtons) do
	b.Activated:Connect(function()
		shopTab = id
		rebuildShop()
	end)
end
replayBtn.Activated:Connect(function() ActionRemote:FireServer("Replay") end)
resHubBtn.Activated:Connect(function() ActionRemote:FireServer("Hub") end)
hubBtn.Activated:Connect(function() ActionRemote:FireServer("Hub") end)
glideBtn.Activated:Connect(function()
	if player:GetAttribute("CarryingEgg") == true then
		toast("Pose ton œuf avant de glisser !", false)
		return
	end
	setPanel(nil)
	ActionRemote:FireServer("Glide")
end)

-- État de l'interface ------------------------------------------------------------------------
local resultReady = false
local lastMoney = nil
function updateStateUI()
	local st = getState()
	local zone = getZone()
	local onTrack = (zone == "Track")
	local panel = openPanel ~= nil
	loadingLabel.Visible = (st == "Loading")
	mainBtn.Visible = onTrack and (st == "Idle" or st == "Charging") and not panel
	if st == "Idle" then
		mainBtn.Text = "⚡  CHARGER   [Espace]"
		Theme.SetVariant(mainBtn, "primary")
	elseif st == "Charging" then
		mainBtn.Text = "🚀  LANCER !"
		Theme.SetVariant(mainBtn, "gold")
	end
	powerFrame.Visible = onTrack and (st == "Charging") and not panel
	local sliding = onTrack and st == "Sliding"
	hud.Visible = sliding
	steerL.Visible = sliding
	steerR.Visible = sliding
	if not sliding then steerHint.Visible = false end
	sideMenu.Visible = (st ~= "Loading") and ((not onTrack) or st == "Idle" or st == "Result")
	glideBtn.Visible = not onTrack
	hubBtn.Visible = onTrack and st == "Idle"
	resultFrame.Visible = onTrack and (st == "Result") and resultReady and not panel
	local mapCfg = Config.MapById[player:GetAttribute("Map") or "snow"]
	mapLabel.Text = mapCfg and (mapCfg.Icon .. " " .. mapCfg.Name) or ""
	local rar = Rarities.RarityById[player:GetAttribute("EquippedRarity") or "commun"]
	if rar then
		mountLabel.Text = "🐧 Monture : " .. rar.Name
		mountLabel.TextColor3 = rar.Color:Lerp(WHITE, 0.2)
	end
	local money = player:GetAttribute("Money") or 0
	moneyLabel.Text = fmt(money)
	if lastMoney and money ~= lastMoney then
		Theme.Pop(moneyFrame, money > lastMoney and 1.12 or 0.92, 0.35)
	end
	lastMoney = money
end

-- Contrôles ---------------------------------------------------------------------------------------
local function currentPower()
	local start = player:GetAttribute("ChargeStart")
	if not start then return 0 end
	local t = Workspace:GetServerTimeNow() - start
	local phase = (t / Config.ChargePeriod) % 1
	return 1 - math.abs(2 * phase - 1)
end

local function primaryAction()
	if openPanel or getZone() ~= "Track" then return end
	local st = getState()
	if st == "Idle" then
		ActionRemote:FireServer("Charge")
	elseif st == "Charging" then
		ActionRemote:FireServer("Release", currentPower())
	end
end
mainBtn.Activated:Connect(primaryAction)

local keyLeft, keyRight, btnLeft, btnRight = false, false, false, false
local sentSteer = 0
local function pushSteer()
	local v = ((keyRight or btnRight) and 1 or 0) - ((keyLeft or btnLeft) and 1 or 0)
	if getZone() ~= "Track" then v = 0 end
	if v ~= sentSteer then
		sentSteer = v
		ActionRemote:FireServer("Steer", v)
	end
end

local function bindSteerButton(btn, setter)
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			setter(true)
			pushSteer()
		end
	end)
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			setter(false)
			pushSteer()
		end
	end)
end
bindSteerButton(steerL, function(v) btnLeft = v end)
bindSteerButton(steerR, function(v) btnRight = v end)

UIS.InputBegan:Connect(function(input, processed)
	if processed or getZone() ~= "Track" then return end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.A or kc == Enum.KeyCode.Left then
		keyLeft = true
		pushSteer()
	elseif kc == Enum.KeyCode.D or kc == Enum.KeyCode.Right then
		keyRight = true
		pushSteer()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		primaryAction()
	end
end)
UIS.InputEnded:Connect(function(input)
	local kc = input.KeyCode
	if kc == Enum.KeyCode.A or kc == Enum.KeyCode.Left then
		keyLeft = false
		pushSteer()
	elseif kc == Enum.KeyCode.D or kc == Enum.KeyCode.Right then
		keyRight = false
		pushSteer()
	end
end)

-- Sur la piste : Espace = charger/lancer (remplace le saut, pour rester en selle)
local trackBound = false
local function setTrackControls(on)
	if on == trackBound then return end
	trackBound = on
	if on then
		ContextActionService:BindActionAtPriority("PenguinPrimary", function(_, state)
			if state == Enum.UserInputState.Begin then primaryAction() end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	else
		ContextActionService:UnbindAction("PenguinPrimary")
		keyLeft, keyRight, btnLeft, btnRight = false, false, false, false
		pushSteer()
	end
	pcall(function() GuiService.TouchControlsEnabled = not on end)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not on)
	end
end

-- HUD (barre de puissance, distance, vitesse, record) ----------------------------------------------
local function getRoot()
	local folder = Workspace:FindFirstChild("Penguins")
	local model = folder and folder:FindFirstChild(tostring(player.UserId))
	return model and model:FindFirstChild("Root")
end

local smoothSpeed = 0
local bestAtStart = 0
local recordCelebrated = false

local lastState = nil
local function onStateChanged()
	local st = getState()
	if st == lastState then return end
	lastState = st
	if st == "Result" then
		resultReady = false
		fillResult()
		task.delay(0.7, function()
			if getState() == "Result" then
				resultReady = true
				updateStateUI()
				Theme.Pop(resultFrame, 0.8, 0.4)
				Theme.FlakeBurst(gui, 26)
			end
		end)
	else
		resultReady = false
	end
	if st == "Sliding" then
		bestAtStart = player:GetAttribute("Best") or 0
		recordCelebrated = false
		steerHint.Visible = true
		task.delay(3.5, function() steerHint.Visible = false end)
	end
	updateStateUI()
end
player:GetAttributeChangedSignal("State"):Connect(onStateChanged)

local function onZoneChanged()
	local onTrack = getZone() == "Track"
	setTrackControls(onTrack)
	if onTrack and openPanel == "shop" then setPanel(nil) end
	updateStateUI()
end
player:GetAttributeChangedSignal("Zone"):Connect(onZoneChanged)
player.CharacterAdded:Connect(function()
	trackBound = not (getZone() == "Track")
	setTrackControls(getZone() == "Track")
end)

local function onDataChanged()
	updateStateUI()
	if openPanel == "shop" then rebuildShop() end
end
for _, a in ipairs({ "Money", "Power", "Glide", "Fur", "Map", "OwnedFurs", "OwnedMaps", "EquippedRarity" }) do
	player:GetAttributeChangedSignal(a):Connect(onDataChanged)
end

-- Nouveaux pingouins / équipement : mise à jour en direct du panneau
local knownCount = #readPenguins()
local function onPenguinsChanged()
	local list = readPenguins()
	if #list > knownCount and knownCount > 0 then
		local newest = list[#list]
		local r = newest and Rarities.RarityById[newest.Rarity]
		if openPanel ~= "penguins" then badge.Visible = true end
		if r then toast("🐣 Nouveau pingouin " .. r.Name .. " dans ta collection !", true, r.Color) end
	end
	knownCount = #list
	if openPanel == "penguins" then rebuildPenguins() end
	updateStateUI()
end
player:GetAttributeChangedSignal("Penguins"):Connect(onPenguinsChanged)
player:GetAttributeChangedSignal("EquippedPenguin"):Connect(function()
	if openPanel == "penguins" then rebuildPenguins() end
	updateStateUI()
end)

RunService.RenderStepped:Connect(function(dt)
	local st = getState()
	if st == "Charging" then
		local p = currentPower()
		marker.Position = UDim2.fromScale(p, 0.5)
		powerClip.Size = UDim2.fromScale(p, 1)
		powerText.Text = "PUISSANCE  " .. math.floor(p * 100) .. "%"
	elseif st == "Sliding" and getZone() == "Track" then
		local root = getRoot()
		if root then
			local dist = math.max(0, -root.Position.Z)
			distLabel.Text = fmt(dist) .. " m"
			local v = root.AssemblyLinearVelocity
			speedLabel.Text = "Vitesse : " .. math.floor(Vector3.new(v.X, 0, v.Z).Magnitude) .. " m/s"
			local mapCfg = Config.MapById[player:GetAttribute("Map") or "snow"]
			local len = mapCfg and mapCfg.Length or 5000
			progFill.Size = UDim2.fromScale(math.clamp(dist / len, 0, 1), 1)
			recordTick.Visible = bestAtStart > 0
			recordTick.Position = UDim2.fromScale(math.clamp(bestAtStart / len, 0, 1), 0.5)
			if bestAtStart > 0 and dist > bestAtStart and not recordCelebrated then
				recordCelebrated = true
				toast("🏆  NOUVEAU RECORD !", true, GOLD)
				flash(GOLD, 0.6)
				confetti(40)
				distLabel.TextColor3 = GOLD
			elseif not recordCelebrated then
				distLabel.TextColor3 = WHITE
			end
		end
	end
	-- Panneau pingouins : aperçus qui tournent
	if openPanel == "penguins" then
		local t = os.clock()
		for _, sp in ipairs(spinning) do
			if sp.model.Parent then
				sp.model:PivotTo(sp.base * CFrame.Angles(0, math.sin(t * 0.8 + sp.phase) * 0.6, 0))
			end
		end
	end
end)

-- Caméra ------------------------------------------------------------------------------------------------
local camPos, camLook = nil, nil
local shake = 0
local fovKick = 0
local camState = nil
local scripted = false

local function updateSpeedLines(dt, factor)
	for _, ln in ipairs(speedLines) do
		ln.life -= dt
		if factor <= 0.02 then
			ln.f.BackgroundTransparency = 1
		elseif ln.life <= 0 then
			ln.life = 0.06 + math.random() * 0.12
			local a = math.random() * math.pi * 2
			local r = 0.42 + math.random() * 0.18
			ln.f.Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r * 0.95)
			ln.f.Rotation = math.deg(a)
			ln.f.Size = UDim2.fromOffset(60 + factor * 260 * (0.6 + math.random() * 0.4), 2 + math.floor(factor * 2))
			ln.f.BackgroundTransparency = 1 - factor * (0.35 + math.random() * 0.35)
		end
	end
end

RunService:BindToRenderStep("PenguinCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local root = (getZone() == "Track") and getRoot() or nil
	if not root then
		if scripted then
			scripted = false
			camPos = nil
			camera.CameraType = Enum.CameraType.Custom
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then camera.CameraSubject = hum end
			camera.FieldOfView = 70
		end
		smoothSpeed = 0
		updateSpeedLines(dt, 0)
		return
	end
	scripted = true
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local st = getState()
	if st ~= camState then
		if st == "Idle" or st == "Charging" then camPos = nil end -- on se replace d'un coup au départ
		camState = st
	end

	local v = root.AssemblyLinearVelocity
	local speed = (st == "Sliding") and Vector3.new(v.X, 0, v.Z).Magnitude or 0
	smoothSpeed += (speed - smoothSpeed) * math.min(1, dt * 6)

	local p = root.Position
	local desiredPos, desiredLook
	if st == "Sliding" or st == "Result" then
		desiredPos = p + Vector3.new(0, 10 + smoothSpeed * 0.02, 21 + smoothSpeed * 0.06)
		desiredLook = p + Vector3.new(0, 2.5, -24 - smoothSpeed * 0.12)
	else
		desiredPos = p + Vector3.new(7, 5.5, 14)
		desiredLook = p + Vector3.new(0, 3, -6)
	end
	if not camPos then
		camPos, camLook = desiredPos, desiredLook
	end
	local alpha = 1 - math.exp(-dt * 12)
	camPos = camPos:Lerp(desiredPos, alpha)
	camLook = camLook:Lerp(desiredLook, alpha)
	if st == "Sliding" then
		-- pas de retard sur l'axe de glisse
		camPos = Vector3.new(camPos.X, camPos.Y, desiredPos.Z)
		camLook = Vector3.new(camLook.X, camLook.Y, desiredLook.Z)
	end

	shake = math.max(0, shake - dt * 3)
	fovKick = math.max(0, fovKick - dt * 22)
	local factor = math.clamp((smoothSpeed - 50) / 150, 0, 1)
	local rumble = (st == "Sliding") and factor * 0.08 or 0
	local amp = shake + rumble
	local offset = Vector3.new((math.random() - 0.5) * amp, (math.random() - 0.5) * amp, 0)
	camera.CFrame = CFrame.lookAt(camPos + offset, camLook)
	local targetFov = 70 + math.clamp(smoothSpeed / 200, 0, 1) * 30 + fovKick
	camera.FieldOfView += (targetFov - camera.FieldOfView) * math.min(1, dt * 8)
	updateSpeedLines(dt, (st == "Sliding") and factor or 0)
end)

FXRemote.OnClientEvent:Connect(function(kind, a, b)
	if kind == "Hit" then
		shake = 1.4 + (tonumber(a) or 0.5) * 1.8
		flash(RED, 0.55)
	elseif kind == "Boost" then
		fovKick = 16
		flash(ICE, 0.6)
	elseif kind == "Fade" then
		fade(a == true)
	elseif kind == "Toast" then
		if typeof(a) == "string" then toast(a, b == true) end
	elseif kind == "Teleport" then
		-- retour au hub : le client possède son personnage, il se replace lui-même
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and typeof(a) == "CFrame" then
			if hum then
				hum.Sit = false
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
			char:PivotTo(a)
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp then hrp.AssemblyLinearVelocity = Vector3.zero end
		end
	end
end)

setTrackControls(getZone() == "Track")
onStateChanged()
updateStateUI()
