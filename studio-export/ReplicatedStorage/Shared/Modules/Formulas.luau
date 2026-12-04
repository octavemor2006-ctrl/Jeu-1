-- Formulas : calculs partagés. Le client les utilise pour AFFICHER, le serveur pour DÉCIDER :
-- une seule formule, aucun écart possible entre les deux.

local Config = script.Parent.Parent.Config
local LaunchConfig = require(Config.LaunchConfig)

local Formulas = {}

-- Position de l'aiguille (0..1..0) après `elapsed` secondes.
function Formulas.GaugePosition(elapsed: number, period: number): number
	local phase = (elapsed / period) % 1
	return 1 - math.abs(2 * phase - 1)
end

-- Qualité du lancement pour une position d'aiguille.
function Formulas.GradeFor(position: number)
	for _, grade in LaunchConfig.Grades do
		if position >= grade.Min then
			return grade
		end
	end
	return LaunchConfig.Grades[#LaunchConfig.Grades]
end

function Formulas.GradeById(id: string)
	for _, grade in LaunchConfig.Grades do
		if grade.Id == id then
			return grade
		end
	end
	return nil
end

-- Multiplicateurs du lancement, en détail (affichage) et au total (vitesse).
--   grade : multiplicateur du palier (LaunchConfig.Grades) ; legPowerLevel : niveau d'amélioration ;
--   snow, pets : multiplicateurs de la neige équipée et des animaux (1 = aucun bonus).
export type LaunchMultipliers = { Grade: number, LegPower: number, Snow: number, Pets: number, Total: number }

function Formulas.LaunchMultipliers(grade: number, legPowerLevel: number?, snow: number?, pets: number?): LaunchMultipliers
	local legPower = 1 + LaunchConfig.LegPowerBonusPerLevel * math.max(legPowerLevel or 0, 0)
	local snowMultiplier = snow or 1
	local petMultiplier = pets or 1
	return {
		Grade = grade,
		LegPower = legPower,
		Snow = snowMultiplier,
		Pets = petMultiplier,
		Total = grade * legPower * snowMultiplier * petMultiplier,
	}
end

-- Vitesse de lancement (studs/s) pour un multiplicateur total.
function Formulas.LaunchSpeedFor(total: number): number
	return LaunchConfig.BaseSpeed * total
end

-- Raccourci (palier + Leg Power seulement), gardé pour les anciens appels et les tests.
function Formulas.LaunchSpeed(multiplier: number, legPowerLevel: number?): number
	return Formulas.LaunchSpeedFor(Formulas.LaunchMultipliers(multiplier, legPowerLevel).Total)
end

return Formulas
