-- PlayerData : sauvegarde + inventaire du joueur (serveur uniquement)
-- CONTRAT COMMUN entre agents. API :
--   PlayerData.Load(player) -> data        (appelé par PenguinGame au PlayerAdded, crée leaderstats)
--   PlayerData.Get(player) -> data?         (nil tant que pas chargé)
--   PlayerData.WaitFor(player, timeout?) -> data?
--   PlayerData.Sync(player)                 (recopie data -> attributs du joueur, déclenche Changed)
--   PlayerData.Save(player)                 (peut bloquer, appelle-la dans task.spawn)
--   PlayerData.Release(player)              (PlayerRemoving : sauvegarde + oubli)
--   PlayerData.AddMoney(player, n) / PlayerData.TrySpend(player, n) -> boolean
--   PlayerData.AddPenguin(player, rarityId) -> entry {Id, Rarity}
--   PlayerData.RemovePenguin(player, penguinId) -> boolean
--   PlayerData.Equip(player, penguinId) -> boolean
--   PlayerData.GetEquipped(player) -> entry?
--   PlayerData.Changed : BindableEvent, Fire(player) après chaque Sync
-- Attributs du joueur : Money, Best, Power, Glide, Fur, Map, OwnedFurs, OwnedMaps,
--   Penguins (JSON de la liste {Id, Rarity}), EquippedPenguin (Id), EquippedRarity (rarityId)
-- data.Eggs est réservé au système d'œufs (EggService) pour sauvegarder ce qui couve dans la base.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local Config = require(RS:WaitForChild("Config"))
local PenguinRarities = require(RS:WaitForChild("PenguinRarities"))

local PlayerData = {}
PlayerData.Changed = Instance.new("BindableEvent")

local store = nil
pcall(function() store = DataStoreService:GetDataStore("PenguinSlide_v1") end)

local loaded = {} -- [Player] = data
local warned = false

local function defaultData()
	return {
		Money = 0, Best = 0, Power = 0, Glide = 0,
		Fur = "classic", Furs = { classic = true },
		Map = "snow", Maps = { snow = true },
		Penguins = {}, NextPenguinId = 1, Equipped = "",
		Eggs = {},
	}
end

local function newPenguin(data, rarityId)
	local entry = { Id = "p" .. data.NextPenguinId, Rarity = rarityId }
	data.NextPenguinId += 1
	table.insert(data.Penguins, entry)
	return entry
end

local function reconcile(data)
	local d = defaultData()
	for k, v in pairs(d) do
		if data[k] == nil then data[k] = v end
	end
	data.Furs.classic = true
	data.Maps.snow = true
	if not Config.FurById[data.Fur] or not data.Furs[data.Fur] then data.Fur = "classic" end
	if not Config.MapById[data.Map] or not data.Maps[data.Map] then data.Map = "snow" end
	data.Power = math.clamp(math.floor(data.Power), 0, Config.Upgrades.Power.Max)
	data.Glide = math.clamp(math.floor(data.Glide), 0, Config.Upgrades.Glide.Max)
	data.Money = math.max(0, math.floor(data.Money))
	data.Best = math.max(0, math.floor(data.Best))
	-- pingouins : on retire les raretés inconnues, on donne un pingouin commun de départ
	local clean = {}
	for _, p in ipairs(data.Penguins) do
		if type(p) == "table" and PenguinRarities.RarityById[p.Rarity] then table.insert(clean, p) end
	end
	data.Penguins = clean
	if #data.Penguins == 0 then newPenguin(data, "commun") end
	local found = false
	for _, p in ipairs(data.Penguins) do
		if p.Id == data.Equipped then found = true end
	end
	if not found then data.Equipped = data.Penguins[1].Id end
	return data
end

local function setToList(set)
	local list = {}
	for id in pairs(set) do table.insert(list, id) end
	table.sort(list)
	return table.concat(list, ",")
end

function PlayerData.Get(player)
	return loaded[player]
end

function PlayerData.WaitFor(player, timeout)
	local t0 = os.clock()
	while not loaded[player] and player.Parent do
		if timeout and os.clock() - t0 > timeout then return nil end
		task.wait(0.1)
	end
	return loaded[player]
end

function PlayerData.GetEquipped(player)
	local data = loaded[player]
	if not data then return nil end
	for _, p in ipairs(data.Penguins) do
		if p.Id == data.Equipped then return p end
	end
	return data.Penguins[1]
end

function PlayerData.Sync(player)
	local data = loaded[player]
	if not data then return end
	player:SetAttribute("Money", data.Money)
	player:SetAttribute("Best", data.Best)
	player:SetAttribute("Power", data.Power)
	player:SetAttribute("Glide", data.Glide)
	player:SetAttribute("Fur", data.Fur)
	player:SetAttribute("Map", data.Map)
	player:SetAttribute("OwnedFurs", setToList(data.Furs))
	player:SetAttribute("OwnedMaps", setToList(data.Maps))
	player:SetAttribute("Penguins", HttpService:JSONEncode(data.Penguins))
	local eq = PlayerData.GetEquipped(player)
	player:SetAttribute("EquippedPenguin", eq and eq.Id or "")
	player:SetAttribute("EquippedRarity", eq and eq.Rarity or "commun")
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls.Argent.Value = data.Money
		ls.Record.Value = data.Best
	end
	PlayerData.Changed:Fire(player)
end

function PlayerData.Save(player)
	local data = loaded[player]
	if not data or not store then return end
	local ok, err = pcall(function()
		store:SetAsync("P_" .. player.UserId, data)
	end)
	if not ok and not warned then
		warned = true
		warn("[PlayerData] Sauvegarde impossible (normal tant que le jeu n'est pas publié / API désactivées) : " .. tostring(err))
	end
end

function PlayerData.Load(player)
	if loaded[player] then return loaded[player] end
	if not player:FindFirstChild("leaderstats") then
		local ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		local money = Instance.new("IntValue")
		money.Name = "Argent"
		money.Parent = ls
		local best = Instance.new("IntValue")
		best.Name = "Record"
		best.Parent = ls
		ls.Parent = player
	end
	local raw
	if store then
		local ok, res = pcall(function()
			return store:GetAsync("P_" .. player.UserId)
		end)
		if ok and type(res) == "table" then
			raw = res
		elseif not ok then
			warn("[PlayerData] Chargement impossible (normal tant que le jeu n'est pas publié) : " .. tostring(res))
		end
	end
	if not player.Parent then return nil end
	local data = reconcile(raw or {})
	loaded[player] = data
	PlayerData.Sync(player)
	return data
end

function PlayerData.Release(player)
	PlayerData.Save(player)
	loaded[player] = nil
end

function PlayerData.AddMoney(player, amount)
	local data = loaded[player]
	if not data or type(amount) ~= "number" or amount ~= amount then return end
	data.Money = math.max(0, math.floor(data.Money + amount))
	PlayerData.Sync(player)
end

function PlayerData.TrySpend(player, amount)
	local data = loaded[player]
	if not data or type(amount) ~= "number" or amount < 0 or data.Money < amount then return false end
	data.Money -= math.floor(amount)
	PlayerData.Sync(player)
	return true
end

function PlayerData.AddPenguin(player, rarityId)
	local data = loaded[player]
	if not data or not PenguinRarities.RarityById[rarityId] then return nil end
	local entry = newPenguin(data, rarityId)
	PlayerData.Sync(player)
	task.spawn(PlayerData.Save, player)
	return entry
end

function PlayerData.RemovePenguin(player, penguinId)
	local data = loaded[player]
	if not data or #data.Penguins <= 1 then return false end
	for i, p in ipairs(data.Penguins) do
		if p.Id == penguinId then
			table.remove(data.Penguins, i)
			if data.Equipped == penguinId then data.Equipped = data.Penguins[1].Id end
			PlayerData.Sync(player)
			return true
		end
	end
	return false
end

function PlayerData.Equip(player, penguinId)
	local data = loaded[player]
	if not data then return false end
	for _, p in ipairs(data.Penguins) do
		if p.Id == penguinId then
			data.Equipped = penguinId
			PlayerData.Sync(player)
			return true
		end
	end
	return false
end

game:BindToClose(function()
	for player in pairs(loaded) do
		task.spawn(PlayerData.Save, player)
	end
	task.wait(2)
end)

return PlayerData
