-- LaunchConfig : jauge de lancement. Partagé client (affichage) + serveur (décision).
-- L'aiguille va de 0 à 1 puis revient à 0 (aller-retour = GaugePeriod secondes).

local LaunchConfig = {
	GaugePeriod = 1.2, -- secondes pour un aller-retour complet de l'aiguille
	Timeout = 8, -- sans appui pendant ce temps : lancement automatique (Weak)
	-- Compensation de latence : le serveur recule son horloge de min(ping/2, cette valeur).
	MaxLatencyCompensation = 0.15,

	BaseSpeed = 95, -- vitesse de lancement (studs/s) avant multiplicateurs
	LegPowerBonusPerLevel = 0.08, -- +8 % de vitesse par niveau de Leg Power

	-- Multiplicateurs (Formulas.LaunchMultipliers) : palier × Leg Power × neige × animaux, calculés par le serveur.
	-- Neige équipée (données SnowTypes.Equipped) -> multiplicateur. Type absent = 1. La boutique de neige
	-- ajoutera ses types ici.
	SnowMultipliers = {
		Basic = 1,
	},
	-- Bonus des animaux : 1 tant que les animaux n'existent pas (Sprint 5, PetService). Plafond de sécurité.
	MaxPetMultiplier = 10,

	-- Du MEILLEUR au moins bon. Min = position minimale de l'aiguille (0..1).
	Grades = {
		{ Id = "Perfect", Label = "PERFECT!", Min = 0.9, Multiplier = 1.5, Color = Color3.fromRGB(255, 200, 40) },
		{ Id = "Good", Label = "GOOD", Min = 0.6, Multiplier = 1.10, Color = Color3.fromRGB(90, 220, 120) },
		{ Id = "Weak", Label = "WEAK", Min = 0, Multiplier = 0.75, Color = Color3.fromRGB(150, 170, 200) },
	},
}

return table.freeze(LaunchConfig)
