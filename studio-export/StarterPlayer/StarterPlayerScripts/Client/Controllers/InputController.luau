-- InputController : traduit clavier / tactile / manette en INTENTIONS.
--
--   InputController:GetSteer() -> -1..1   (gauche / droite, lu à chaque image)
--   InputController.Action : Signal(kind)  kind = "Primary" (lancer) ou "Confirm" (jouer / retour)
--   InputController:SetTouchSteer(side, pressed)   appelé par les boutons tactiles
--
-- PC      : A/D ou flèches pour diriger, ESPACE pour lancer, E / Entrée pour jouer / revenir.
-- Manette : stick gauche ou croix pour diriger, A / R2 pour lancer, X pour jouer / revenir.
-- Mobile  : glisser le doigt à gauche / droite (n'importe où) OU boutons ◀ ▶ pour diriger,
--           toucher l'écran pour lancer, boutons d'interface pour jouer / revenir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local RunConfig = require(ReplicatedStorage.Shared.Config.RunConfig)

local Controls = RunConfig.Controls

local PRIMARY = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.ButtonR2] = true,
}
local CONFIRM = {
	[Enum.KeyCode.E] = true,
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.ButtonX] = true,
}

local InputController = {}
InputController.Action = Signal.new()

local touchLeft, touchRight = false, false

-- Glisser : un seul doigt suivi à la fois (le premier qui touche hors d'un bouton).
local dragInput: InputObject? = nil
local dragStartX = 0
local dragSteer = 0

local function updateDrag(x: number)
	local range = workspace.CurrentCamera.ViewportSize.X * Controls.TouchDragRange
	local delta = x - dragStartX
	-- Au-delà de la course maximale, le point de départ suit le doigt : revenir en arrière
	-- réagit tout de suite, sans devoir d'abord « rembobiner » la distance en trop.
	if math.abs(delta) > range then
		dragStartX = x - math.sign(delta) * range
		delta = math.sign(delta) * range
	end
	local value = delta / range
	dragSteer = if math.abs(value) < Controls.TouchDragDeadzone then 0 else value
end

function InputController:GetDragSteer(): number
	return dragSteer
end

function InputController:SetTouchSteer(side: string, pressed: boolean)
	if side == "Left" then
		touchLeft = pressed
	else
		touchRight = pressed
	end
end

function InputController:GetSteer(): number
	local steer = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		steer -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		steer += 1
	end
	if touchLeft then
		steer -= 1
	end
	if touchRight then
		steer += 1
	end
	steer += dragSteer
	if UserInputService.GamepadEnabled then
		local pad = Enum.UserInputType.Gamepad1
		if UserInputService:IsGamepadButtonDown(pad, Enum.KeyCode.DPadLeft) then
			steer -= 1
		end
		if UserInputService:IsGamepadButtonDown(pad, Enum.KeyCode.DPadRight) then
			steer += 1
		end
		for _, input in UserInputService:GetGamepadState(pad) do
			if input.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(input.Position.X) > Controls.StickDeadzone then
				steer += input.Position.X
			end
		end
	end
	return math.clamp(steer, -1, 1)
end

function InputController:Init()
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return -- chat, bouton d'interface...
		end
		if input.UserInputType == Enum.UserInputType.Touch then
			-- Toucher l'écran = lancer (pendant la jauge) ; le même doigt peut ensuite glisser pour diriger.
			InputController.Action:Fire("Primary")
			if not dragInput then
				dragInput = input
				dragStartX = input.Position.X
				dragSteer = 0
			end
		elseif PRIMARY[input.KeyCode] then
			InputController.Action:Fire("Primary")
		elseif CONFIRM[input.KeyCode] then
			InputController.Action:Fire("Confirm")
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		InputController:ResetTouch()
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput then
			updateDrag(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragInput then
			dragInput = nil
			dragSteer = 0
		end
	end)
end

-- Remet les entrées tactiles à zéro (fin de course, perte de focus).
function InputController:ResetTouch()
	touchLeft, touchRight = false, false
	dragInput, dragSteer = nil, 0
end

return InputController
