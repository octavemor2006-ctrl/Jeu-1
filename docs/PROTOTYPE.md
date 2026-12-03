# Snowball Rush — Prototype jouable (PROMPT 4)

Version 1 — 2026-12-03. Place Studio `73554632709592`, enregistrée en version 9.

Boucle jouable : **Hub → Préparation → Lancement (jauge) → Course → Arrivée/Fin → Résultats → Hub**.
Hors périmètre : œufs, animaux, bases, économie complète.

---

## 1. Physique de la boule

### Approche retenue : B — boule possédée par le client, force calculée à chaque pas

1. Le serveur crée la boule (sphère Ø 7, densité 0,6, frottement 0,5, élasticité 0,05, groupe de collision `Snowballs`).
2. Au lancement, le serveur donne la vitesse de départ **et** la rotation de roulement correspondante (ω = v / r), puis donne la boule au joueur (`SetNetworkOwner`).
3. Le client (`SnowballController`) règle à chaque `PreSimulation` **une seule** `VectorForce` (« ControlForce ») qui contient : la direction latérale, la résistance de la neige (seulement au sol), la traînée de l'air, les accélérateurs et ralentisseurs, et le frein au-delà de `MaxSpeed`.
4. La gravité, le roulement et les collisions restent gérés par le moteur physique de Roblox : aucune téléportation, aucune vitesse imposée.

Pourquoi B : la réponse est immédiate pour le joueur (aucune latence réseau sur la direction) et les distances obtenues sont nettement séparées selon la qualité du lancer. Mesures en sandbox, sans obstacle : 461 / 874 / 1 294 studs pour Faible / Bien / Parfait. L'approche A, comparée au même moment, donnait des écarts moins nets entre les paliers.

Le revers : le client contrôle sa boule. Le serveur vérifie donc à chaque Heartbeat :
- vitesse ≤ max(MaxSpeed, vitesse de lancement) × 1,25 (au-delà pendant 0,5 s → « Vitesse anormale ») ;
- la distance retenue ne progresse jamais plus vite que la vitesse autorisée ;
- les obstacles touchés (comptés côté serveur) ;
- les conditions de fin : Arrivée, Chute, Temps écoulé, Arrêt.

### Règle des obstacles : la boule les brise

Constat en test : un choc de face contre un bloc de glace arrêtait net la boule (88 → 0 studs/s). Comme la résistance de la neige (18) est plus forte que la gravité dans la pente (≈ 9,8), une boule arrêtée ne repart jamais : un seul obstacle suffisait à finir la course.

Nouvelle règle :
- quand la boule touche un obstacle (`Kind = "Obstacle"`), le client coupe sa collision **localement**, le rend transparent et applique une impulsion qui retire `ObstacleSpeedLoss` (40 %) de la vitesse et de la rotation ;
- un obstacle peut avoir son propre attribut `SpeedLoss` (de 0 à 1) ;
- la détection anticipe sur `ObstacleLookahead` pas de simulation (balayage de segment), pour qu'un obstacle ne soit pas traversé sans être vu à grande vitesse ;
- au `Detach` (fin de course), les obstacles retrouvent leur état d'origine ;
- le serveur compte les chocs en balayant le trajet entre deux images (`ObstacleService:CheckHits(..., from, to, ...)`) ;
- les **murs** restent des collisions physiques normales : la boule glisse le long sans s'arrêter.

Code commun : `TrackMath.GapTo(part, point)` et `TrackMath.SweepGap(part, from, to, step)` (dans `ReplicatedStorage.Shared.Modules.TrackMath`).

À faire plus tard (noté, pas bloquant) :
- le serveur pourra vérifier qu'après un choc la vitesse a bien baissé (vitesse ≤ vitesse avant × (1 − perte) + tolérance) ;
- les autres joueurs voient encore l'obstacle intact : il faudra diffuser un effet de bris depuis le serveur (morceaux de glace, son).

---

## 2. Réglages (tous dans `ReplicatedStorage.Shared.Config`)

| Fichier | Réglages principaux |
|---|---|
| `LaunchConfig` | GaugePeriod 1,2 s · Timeout 8 s · BaseSpeed 95 · LegPowerBonusPerLevel 0,08 · paliers Parfait ≥ 0,9 (×1,5), Bien ≥ 0,6 (×1,10), Faible (×0,75) |
| `SnowballConfig` | Diameter 7 · Resistance 18 · AirDrag 0,0006 · MaxSpeed 180 · SteerAcceleration 120 · MaxLateralSpeed 45 · BoostAcceleration 70 · SlowDeceleration 40 · ObstacleSpeedLoss 0,4 · ObstacleLookahead 2 · ObstacleContactMargin 0,5 |
| `RunConfig` | PrepareTime 1 s · StartGrace 1,5 s · StopSpeed 4 · StopDelay 1,2 s · MaxRunTime 90 s · FallDepth 40 · StudsToMeters 0,28 · caméra |

Équilibrage actuel : sans amélioration, même un lancer parfait (142 studs/s) ne va pas au bout de la piste de test (2 510 studs). C'est voulu : il faut monter `LegPower` pour atteindre l'arrivée.

---

## 3. Tests réalisés dans Studio (2026-12-03)

| Cas | Résultat |
|---|---|
| Boucle complète Hub → Résultats → Hub, plusieurs courses d'affilée (5) | OK, le retour au hub (E) marche à chaque fois |
| Jauge : note décidée par le serveur (aiguille en haut → Parfait) | OK |
| Diriger contre le mur droit (D maintenu) | OK : la boule reste collée au mur (x = 18,4) et continue de rouler |
| Choc d'obstacle à d = 216 | OK : 76 → 44 studs/s (−42 %), la course continue ; 2 chocs comptés par le serveur |
| Accélérateur (d ≈ 290–330) | OK : 37 → 62 studs/s |
| Ralentisseur (d ≈ 585–615) | OK : décélération ≈ 45 studs/s² dans la zone, ≈ 9 en dehors |
| Arrivée (vitesse maintenue à 150 par un script de test) | OK : « Arrivée », 702 m, nouveau record, 9 obstacles |
| Chute (boule envoyée par-dessus le mur) | OK : « Chute », 100 m |
| Arrêt naturel | OK : « Arrêt » après 1,2 s sous 4 studs/s |
| Obstacles remis en état après la course | OK : 21/21 |
| Jauge descendue en bas d'écran | OK : elle ne recouvre plus la boule |
| Console | Aucune erreur de script. Un avertissement `rbxassetid://203785492` vient de Studio ou du plugin Assistant : aucun objet ni script de la place ne l'utilise |

---

## 4. Vérifications manuelles à faire (non testables par l'outil)

**Mobile** (Studio : *Test → Device* → un téléphone) :
- lancer : toucher n'importe où pendant la jauge ;
- direction : maintenir un doigt sur la moitié gauche ou droite de l'écran ;
- vérifier que la jauge et le panneau de résultats tiennent dans l'écran en mode portrait et paysage.

**Manette** (manette branchée, ou émulateur de Studio) :
- lancer : A ou R2 ; retour au hub : X ;
- direction : stick gauche ou croix directionnelle.

**Sensations à juger à la main** : fluidité de la caméra (raideur 10, FOV +18 max), dosage de la direction, force des boosts, perte de 40 % aux obstacles.

---

## 5. Où est le code

| Rôle | Emplacement dans Studio |
|---|---|
| Machine d'états, surveillance de course, résultats | `ServerScriptService.Server.Services.Gameplay.RunSessionService` |
| Jauge (début, note) | `…Gameplay.LaunchService` |
| Création, lancement de la boule | `…Gameplay.SnowballService` |
| Comptage des obstacles | `…Gameplay.ObstacleService` |
| Pistes | `…Gameplay.TrackService` + `Workspace.Tracks.Glacier` |
| Physique côté joueur | `StarterPlayerScripts.Client.Controllers.SnowballController` |
| États, jauge, HUD côté joueur | `…Controllers.RunController` |
| Caméra / entrées | `…Controllers.CameraController`, `…Controllers.InputController` |
| Interfaces | `StarterGui.RunHUD`, `StarterGui.LaunchGauge`, `StarterGui.Results` |
