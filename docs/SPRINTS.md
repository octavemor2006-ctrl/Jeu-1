# Snowball Rush — Plan de développement par sprints

Version 1 — 2026-12-03. Références : [ARCHITECTURE](ARCHITECTURE.md), [MIGRATION](MIGRATION.md), [PROTOTYPE](PROTOTYPE.md), [ASSETS](ASSETS.md).

## Règles de travail

1. **Un sprint à la fois.** À la fin de chaque sprint : tests, compte rendu (`docs/sprints/SPRINT-N.md`), place enregistrée, `studio-export/` à jour, puis **attente de ta validation** avant le sprint suivant.
2. **Un système majeur à la fois.** Dans un sprint, les tâches se font dans l'ordre et chaque système est testé avant de toucher au suivant.
3. **Rien n'est remplacé sans analyse.** Le prototype (PROMPT 4) a déjà construit une partie des sprints 2 à 4. Chaque sprint commence par faire le point sur l'existant : ce qui est gardé, ce qui est repris et pourquoi.
4. **À deux** : chaque sprint indique deux domaines indépendants (**A** et **B**). Règle Team Create : une personne par script ; on ne touche jamais au même script en même temps ; on se prévient avant de modifier un module partagé (`Shared/Config`, `Shared/Modules`).
5. **Validation** : un critère n'est coché que s'il a été vérifié dans Studio (playtest, console sans erreur) ou, à défaut, marqué « vérification manuelle » avec la procédure.

## Vue d'ensemble

| Sprint | Objectif | Déjà fait (prototype) | Gros morceaux à faire |
|---|---|---|---|
| 1 Fondation | Socle v1 fiable sur lequel tous les systèmes s'appuient | Sauvegarde verrouillée (DataService), Bootstrap, configs, remotes, RemoteGuard | SaveService / PlayerDataService / CurrencyService, réplication des données au client, cycle de vie des joueurs, contrôle des configs, `studio-export/` |
| 2 Gameplay principal | Boule, caméra, contrôles, collisions, piste stables sur PC / mobile / manette | Tout existe et a été testé sur PC | Contrôles tactiles et manette vérifiés, réglages caméra, piste fermée (pas de vide), effets de bris visibles par tous, contrôle serveur après un choc |
| 3 Lancement | Lancement juste, lisible et lié à Leg Power | Jauge synchronisée serveur, paliers ×0,75 / ×1,10 / ×1,50 | Effet réel de Leg Power, multiplicateurs extensibles (animaux, neige), interface de lancement finale |
| 4 Progression | Chaque course rapporte et fait progresser | Distance mesurée, record, écran de résultats | ProgressionService (récompense, zones), UpgradeService + boutique, résultats détaillés |
| 5 Collection | Œufs → animaux de 7 raretés × 5 variantes, inventaire | — | EggService, PetService, PetConfig, pingouins `_rbx`, révélation d'œuf, inventaire, animaux qui suivent |
| 6 Base | Les animaux placés rapportent, même hors ligne | — | BaseService, PetIncomeService, parcelles, emplacements, collecte, revenus hors ligne plafonnés |
| 7 Contenu | Zones et contenu au-delà du Glacier | — | 5 zones (pistes, obstacles, décor, espèce, œuf), Snow Types, améliorations supplémentaires |
| 8 Finalisation | Prêt à publier | — | Interfaces finales, effets, sons, optimisation mobile, tests multijoueurs et mobiles |

---

## Sprint 1 — Fondation

> **Statut : validé le 2026-12-03.** Compte rendu : [sprints/SPRINT-1.md](sprints/SPRINT-1.md).

**Objectif.** Un socle conforme à l'architecture v1 : toute donnée joueur passe par une seule API, arrive au client automatiquement, est sauvegardée sans risque de perte ni de duplication ; chaque service démarre dans un ordre connu et une erreur de démarrage est signalée clairement.

**Existant.** `DataService` (sauvegarde testée : verrou, UpdateAsync, retries, BindToClose), `EconomyService`, `Bootstrap` serveur et client, 5 configs, `Remotes`, `RemoteGuard`, `Signal`. Le code DataStore est repris **tel quel** : il est testé et délicat.

**Tâches (dans l'ordre).**
1. `DataService` → **SaveService** : même code ; Signals `ProfileLoaded`, `ProfileReleasing`, `LockLost` ; migrations dans `Modules/Migrations`.
2. **PlayerDataService** : `Get`, `GetValue(path)`, `Set`, `Increment`, `Update` ; Signals `Ready`, `Changed` ; remotes S→C `DataSnapshot`, `DataChanged` ; `OnReady(callback)` pour les services (gère les joueurs déjà prêts).
3. `EconomyService` → **CurrencyService** : passe par PlayerDataService, Signal `CurrencyChanged`, leaderstats.
4. Brancher `RunSessionService` sur PlayerDataService (record, nombre de courses) au lieu d'écrire dans la table brute.
5. **Client** : `DataController` (copie locale des données, `Get(path)`, Signal `Changed`), chargé par le Bootstrap client.
6. **Gestion des joueurs** : attribut `DataLoaded`, nettoyage à la déconnexion vérifié dans chaque service (boule, course, jauge).
7. **Configurations** : contrôle automatique au démarrage en Studio (`ConfigCheck`) : paliers triés, délais cohérents, valeurs positives.
8. **Bootstrap** : nouvel ordre des services, message d'erreur clair si un service échoue à `Init`/`Start`, temps de démarrage affiché.
9. **`studio-export/`** : copie lisible de tous les scripts dans le dépôt.

**Scripts.** `Server/Services/Data/SaveService`, `Server/Services/Data/PlayerDataService`, `Server/Services/Economy/CurrencyService`, `Server/Modules/DataTemplate`, `Server/Modules/Migrations`, `Server/Modules/ConfigCheck`, `Server/Bootstrap`, `Server/Services/Gameplay/RunSessionService` (branchement seulement), `Shared/Modules/Remotes`, `Client/Bootstrap`, `Client/Controllers/DataController`.

**Assets.** Aucun.

**Critères de validation.**
- Démarrage serveur et client sans erreur ni avertissement venant de la place.
- Le client reçoit `DataSnapshot` au chargement, puis un `DataChanged` à chaque modification (vérifié avec Money et BestDistance).
- `Set` / `Increment` refusent un chemin inconnu ou un type différent.
- Le Signal `Changed` transmet la vraie valeur (pas une copie).
- CurrencyService : +150 / −50 → 100 ; montants négatifs, NaN, infini et dépense supérieure au solde refusés.
- Une course met à jour record et nombre de courses, visibles côté client.
- Sauvegarde : redémarrage → données rechargées (mode mémoire en Studio ; vrai DataStore à vérifier manuellement si l'accès API est activé).
- Un service qui plante au démarrage est nommé dans le message d'erreur.
- `studio-export/` contient tous les scripts.

**À deux.** A : serveur (tâches 1–4, 6–8). B : client (`DataController`, tâche 5) une fois l'API `DataSnapshot`/`DataChanged` posée ; puis relecture de `studio-export/`.

---

## Sprint 2 — Gameplay principal

> **Statut : validé le 2026-12-03** (3 vérifications manuelles restantes : tactile, stick, fluidité mobile). Compte rendu : [sprints/SPRINT-2.md](sprints/SPRINT-2.md).

**Objectif.** La boule se contrôle bien sur PC, mobile et manette ; aucune course ne casse (chute, blocage, traversée) ; la piste ne flotte plus dans le vide.

**Tâches.** Contrôles tactiles (boutons ou glisser) et manette vérifiés ; réglages caméra (douceur, champ de vision, collisions avec les murs) ; collisions : effet de bris diffusé par le serveur à tous les joueurs, vérification serveur de la perte de vitesse après un choc ; piste : falaises et décor sous la piste (lot 4 des assets), panneaux de distance ; tests de non-régression de la physique.

**Scripts.** `SnowballController`, `CameraController`, `InputController`, `SnowballService`, `ObstacleService`, `TrackService`, `Builders/TrackDecorBuilder` (nouveau).
**Assets.** Lot 4 (décor Glacier : sapins, cristaux, falaise modulaire, panneaux).
**Validation.** 10 courses d'affilée sans erreur ; aucune traversée d'obstacle ou de mur à 180 studs/s ; contrôle tactile testé dans l'émulateur mobile de Studio ; manette testée (manuel si pas de manette) ; image fluide sur le profil mobile.
**À deux.** A : contrôles + caméra (client). B : piste + décor + effets de bris (serveur / assets).

## Sprint 3 — Lancement

**Objectif.** Le lancement est le moment fort : timing lisible, récompensé, et Leg Power a un effet clair.

**Tâches.** Leg Power branché sur la vitesse de lancement (`Formulas.LaunchSpeed`) ; module de multiplicateurs (palier × Leg Power × neige × bonus d'animaux) calculé côté serveur ; interface de lancement finale (jauge, zones, retour visuel du palier, vibration manette/mobile) ; anti-triche (horodatage serveur, un seul appui).

**Scripts.** `LaunchService`, `Formulas`, `LaunchConfig`, `RunController` (partie jauge), ScreenGui `LaunchGauge`.
**Assets.** Icônes de palier (UI).
**Validation.** Distances Faible < Bien < Parfait à Leg Power égal ; +1 niveau de Leg Power = gain mesuré conforme à la config ; double appui ignoré ; jauge lisible sur mobile.
**À deux.** A : serveur (LaunchService, Formulas). B : interface de lancement.

## Sprint 4 — Progression

**Objectif.** Chaque course rapporte de l'argent selon la distance ; l'argent achète des améliorations qui font aller plus loin.

**Tâches.** ProgressionService (récompense = distance × multiplicateur de zone × bonus ; record ; déblocage de zones) ; UpgradeService (Leg Power, Snowball Power) + `UpgradeConfig` ; boutique d'améliorations ; écran de résultats détaillé (distance, pièces, record, palier).

**Scripts.** `ProgressionService`, `UpgradeService`, `ZoneConfig`, `UpgradeConfig`, `RunSessionService`, `Controllers/ShopController`, ScreenGuis `Results`, `Shop`.
**Assets.** Icônes (pièce, flèche, éclair) déjà dans `assets/ui`.
**Validation.** Achat refusé si fonds insuffisants ; coût identique client/serveur ; courbe de progression jouée sur 15 min sans blocage.
**À deux.** A : services + configs. B : boutique + écran de résultats.

## Sprint 5 — Collection

**Objectif.** Ouvrir des œufs donne des animaux de raretés et variantes différentes, visibles et gérables dans un inventaire.

**Tâches.** `PetConfig` / `EggConfig` (chances affichées) ; EggService (tirage serveur `WeightedRandom`) ; PetService (inventaire, verrouillage, suppression) ; pingouins `_rbx` (lot 2) + Peu commun ; `PetModelBuilder` (variantes par matériau) ; révélation d'œuf ; inventaire ; animaux qui suivent le joueur.

**Scripts.** `EggService`, `PetService`, `PetConfig`, `EggConfig`, `WeightedRandom`, `Builders/PetModelBuilder`, `EggController`, `PetController`, ScreenGuis `EggReveal`, `Inventory`.
**Assets.** Lot 2 (pingouins `_rbx`), lot 3 (œuf + stand).
**Validation.** 10 000 tirages simulés conformes aux chances ; inventaire plein refusé ; variantes visibles ; 6 animaux suivis sans baisse de fluidité.
**À deux.** A : services de collection. B : modèles, révélation, inventaire.

## Sprint 6 — Base

**Objectif.** Les animaux placés dans la base produisent un revenu passif, y compris hors ligne (plafonné).

**Tâches.** Parcelles et attribution ; `BaseBuilder` ; emplacements achetables ; placement / retrait d'un animal ; PetIncomeService (horloge serveur) ; revenus hors ligne plafonnés au chargement ; collecte.

**Scripts.** `BaseService`, `PetIncomeService`, `BaseConfig`, `Builders/BaseBuilder`, `BaseController`, ScreenGui `Base`.
**Assets.** Lot 5 (parcelle, igloo, emplacements, collecteur).
**Validation.** Revenu par seconde = somme attendue ; absence de 2 h avec plafond à 1 h → 1 h payée ; un joueur ne peut pas toucher la base d'un autre.
**À deux.** A : services. B : base visuelle et interface.

## Sprint 7 — Contenu

**Objectif.** Les 6 zones jouables, chacune avec sa piste, ses obstacles, son décor, son animal et son œuf ; types de neige et améliorations supplémentaires.

**Tâches.** Une zone à la fois (Volcan, Cimetière, Forêt maudite, Dimension cosmique, Royaume divin) ; `SnowTypeConfig` + effets de neige ; nouvelles améliorations ; portails entre zones.
**Assets.** Lots 6 et 7 (progression, kits de zone, espèces).
**Validation.** Chaque zone se termine sans bug ; progression de zone en zone jouée de bout en bout.
**À deux.** Une zone par personne.

## Sprint 8 — Finalisation

**Objectif.** Publier une version stable, belle et fluide.

**Tâches.** Interfaces finales (UITheme), effets visuels, sons et musique, optimisation (MicroProfiler, profil mobile), tests multijoueurs (serveur à 8+ joueurs dans Studio), tests sur vrais téléphones, liste de publication.
**Validation.** Aucune erreur en console sur 30 min à plusieurs ; fluidité correcte sur mobile milieu de gamme ; checklist de publication remplie.
**À deux.** A : technique (optimisation, tests). B : visuel et sonore.
