-- CurrencyService (ex-EconomyService, Sprint 1) : SEUL endroit du jeu qui ajoute ou retire
-- de l'argent. Tous les autres services (courses, boutiques, base...) passent par lui.
--
-- API (serveur uniquement) :
--   CurrencyService:Get(player) -> number
--   CurrencyService:Add(player, amount, reason) -> boolean
--   CurrencyService:TrySpend(player, amount, reason) -> boolean   (false si fonds insuffisants)
--   CurrencyService.CurrencyChanged : Signal (player, newAmount, delta, reason)
--
-- Réplication : donnée "Money" via PlayerDataService (DataChanged) + leaderstats.<CurrencyName>.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

local CurrencyService = {}
CurrencyService.CurrencyChanged = Signal.new()

local PlayerDataService

local function isValidAmount(amount: any): boolean
	return type(amount) == "number" and amount == amount and amount >= 0 and amount < math.huge
end

local function updateLeaderstats(player: Player, money: number)
	local leaderstats = PlayerDataService:GetLeaderstats(player)
	local value = leaderstats:FindFirstChild(EconomyConfig.CurrencyName) :: NumberValue?
	if not value then
		local created = Instance.new("NumberValue")
		created.Name = EconomyConfig.CurrencyName
		created.Parent = leaderstats
		value = created
	end
	(value :: NumberValue).Value = money
end

local function setMoney(player: Player, newAmount: number, delta: number, reason: string): boolean
	if not PlayerDataService:Set(player, "Money", newAmount) then
		return false
	end
	updateLeaderstats(player, newAmount)
	CurrencyService.CurrencyChanged:Fire(player, newAmount, delta, reason)
	if GameConfig.Debug then
		print(`[CurrencyService] {if delta >= 0 then "+" else ""}{delta} {player.Name} ({reason}) -> {newAmount}`)
	end
	return true
end

function CurrencyService:Get(player: Player): number
	return PlayerDataService:GetValue(player, "Money") or 0
end

function CurrencyService:Add(player: Player, amount: number, reason: string): boolean
	if not PlayerDataService:IsReady(player) or not isValidAmount(amount) then
		warn(`[CurrencyService] Add refusé pour {player.Name} ({amount}, {reason})`)
		return false
	end
	local current = self:Get(player)
	local newAmount = math.min(current + math.floor(amount), EconomyConfig.MaxMoney)
	return setMoney(player, newAmount, newAmount - current, reason)
end

function CurrencyService:TrySpend(player: Player, amount: number, reason: string): boolean
	if not PlayerDataService:IsReady(player) or not isValidAmount(amount) then
		return false
	end
	amount = math.ceil(amount)
	local current = self:Get(player)
	if current < amount then
		return false
	end
	return setMoney(player, current - amount, -amount, reason)
end

function CurrencyService:Init(services)
	PlayerDataService = services.PlayerDataService
	PlayerDataService:OnReady(function(player, data)
		updateLeaderstats(player, data.Money)
	end)
end

return CurrencyService
