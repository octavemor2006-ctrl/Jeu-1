-- SaveService : chargement / sauvegarde fiable des données joueur (ex-DataService, Sprint 1).
-- Ne connaît rien au gameplay et n'envoie rien au client : le reste du jeu passe par
-- PlayerDataService, qui reçoit les données via ProfileLoaded.
--
-- Garanties :
--  * Verrou de session : un joueur ne peut pas être chargé sur deux serveurs à la fois
--    (empêche la duplication d'argent / d'animaux en changeant vite de serveur).
--  * Toutes les écritures passent par UpdateAsync, avec nouvelles tentatives.
--  * Sauvegarde auto périodique, à la déconnexion et à l'arrêt du serveur (BindToClose).
--  * Si le chargement échoue, le joueur est expulsé plutôt que de jouer avec des données
--    vides qui écraseraient sa vraie sauvegarde.
--
-- API (serveur uniquement, réservée à PlayerDataService) :
--   SaveService:GetData(player) -> data?          table en mémoire (nil si pas chargée)
--   SaveService:IsMock() -> boolean               true si sauvegarde en mémoire (Studio)
--   SaveService:SaveNow(player)                   sauvegarde immédiate (sans libérer le verrou)
--   SaveService.ProfileLoaded : Signal            Fire(player, data) une fois les données chargées
--   SaveService.ProfileReleasing : Signal         Fire(player, data) juste avant la sauvegarde finale
--   SaveService.LockLost : Signal                 Fire(player) si un autre serveur a pris la sauvegarde
--   (Signal et non BindableEvent : la table `data` reçue est la VRAIE table, pas une copie.)

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local DataTemplate = require(script:FindFirstAncestor("Server").Modules.DataTemplate)

type Profile = {
	Key: string,
	Data: any,
	Saving: boolean,
	Released: boolean,
}

local SaveService = {}
SaveService.ProfileLoaded = Signal.new()
SaveService.ProfileReleasing = Signal.new()
SaveService.LockLost = Signal.new()

-- Identifiant unique de CE serveur (game.JobId est vide en Studio).
local SESSION_ID = HttpService:GenerateGUID(false)

local store: any = nil
local usingMock = false
local profiles: { [Player]: Profile } = {}
local shuttingDown = false

local function log(...)
	if GameConfig.Debug then
		print("[SaveService]", ...)
	end
end

local function keyFor(userId: number): string
	return "Player_" .. userId
end

-- Store en mémoire, même interface que UpdateAsync. Utilisé seulement en Studio.
local function newMockStore()
	local memory = {}
	return {
		UpdateAsync = function(_, key: string, transform)
			-- Copie profonde via JSON pour imiter la (dé)sérialisation réelle.
			local stored = memory[key]
			local current = if stored then HttpService:JSONDecode(stored) else nil
			local result = transform(current)
			if result ~= nil then
				memory[key] = HttpService:JSONEncode(result)
			end
			return result
		end,
	}
end

local function initStore()
	local ok, result = pcall(function()
		local ds = DataStoreService:GetDataStore(GameConfig.DataStoreName)
		if RunService:IsStudio() then
			ds:GetAsync("__probe") -- échoue si l'accès API est désactivé dans Studio
		end
		return ds
	end)
	if ok then
		store = result
	elseif RunService:IsStudio() and GameConfig.AllowMockDataStoreInStudio then
		warn("[SaveService] DataStore indisponible en Studio, sauvegarde EN MÉMOIRE :", result)
		store = newMockStore()
		usingMock = true
	else
		-- En jeu réel on garde le vrai store : les appels réessaieront et, si ça échoue,
		-- les joueurs seront expulsés plutôt que de perdre leurs données.
		warn("[SaveService] Erreur d'initialisation du DataStore :", result)
		store = DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end
end

-- UpdateAsync avec nouvelles tentatives (attente exponentielle). Renvoie (ok, erreur?).
local function updateWithRetry(key: string, transform: (any) -> any): (boolean, string?)
	local lastError = nil
	for attempt = 1, GameConfig.DataStoreRetries do
		local ok, err = pcall(store.UpdateAsync, store, key, transform)
		if ok then
			return true, nil
		end
		lastError = tostring(err)
		warn(`[SaveService] UpdateAsync {key} échec ({attempt}/{GameConfig.DataStoreRetries}) : {lastError}`)
		if attempt < GameConfig.DataStoreRetries then
			task.wait(2 ^ attempt)
		end
	end
	return false, lastError
end

-- Charge et verrouille les données. Renvoie (data?, raison?).
local function loadData(player: Player): (any?, string?)
	local key = keyFor(player.UserId)
	for attempt = 1, GameConfig.LoadAttempts do
		local outcome: string? = nil
		local loaded = nil

		local ok, err = updateWithRetry(key, function(record)
			local now = os.time()
			if record == nil then
				record = { Meta = { Version = DataTemplate.Version }, Data = DataTemplate.New() }
			end
			local meta = record.Meta
			local lock = meta.Lock
			if lock and lock.Session ~= SESSION_ID and now - lock.Time < GameConfig.SessionLockTimeout then
				outcome = "locked"
				return nil -- on n'écrit rien
			end
			if (meta.Version or 1) > DataTemplate.Version then
				outcome = "newer" -- données écrites par une version plus récente du jeu
				return nil
			end
			local data, version = DataTemplate.Migrate(record.Data, meta.Version or 1)
			DataTemplate.Reconcile(data, DataTemplate.New())
			record.Data = data
			meta.Version = version
			meta.Lock = { Session = SESSION_ID, Time = now }
			outcome = "ok"
			loaded = data
			return record
		end)

		if not ok then
			return nil, "datastore: " .. tostring(err)
		end
		if outcome == "ok" then
			return loaded, nil
		end
		if outcome == "newer" then
			return nil, "newer"
		end
		log(`{player.Name} verrouillé ailleurs, tentative {attempt}/{GameConfig.LoadAttempts}`)
		if attempt < GameConfig.LoadAttempts then
			task.wait(GameConfig.LoadRetryDelay)
			if not player.Parent then
				return nil, "left"
			end
		end
	end
	return nil, "locked"
end

-- Écrit les données. release = true libère le verrou (déconnexion / arrêt).
-- Renvoie "ok", "lostLock" ou "error".
local function writeData(key: string, data: any, release: boolean): string
	local outcome = "error"
	local ok = updateWithRetry(key, function(record)
		if not record or not record.Meta or not record.Meta.Lock or record.Meta.Lock.Session ~= SESSION_ID then
			outcome = "lostLock" -- un autre serveur a pris la main : on n'écrase surtout pas
			return nil
		end
		data.LastOnline = os.time()
		record.Data = data
		record.Meta.Version = DataTemplate.Version
		record.Meta.Lock = if release then nil else { Session = SESSION_ID, Time = os.time() }
		outcome = "ok"
		return record
	end)
	return if ok then outcome else "error"
end

local function saveProfile(player: Player, profile: Profile, release: boolean)
	-- Une seule écriture à la fois par profil.
	while profile.Saving do
		task.wait()
	end
	if profile.Released then
		return
	end
	profile.Saving = true
	if release then
		profile.Released = true
	end
	local outcome = writeData(profile.Key, profile.Data, release)
	profile.Saving = false

	if outcome == "ok" then
		log(`sauvegarde {player.Name}{if release then " (libéré)" else ""}`)
	elseif outcome == "lostLock" then
		warn(`[SaveService] verrou perdu pour {player.Name}, données non écrites`)
		profile.Released = true
		profiles[player] = nil
		SaveService.LockLost:Fire(player)
		if player.Parent then
			player:Kick("Your game was opened on another server.")
		end
	else
		warn(`[SaveService] échec de sauvegarde pour {player.Name}`)
	end
end

local KICK_MESSAGES = {
	locked = "Your save is still in use by another server. Try again in a minute.",
	newer = "This server is out of date. Please join another server.",
}

local function onPlayerAdded(player: Player)
	if profiles[player] then
		return
	end
	local data, reason = loadData(player)

	if not player.Parent then
		-- Parti pendant le chargement : on libère le verrou qu'on vient de poser.
		if data then
			writeData(keyFor(player.UserId), data, true)
		end
		return
	end
	if not data then
		warn(`[SaveService] chargement impossible pour {player.Name} : {reason}`)
		player:Kick(KICK_MESSAGES[reason :: string] or "Could not load your save. Please try again later.")
		return
	end

	profiles[player] = { Key = keyFor(player.UserId), Data = data, Saving = false, Released = false }
	log(`chargé {player.Name}`)
	SaveService.ProfileLoaded:Fire(player, data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	SaveService.ProfileReleasing:Fire(player, profile.Data)
	saveProfile(player, profile, true)
	profiles[player] = nil
end

-- API -------------------------------------------------------------------------

function SaveService:GetData(player: Player): any?
	local profile = profiles[player]
	return if profile and not profile.Released then profile.Data else nil
end

function SaveService:IsMock(): boolean
	return usingMock
end

function SaveService:SaveNow(player: Player)
	local profile = profiles[player]
	if profile then
		saveProfile(player, profile, false)
	end
end

-- Cycle de vie (appelé par Bootstrap) ----------------------------------------

function SaveService:Init()
	initStore()
end

function SaveService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Sauvegarde automatique, étalée pour ne pas saturer le budget DataStore.
	task.spawn(function()
		while not shuttingDown do
			task.wait(GameConfig.AutosaveInterval)
			for player, profile in profiles do
				if shuttingDown then
					break
				end
				task.spawn(saveProfile, player, profile, false)
				task.wait(0.5)
			end
		end
	end)

	game:BindToClose(function()
		shuttingDown = true
		local pending = 0
		for player, profile in profiles do
			pending += 1
			task.spawn(function()
				SaveService.ProfileReleasing:Fire(player, profile.Data)
				saveProfile(player, profile, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

return SaveService
