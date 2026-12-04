-- LaunchService : jauge de lancement, décidée côté serveur.
--
-- Le serveur fixe l'heure de départ de la jauge (horloge serveur partagée). Le client affiche
-- l'aiguille avec workspace:GetServerTimeNow() et envoie seulement "j'appuie", SANS valeur.
-- À la réception, le serveur calcule la position de l'aiguille avec SON heure, reculée de
-- min(ping/2, MaxLatencyCompensation) pour ne pas pénaliser les joueurs éloignés.
--
-- Un seul appui par jauge : Resolve efface la jauge, tout appui suivant est ignoré (et compté).
--
-- API :
--   LaunchService:Begin(player) -> { StartTime, Period }
--   LaunchService:Resolve(player, automatic) -> { Grade, Multiplier, Position }?
--   LaunchService:GetMultipliers(player, gradeMultiplier) -> Formulas.LaunchMultipliers
--   LaunchService:Cancel(player)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LaunchConfig = require(ReplicatedStorage.Shared.Config.LaunchConfig)
local Formulas = require(ReplicatedStorage.Shared.Modules.Formulas)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local LaunchService = {}
LaunchService.IgnoredPresses = 0 -- appuis refusés (hors jauge, doublons) : suivi et tests

local PlayerDataService
local gauges: { [Player]: { StartTime: number, Period: number } } = {}

function LaunchService:Begin(player: Player)
	local gauge = { StartTime = workspace:GetServerTimeNow(), Period = LaunchConfig.GaugePeriod }
	gauges[player] = gauge
	return { StartTime = gauge.StartTime, Period = gauge.Period }
end

function LaunchService:Resolve(player: Player, automatic: boolean)
	local gauge = gauges[player]
	gauges[player] = nil
	if not gauge then
		return nil
	end
	local position = 0 -- lancement automatique = le plus faible
	if not automatic then
		local latency = math.min(player:GetNetworkPing() * 0.5, LaunchConfig.MaxLatencyCompensation)
		local elapsed = math.max(workspace:GetServerTimeNow() - latency - gauge.StartTime, 0)
		position = Formulas.GaugePosition(elapsed, gauge.Period)
	end
	local grade = Formulas.GradeFor(position)
	return { Grade = grade.Id, Multiplier = grade.Multiplier, Position = position }
end

function LaunchService:Cancel(player: Player)
	gauges[player] = nil
end

-- Appelé par RunSessionService pour un appui reçu hors de la jauge (doublon, trop tard...).
function LaunchService:NoteIgnoredPress(player: Player)
	self.IgnoredPresses += 1
	if GameConfig.Debug then
		print(`[LaunchService] appui ignoré ({player.Name})`)
	end
end

-- Bonus des animaux équipés. Les animaux arrivent au Sprint 5 (PetService) : 1 en attendant.
local function petMultiplier(_player: Player): number
	return 1
end

-- Tous les multiplicateurs du lancement, lus dans les données du SERVEUR (jamais envoyés par le client).
function LaunchService:GetMultipliers(player: Player, gradeMultiplier: number)
	local legPower = PlayerDataService:GetValue(player, "Upgrades.LegPower")
	local snowType = PlayerDataService:GetValue(player, "SnowTypes.Equipped")
	local snow = LaunchConfig.SnowMultipliers[snowType] or 1
	local pets = math.clamp(petMultiplier(player), 1, LaunchConfig.MaxPetMultiplier)
	return Formulas.LaunchMultipliers(gradeMultiplier, if type(legPower) == "number" then legPower else 0, snow, pets)
end

function LaunchService:Init(services)
	PlayerDataService = services.PlayerDataService
	Players.PlayerRemoving:Connect(function(player)
		gauges[player] = nil
	end)
end

return LaunchService
