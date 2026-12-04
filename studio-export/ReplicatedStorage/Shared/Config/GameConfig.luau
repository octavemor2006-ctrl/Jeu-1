--!strict
-- GameConfig : réglages techniques globaux (sauvegarde, debug).
-- Partagé client + serveur. Ne contient AUCUN secret.

local GameConfig = {
	-- Sauvegarde ---------------------------------------------------------
	-- Changer le nom du DataStore = repartir de zéro pour tous les joueurs.
	DataStoreName = "SnowballRush_PlayerData_v1",
	-- Version du schéma de données. À incrémenter quand on ajoute une migration
	-- dans ServerScriptService.Server.Modules.DataTemplate.
	SchemaVersion = 1,

	AutosaveInterval = 120, -- secondes entre deux sauvegardes automatiques
	-- Un verrou de session plus vieux que ça est considéré comme abandonné
	-- (serveur crashé). Doit rester bien supérieur à AutosaveInterval.
	SessionLockTimeout = 600,
	LoadAttempts = 5, -- tentatives si les données sont verrouillées par un autre serveur
	LoadRetryDelay = 5, -- secondes entre ces tentatives
	DataStoreRetries = 3, -- tentatives par appel DataStore en cas d'erreur réseau

	-- En Studio sans "Enable Studio Access to API Services", on bascule sur une
	-- sauvegarde en mémoire (perdue à l'arrêt). Jamais utilisé en jeu réel.
	AllowMockDataStoreInStudio = true,

	Debug = true, -- logs détaillés dans la console
}

return table.freeze(GameConfig)
