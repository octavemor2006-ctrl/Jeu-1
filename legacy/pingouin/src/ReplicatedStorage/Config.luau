-- Config : toutes les valeurs d'équilibrage du jeu (partagé client + serveur)
local Config = {}

Config.CurrencyIcon = "💰"
Config.ChargePeriod = 1.1      -- secondes pour un aller-retour complet de la barre de puissance

-- Physique de glisse
Config.BaseDecel = 3.5         -- décélération de base (studs/s²)
Config.DragDecel = 0.015       -- frottement proportionnel à la vitesse
Config.MinSpeed = 2            -- sous cette vitesse la glissade est terminée
Config.RewardPerStud = 0.5     -- argent gagné par stud parcouru (avant bonus)
Config.NoHitBonus = 0.2        -- +20% si aucun obstacle touché

-- Améliorations
Config.Upgrades = {
	Power = { Name = "Puissance", Icon = "💪", Desc = "Vitesse de lancement maximale", Max = 10, BaseCost = 60, Growth = 1.6 },
	Glide = { Name = "Glisse", Icon = "🧊", Desc = "Moins de frottements : tu glisses plus loin", Max = 8, BaseCost = 90, Growth = 1.65 },
}
Config.UpgradeOrder = { "Power", "Glide" }

function Config.UpgradeCost(id, level)
	local u = Config.Upgrades[id]
	return math.floor(u.BaseCost * u.Growth ^ level)
end
function Config.LaunchSpeed(powerLevel)
	return 55 + 11 * powerLevel
end
function Config.GlideFactor(glideLevel)
	return 0.93 ^ glideLevel
end

-- Fourrures (Bonus = bonus d'argent, mets 0 partout si tu veux du 100% cosmétique)
Config.Furs = {
	{ Id = "classic", Name = "Classique", Price = 0, Bonus = 0, Body = Color3.fromRGB(35, 38, 50), Belly = Color3.fromRGB(245, 245, 245), Material = "SmoothPlastic", BellyMaterial = "SmoothPlastic", Desc = "Le pingouin d'origine." },
	{ Id = "silver", Name = "Argenté", Price = 300, Bonus = 0.05, Body = Color3.fromRGB(195, 200, 212), Belly = Color3.fromRGB(245, 248, 255), Material = "Metal", BellyMaterial = "SmoothPlastic", Desc = "Un éclat métallique." },
	{ Id = "ice", Name = "Bleu Glacier", Price = 800, Bonus = 0.10, Body = Color3.fromRGB(120, 195, 255), Belly = Color3.fromRGB(235, 250, 255), Material = "Ice", BellyMaterial = "SmoothPlastic", Desc = "Froid comme la banquise." },
	{ Id = "gold", Name = "Doré", Price = 2000, Bonus = 0.20, Body = Color3.fromRGB(255, 195, 40), Belly = Color3.fromRGB(255, 240, 170), Material = "Metal", BellyMaterial = "SmoothPlastic", Desc = "Le pingouin en or massif." },
	{ Id = "emerald", Name = "Émeraude", Price = 5000, Bonus = 0.35, Body = Color3.fromRGB(30, 200, 120), Belly = Color3.fromRGB(200, 255, 225), Material = "Marble", BellyMaterial = "SmoothPlastic", Desc = "Vert précieux." },
	{ Id = "ruby", Name = "Rubis", Price = 12000, Bonus = 0.50, Body = Color3.fromRGB(215, 25, 60), Belly = Color3.fromRGB(255, 190, 200), Material = "Foil", BellyMaterial = "SmoothPlastic", Desc = "Rouge flamboyant." },
	{ Id = "neon", Name = "Néon", Price = 30000, Bonus = 0.75, Body = Color3.fromRGB(0, 255, 200), Belly = Color3.fromRGB(255, 255, 255), Material = "Neon", BellyMaterial = "Neon", Light = true, Desc = "Brille dans le noir." },
	{ Id = "galaxy", Name = "Galaxie", Price = 80000, Bonus = 1.0, Body = Color3.fromRGB(70, 30, 170), Belly = Color3.fromRGB(150, 100, 255), Material = "ForceField", BellyMaterial = "ForceField", Light = true, Effect = "Stars", Desc = "Un morceau d'univers." },
}
Config.FurById = {}
for i, f in ipairs(Config.Furs) do
	f.Index = i
	Config.FurById[f.Id] = f
end

-- Maps : définies dans ReplicatedStorage.MapConfig
Config.Maps = require(script.Parent:WaitForChild("MapConfig"))
Config.MapById = {}
for i, m in ipairs(Config.Maps) do
	m.Index = i
	Config.MapById[m.Id] = m
end

return Config
