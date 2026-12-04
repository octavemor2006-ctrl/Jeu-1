-- Bootstrap : point d'entrée serveur UNIQUE de Snowball Rush.
--
-- 1. Vérifie les configurations (Modules.ConfigCheck).
-- 2. Crée les remotes.
-- 3. Charge les services dans SERVICE_ORDER (cherchés par nom dans Server.Services et ses sous-dossiers).
-- 4. Appelle :Init(services) sur chacun (récupérer les dépendances, connecter les signaux).
-- 5. Appelle :Start() sur chacun (écouter les joueurs, lancer les boucles).
-- Si une étape échoue, le démarrage s'arrête avec un message qui nomme le service fautif.
--
-- Pour ajouter un service : créer le ModuleScript dans le bon sous-dossier de Server.Services,
-- puis l'ajouter ici APRÈS les services dont il dépend.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Remotes = require(ReplicatedStorage.Shared.Modules.Remotes)
local ConfigCheck = require(script.Parent.Modules.ConfigCheck)

local SERVICE_ORDER = {
	"SaveService", -- DataStore, verrou de session, sauvegardes (aucun remote)
	"PlayerDataService", -- seule API de lecture/écriture des données + synchro client
	"CurrencyService", -- argent (Money) + leaderstats
	"TrackService",
	"BaseService", -- bases de la zone de départ, apparition des joueurs
	"LaunchService",
	"SnowballService",
	"ObstacleService",
	"RunSessionService",
}

local startClock = os.clock()

-- 1. Configurations
local problems = ConfigCheck.Run()
if #problems > 0 then
	local report = "[Bootstrap] Configuration incohérente :\n  - " .. table.concat(problems, "\n  - ")
	if RunService:IsStudio() then
		error(report, 0)
	end
	warn(report)
end

-- 2. Remotes
Remotes.InitServer()

-- 3 à 5. Services. Chaque étape est protégée : l'erreur indique le service et l'étape.
local function fail(name: string, step: string, err: any)
	error(`[Bootstrap] ÉCHEC du service {name} pendant {step} : {err}\nDémarrage interrompu.`, 0)
end

-- Temps passé par service (Init + Start) : les services lents sont signalés à la fin.
local SLOW_SERVICE_MS = 100
local timings: { [string]: number } = {}
local function timed(name: string, fn: (...any) -> ...any, ...): (boolean, any)
	local t = os.clock()
	local ok, err = pcall(fn, ...)
	timings[name] = (timings[name] or 0) + (os.clock() - t) * 1000
	return ok, err
end

local services = {}
for _, name in SERVICE_ORDER do
	local module = script.Parent.Services:FindFirstChild(name, true)
	if not (module and module:IsA("ModuleScript")) then
		fail(name, "require", "ModuleScript introuvable dans Server.Services")
	end
	local ok, result = pcall(require, module)
	if not ok then
		fail(name, "require", result)
	end
	services[name] = result
end

for _, name in SERVICE_ORDER do
	local service = services[name]
	if service.Init then
		local ok, err = timed(name, service.Init, service, services)
		if not ok then
			fail(name, "Init", err)
		end
	end
end

for _, name in SERVICE_ORDER do
	local service = services[name]
	if service.Start then
		local ok, err = timed(name, service.Start, service)
		if not ok then
			fail(name, "Start", err)
		end
	end
end

-- Passerelle de test, UNIQUEMENT en Studio : permet aux outils de test (barre de commande,
-- MCP) d'appeler un service : DevBridge:Invoke("CurrencyService", "Add", player, 100, "test").
-- Elle vit dans ServerStorage (invisible pour les clients) et n'existe jamais en jeu réel.
if RunService:IsStudio() then
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = function(serviceName: string, method: string, ...)
		local service = services[serviceName]
		assert(service and type(service[method]) == "function", `DevBridge : {serviceName}.{method} introuvable`)
		return service[method](service, ...)
	end
	bridge.Parent = ServerStorage
end

local slow = {}
for _, name in SERVICE_ORDER do
	if (timings[name] or 0) > SLOW_SERVICE_MS then
		table.insert(slow, string.format("%s %.0f ms", name, timings[name]))
	end
end
if #slow > 0 then
	print("[Bootstrap] services lents : " .. table.concat(slow, ", "))
end
print(string.format("[Bootstrap] Snowball Rush démarré (%d services, %.0f ms)", #SERVICE_ORDER, (os.clock() - startClock) * 1000))
