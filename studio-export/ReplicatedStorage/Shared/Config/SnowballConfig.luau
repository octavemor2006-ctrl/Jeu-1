-- SnowballConfig : physique de la boule de neige. Partagé client (simulation) + serveur (contrôles).
-- Unités : studs, secondes. Les "accélérations" sont en studs/s².
-- Repère : sur la piste de test (pente 4°), la gravité pousse une boule qui roule à ~9.8 studs/s².

local SnowballConfig = {
	-- Objet physique
	Diameter = 7,
	Density = 0.6,
	Friction = 0.5,
	Elasticity = 0.05,
	-- Habillage (ReplicatedStorage.Assets.Snowballs) : "SR_Snowball_Round" (sphère, style blocs),
	-- "SR_Snowball_Brick" (croix de blocs) ou "SR_Snowball" (mesh Blender du lot 1). Tous gardés.
	VisualTemplate = "SR_Snowball_Round",

	-- Freinage (approche retenue : force calculée chaque image par le client propriétaire)
	Resistance = 18, -- résistance de la neige quand la boule touche le sol
	AirDrag = 0.0006, -- traînée : décélération = AirDrag × vitesse²
	MaxSpeed = 180, -- vitesse maximale autorisée

	-- Direction latérale
	SteerAcceleration = 120,
	MaxLateralSpeed = 45,
	SteerTurnRate = 3, -- braquage max = vitesse × ce facteur (1/s) : on ne braque pas à l'arrêt
	LateralDamping = 3, -- amortissement latéral sans entrée (1/s)
	GroundCheckExtra = 1.5, -- marge du rayon de détection du sol

	-- Zones de la piste
	BoostAcceleration = 70,
	SlowDeceleration = 40,

	-- Obstacles : la boule les brise et perd une part de sa vitesse (au lieu de s'arrêter net).
	-- Un obstacle peut avoir son propre attribut "SpeedLoss" (0 à 1) qui remplace cette valeur.
	ObstacleSpeedLoss = 0.4,
	ObstacleLookahead = 2, -- nombre de pas de simulation anticipés pour détecter le choc
	ObstacleContactMargin = 0.5, -- studs

	-- Contrôles serveur
	ServerSpeedTolerance = 1.25, -- marge au-dessus de MaxSpeed avant d'être suspect
	ServerViolationTime = 0.5, -- secondes au-dessus de la limite avant d'annuler la course
	-- Après un choc franc, le serveur vérifie que la boule a bien ralenti :
	-- vitesse après HitCheckDelay <= vitesse avant × (1 - perte) × HitSpeedTolerance + HitSpeedAllowance.
	HitCheckDelay = 0.3, -- secondes
	HitSpeedTolerance = 1.15,
	HitSpeedAllowance = 25, -- studs/s (pente, accélérateur proche, latence)
	HitViolationLimit = 3, -- chocs « sans ralentissement » tolérés avant d'annuler la course (exclu)

	-- Apparence (client seulement, SnowballVisualController) : la boule de collision garde Diameter.
	-- Une coque de neige plus grosse, posée au sol, rétrécit avec la distance parcourue et devient
	-- translucide : on découvre peu à peu le personnage qui court dedans.
	Look = {
		StartDiameter = 13, -- coque au départ (studs)
		MinDiameter = 7.6, -- taille minimale (juste au-dessus de Diameter)
		ShrinkLength = 260, -- studs : à cette distance, il reste 37 % de l'écart Start -> Min
		MaxTransparency = 0.72, -- transparence de la coque une fois au plus petit
		BuildTime = 2.4, -- animation « le personnage fabrique sa boule » (doit tenir dans RunConfig.PrepareTime)
		StrideLength = 4.5, -- studs parcourus par cycle de course du personnage (vitesse des jambes)
	},
}

return table.freeze(SnowballConfig)
