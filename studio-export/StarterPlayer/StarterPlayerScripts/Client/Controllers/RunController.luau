-- RunController : côté client de la course. Suit l'état décidé par le serveur (remote RunState)
-- et pilote l'interface, la caméra, la physique locale et les contrôles par défaut.
-- Il n'envoie que des demandes : RequestStartRun, LaunchPress, RequestReturnToHub.
--
-- Interfaces utilisées (StarterGui, modifiables dans Studio) : RunHUD, LaunchGauge, Results.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Modules.Remotes)
local TrackMath = require(Shared.Modules.TrackMath)
local Formulas = require(Shared.Modules.Formulas)
local LaunchConfig = require(Shared.Config.LaunchConfig)
local RunConfig = require(Shared.Config.RunConfig)

local player = Players.LocalPlayer

local RunController = {}

local Input, Camera, Snowball
local state = "Hub"
local ball: BasePart? = nil
local axis, trackModel
local controls
local ui = {}
local gaugeConnection: RBXScriptConnection? = nil
local pressed = false

local function meters(studs: number): number
	return math.floor(studs * RunConfig.StudsToMeters)
end

local function trackForward(): Vector3
	if ball and axis then
		local _, _, direction = axis:Project(ball.Position)
		return direction
	end
	return -Vector3.zAxis
end

local function setControls(enabled: boolean)
	if controls then
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end

local function setSteerButtons(visible: boolean)
	local show = visible and UserInputService.TouchEnabled
	ui.SteerLeft.Visible = show
	ui.SteerRight.Visible = show
	if not visible then
		Input:ResetTouch()
	end
end

-- Textes d'aide selon le périphérique utilisé (clavier, manette, tactile).
local PROMPTS = {
	-- Jeu en anglais (décidé le 2026-12-03). Plus de bouton Jouer : la course démarre sur la plaque PLAY.
	Keyboard = { Hub = "BACK TO BASE  (E)", Hint = "SPACE or click at the right time" },
	Gamepad = { Hub = "BACK TO BASE  (X)", Hint = "(A) at the right time" },
	Touch = { Hub = "BACK TO BASE", Hint = "Tap the screen at the right time" },
}

local function currentDevice(): string
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	if ok and preferred then
		if preferred == Enum.PreferredInput.Gamepad then
			return "Gamepad"
		elseif preferred == Enum.PreferredInput.Touch then
			return "Touch"
		end
		return "Keyboard"
	end
	-- Repli si PreferredInput n'existe pas
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Gamepad"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
end

local function updatePrompts()
	local texts = PROMPTS[currentDevice()]
	ui.HubButton.Text = texts.Hub
	ui.Hint.Text = texts.Hint
end

-- Petits écrans (téléphone en paysage) : réduit les panneaux de taille fixe pour qu'ils tiennent.
-- Les éléments dimensionnés en proportion de l'écran (boutons ◀ ▶, zone d'appui) ne sont pas touchés.
local function fitToScreen(elements: { GuiObject })
	local scales = {}
	for _, element in elements do
		local scale = element:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = element
		table.insert(scales, scale)
	end
	local function update()
		local height = workspace.CurrentCamera.ViewportSize.Y
		local value = math.clamp(height / RunConfig.UiReferenceHeight, RunConfig.UiMinScale, 1)
		for _, scale in scales do
			scale.Scale = value
		end
	end
	update()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
end

local function showStatus(text: string?, color: Color3?, duration: number?)
	ui.Status.Visible = text ~= nil
	ui.Status.Text = text or ""
	ui.Status.TextColor3 = color or Color3.fromRGB(245, 250, 255)
	if text and duration then
		task.delay(duration, function()
			if ui.Status.Text == text then
				ui.Status.Visible = false
			end
		end)
	end
end

local function stopGauge()
	if gaugeConnection then
		gaugeConnection:Disconnect()
		gaugeConnection = nil
	end
	ui.GaugeRoot.Visible = false
end

-- Jauge « qui charge » : dégradé rouge → orange → jaune → vert sur toute la barre ; un cache sombre
-- recouvre la partie pas encore chargée (de l'aiguille jusqu'au bout). Petits repères blancs aux seuils
-- des grades de LaunchConfig (aucune valeur en dur).
local GAUGE_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(230, 45, 45)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 145, 30)),
	ColorSequenceKeypoint.new(0.65, Color3.fromRGB(255, 225, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 215, 90)),
})

local function buildGaugeZones()
	local zones = ui.GaugeZones
	zones:ClearAllChildren()
	zones.BackgroundTransparency = 0
	zones.BackgroundColor3 = Color3.new(1, 1, 1)
	zones.BorderSizePixel = 0
	local gradient = Instance.new("UIGradient")
	gradient.Color = GAUGE_COLORS
	gradient.Parent = zones
	local corner = Instance.new("UICorner")
	corner.Parent = zones
	local cover = Instance.new("Frame")
	cover.Name = "Cover"
	cover.BorderSizePixel = 0
	cover.BackgroundColor3 = Color3.fromRGB(18, 30, 52)
	cover.BackgroundTransparency = 0.15
	cover.AnchorPoint = Vector2.new(1, 0)
	cover.Position = UDim2.fromScale(1, 0)
	cover.Size = UDim2.fromScale(1, 1)
	cover.ZIndex = 2
	cover.Parent = zones
	local coverCorner = Instance.new("UICorner")
	coverCorner.Parent = cover
	ui.GaugeCover = cover
	for _, grade in LaunchConfig.Grades do
		if grade.Min > 0 then
			local tick = Instance.new("Frame")
			tick.Name = grade.Id .. "Tick"
			tick.BorderSizePixel = 0
			tick.BackgroundColor3 = Color3.new(1, 1, 1)
			tick.BackgroundTransparency = 0.3
			tick.AnchorPoint = Vector2.new(0.5, 0)
			tick.Position = UDim2.fromScale(grade.Min, 0)
			tick.Size = UDim2.new(0, 2, 1, 0)
			tick.ZIndex = 3
			tick.Parent = zones
		end
	end
end

local function setGaugeFill(position: number)
	ui.Needle.Position = UDim2.fromScale(position, 0.5)
	if ui.GaugeCover then
		ui.GaugeCover.Size = UDim2.fromScale(1 - position, 1)
	end
end

-- Vibrations (HapticEffect : manette et mobile ; sans effet sur PC sans manette).
local haptics: { [string]: HapticEffect } = {}
local function makeHaptics()
	local kinds = {
		Press = Enum.HapticEffectType.UIClick,
		Good = Enum.HapticEffectType.GameplayCollision,
		Perfect = Enum.HapticEffectType.GameplayExplosion,
	}
	for name, kind in kinds do
		local ok, effect = pcall(function()
			local h = Instance.new("HapticEffect")
			h.Name = "SR_Haptic" .. name
			h.Type = kind
			h.Parent = player:WaitForChild("PlayerScripts")
			return h
		end)
		if ok and effect then
			haptics[name] = effect
		end
	end
end

local function vibrate(name: string)
	local effect = haptics[name]
	if effect and effect.Parent then
		pcall(effect.Play, effect)
	end
end

-- Retour du palier au lancement : le texte « saute », le détail des bonus s'affiche dessous,
-- flash de couleur (PERFECT) et vibration. Le serveur a décidé : on affiche ce qu'il envoie.
local feedbackToken = 0
local function fmt(multiplier: number): string
	return string.format("×%.2f", multiplier)
end

local function bonusText(multipliers, speed: number?): string
	local parts = {}
	if multipliers then
		table.insert(parts, `{fmt(multipliers.Grade)} timing`)
		if multipliers.LegPower ~= 1 then
			table.insert(parts, `{fmt(multipliers.LegPower)} legs`)
		end
		if multipliers.Snow ~= 1 then
			table.insert(parts, `{fmt(multipliers.Snow)} snow`)
		end
		if multipliers.Pets ~= 1 then
			table.insert(parts, `{fmt(multipliers.Pets)} pets`)
		end
	end
	if speed then
		table.insert(parts, `{math.floor(speed * RunConfig.StudsToMeters * 3.6)} km/h`)
	end
	return table.concat(parts, "   ·   ")
end

local function showLaunchFeedback(grade, automatic: boolean, multipliers, speed: number?)
	feedbackToken += 1
	local token = feedbackToken
	local label = ui.Grade
	label.Text = if automatic then "TOO LATE!" else grade.Label
	label.TextColor3 = grade.Color
	label.Rotation = if grade.Id == "Perfect" then -6 else 0
	label.Size = UDim2.fromOffset(ui.GradeSize.X.Offset * 1.7, ui.GradeSize.Y.Offset * 1.7)
	label.Visible = true
	TweenService:Create(label, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = ui.GradeSize,
		Rotation = 0,
	}):Play()

	ui.Bonus.Text = bonusText(multipliers, speed)
	ui.Bonus.Visible = ui.Bonus.Text ~= ""

	if grade.Id == "Perfect" and not automatic then
		ui.Flash.BackgroundColor3 = grade.Color
		ui.Flash.BackgroundTransparency = 0.35
		ui.Flash.Visible = true
		TweenService:Create(ui.Flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		vibrate("Perfect")
	elseif grade.Id == "Good" and not automatic then
		vibrate("Good")
	end

	task.delay(1.6, function()
		if token == feedbackToken then
			label.Visible = false
			ui.Bonus.Visible = false
			ui.Flash.Visible = false
		end
	end)
end

-- Éléments ajoutés par code à l'écran LaunchGauge : détail des bonus et flash plein écran.
local function buildFeedbackUi()
	local screen = ui.Grade.Parent
	ui.GradeSize = ui.Grade.Size
	local bonus = screen:FindFirstChild("Bonus") or Instance.new("TextLabel")
	bonus.Name = "Bonus"
	bonus.AnchorPoint = Vector2.new(0.5, 0.5)
	bonus.Position = ui.Grade.Position + UDim2.fromOffset(0, ui.GradeSize.Y.Offset * 0.75)
	bonus.Size = UDim2.fromOffset(560, 30)
	bonus.BackgroundTransparency = 1
	bonus.TextScaled = true
	bonus.FontFace = ui.Grade.FontFace
	bonus.TextColor3 = Color3.fromRGB(245, 250, 255)
	bonus.Visible = false
	if not bonus:FindFirstChildOfClass("UIStroke") then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(18, 30, 52)
		stroke.Parent = bonus
	end
	bonus.Parent = screen
	ui.Bonus = bonus

	local flash = screen:FindFirstChild("Flash") or Instance.new("Frame")
	flash.Name = "Flash"
	flash.Position = UDim2.fromOffset(0, -80)
	flash.Size = UDim2.new(1, 0, 1, 80)
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 1
	flash.ZIndex = 0
	flash.Active = false
	flash.Visible = false
	flash.Parent = screen
	ui.Flash = flash
end

local function findBall()
	local folder = workspace:WaitForChild("Snowballs", 10)
	local model = folder and folder:WaitForChild("Snowball_" .. player.UserId, 10)
	return model and model:WaitForChild("Ball", 5)
end

local function press()
	if state ~= "Launching" or pressed then
		return
	end
	pressed = true -- l'aiguille se fige à l'écran ; le serveur décide du résultat
	vibrate("Press")
	;(Remotes.Get("LaunchPress") :: RemoteEvent):FireServer()
end

local function requestHub()
	if state == "Results" then
		(Remotes.Get("RequestReturnToHub") :: RemoteEvent):FireServer()
	end
end

local handlers = {}

function handlers.Hub()
	stopGauge()
	Snowball:Detach()
	Camera:Reset()
	ball = nil
	setControls(true)
	setSteerButtons(false)
	showStatus(nil)
	ui.RunInfo.Visible = false
	ui.ResultsPanel.Visible = false
	ui.Grade.Visible = false
	if ui.Bonus then
		ui.Bonus.Visible = false
		ui.Flash.Visible = false
	end
end

function handlers.Preparing()
	ui.ResultsPanel.Visible = false
	setControls(false)
	showStatus("Get ready...")
	task.spawn(function()
		local found = findBall()
		if found and state ~= "Hub" then
			ball = found
			Camera:Follow(found, trackForward)
		end
	end)
end

function handlers.Launching(payload)
	showStatus(nil)
	pressed = false
	ui.GaugeRoot.Visible = true
	local startTime, period = payload.StartTime, payload.Period
	if gaugeConnection then
		gaugeConnection:Disconnect()
	end
	gaugeConnection = RunService.RenderStepped:Connect(function()
		if not pressed then
			local position = Formulas.GaugePosition(workspace:GetServerTimeNow() - startTime, period)
			setGaugeFill(position)
		end
	end)
end

function handlers.Running(payload)
	stopGauge()
	local grade = Formulas.GradeById(payload.Grade)
	if grade then
		showLaunchFeedback(grade, payload.Automatic == true, payload.Multipliers, payload.Speed)
	end
	ui.RunInfo.Visible = true
	setSteerButtons(true)
	task.spawn(function()
		local found = ball or findBall()
		if found and state == "Running" then
			ball = found
			Snowball:Attach(found, axis, trackModel:WaitForChild("Features"))
		end
	end)
end

-- Raisons de fin envoyées par le serveur (identifiants internes) -> textes affichés.
local REASON_TEXT = {
	["Arrivée"] = "FINISH!",
	["Arrêt"] = "Your snowball stopped",
	["Chute"] = "Fell off!",
	["Temps écoulé"] = "Time's up",
	["Sortie de piste"] = "Off the track",
	["Vitesse anormale"] = "Run cancelled",
	["Erreur"] = "Error",
}
local REASON_SHORT = {
	["Arrivée"] = "Finish",
	["Arrêt"] = "Stopped",
	["Chute"] = "Fell",
	["Temps écoulé"] = "Time's up",
	["Sortie de piste"] = "Off track",
	["Vitesse anormale"] = "Invalid speed",
	["Erreur"] = "Error",
}

function handlers.Finishing(payload)
	Snowball:Detach()
	setSteerButtons(false)
	showStatus(REASON_TEXT[payload.Reason] or payload.Reason)
end

function handlers.Results(payload)
	showStatus(nil)
	ui.RunInfo.Visible = false
	local grade = Formulas.GradeById(payload.Grade)
	ui.ResultDistance.Text = `{meters(payload.Distance)} m`
	ui.ResultRecord.Text = if payload.Invalid
		then "Run cancelled"
		elseif payload.NewRecord then "NEW RECORD!"
		else `Best: {meters(payload.Best)} m`
	ui.ResultDetails.Text = string.format(
		"Launch: <b>%s</b>%s\nObstacles hit: <b>%d</b>\nTime: <b>%.1f s</b>   ·   %s",
		grade and grade.Label or "?",
		if payload.LaunchMultiplier then "  " .. fmt(payload.LaunchMultiplier) else "",
		payload.Hits or 0,
		payload.Duration or 0,
		REASON_SHORT[payload.Reason] or payload.Reason or ""
	)
	ui.ResultsPanel.Visible = true
end

local function onState(newState: string, payload: any?)
	state = newState
	local handler = handlers[newState]
	if handler then
		handler(payload or {})
	end
end

function RunController:Init(controllers)
	Input = controllers.InputController
	Camera = controllers.CameraController
	Snowball = controllers.SnowballController
end

function RunController:Start()
	local playerScripts = player:WaitForChild("PlayerScripts")
	local ok, module = pcall(function()
		return require(playerScripts:WaitForChild("PlayerModule", 10))
	end)
	if ok and module then
		controls = module:GetControls()
	end

	-- Piste (modèle "Persistent" : toujours présent chez le client)
	trackModel = workspace:WaitForChild("Tracks"):WaitForChild(RunConfig.TrackId)
	local pathFolder = trackModel:WaitForChild("Path")
	local expected = trackModel:GetAttribute("PathPoints") or 2
	while #pathFolder:GetChildren() < expected do
		pathFolder.ChildAdded:Wait()
	end
	axis = TrackMath.fromFolder(pathFolder)

	-- Interfaces
	local gui = player:WaitForChild("PlayerGui")
	local hud = gui:WaitForChild("RunHUD")
	local gauge = gui:WaitForChild("LaunchGauge")
	local results = gui:WaitForChild("Results")
	ui.RunInfo = hud:WaitForChild("RunInfo")
	ui.Distance = ui.RunInfo:WaitForChild("Distance")
	ui.Speed = ui.RunInfo:WaitForChild("Speed")
	ui.Status = hud:WaitForChild("Status")
	ui.SteerLeft = hud:WaitForChild("SteerLeft")
	ui.SteerRight = hud:WaitForChild("SteerRight")
	ui.GaugeRoot = gauge:WaitForChild("Root")
	ui.GaugeZones = ui.GaugeRoot:WaitForChild("Bar"):WaitForChild("Zones")
	ui.Needle = ui.GaugeRoot.Bar:WaitForChild("Needle")
	ui.PressArea = ui.GaugeRoot:WaitForChild("PressArea")
	ui.Grade = gauge:WaitForChild("Grade")
	ui.ResultsPanel = results:WaitForChild("Panel")
	ui.ResultDistance = ui.ResultsPanel:WaitForChild("Distance")
	ui.ResultRecord = ui.ResultsPanel:WaitForChild("Record")
	ui.ResultDetails = ui.ResultsPanel:WaitForChild("Details")
	ui.HubButton = ui.ResultsPanel:WaitForChild("HubButton")
	ui.Hint = ui.GaugeRoot:WaitForChild("Hint")
	buildGaugeZones()
	buildFeedbackUi()
	if next(haptics) == nil then
		makeHaptics()
	end
	updatePrompts()
	pcall(function()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updatePrompts)
	end)
	fitToScreen({
		ui.RunInfo,
		ui.Status,
		ui.GaugeRoot.Bar,
		ui.GaugeRoot:WaitForChild("Title"),
		ui.GaugeRoot:WaitForChild("Hint"),
		ui.Grade,
		ui.ResultsPanel,
	})

	ui.HubButton.Activated:Connect(requestHub)
	ui.PressArea.Activated:Connect(press)
	for _, side in { "Left", "Right" } do
		local button = ui["Steer" .. side]
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				Input:SetTouchSteer(side, true)
			end
		end)
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				Input:SetTouchSteer(side, false)
			end
		end)
	end

	Input.Action:Connect(function(kind)
		if state == "Launching" and (kind == "Primary" or kind == "Confirm") then
			press()
		elseif kind == "Confirm" and state == "Results" then
			requestHub()
		end
	end)

	-- HUD : distance et vitesse calculées localement (affichage seulement ; le serveur a le dernier mot)
	RunService.RenderStepped:Connect(function()
		if ball and ball.Parent and (state == "Running" or state == "Finishing") then
			local distance = axis:Project(ball.Position)
			ui.Distance.Text = `{meters(distance)} m`
			ui.Speed.Text = `{math.floor(ball.AssemblyLinearVelocity.Magnitude * RunConfig.StudsToMeters * 3.6)} km/h`
		end
	end)

	;(Remotes.Get("RunState") :: RemoteEvent).OnClientEvent:Connect(onState)
	onState(player:GetAttribute("RunState") or "Hub", nil)
end

return RunController
