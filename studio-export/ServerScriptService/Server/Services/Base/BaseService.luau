-- BaseService : attribution des 4 bases de la zone de départ (Workspace.BaseHub.Plots, Builders/BaseBuilder)
-- et apparition des joueurs dans leur base.
--
--   BaseService:GetBase(player) -> Model?          sa parcelle (nil si les 4 sont prises)
--   BaseService:GetSpawnCFrame(player) -> CFrame   où placer son personnage (base, sinon allée)
--
-- À l'arrivée, chaque joueur reçoit la première base libre : attribut Owner = UserId sur la parcelle,
-- attribut BaseIndex sur le joueur, panneau de la base = son nom. Libérée quand il quitte le serveur.
-- Son personnage apparaît (et réapparaît) devant la cabane de sa base ; RunSessionService l'y ramène
-- après chaque course. Plus de 4 joueurs : allée centrale (SpawnLocation invisible).
-- Contenu des bases (animaux, revenus) : Sprint 6.

local Players = game:GetService("Players")

local BaseService = {}

local owners: { [Player]: Model } = {}

local function getPlots(): { Model }
	local list = {}
	local hub = workspace:FindFirstChild("BaseHub")
	local folder = hub and hub:FindFirstChild("Plots")
	if folder then
		for _, plot in folder:GetChildren() do
			if plot:IsA("Model") and plot:GetAttribute("BaseIndex") then
				table.insert(list, plot)
			end
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("BaseIndex") :: number) < (b:GetAttribute("BaseIndex") :: number)
	end)
	return list
end

local function setSign(plot: Model, text: string)
	local board = plot:FindFirstChild("SignBoard")
	local label = board and board:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		label.Text = text
	end
end

local function claim(player: Player)
	for _, plot in getPlots() do
		if (plot:GetAttribute("Owner") or 0) == 0 then
			plot:SetAttribute("Owner", player.UserId)
			owners[player] = plot
			player:SetAttribute("BaseIndex", plot:GetAttribute("BaseIndex"))
			setSign(plot, player.DisplayName)
			return
		end
	end
	warn(`[BaseService] aucune base libre pour {player.Name} (apparition dans l'allée)`)
end

local function release(player: Player)
	local plot = owners[player]
	owners[player] = nil
	if plot and plot:GetAttribute("Owner") == player.UserId then
		plot:SetAttribute("Owner", 0)
		setSign(plot, `BASE {plot:GetAttribute("BaseIndex")}`)
	end
end

function BaseService:GetBase(player: Player): Model?
	return owners[player]
end

function BaseService:GetSpawnCFrame(player: Player): CFrame
	local plot = owners[player]
	local point = plot and plot:FindFirstChild("SpawnPoint")
	if point and point:IsA("BasePart") then
		return point.CFrame + Vector3.new(0, 3, 0)
	end
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	return if spawn then spawn.CFrame + Vector3.new(0, 4, 0) else CFrame.new(0, 10, 0)
end

local function placeCharacter(player: Player, character: Model)
	if not character:WaitForChild("HumanoidRootPart", 5) then
		return
	end
	task.wait() -- laisse le moteur poser le personnage sur la SpawnLocation, puis le déplace
	if character.Parent and player.Character == character then
		character:PivotTo(BaseService:GetSpawnCFrame(player))
	end
end

local function onPlayerAdded(player: Player)
	claim(player)
	player.CharacterAdded:Connect(function(character)
		placeCharacter(player, character)
	end)
	if player.Character then
		task.spawn(placeCharacter, player, player.Character)
	end
end

function BaseService:Start()
	-- bases libres au démarrage (un Owner resté enregistré dans la place ne compte pas)
	for _, plot in getPlots() do
		plot:SetAttribute("Owner", 0)
		setSign(plot, `BASE {plot:GetAttribute("BaseIndex")}`)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return BaseService
