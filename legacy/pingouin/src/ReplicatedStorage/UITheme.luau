-- UITheme : charte graphique « Hiver » commune à toutes les interfaces (agent Interfaces)
-- Utilisée par StarterPlayerScripts.PenguinClient et StarterPlayerScripts.EggClient.
-- Palette : nuit polaire (fonds), givre (panneaux), glace (boutons), aurore (accents), neige (textes),
-- or (argent), baie de houx (alertes). Composants : Panel, Button, Title, Label, Tab, Card, Plate, Pill,
-- Notify (toasts), ProgressBar, Tooltip, Snowfall, SnowCap, Icicles, FlakeBurst, Pop, AutoScale.
-- Rien ici ne touche à la logique du jeu : uniquement de l'apparence.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function kp(t, c)
	return ColorSequenceKeypoint.new(t, c)
end

----- Palette -----
Theme.Colors = {
	Night = rgb(10, 20, 46),       -- nuit polaire
	Night2 = rgb(22, 40, 82),
	Night3 = rgb(44, 78, 140),
	Frost = rgb(214, 236, 255),    -- givre
	FrostDeep = rgb(130, 180, 232),
	Ice = rgb(110, 215, 255),      -- glace
	IceDeep = rgb(40, 140, 225),
	Mint = rgb(90, 240, 190),      -- aurore (vert menthe)
	Violet = rgb(170, 120, 255),   -- aurore (violet)
	Snow = rgb(250, 253, 255),     -- blanc neige
	SnowShade = rgb(205, 226, 246),
	Gold = rgb(255, 210, 80),      -- or chaud
	GoldDeep = rgb(225, 145, 30),
	Holly = rgb(225, 50, 72),      -- baie de houx
	Muted = rgb(185, 210, 238),
	Disabled = rgb(110, 125, 155),
	Stroke = rgb(8, 18, 42),
}
local C = Theme.Colors

Theme.AuroraSequence = ColorSequence.new({
	kp(0, rgb(110, 215, 255)),
	kp(0.4, rgb(90, 240, 190)),
	kp(0.75, rgb(170, 120, 255)),
	kp(1, rgb(255, 130, 220)),
})

----- Polices -----
local function fontFrom(enumName, fallback)
	local ok, f = pcall(function()
		return Font.fromEnum(Enum.Font[enumName])
	end)
	if ok and f then
		return f
	end
	return Font.fromEnum(fallback)
end
Theme.Fonts = {
	Title = fontFrom("FredokaOne", Enum.Font.GothamBlack),
	Body = fontFrom("BuilderSansMedium", Enum.Font.Gotham),
	Bold = fontFrom("BuilderSansBold", Enum.Font.GothamBold),
	Heavy = fontFrom("BuilderSansExtraBold", Enum.Font.GothamBlack),
}

----- Variantes de boutons (dégradés « bloc de glace ») -----
Theme.Variants = {
	primary = { Top = rgb(200, 245, 255), Mid = rgb(105, 205, 255), Bottom = rgb(35, 130, 220), Stroke = rgb(230, 250, 255), Text = C.Snow, TextStroke = rgb(10, 55, 115) },
	secondary = { Top = rgb(95, 130, 195), Mid = rgb(48, 78, 140), Bottom = rgb(22, 40, 86), Stroke = rgb(150, 200, 245), Text = C.Snow, TextStroke = rgb(8, 18, 42) },
	success = { Top = rgb(170, 255, 225), Mid = rgb(70, 220, 175), Bottom = rgb(15, 150, 130), Stroke = rgb(215, 255, 240), Text = C.Snow, TextStroke = rgb(5, 70, 62) },
	violet = { Top = rgb(215, 185, 255), Mid = rgb(155, 110, 250), Bottom = rgb(90, 50, 200), Stroke = rgb(235, 222, 255), Text = C.Snow, TextStroke = rgb(45, 18, 100) },
	gold = { Top = rgb(255, 240, 160), Mid = rgb(255, 200, 70), Bottom = rgb(215, 125, 20), Stroke = rgb(255, 246, 205), Text = C.Snow, TextStroke = rgb(105, 55, 0) },
	danger = { Top = rgb(255, 150, 160), Mid = rgb(230, 60, 80), Bottom = rgb(150, 15, 45), Stroke = rgb(255, 205, 210), Text = C.Snow, TextStroke = rgb(85, 0, 20) },
	disabled = { Top = rgb(160, 175, 198), Mid = rgb(115, 128, 156), Bottom = rgb(78, 90, 118), Stroke = rgb(185, 198, 218), Text = rgb(228, 234, 244), TextStroke = rgb(45, 55, 78) },
	owned = { Top = rgb(70, 140, 130), Mid = rgb(32, 98, 92), Bottom = rgb(16, 62, 64), Stroke = rgb(120, 255, 205), Text = rgb(200, 255, 235), TextStroke = rgb(4, 40, 38) },
	tab = { Top = rgb(70, 105, 170), Mid = rgb(38, 64, 120), Bottom = rgb(22, 40, 84), Stroke = rgb(120, 170, 225), Text = rgb(205, 225, 250), TextStroke = rgb(8, 18, 42) },
	tabActive = { Top = rgb(215, 250, 255), Mid = rgb(120, 215, 255), Bottom = rgb(45, 145, 230), Stroke = rgb(240, 252, 255), Text = C.Snow, TextStroke = rgb(10, 55, 115) },
}

----- Outils -----
function Theme.new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local new = Theme.new

function Theme.Corner(inst, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, inst)
end
local function pill(inst)
	return new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, inst)
end
local function zOf(inst)
	return (inst:IsA("GuiObject") and inst.ZIndex) or 1
end

-- UIScale selon la taille de l'écran (mobile → petit, grand écran → un peu plus grand)
function Theme.AutoScale(gui, baseW, baseH, minS, maxS)
	local s = gui:FindFirstChild("ThemeScale") or new("UIScale", { Name = "ThemeScale" }, gui)
	local function update()
		local cam = workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		s.Scale = math.clamp(math.min(vp.X / (baseW or 1150), vp.Y / (baseH or 680)), minS or 0.55, maxS or 1.15)
	end
	update()
	local conn
	local function bind()
		if conn then conn:Disconnect() end
		if workspace.CurrentCamera then
			conn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	bind()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bind)
	return s
end

-- Petit « pop » d'apparition
function Theme.Pop(frame, from, duration)
	local sc = frame:FindFirstChild("PopScale") or new("UIScale", { Name = "PopScale" }, frame)
	sc.Scale = from or 0.85
	TweenService:Create(sc, TweenInfo.new(duration or 0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

----- Textes -----
function Theme.Title(parent, text, size, props)
	size = size or 28
	local l = new("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Text = text or "", FontFace = Theme.Fonts.Title, TextSize = size,
		TextColor3 = C.Snow, TextWrapped = true,
	})
	for k, v in pairs(props or {}) do
		l[k] = v
	end
	new("UIStroke", { Name = "TextStroke", Color = C.Stroke, Thickness = math.clamp(size / 11, 1.5, 4), ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, l)
	l.Parent = parent
	return l
end

function Theme.Label(parent, text, size, color, props)
	local l = new("TextLabel", {
		Name = "Label", BackgroundTransparency = 1, Text = text or "", FontFace = Theme.Fonts.Bold, TextSize = size or 18,
		TextColor3 = color or C.Snow, TextWrapped = true,
	})
	for k, v in pairs(props or {}) do
		l[k] = v
	end
	new("UIStroke", { Name = "TextStroke", Color = C.Stroke, Thickness = 1.5, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, l)
	l.Parent = parent
	return l
end

----- Neige et glace -----
-- Chapeau de neige arrondi qui déborde sur le bord supérieur
function Theme.SnowCap(parent, opts)
	opts = opts or {}
	local h = opts.Height or 14
	local inset = opts.Inset or 12
	local z = zOf(parent) + (opts.ZOffset or 3)
	local cap = new("Frame", {
		Name = "SnowCap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, opts.OffsetY or 1),
		Size = UDim2.new(1, -inset * 2, 0, h), BackgroundColor3 = C.Snow, BorderSizePixel = 0, ZIndex = z, Active = false,
	}, parent)
	pill(cap)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ kp(0, C.Snow), kp(0.55, C.Snow), kp(1, C.SnowShade) }) }, cap)
	local rng = Random.new(opts.Seed or 7)
	local lumps = opts.Lumps or 3
	for i = 1, lumps do
		local s = h * rng:NextNumber(0.9, 1.45)
		local x = (i - 0.5) / lumps + rng:NextNumber(-0.07, 0.07)
		local l = new("Frame", {
			Name = "Lump", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, 0.42, 0),
			Size = UDim2.fromOffset(s * 1.9, s), BackgroundColor3 = C.Snow, BorderSizePixel = 0, ZIndex = z,
		}, cap)
		pill(l)
	end
	for _ = 1, (opts.Drips or 0) do
		local s = h * rng:NextNumber(0.45, 0.7)
		local d = new("Frame", {
			Name = "Drip", AnchorPoint = Vector2.new(0.5, 0.35), Position = UDim2.new(rng:NextNumber(0.08, 0.92), 0, 1, -2),
			Size = UDim2.fromOffset(s, s * 1.35), BackgroundColor3 = C.Snow, BorderSizePixel = 0, ZIndex = z,
		}, cap)
		pill(d)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.Snow, C.SnowShade) }, d)
	end
	return cap
end

-- Petites stalactites sous le bord inférieur
function Theme.Icicles(parent, opts)
	opts = opts or {}
	local count = opts.Count or 9
	local maxLen = opts.MaxLength or 20
	local rng = Random.new(opts.Seed or 3)
	local holder = new("Frame", {
		Name = "Icicles", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(1, -(opts.Inset or 44), 0, maxLen), ZIndex = zOf(parent), Active = false,
	}, parent)
	for i = 1, count do
		local w = rng:NextInteger(6, 10)
		local len = rng:NextInteger(math.floor(maxLen * 0.45), maxLen)
		local x = (i - 0.5) / count + rng:NextNumber(-0.03, 0.03)
		local body = new("Frame", {
			Name = "Icicle", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, 0), Size = UDim2.fromOffset(w, math.floor(len * 0.6)),
			BackgroundColor3 = rgb(225, 245, 255), BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = holder.ZIndex,
		}, holder)
		pill(body)
		local tip = new("Frame", {
			Name = "Tip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, math.floor(len * 0.35)), Size = UDim2.fromOffset(math.max(3, math.floor(w * 0.45)), math.floor(len * 0.65)),
			BackgroundColor3 = rgb(200, 235, 255), BorderSizePixel = 0, ZIndex = holder.ZIndex,
		}, holder)
		pill(tip)
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.85) }) }, tip)
	end
	return holder
end

-- Flocons qui tombent doucement dans un cadre (très léger : ne s'anime que si le cadre est visible)
function Theme.Snowfall(frame, opts)
	opts = opts or {}
	local count = opts.Count or 18
	local holder = new("Frame", {
		Name = "Snowfall", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16),
		ClipsDescendants = true, ZIndex = opts.ZIndex or 0, Active = false,
	}, frame)
	local rng = Random.new()
	local flakes = {}
	for i = 1, count do
		local s = rng:NextInteger(2, 5)
		local f = new("Frame", {
			Name = "Flake", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), BackgroundColor3 = opts.Color or C.Snow,
			BackgroundTransparency = rng:NextNumber(0.2, 0.6), BorderSizePixel = 0, ZIndex = holder.ZIndex,
		}, holder)
		pill(f)
		flakes[i] = { f = f, x = rng:NextNumber(), y = rng:NextNumber(), v = rng:NextNumber(0.04, 0.12), sway = rng:NextNumber(0.006, 0.02), ph = rng:NextNumber(0, 6.28) }
	end
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not holder.Parent then
			conn:Disconnect()
			return
		end
		if not frame.Visible then return end
		local t = os.clock()
		for _, fl in ipairs(flakes) do
			fl.y += fl.v * dt
			if fl.y > 1.05 then
				fl.y = -0.05
				fl.x = math.random()
			end
			fl.f.Position = UDim2.fromScale(fl.x + math.sin(t * 1.3 + fl.ph) * fl.sway, fl.y)
		end
	end)
	holder.Destroying:Connect(function()
		conn:Disconnect()
	end)
	return holder
end

-- Pluie de flocons plein écran (remplace les confettis)
function Theme.FlakeBurst(gui, n, colors)
	colors = colors or { C.Snow, C.Ice, C.Mint, C.Violet, C.Gold, C.Frost }
	for _ = 1, n or 40 do
		local col = colors[math.random(#colors)]
		local obj
		if math.random() < 0.6 then
			local s = math.random(16, 34)
			obj = new("TextLabel", {
				Name = "Flake", BackgroundTransparency = 1, Text = "❄", TextSize = s, TextColor3 = col, FontFace = Theme.Fonts.Bold,
				Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(math.random(), 0, 0, -30), ZIndex = 40,
			})
			new("UIStroke", { Color = C.Night2, Thickness = 1, Transparency = 0.4 }, obj)
		else
			local s = math.random(6, 11)
			obj = new("Frame", {
				Name = "Sparkle", BackgroundColor3 = col, BorderSizePixel = 0, Size = UDim2.fromOffset(s, s), Rotation = 45,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(math.random(), 0, 0, -30), ZIndex = 40,
			})
			Theme.Corner(obj, 2)
		end
		obj.Rotation = math.random(0, 360)
		obj.Parent = gui
		local t = math.random(22, 38) / 10
		TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
			Position = UDim2.new(obj.Position.X.Scale + (math.random() - 0.5) * 0.25, 0, 1.08, 0),
			Rotation = obj.Rotation + math.random(-300, 300),
		}):Play()
		task.delay(t, function()
			obj:Destroy()
		end)
	end
end

----- Composants -----
-- Panneau givré : nuit polaire en dégradé, liseré glacé, givre en haut, chapeau de neige, stalactites
function Theme.Panel(parent, opts)
	opts = opts or {}
	local r = opts.Corner or 22
	local f = new("Frame", {
		Name = opts.Name or "Panel", AnchorPoint = opts.AnchorPoint or Vector2.new(0.5, 0.5), Position = opts.Position or UDim2.fromScale(0.5, 0.5),
		Size = opts.Size or UDim2.fromOffset(400, 300), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = opts.Transparency or 0.04,
		BorderSizePixel = 0, Visible = opts.Visible ~= false, ZIndex = opts.ZIndex or 1, Active = true,
	})
	Theme.Corner(f, r)
	new("UIGradient", { Name = "PanelGradient", Rotation = 90, Color = ColorSequence.new({ kp(0, rgb(64, 108, 172)), kp(0.32, rgb(30, 56, 110)), kp(1, rgb(11, 21, 48)) }) }, f)
	local st = new("UIStroke", { Name = "PanelStroke", Color = Color3.new(1, 1, 1), Thickness = opts.StrokeThickness or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(240, 252, 255), rgb(110, 200, 255)) }, st)
	local frost = new("Frame", { Name = "Frost", Size = UDim2.new(1, 0, 0, math.min(80, (opts.Size and opts.Size.Y.Offset or 200) * 0.6)), BackgroundColor3 = C.Frost, BorderSizePixel = 0, ZIndex = 0, Active = false }, f)
	Theme.Corner(frost, r)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.7, 1) }, frost)
	if opts.SnowCap ~= false then
		Theme.SnowCap(f, { Height = opts.CapHeight or 18, Inset = math.max(14, r - 2), Lumps = opts.Lumps or 5, Drips = opts.Drips or 4, Seed = opts.Seed, ZOffset = 20 })
	end
	if opts.Icicles then
		Theme.Icicles(f, { Count = (opts.Icicles == true) and 9 or opts.Icicles, MaxLength = opts.IcicleLength or 20, Seed = opts.Seed })
	end
	local title, close
	if opts.Title then
		title = Theme.Title(f, opts.Title, opts.TitleSize or 30, {
			Name = "PanelTitle", Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -110, 0, 40), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = f.ZIndex + 1,
		})
	end
	if opts.Close then
		close = Theme.Button(f, "X", "danger", {
			Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(44, 44), TextSize = 24, ZIndex = f.ZIndex + 2,
		}, { SnowCap = false, Corner = 22 })
	end
	f.Parent = parent
	return f, close, title
end

-- Plaque de glace (compteurs, HUD)
function Theme.Plate(parent, props, opts)
	opts = opts or {}
	local f = new("Frame", { Name = "Plate", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.06, BorderSizePixel = 0 })
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	Theme.Corner(f, opts.Corner or 16)
	local night = opts.Variant == "night"
	new("UIGradient", {
		Name = "PlateGradient", Rotation = 90,
		Color = night and ColorSequence.new({ kp(0, rgb(60, 100, 165)), kp(0.5, rgb(26, 48, 98)), kp(1, rgb(12, 24, 54)) })
			or ColorSequence.new({ kp(0, rgb(165, 225, 255)), kp(0.45, rgb(70, 140, 215)), kp(1, rgb(24, 58, 128)) }),
	}, f)
	local st = new("UIStroke", { Name = "PlateStroke", Color = Color3.new(1, 1, 1), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(245, 252, 255), rgb(140, 210, 255)) }, st)
	-- reflet glacé
	local shine = new("Frame", { Name = "Shine", Position = UDim2.new(0, 8, 0, 4), Size = UDim2.new(1, -16, 0.38, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 0, Active = false }, f)
	pill(shine)
	if opts.SnowCap ~= false then
		Theme.SnowCap(f, { Height = opts.CapHeight or 12, Inset = 12, Lumps = opts.Lumps or 3, Drips = opts.Drips or 2, Seed = opts.Seed or 5, ZOffset = 10 })
	end
	if parent then
		f.Parent = parent
	end
	return f
end

-- Petite pastille givrée (infos) : renvoie le cadre et son texte
function Theme.Pill(parent, text, color, props)
	local f = new("Frame", {
		Name = "Pill", BackgroundColor3 = C.Night, BackgroundTransparency = 0.25, BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26),
	})
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	pill(f)
	new("UIStroke", { Color = C.Frost, Thickness = 1.5, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, f)
	local l = Theme.Label(f, text, 16, color or C.Snow, {
		Name = "Text", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextWrapped = false, ZIndex = zOf(f) + 1,
	})
	f.Parent = parent
	return f, l
end

-- Bouton « bloc de glace » avec chapeau de neige, survol et appui animés
local function scaleTo(b, s)
	local sc = b:FindFirstChild("PressScale")
	if sc then
		TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = s }):Play()
	end
end

function Theme.SetVariant(b, variant)
	local v = Theme.Variants[variant] or Theme.Variants.primary
	if b:GetAttribute("Variant") == variant then return end
	b:SetAttribute("Variant", variant)
	-- le dégradé est sur un cadre « Fill » séparé pour ne pas teinter le texte
	local holder = b:FindFirstChild("Fill") or b
	local g = holder:FindFirstChild("ThemeGradient")
	if g then
		g.Color = ColorSequence.new({ kp(0, v.Top), kp(0.45, v.Mid), kp(1, v.Bottom) })
	end
	local s = holder:FindFirstChild("ThemeStroke")
	if s then s.Color = v.Stroke end
	local lbl = b:FindFirstChild("Label")
	local ts = (lbl or b):FindFirstChild("TextStroke")
	if ts then ts.Color = v.TextStroke end
	if lbl then
		lbl.TextColor3 = v.Text
	else
		b.TextColor3 = v.Text
	end
end
local function strokeOf(b)
	local f = b:FindFirstChild("Fill")
	return f and f:FindFirstChild("ThemeStroke")
end

function Theme.Button(parent, text, variant, props, opts)
	opts = opts or {}
	local b = new("TextButton", {
		Name = "Button", Text = text or "", FontFace = Theme.Fonts.Title, TextSize = 22, TextColor3 = C.Snow, TextWrapped = true, TextTransparency = 1,
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.fromOffset(180, 50),
	})
	local fillTransparency = 0
	for k, v in pairs(props or {}) do
		if k == "BackgroundTransparency" then
			fillTransparency = v
		elseif k ~= "TextColor3" and k ~= "TextTransparency" then
			b[k] = v
		end
	end
	local z = b.ZIndex
	-- fond « bloc de glace » (dégradé + liseré) et texte séparés
	local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = fillTransparency, BorderSizePixel = 0, ZIndex = z, Active = false }, b)
	Theme.Corner(fill, opts.Corner or 14)
	new("UIGradient", { Name = "ThemeGradient", Rotation = 90 }, fill)
	new("UIStroke", { Name = "ThemeStroke", Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, fill)
	local gloss = new("Frame", { Name = "Gloss", Position = UDim2.new(0, 6, 0, 3), Size = UDim2.new(1, -12, 0.36, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = math.max(fillTransparency, 0.78), BorderSizePixel = 0, ZIndex = z, Active = false }, fill)
	pill(gloss)
	local lbl = new("TextLabel", {
		Name = "Label", BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), Text = b.Text, FontFace = b.FontFace,
		TextSize = b.TextSize, TextWrapped = true, TextScaled = b.TextScaled, TextColor3 = C.Snow, ZIndex = z + 1, Active = false,
	}, b)
	new("UIStroke", { Name = "TextStroke", Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, lbl)
	b:GetPropertyChangedSignal("Text"):Connect(function()
		lbl.Text = b.Text
	end)
	b:GetPropertyChangedSignal("TextSize"):Connect(function()
		lbl.TextSize = b.TextSize
	end)
	new("UIScale", { Name = "PressScale" }, b)
	if opts.SnowCap ~= false then
		Theme.SnowCap(b, { Height = opts.CapHeight or 9, Inset = opts.CapInset or ((opts.Corner or 14) - 2), Lumps = 2, Drips = opts.Drips or 1, Seed = opts.Seed or #(text or ""), ZOffset = 2 })
	end
	Theme.SetVariant(b, variant or "primary")
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Variant") == "disabled" then return end
		scaleTo(b, 1.06)
		local s = strokeOf(b)
		if s then s.Thickness = 3.5 end
	end)
	b.MouseLeave:Connect(function()
		scaleTo(b, 1)
		local s = strokeOf(b)
		if s then s.Thickness = 2.5 end
	end)
	b.MouseButton1Down:Connect(function()
		scaleTo(b, 0.93)
	end)
	b.MouseButton1Up:Connect(function()
		scaleTo(b, 1)
	end)
	if parent then
		b.Parent = parent
	end
	return b
end

-- Onglet
function Theme.Tab(parent, text, props)
	local b = Theme.Button(parent, text, "tab", props, { Corner = 12, CapHeight = 8, Drips = 0 })
	local cap = b:FindFirstChild("SnowCap")
	if cap then cap.Visible = false end
	return b
end
function Theme.SetTabActive(b, active)
	Theme.SetVariant(b, active and "tabActive" or "tab")
	local cap = b:FindFirstChild("SnowCap")
	if cap then cap.Visible = active end
end

-- Carte givrée (objets de boutique, pingouins) avec liseré et halo de couleur
function Theme.Card(parent, accent, props, opts)
	opts = opts or {}
	local c = new("Frame", { Name = "Card", BackgroundColor3 = C.Frost, BackgroundTransparency = 0.84, BorderSizePixel = 0 })
	for k, v in pairs(props or {}) do
		c[k] = v
	end
	Theme.Corner(c, opts.Corner or 16)
	new("UIGradient", { Name = "CardGradient", Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(170, 205, 245)) }, c)
	new("UIStroke", { Name = "CardStroke", Color = accent or C.Frost, Thickness = 2, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c)
	if accent and opts.Halo ~= false then
		local halo = new("Frame", { Name = "Halo", Size = UDim2.fromScale(1, opts.HaloHeight or 0.75), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 0, Active = false }, c)
		Theme.Corner(halo, opts.Corner or 16)
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(opts.HaloAlpha or 0.62, 1) }, halo)
	end
	if accent and opts.Edge ~= false then
		local edge = new("Frame", { Name = "Edge", Position = UDim2.new(0, 5, 0, 10), Size = UDim2.new(0, 5, 1, -20), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = zOf(c) }, c)
		pill(edge)
	end
	-- survol : la carte s'illumine
	if opts.Hover ~= false then
		local st = c:FindFirstChild("CardStroke")
		c.MouseEnter:Connect(function()
			TweenService:Create(c, TweenInfo.new(0.15), { BackgroundTransparency = 0.74 }):Play()
			if st then TweenService:Create(st, TweenInfo.new(0.15), { Thickness = (st:GetAttribute("BaseThickness") or 2) + 1.5 }):Play() end
		end)
		c.MouseLeave:Connect(function()
			TweenService:Create(c, TweenInfo.new(0.2), { BackgroundTransparency = 0.84 }):Play()
			if st then TweenService:Create(st, TweenInfo.new(0.2), { Thickness = st:GetAttribute("BaseThickness") or 2 }):Play() end
		end)
	end
	if parent then
		c.Parent = parent
	end
	return c
end

-- Barre de glace qui se remplit (dégradé froid → aurore). Renvoie { Frame, Fill, Set(frac) }
function Theme.ProgressBar(parent, props, opts)
	opts = opts or {}
	local back = new("Frame", { Name = "ProgressBar", BackgroundColor3 = C.Night, BackgroundTransparency = 0.15, BorderSizePixel = 0, Size = UDim2.fromOffset(300, 14) })
	for k, v in pairs(props or {}) do
		back[k] = v
	end
	pill(back)
	new("UIStroke", { Name = "BarStroke", Color = C.Frost, Thickness = opts.StrokeThickness or 2, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, back)
	local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = zOf(back) }, back)
	pill(fill)
	new("UIGradient", { Name = "FillGradient", Color = opts.Color or Theme.AuroraSequence }, fill)
	local shine = new("Frame", { Name = "Shine", Position = UDim2.new(0, 3, 0, 1), Size = UDim2.new(1, -6, 0.38, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = zOf(back) }, fill)
	pill(shine)
	if parent then
		back.Parent = parent
	end
	local obj = { Frame = back, Fill = fill }
	function obj.Set(frac, animate)
		frac = math.clamp(frac or 0, 0, 1)
		if animate then
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(frac, 1) }):Play()
		else
			fill.Size = UDim2.fromScale(frac, 1)
		end
	end
	return obj
end

----- Toasts communs (un seul empilement pour tout le jeu, pas de chevauchement) -----
Theme.ToastTop = 168
local notifyGui, notifyHolder
local toastCount = 0
local function ensureNotify()
	if notifyHolder and notifyHolder.Parent and notifyGui and notifyGui.Parent then
		return notifyHolder
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	notifyGui = pg:FindFirstChild("WinterNotify")
	if not notifyGui then
		notifyGui = new("ScreenGui", { Name = "WinterNotify", ResetOnSpawn = false, DisplayOrder = 30, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = false }, pg)
		Theme.AutoScale(notifyGui, 1280, 720, 0.55, 1.2)
	end
	notifyHolder = notifyGui:FindFirstChild("Toasts")
	if not notifyHolder then
		notifyHolder = new("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, Theme.ToastTop), Size = UDim2.fromOffset(660, 280), BackgroundTransparency = 1 }, notifyGui)
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center }, notifyHolder)
	end
	return notifyHolder
end

function Theme.Notify(text, color, duration)
	local holder = ensureNotify()
	color = color or C.Ice
	toastCount += 1
	local f = new("Frame", { Name = "Toast", Size = UDim2.fromOffset(600, 44), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.08, BorderSizePixel = 0, LayoutOrder = toastCount })
	Theme.Corner(f, 16)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ kp(0, rgb(52, 90, 150)), kp(1, rgb(12, 24, 54)) }) }, f)
	local st = new("UIStroke", { Color = color, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	Theme.Title(f, "❄", 22, { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(28, 28), TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3) })
	local l = Theme.Title(f, text, 21, {
		Name = "Text", Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -56, 1, 0), TextScaled = true, TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35),
	})
	new("UITextSizeConstraint", { MaxTextSize = 22 }, l)
	Theme.SnowCap(f, { Height = 9, Inset = 16, Lumps = 3, Drips = 1, Seed = toastCount, ZOffset = 3 })
	f.Parent = holder
	Theme.Pop(f, 0.7, 0.28)
	local kids = {}
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") then table.insert(kids, c) end
	end
	if #kids > 4 then
		table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		for i = 1, #kids - 4 do kids[i]:Destroy() end
	end
	task.delay(duration or 3.4, function()
		if not f.Parent then return end
		local info = TweenInfo.new(0.45)
		TweenService:Create(f, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(st, info, { Transparency = 1 }):Play()
		for _, d in ipairs(f:GetDescendants()) do
			if d:IsA("TextLabel") then
				TweenService:Create(d, info, { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, info, { Transparency = 1 }):Play()
			elseif d:IsA("Frame") then
				TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
			end
		end
		task.wait(0.5)
		f:Destroy()
	end)
	return f
end
-- Alias demandé par la charte
Theme.Toast = Theme.Notify

----- Info-bulle -----
local tipGui, tipFrame, tipLabel
local function ensureTip()
	if tipFrame and tipFrame.Parent and tipGui.Parent then return end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	tipGui = pg:FindFirstChild("WinterTooltip") or new("ScreenGui", { Name = "WinterTooltip", ResetOnSpawn = false, DisplayOrder = 60, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	tipFrame, tipLabel = Theme.Pill(tipGui, "", C.Snow, { Name = "Tip", Visible = false, Size = UDim2.fromOffset(0, 30), BackgroundTransparency = 0.08 })
end
function Theme.Tooltip(target, text)
	local function place()
		local m = UserInputService:GetMouseLocation()
		tipFrame.Position = UDim2.fromOffset(m.X + 16, m.Y + 14)
	end
	target.MouseEnter:Connect(function()
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then return end
		ensureTip()
		tipLabel.Text = text
		place()
		tipFrame.Visible = true
	end)
	target.MouseMoved:Connect(function()
		if tipFrame and tipFrame.Visible then place() end
	end)
	local function hide()
		if tipFrame then tipFrame.Visible = false end
	end
	target.MouseLeave:Connect(hide)
	target:GetPropertyChangedSignal("Visible"):Connect(hide)
end

return Theme
