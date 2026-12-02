--!strict
-- PenguinRarities : raretés des pingouins + types d'œufs (partagé client + serveur)
-- CONTRAT COMMUN entre agents : ne change pas les Id ni les noms de champs, ajoute seulement.
--   Speed : multiplicateur de vitesse de lancement
--   Glide : multiplicateur de frottement (plus petit = glisse plus loin)
--   Money : bonus d'argent (+0.5 = +50 %)

export type Rarity = {
	Id: string, Name: string, Order: number, Color: Color3,
	Speed: number, Glide: number, Money: number,
}
export type Egg = {
	Id: string, Name: string, Order: number, Price: number, HatchTime: number,
	SpawnWeight: number, Color: Color3, Accent: Color3, Odds: { [string]: number },
}

local M = {}

M.Rarities = {
	{ Id = "commun",     Name = "Commun",     Order = 1, Color = Color3.fromRGB(200, 205, 215), Speed = 1.00, Glide = 1.00, Money = 0.00 },
	{ Id = "rare",       Name = "Rare",       Order = 2, Color = Color3.fromRGB(70, 160, 255),  Speed = 1.12, Glide = 0.95, Money = 0.15 },
	{ Id = "epique",     Name = "Épique",     Order = 3, Color = Color3.fromRGB(170, 85, 255),  Speed = 1.25, Glide = 0.90, Money = 0.35 },
	{ Id = "legendaire", Name = "Légendaire", Order = 4, Color = Color3.fromRGB(255, 190, 40),  Speed = 1.40, Glide = 0.84, Money = 0.70 },
	{ Id = "mythique",   Name = "Mythique",   Order = 5, Color = Color3.fromRGB(255, 60, 120),  Speed = 1.60, Glide = 0.78, Money = 1.20 },
	{ Id = "secret",     Name = "Secret",     Order = 6, Color = Color3.fromRGB(20, 255, 210),  Speed = 1.85, Glide = 0.70, Money = 2.00 },
} :: { Rarity }

-- Œufs qui défilent au centre du hub. SpawnWeight = fréquence d'apparition.
M.Eggs = {
	{ Id = "banquise", Name = "Œuf de Banquise", Order = 1, Price = 0,     HatchTime = 30,  SpawnWeight = 50,
	  Color = Color3.fromRGB(235, 245, 255), Accent = Color3.fromRGB(150, 200, 240),
	  Odds = { commun = 80, rare = 18, epique = 2 } },
	{ Id = "givre",    Name = "Œuf de Givre",    Order = 2, Price = 400,   HatchTime = 60,  SpawnWeight = 28,
	  Color = Color3.fromRGB(120, 200, 255), Accent = Color3.fromRGB(230, 250, 255),
	  Odds = { commun = 45, rare = 40, epique = 13, legendaire = 2 } },
	{ Id = "cristal",  Name = "Œuf de Cristal",  Order = 3, Price = 2500,  HatchTime = 120, SpawnWeight = 14,
	  Color = Color3.fromRGB(160, 100, 255), Accent = Color3.fromRGB(240, 200, 255),
	  Odds = { rare = 45, epique = 40, legendaire = 13, mythique = 2 } },
	{ Id = "aurore",   Name = "Œuf d'Aurore",    Order = 4, Price = 12000, HatchTime = 240, SpawnWeight = 6,
	  Color = Color3.fromRGB(60, 255, 170), Accent = Color3.fromRGB(255, 120, 220),
	  Odds = { epique = 50, legendaire = 38, mythique = 11, secret = 1 } },
	{ Id = "cosmique", Name = "Œuf Cosmique",    Order = 5, Price = 50000, HatchTime = 420, SpawnWeight = 2,
	  Color = Color3.fromRGB(40, 20, 110), Accent = Color3.fromRGB(255, 230, 120),
	  Odds = { legendaire = 55, mythique = 38, secret = 7 } },
} :: { Egg }

M.RarityById = {} :: { [string]: Rarity }
for _, r in M.Rarities do M.RarityById[r.Id] = r end
M.EggById = {} :: { [string]: Egg }
for _, e in M.Eggs do M.EggById[e.Id] = e end

-- Tire une rareté selon les chances d'un œuf (rng optionnel pour les tests)
function M.RollRarity(eggId: string, rng: Random?): string
	local egg = M.EggById[eggId]
	assert(egg, "Œuf inconnu : " .. tostring(eggId))
	local total = 0
	for _, w in egg.Odds do total += w end
	local roll = (rng or Random.new()):NextNumber() * total
	for _, r in M.Rarities do
		local w = egg.Odds[r.Id]
		if w then
			roll -= w
			if roll <= 0 then return r.Id end
		end
	end
	return "commun"
end

return M
