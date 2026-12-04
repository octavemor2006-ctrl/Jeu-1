-- RunConfig : déroulement d'une course (machine à états). Partagé client + serveur.
-- États : Hub -> Preparing -> Launching -> Running -> Finishing -> Results -> Hub

local RunConfig = {
	TrackId = "Glacier", -- piste utilisée (Workspace.Tracks.<TrackId>)

	PrepareTime = 2.6, -- Preparing : le personnage fabrique sa boule (SnowballConfig.Look.BuildTime), puis la jauge
	StartPad = true, -- la course démarre en marchant sur la plaque de départ (BaseHub.StartPad) ; bouton Jouer caché
	StartPadCheck = 0.2, -- intervalle (s) entre deux vérifications serveur de la plaque
	StartGrace = 1.5, -- début de course pendant lequel l'arrêt n'est pas détecté
	StopSpeed = 4, -- sous cette vitesse...
	StopDelay = 1.2, -- ...pendant ce temps : la course est terminée
	-- Arrêt aussi si la boule n'AVANCE plus le long de la piste (zigzag, triche) :
	-- moins de StallProgress studs gagnés pendant StallTime secondes.
	StallProgress = 12,
	StallTime = 3,
	MaxRunTime = 90, -- durée maximale d'une course
	FallDepth = 40, -- studs sous la piste : chute
	-- Sortie de piste : la boule est à plus de (demi-largeur de la piste + cette marge) de l'axe
	-- (attribut HalfWidth du modèle de piste). Avec le relief, elle ne tombe plus dans le vide.
	OffTrackMargin = 12,
	FinishTime = 1.5, -- Finishing : pause avant l'écran de résultats
	ResultsTimeout = 30, -- retour automatique au hub

	StudsToMeters = 0.28, -- affichage des distances en mètres

	-- Contrôles (InputController)
	Controls = {
		StickDeadzone = 0.2, -- manette : zone morte du stick gauche
		-- Mobile : glisser le doigt horizontalement pour diriger. Fraction de la largeur d'écran
		-- pour braquer à fond (0.12 = 12 % de l'écran).
		TouchDragRange = 0.12,
		TouchDragDeadzone = 0.08, -- fraction de TouchDragRange ignorée (tremblements du doigt)
	},

	-- Interfaces : en dessous de cette hauteur d'écran (pixels), les panneaux sont réduits.
	UiReferenceHeight = 720,
	UiMinScale = 0.6,

	Camera = {
		Distance = 24,
		Height = 9,
		LookAhead = 25,
		Stiffness = 10, -- plus grand = caméra plus réactive
		BaseFov = 70,
		MaxFovBonus = 18, -- champ de vision en plus à vitesse max
		-- Anti-collision : si un mur / le relief cache la boule, la caméra se rapproche aussitôt,
		-- puis revient à sa distance normale à cette vitesse (plus petit = retour plus lent).
		CollisionReturn = 4,
		CollisionPadding = 1.5, -- studs gardés entre la caméra et l'obstacle
		MinDistance = 6, -- la caméra ne s'approche jamais plus près de la boule
	},
}

return table.freeze(RunConfig)
