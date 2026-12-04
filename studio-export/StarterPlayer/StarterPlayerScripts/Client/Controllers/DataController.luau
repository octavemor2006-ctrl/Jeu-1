-- DataController : copie LOCALE (lecture seule) des données du joueur, envoyée par PlayerDataService.
-- Le client ne modifie jamais ses données : il les affiche. Toute modification passe par le serveur.
--
-- API :
--   DataController:IsReady() -> boolean
--   DataController:Get(path?: string) -> any      ex. Get("Money"), Get("Upgrades.LegPower"), Get() = tout
--   DataController.Ready : Signal(data)           premier DataSnapshot reçu
--   DataController.Changed : Signal(path, value)  une valeur a changé (path = nil après un nouveau snapshot)
--   DataController:OnReady(callback)              appelle callback(data) maintenant si prêt, sinon au chargement

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Modules.Remotes)
local Signal = require(Shared.Modules.Signal)
local GameConfig = require(Shared.Config.GameConfig)

local DataController = {
	Ready = Signal.new(),
	Changed = Signal.new(),
}

local data: { [string]: any }? = nil

local function split(path: string): { string }
	return string.split(path, ".")
end

function DataController:IsReady(): boolean
	return data ~= nil
end

function DataController:Get(path: string?): any
	if not data or not path then
		return data
	end
	local node: any = data
	for _, key in split(path) do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return node
end

function DataController:OnReady(callback: (any) -> ())
	if data then
		task.spawn(callback, data)
	end
	return self.Ready:Connect(callback)
end

local function onSnapshot(snapshot: any)
	if type(snapshot) ~= "table" then
		return
	end
	local first = data == nil
	data = snapshot
	if first then
		if GameConfig.Debug then
			print(`[DataController] données reçues (Money = {snapshot.Money}, TotalRuns = {snapshot.TotalRuns})`)
		end
		DataController.Ready:Fire(snapshot)
	else
		DataController.Changed:Fire(nil, snapshot)
	end
end

local function onChanged(path: any, value: any)
	if not data or type(path) ~= "string" then
		return
	end
	local keys = split(path)
	local node: any = data
	for i = 1, #keys - 1 do
		local child = node[keys[i]]
		if type(child) ~= "table" then
			child = {}
			node[keys[i]] = child
		end
		node = child
	end
	node[keys[#keys]] = value
	DataController.Changed:Fire(path, value)
end

function DataController:Init()
	(Remotes.Get("DataSnapshot") :: RemoteEvent).OnClientEvent:Connect(onSnapshot);
	(Remotes.Get("DataChanged") :: RemoteEvent).OnClientEvent:Connect(onChanged)
end

function DataController:Start()
	-- Le serveur a pu envoyer le snapshot avant que ce script écoute : on le redemande.
	if not data then
		(Remotes.Get("RequestDataSnapshot") :: RemoteEvent):FireServer()
	end
end

return DataController
