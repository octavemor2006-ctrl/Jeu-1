--!strict
-- ConfigCheck : vérifie la cohérence des configurations au démarrage du serveur.
-- Appelé par Bootstrap AVANT de charger les services. Renvoie la liste des problèmes (vide = tout va bien).
-- Une config incohérente est une erreur de développement : en Studio, Bootstrap arrête le démarrage ;
-- en jeu réel, il se contente d'avertir (pour ne pas bloquer un serveur déjà publié).
--
-- Pour ajouter un contrôle : écrire une ligne check(condition, "message") dans la bonne section.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local GameConfig = require(Config.GameConfig)
local EconomyConfig = require(Config.EconomyConfig)
local LaunchConfig = require(Config.LaunchConfig)
local SnowballConfig = require(Config.SnowballConfig)
local RunConfig = require(Config.RunConfig)
local Migrations = require(script.Parent.Migrations)

local ConfigCheck = {}

function ConfigCheck.Run(): { string }
	local problems: { string } = {}
	local function check(ok: boolean, message: string)
		if not ok then
			table.insert(problems, message)
		end
	end
	local function positive(name: string, value: any)
		check(type(value) == "number" and value > 0 and value == value, `{name} doit être un nombre > 0 (actuel : {value})`)
	end

	-- GameConfig : sauvegarde
	check(type(GameConfig.DataStoreName) == "string" and #GameConfig.DataStoreName > 0, "GameConfig.DataStoreName vide")
	check(
		type(GameConfig.SchemaVersion) == "number" and GameConfig.SchemaVersion >= 1 and GameConfig.SchemaVersion % 1 == 0,
		"GameConfig.SchemaVersion doit être un entier >= 1"
	)
	for version = 1, (GameConfig.SchemaVersion or 1) - 1 do
		check(type(Migrations[version]) == "function", `Migration manquante : Migrations[{version}] (v{version} -> v{version + 1})`)
	end
	for version in Migrations do
		check(version < GameConfig.SchemaVersion, `Migrations[{version}] existe mais SchemaVersion = {GameConfig.SchemaVersion} (oubli d'incrémenter ?)`)
	end
	positive("GameConfig.AutosaveInterval", GameConfig.AutosaveInterval)
	positive("GameConfig.SessionLockTimeout", GameConfig.SessionLockTimeout)
	check(
		GameConfig.SessionLockTimeout >= GameConfig.AutosaveInterval * 3,
		"GameConfig.SessionLockTimeout doit valoir au moins 3 × AutosaveInterval (sinon un verrou actif peut être volé)"
	)
	positive("GameConfig.LoadAttempts", GameConfig.LoadAttempts)
	positive("GameConfig.DataStoreRetries", GameConfig.DataStoreRetries)
	check(GameConfig.LoadRetryDelay >= 0, "GameConfig.LoadRetryDelay négatif")

	-- EconomyConfig
	check(type(EconomyConfig.CurrencyName) == "string" and #EconomyConfig.CurrencyName > 0, "EconomyConfig.CurrencyName vide")
	check(EconomyConfig.StartingMoney >= 0, "EconomyConfig.StartingMoney négatif")
	check(EconomyConfig.MaxMoney > EconomyConfig.StartingMoney, "EconomyConfig.MaxMoney doit dépasser StartingMoney")

	-- LaunchConfig : jauge
	positive("LaunchConfig.GaugePeriod", LaunchConfig.GaugePeriod)
	positive("LaunchConfig.Timeout", LaunchConfig.Timeout)
	positive("LaunchConfig.BaseSpeed", LaunchConfig.BaseSpeed)
	check(LaunchConfig.LegPowerBonusPerLevel >= 0, "LaunchConfig.LegPowerBonusPerLevel négatif")
	check(type(LaunchConfig.SnowMultipliers) == "table" and LaunchConfig.SnowMultipliers.Basic ~= nil,
		"LaunchConfig.SnowMultipliers doit contenir Basic (neige de départ)")
	for snowType, value in LaunchConfig.SnowMultipliers or {} do
		positive(`LaunchConfig.SnowMultipliers.{snowType}`, value)
	end
	check((LaunchConfig.MaxPetMultiplier or 0) >= 1, "LaunchConfig.MaxPetMultiplier doit être >= 1")
	check(LaunchConfig.MaxLatencyCompensation >= 0 and LaunchConfig.MaxLatencyCompensation < LaunchConfig.GaugePeriod / 2,
		"LaunchConfig.MaxLatencyCompensation doit être entre 0 et GaugePeriod / 2")
	local grades = LaunchConfig.Grades
	check(#grades >= 1, "LaunchConfig.Grades vide")
	local ids = {}
	for i, grade in grades do
		check(type(grade.Id) == "string" and not ids[grade.Id], `LaunchConfig.Grades[{i}] : Id manquant ou en double`)
		ids[grade.Id] = true
		check(grade.Min >= 0 and grade.Min <= 1, `LaunchConfig.Grades[{i}] ({grade.Id}) : Min hors de 0..1`)
		positive(`LaunchConfig.Grades[{i}].Multiplier`, grade.Multiplier)
		if i > 1 then
			local better = grades[i - 1]
			check(grade.Min < better.Min, `LaunchConfig.Grades : {grade.Id} doit avoir un Min plus petit que {better.Id} (ordre du meilleur au moins bon)`)
			check(grade.Multiplier < better.Multiplier, `LaunchConfig.Grades : {grade.Id} doit avoir un Multiplier plus petit que {better.Id}`)
		end
	end
	check(#grades >= 1 and grades[#grades].Min == 0, "LaunchConfig.Grades : le dernier grade doit avoir Min = 0 (toute position de l'aiguille donne un grade)")

	-- SnowballConfig : physique
	for _, key in { "Diameter", "Density", "MaxSpeed", "SteerAcceleration", "MaxLateralSpeed", "Resistance" } do
		positive(`SnowballConfig.{key}`, (SnowballConfig :: any)[key])
	end
	check(SnowballConfig.ObstacleSpeedLoss >= 0 and SnowballConfig.ObstacleSpeedLoss <= 1, "SnowballConfig.ObstacleSpeedLoss hors de 0..1")
	positive("SnowballConfig.HitCheckDelay", SnowballConfig.HitCheckDelay)
	check(SnowballConfig.HitSpeedTolerance >= 1, "SnowballConfig.HitSpeedTolerance doit être >= 1")
	check(SnowballConfig.HitSpeedAllowance >= 0, "SnowballConfig.HitSpeedAllowance négatif")
	check(SnowballConfig.HitViolationLimit >= 1 and SnowballConfig.HitViolationLimit % 1 == 0, "SnowballConfig.HitViolationLimit doit être un entier >= 1")
	check(SnowballConfig.ServerSpeedTolerance >= 1, "SnowballConfig.ServerSpeedTolerance doit être >= 1 (sinon les joueurs honnêtes sont sanctionnés)")
	check(
		LaunchConfig.BaseSpeed * grades[1].Multiplier <= SnowballConfig.MaxSpeed * SnowballConfig.ServerSpeedTolerance,
		"Un lancement Parfait sans amélioration dépasse déjà la limite serveur (MaxSpeed × ServerSpeedTolerance)"
	)

	-- RunConfig : course
	check(type(RunConfig.TrackId) == "string" and #RunConfig.TrackId > 0, "RunConfig.TrackId vide")
	for _, key in { "PrepareTime", "StopSpeed", "StopDelay", "StallProgress", "StallTime", "MaxRunTime", "FallDepth", "ResultsTimeout", "StudsToMeters" } do
		positive(`RunConfig.{key}`, (RunConfig :: any)[key])
	end
	positive("RunConfig.OffTrackMargin", RunConfig.OffTrackMargin)
	local controls, camera = RunConfig.Controls, RunConfig.Camera
	check(controls.StickDeadzone >= 0 and controls.StickDeadzone < 1, "RunConfig.Controls.StickDeadzone hors de 0..1")
	check(controls.TouchDragRange > 0 and controls.TouchDragRange <= 0.5, "RunConfig.Controls.TouchDragRange hors de 0..0,5")
	check(controls.TouchDragDeadzone >= 0 and controls.TouchDragDeadzone < 1, "RunConfig.Controls.TouchDragDeadzone hors de 0..1")
	check(RunConfig.UiMinScale > 0 and RunConfig.UiMinScale <= 1, "RunConfig.UiMinScale hors de 0..1")
	positive("RunConfig.UiReferenceHeight", RunConfig.UiReferenceHeight)
	positive("RunConfig.Camera.CollisionReturn", camera.CollisionReturn)
	check(camera.MinDistance > 0 and camera.MinDistance < camera.Distance, "RunConfig.Camera.MinDistance doit être entre 0 et Distance")
	check(RunConfig.StartGrace < RunConfig.MaxRunTime, "RunConfig.StartGrace doit être inférieur à MaxRunTime")
	check(RunConfig.StopSpeed < LaunchConfig.BaseSpeed * grades[#grades].Multiplier,
		"RunConfig.StopSpeed >= vitesse d'un lancement Faible : la course s'arrêterait aussitôt")

	return problems
end

return ConfigCheck
