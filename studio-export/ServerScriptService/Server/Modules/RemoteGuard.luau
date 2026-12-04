-- RemoteGuard : point d'entrée OBLIGATOIRE pour tout remote client -> serveur.
-- Apporte : limite de débit par joueur et par remote, validation des arguments,
-- isolation des erreurs (un handler qui plante ne casse pas le serveur).
--
-- Exemple :
--   RemoteGuard.OnEvent("Steer", {
--       Rate = 30, Burst = 40,
--       Validate = function(dir) return RemoteGuard.IsFiniteNumber(dir) and math.abs(dir) <= 1 end,
--   }, function(player, dir) ... end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Modules.Remotes)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

export type Options = {
	Rate: number, -- appels autorisés par seconde (régénération)
	Burst: number?, -- rafale maximale (par défaut = Rate)
	Validate: ((...any) -> boolean)?, -- reçoit les arguments du client (sans player)
}

local RemoteGuard = {}

-- [Player] = { [remoteName] = { Tokens: number, Last: number } }
local buckets: { [Player]: { [string]: { Tokens: number, Last: number } } } = {}
-- [Player] = nombre d'appels suspects (arguments invalides)
local flags: { [Player]: number } = {}

local function consumeToken(player: Player, name: string, rate: number, burst: number): boolean
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local bucket = perPlayer[name]
	if not bucket then
		bucket = { Tokens = burst, Last = now }
		perPlayer[name] = bucket
	end
	bucket.Tokens = math.min(burst, bucket.Tokens + (now - bucket.Last) * rate)
	bucket.Last = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

-- Signale un comportement suspect. Pour l'instant : log. Plus tard : heuristiques / sanctions.
function RemoteGuard.Flag(player: Player, remoteName: string, reason: string)
	flags[player] = (flags[player] or 0) + 1
	if GameConfig.Debug then
		warn(`[RemoteGuard] {player.Name} -> {remoteName} : {reason} (total {flags[player]})`)
	end
end

function RemoteGuard.GetFlagCount(player: Player): number
	return flags[player] or 0
end

local function guard(player: Player, name: string, options: Options, ...: any): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return false
	end
	if not consumeToken(player, name, options.Rate, options.Burst or options.Rate) then
		return false -- trop d'appels : ignoré silencieusement
	end
	if options.Validate then
		local ok, valid = pcall(options.Validate, ...)
		if not ok or valid ~= true then
			RemoteGuard.Flag(player, name, "arguments invalides")
			return false
		end
	end
	return true
end

-- Écoute un RemoteEvent client -> serveur.
function RemoteGuard.OnEvent(name: string, options: Options, handler: (Player, ...any) -> ())
	local remote = Remotes.Get(name)
	assert(remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent"), name .. " n'est pas un RemoteEvent")
	;(remote :: RemoteEvent).OnServerEvent:Connect(function(player: Player, ...)
		if not guard(player, name, options, ...) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[RemoteGuard] erreur dans le handler {name} : {err}`)
		end
	end)
end

-- Répond à une RemoteFunction client -> serveur. Renvoie nil si l'appel est refusé.
function RemoteGuard.OnInvoke(name: string, options: Options, handler: (Player, ...any) -> ...any)
	local remote = Remotes.Get(name)
	assert(remote:IsA("RemoteFunction"), name .. " n'est pas une RemoteFunction")
	;(remote :: RemoteFunction).OnServerInvoke = function(player: Player, ...)
		if not guard(player, name, options, ...) then
			return nil
		end
		local results = table.pack(pcall(handler, player, ...))
		if not results[1] then
			warn(`[RemoteGuard] erreur dans le handler {name} : {results[2]}`)
			return nil
		end
		return table.unpack(results, 2, results.n)
	end
end

-- Helpers de validation ------------------------------------------------------

function RemoteGuard.IsFiniteNumber(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function RemoteGuard.IsInteger(v: any, min: number?, max: number?): boolean
	if not RemoteGuard.IsFiniteNumber(v) or v % 1 ~= 0 then
		return false
	end
	return (min == nil or v >= min) and (max == nil or v <= max)
end

function RemoteGuard.IsString(v: any, maxLength: number): boolean
	return type(v) == "string" and #v <= maxLength and utf8.len(v) ~= nil
end

-- Vérifie que v est une clé de la table set (ex : un Id présent dans une config).
function RemoteGuard.IsKeyOf(v: any, set: { [any]: any }): boolean
	return type(v) == "string" and set[v] ~= nil
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
	flags[player] = nil
end)

return RemoteGuard
