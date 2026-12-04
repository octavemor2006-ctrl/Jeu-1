-- DataTemplate : schéma des données sauvegardées d'un joueur + migrations.
--
-- RÈGLES :
--  * Ajouter un champ : l'ajouter dans New(). Reconcile() le créera chez les anciens joueurs.
--  * Renommer / transformer un champ : incrémenter GameConfig.SchemaVersion et ajouter
--    une fonction dans le module Migrations (Server.Modules.Migrations).
--  * Ne JAMAIS stocker d'Instance, de Vector3, de Color3... uniquement nombres, chaînes,
--    booléens et tables (les clés de tables doivent être des chaînes, pas des nombres mélangés).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Migrations = require(script.Parent.Migrations)

local DataTemplate = {}

DataTemplate.Version = GameConfig.SchemaVersion

function DataTemplate.New()
	return {
		Money = EconomyConfig.StartingMoney,
		BestDistance = 0, -- meilleure distance (studs le long de la piste)
		TotalRuns = 0,
		Upgrades = {
			LegPower = 0,
			SnowballPower = 0,
		},
		SnowTypes = { Owned = { Basic = true }, Equipped = "Basic" },
		Zones = { Glacier = true }, -- zones débloquées
		Pets = {}, -- [petId: string] = { Id, Rarity, Variant, ... } (étape œufs)
		NextPetId = 1,
		Base = {}, -- (étape base)
		LastOnline = 0, -- os.time() de la dernière sauvegarde (revenus hors-ligne)
	}
end

DataTemplate.Migrations = Migrations

-- Ajoute les champs manquants (récursivement) sans écraser l'existant.
function DataTemplate.Reconcile(data: { [any]: any }, template: { [any]: any })
	for key, defaultValue in template do
		local current = data[key]
		if current == nil or type(current) ~= type(defaultValue) then
			data[key] = if type(defaultValue) == "table" then table.clone(defaultValue) else defaultValue
		elseif type(defaultValue) == "table" and next(defaultValue) ~= nil then
			-- On ne réconcilie que les tables à structure fixe (non vides dans le modèle).
			DataTemplate.Reconcile(current, defaultValue)
		end
	end
end

-- Applique les migrations successives. Renvoie (data, nouvelleVersion).
function DataTemplate.Migrate(data: any, fromVersion: number): (any, number)
	local version = fromVersion
	while version < DataTemplate.Version do
		local migrate = DataTemplate.Migrations[version]
		assert(migrate, `Migration manquante pour la version {version}`)
		data = migrate(data)
		version += 1
	end
	return data, version
end

return DataTemplate
