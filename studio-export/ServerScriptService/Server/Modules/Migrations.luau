--!strict
-- Migrations : conversions des données sauvegardées d'une version du schéma à la suivante.
--
-- Migrations[n](data) reçoit des données en version n et renvoie les mêmes données en version n + 1.
-- Procédure pour changer le schéma (renommer, déplacer, transformer un champ) :
--   1. ajouter Migrations[versionActuelle] ici ;
--   2. incrémenter GameConfig.SchemaVersion ;
--   3. tester en Studio avec une sauvegarde de l'ancienne version.
-- Ajouter un simple champ ne demande PAS de migration : DataTemplate.Reconcile le crée.
-- Une migration ne doit jamais échouer : en cas de doute, garder l'ancienne valeur.

local Migrations: { [number]: (any) -> any } = {
	-- [1] = function(data) ... return data end,  -- v1 -> v2 (aucune pour l'instant)
}

return Migrations
