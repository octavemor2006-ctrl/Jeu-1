-- Remotes : déclaration UNIQUE de tous les RemoteEvents / RemoteFunctions du jeu.
--
-- Pour ajouter un remote : l'ajouter dans DEFINITIONS ci-dessous. Le serveur le crée au
-- démarrage (Remotes.InitServer, appelé par Bootstrap). Côté serveur, les événements venant
-- du client doivent TOUJOURS être écoutés via RemoteGuard (validation + limite de débit).
--
-- API :
--   Remotes.InitServer()        (serveur uniquement, une seule fois)
--   Remotes.Get(name) -> Instance (client ou serveur ; attend si nécessaire)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"
local WAIT_TIMEOUT = 30

-- [nom] = classe. Direction indiquée en commentaire.
local DEFINITIONS: { [string]: string } = {
	Notify = "RemoteEvent", -- serveur -> client : (message: string) notification à afficher

	-- Données joueur (PlayerDataService / DataController)
	DataSnapshot = "RemoteEvent", -- serveur -> client : (data: table) toutes les données du joueur
	DataChanged = "RemoteEvent", -- serveur -> client : (path: string, value: any) une valeur a changé
	RequestDataSnapshot = "RemoteEvent", -- client -> serveur : () redemander DataSnapshot

	-- Course (RunSessionService)
	RequestStartRun = "RemoteEvent", -- client -> serveur : () démarrer une course depuis le hub
	LaunchPress = "RemoteEvent", -- client -> serveur : () appui sur la jauge (AUCUNE valeur envoyée)
	RequestReturnToHub = "RemoteEvent", -- client -> serveur : () quitter l'écran de résultats
	RunState = "RemoteEvent", -- serveur -> client : (state: string, payload: table?) nouvel état de course
	ObstacleHit = "RemoteEvent", -- serveur -> tous : (obstacle: BasePart, userId: number) effet de bris à afficher
}

local Remotes = {}

local folder: Instance? = nil

function Remotes.InitServer()
	assert(RunService:IsServer(), "Remotes.InitServer doit être appelé côté serveur")
	local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME) or Instance.new("Folder")
	f.Name = FOLDER_NAME
	for name, className in DEFINITIONS do
		if not f:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = f
		end
	end
	f.Parent = ReplicatedStorage
	folder = f
end

function Remotes.Get(name: string): Instance
	assert(DEFINITIONS[name], "Remote inconnu : " .. tostring(name))
	if not folder then
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, WAIT_TIMEOUT)
		assert(folder, "Dossier ReplicatedStorage.Remotes introuvable")
	end
	local remote = (folder :: Instance):WaitForChild(name, WAIT_TIMEOUT)
	assert(remote, "Remote introuvable : " .. name)
	return remote
end

return Remotes
