-- PlayerDataService : SEUL accès aux données d'un joueur pendant la partie (Sprint 1).
--
-- * Lecture : Get / GetValue (ne JAMAIS modifier la table reçue directement).
-- * Écriture : Set / Increment / Update, par chemin "A.B.C" (ex. "Upgrades.LegPower").
--   Chaque écriture est vérifiée (chemin connu du schéma, même type, valeur sauvegardable),
--   prévient les services (Signal Changed) et envoie au client UNIQUEMENT ce qui a changé
--   (remote DataChanged). Le client reçoit tout au chargement (remote DataSnapshot).
-- * Les tables vides du schéma (Pets, Base...) sont des « cartes libres » : on peut y créer
--   ou supprimer (valeur nil) n'importe quelle clé chaîne.
-- * La sauvegarde elle-même est faite par SaveService (même table en mémoire).
--
-- API (serveur) :
--   PlayerDataService:IsReady(player) -> boolean
--   PlayerDataService:WaitFor(player, timeout?) -> data?
--   PlayerDataService:Get(player) -> data?                  lecture seule
--   PlayerDataService:GetValue(player, path) -> any
--   PlayerDataService:Set(player, path, value) -> boolean
--   PlayerDataService:Increment(player, path, delta) -> number?
--   PlayerDataService:Update(player, path, fn(old) -> new) -> boolean
--   PlayerDataService:OnReady(callback(player, data))       aussi pour les joueurs déjà prêts
--   PlayerDataService:GetLeaderstats(player) -> Folder
--   PlayerDataService.Ready : Signal (player, data)
--   PlayerDataService.Changed : Signal (player, path, value)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Modules.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local ServerModules = script:FindFirstAncestor("Server").Modules
local DataTemplate = require(ServerModules.DataTemplate)
local RemoteGuard = require(ServerModules.RemoteGuard)

local PlayerDataService = {}
PlayerDataService.Ready = Signal.new()
PlayerDataService.Changed = Signal.new()

local MAX_DEPTH = 12
local MAX_STRING = 200

local SaveService
local TEMPLATE = DataTemplate.New()
local ready: { [Player]: any } = {}
local snapshotRemote: RemoteEvent
local changedRemote: RemoteEvent

local function splitPath(path: any): { string }?
	if type(path) ~= "string" or path == "" then
		return nil
	end
	local keys = string.split(path, ".")
	for _, key in keys do
		if key == "" then
			return nil
		end
	end
	return keys
end

-- Renvoie (valeur du schéma, estDansUneCarteLibre).
local function templateAt(keys: { string }): (any, boolean)
	local node: any = TEMPLATE
	for _, key in keys do
		if type(node) ~= "table" then
			return nil, false
		end
		if next(node) == nil then
			return nil, true -- carte libre : tout ce qui est en dessous est accepté
		end
		node = node[key]
		if node == nil then
			return nil, false
		end
	end
	return node, false
end

-- Seules les valeurs que le DataStore sait enregistrer sont acceptées.
local function isSavable(value: any, depth: number): boolean
	local kind = type(value)
	if kind == "number" then
		return value == value and value ~= math.huge and value ~= -math.huge
	elseif kind == "string" then
		return #value <= MAX_STRING
	elseif kind == "boolean" then
		return true
	elseif kind == "table" then
		if depth > MAX_DEPTH then
			return false
		end
		for key, inner in value do
			if type(key) ~= "string" or not isSavable(inner, depth + 1) then
				return false
			end
		end
		return true
	end
	return false
end

local function reject(player: Player, path: any, why: string): boolean
	warn(`[PlayerDataService] écriture refusée pour {player.Name} sur "{tostring(path)}" : {why}`)
	return false
end

local function getAt(data: any, keys: { string }, count: number): any
	local node = data
	for i = 1, count do
		if type(node) ~= "table" then
			return nil
		end
		node = node[keys[i]]
	end
	return node
end

-- API ------------------------------------------------------------------------

function PlayerDataService:IsReady(player: Player): boolean
	return ready[player] ~= nil
end

function PlayerDataService:Get(player: Player): any?
	return ready[player]
end

function PlayerDataService:WaitFor(player: Player, timeout: number?): any?
	local deadline = os.clock() + (timeout or 30)
	while player.Parent and os.clock() < deadline do
		if ready[player] then
			return ready[player]
		end
		task.wait(0.1)
	end
	return ready[player]
end

function PlayerDataService:GetValue(player: Player, path: string): any
	local data = ready[player]
	local keys = splitPath(path)
	if not data or not keys then
		return nil
	end
	return getAt(data, keys, #keys)
end

function PlayerDataService:Set(player: Player, path: string, value: any): boolean
	local data = ready[player]
	if not data then
		return reject(player, path, "données non chargées")
	end
	local keys = splitPath(path)
	if not keys then
		return reject(player, path, "chemin invalide")
	end
	local template, free = templateAt(keys)
	if free then
		if value ~= nil and not isSavable(value, 0) then
			return reject(player, path, "valeur non sauvegardable")
		end
	else
		if template == nil then
			return reject(player, path, "chemin absent du schéma (DataTemplate)")
		end
		if type(value) ~= type(template) then
			return reject(player, path, `type {type(value)} au lieu de {type(template)}`)
		end
		if not isSavable(value, 0) then
			return reject(player, path, "valeur non sauvegardable")
		end
	end
	local parent = getAt(data, keys, #keys - 1)
	if type(parent) ~= "table" then
		return reject(player, path, "parent inexistant")
	end
	parent[keys[#keys]] = value
	PlayerDataService.Changed:Fire(player, path, value)
	changedRemote:FireClient(player, path, value)
	return true
end

function PlayerDataService:Increment(player: Player, path: string, delta: number): number?
	if type(delta) ~= "number" or delta ~= delta or math.abs(delta) == math.huge then
		reject(player, path, "incrément invalide")
		return nil
	end
	local current = self:GetValue(player, path)
	if type(current) ~= "number" then
		reject(player, path, "la valeur actuelle n'est pas un nombre")
		return nil
	end
	local newValue = current + delta
	return if self:Set(player, path, newValue) then newValue else nil
end

-- fn reçoit la valeur actuelle (pour une table : la vraie table) et renvoie la nouvelle valeur.
function PlayerDataService:Update(player: Player, path: string, fn: (any) -> any): boolean
	if not ready[player] then
		return reject(player, path, "données non chargées")
	end
	local current = self:GetValue(player, path)
	if type(current) == "table" then
		current = table.clone(current) -- fn ne modifie pas l'original si la valeur est refusée
	end
	return self:Set(player, path, fn(current))
end

function PlayerDataService:OnReady(callback: (Player, any) -> ())
	for player, data in ready do
		task.spawn(callback, player, data)
	end
	return PlayerDataService.Ready:Connect(callback)
end

function PlayerDataService:GetLeaderstats(player: Player): Folder
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	return folder :: Folder
end

-- Cycle de vie ---------------------------------------------------------------

local function onProfileLoaded(player: Player, data: any)
	if not player.Parent then
		return
	end
	ready[player] = data
	snapshotRemote:FireClient(player, data)
	player:SetAttribute("DataLoaded", true)
	if GameConfig.Debug then
		print(`[PlayerDataService] prêt : {player.Name}`)
	end
	PlayerDataService.Ready:Fire(player, data)
	if SaveService:IsMock() then
		(Remotes.Get("Notify") :: RemoteEvent):FireClient(player, "Studio test mode: saving is disabled.")
	end
end

local function drop(player: Player)
	ready[player] = nil
	if player.Parent then
		player:SetAttribute("DataLoaded", false)
	end
end

function PlayerDataService:Init(services)
	SaveService = services.SaveService
	snapshotRemote = Remotes.Get("DataSnapshot") :: RemoteEvent
	changedRemote = Remotes.Get("DataChanged") :: RemoteEvent
	SaveService.ProfileLoaded:Connect(onProfileLoaded)
	-- Plus aucune écriture une fois la sauvegarde finale lancée ou le verrou perdu.
	SaveService.ProfileReleasing:Connect(drop)
	SaveService.LockLost:Connect(drop)
end

function PlayerDataService:Start()
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)
	-- Le client redemande l'état complet au démarrage de son DataController
	-- (au cas où le DataSnapshot initial serait arrivé avant qu'il écoute).
	RemoteGuard.OnEvent("RequestDataSnapshot", {
		Rate = 0.5,
		Burst = 3,
		Validate = function(...)
			return select("#", ...) == 0
		end,
	}, function(player)
		local data = ready[player]
		if data then
			snapshotRemote:FireClient(player, data)
		end
	end)
end

return PlayerDataService
