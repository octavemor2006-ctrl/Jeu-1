--!strict
-- EconomyConfig : valeurs de l'économie. Partagé client + serveur (affichage).
-- Seul le serveur (CurrencyService) modifie réellement l'argent des joueurs.

local EconomyConfig = {
	CurrencyName = "Coins", -- nom affiché dans le classement
	StartingMoney = 0, -- argent d'un nouveau joueur
	MaxMoney = 1e15, -- plafond de sécurité (évite les débordements)
}

return table.freeze(EconomyConfig)
