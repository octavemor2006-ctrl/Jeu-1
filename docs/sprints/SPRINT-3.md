# Sprint 3 — Lancement : compte rendu

**Date** : 2026-12-03 · **Place** : 73554632709592, version **41** (Team Create) · **Statut** : **validé le 2026-12-03** (« Approved, Sprint 4 »). Partie 1 (visuel de la boule) jugée « à peu près ça, on améliorera plus tard ».

## Objectif (rappel, cf. [SPRINTS.md](../SPRINTS.md))
Le lancement est le moment fort : timing lisible, récompensé, et Leg Power a un effet clair.

## Partie 1 — Visuel de la boule et jauge (demandé par l'utilisateur)

| # | Tâche | Résultat |
|---|---|---|
| 1 | **Animation « je construis ma boule »** (`Controllers/SnowballVisualController`, nouveau) | Quand on marche sur la plaque PLAY : une copie locale de l'avatar (animée par `Motor6D.Transform`, R15 et R6) pousse une boule qui grossit de 1,5 à 13 studs, puis saute dedans. Durée `SnowballConfig.Look.BuildTime` (2,4 s) ; `RunConfig.PrepareTime` passe à 2,6 s pour que la jauge arrive après. Fait par code plutôt que dans Blender : l'animation suit l'avatar de chaque joueur (taille, R15/R6) sans importer d'animation. |
| 2 | **Boule qui fond pendant la course** | La coque visible (purement visuelle, locale) passe de 13 à 7,6 studs selon la distance (`Look.ShrinkLength` = 260) et devient translucide (jusqu'à 0,72) : on voit de plus en plus le personnage **courir dedans**. La foulée suit la vitesse (`Look.StrideLength`), donc courir plus vite = jambes plus rapides, base visuelle pour Leg Power. La boule physique, l'équilibrage et le serveur ne changent pas. |
| 3 | **Jauge en dégradé** (`RunController.buildGaugeZones`, `setGaugeFill`) | Barre qui se remplit avec un dégradé rouge → orange → jaune → vert ; repères blancs aux seuils GOOD / PERFECT ; aiguille au-dessus. |
| 4 | **Panneaux de distance coupés** (`TrackDecorBuilder.PROPS.SignBoardLateral` = 40,5) | Les panneaux (10 de large) étaient à moitié dans le 1er gradin ; posés sur le 2e gradin. Les sapins proches d'un panneau ne sont plus placés. |
| 5 | **Caméra** (`CameraController`) | Ignore `workspace.SR_ClientVisuals` (la coque et le personnage dans la boule) : sinon la caméra se collait à la boule. |

### Corrections pendant les tests
- **Boule projetée en arrière (0 m)** : le Humanoid de la copie de l'avatar remet `CanCollide` sur le torse, et la copie était dans la boule simulée par le client. Toutes les pièces visuelles sont dans le groupe de collision `Snowballs` (ne touchent pas les boules).
- **Coque revenue à 13 après l'arrivée** : le serveur ré-ancre la boule ; un drapeau `Launched` empêche de rejouer la construction.

## Tests (playtest Studio)

| Critère | Résultat |
|---|---|
| Animation de construction | OK (vidéo) : le personnage pousse la boule qui grossit, puis la boule est complète. |
| Jauge | OK (capture) : dégradé rouge → vert visible. |
| Pendant la course | OK (capture à 30 m, 55 km/h) : caméra derrière la boule, personnage visible qui court dans la coque translucide. Déjà vu à 78 m sur la course précédente. |
| Course complète | OK : arrivée, écran de résultats, retour automatique dans la base, personnage de nouveau visible ; aucune erreur de script en console. |
| Panneaux de distance | OK (capture) : panneau « 100 m » entier, debout sur le 2e gradin, lisible depuis la piste. |

**Pas testé** : avatar R6 ; ce que voient les autres joueurs (la coque et le personnage sont créés par chaque client pour toutes les boules, donc ça devrait marcher, mais non vérifié à 2 joueurs) ; fluidité sur mobile.

## Erreur déjà présente (non liée)
`ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` : aucun script n'y fait référence ; probablement un objet de la place. À chercher plus tard.

## Partie 2 — Lancement (tâches de SPRINTS.md)

| # | Tâche | Résultat |
|---|---|---|
| 6 | **Multiplicateurs côté serveur** (`LaunchService:GetMultipliers`, `Formulas.LaunchMultipliers`) | Palier × Leg Power × neige équipée × animaux, lus dans les données du **serveur**. Neige : `LaunchConfig.SnowMultipliers` (Basic = 1, la boutique ajoutera ses types). Animaux : 1 jusqu'au Sprint 5, plafonné par `MaxPetMultiplier`. Vitesse = `BaseSpeed` (95) × total. Le détail est envoyé au client pour l'affichage. |
| 7 | **Leg Power branché** | +8 % de vitesse de lancement par niveau (`LegPowerBonusPerLevel`, déjà dans la config). L'achat des niveaux arrive au Sprint 4 (UpgradeService). |
| 8 | **Retour visuel du palier** (`RunController.showLaunchFeedback`) | Le grade « saute » (grossit puis revient, PERFECT penché), ligne de détail dessous (« ×1.50 timing · ×1.08 legs · 155 km/h », seuls les bonus ≠ 1 sont affichés), flash doré plein écran pour PERFECT. Résultats : « Launch: PERFECT! ×1.62 ». |
| 9 | **Vibration** | `HapticEffect` (manette et mobile) : petit clic à l'appui, choc pour GOOD, explosion pour PERFECT. Sans effet sur PC sans manette. |
| 10 | **Anti-triche du lancement** | Déjà en place depuis le prototype et vérifié : le client n'envoie **aucune valeur**, le serveur calcule la position avec **son** horloge (latence compensée, plafonnée à 0,15 s). Nouveau : tout appui hors jauge ou en double est ignoré et compté (`LaunchService:NoteIgnoredPress`, log en Debug). |
| 11 | **ConfigCheck** | Contrôle `SnowMultipliers` (Basic présent, valeurs positives) et `MaxPetMultiplier ≥ 1`. |

### Tests de la partie 2 (playtest Studio)
L'appui est envoyé par le test au moment voulu (aiguille lue à l'écran), puis le serveur décide comme pour un vrai joueur.

| Critère (SPRINTS.md) | Résultat |
|---|---|
| Faible < Bien < Parfait à Leg Power égal | OK : WEAK (aiguille 0,33) 71,2 studs/s → **583** ; GOOD (0,72) 104,5 → **599** ; PERFECT (0,97) 142,5 → **685** studs. Les 3 courses s'arrêtent à la même zone lente (1 à 2 obstacles touchés). |
| +1 niveau de Leg Power = gain conforme | OK : Leg Power 1 (posé via `DevBridge`, puis remis à 0) → vitesse **153,9** = 142,5 × 1,08 exactement ; distance 717 au lieu de 685. |
| Double appui ignoré | OK : 3 doubles appuis envoyés directement au serveur, 3 « appui ignoré », grade inchangé. Avec la vraie touche Espace, le 2e appui est déjà bloqué par le client. |
| Retour visuel | OK (capture) : « PERFECT! » + « ×1.50 timing · 143 km/h ». Résultats : « Launch: WEAK ×0.75 ». |
| Erreurs | Aucune erreur de script en console. |
| Jauge lisible sur mobile | **À faire à la main** : émulateur de téléphone dans Studio (*Test* → *Appareil*). |
| Vibration | **À faire à la main** : `HapticEffect:Play()` ne fait pas d'erreur, mais je ne peux pas sentir la vibration. |

### Point d'équilibrage (pour le Sprint 4)
Le lancement compte peu : **+17 % de distance** entre WEAK et PERFECT (583 → 685), +5 % pour un niveau de Leg Power. Toutes les courses finissent freinées par la même zone lente. À régler avec la progression (Sprint 4) : vitesse de base, résistance de la neige, place des zones lentes. Autre limite : `MaxSpeed` = 180, donc à partir du niveau 4 de Leg Power, un PERFECT dépasse cette vitesse et `SnowballController` freine aussitôt la boule au-delà : le bonus de Leg Power serait en grande partie perdu.
