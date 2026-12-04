# Snowball Rush — Architecture technique v1

> Statut : **validée** le 2026-12-02 (décisions D1 à D7 acceptées telles que recommandées). Remplace la v0.
> Le socle (étape 1) existe déjà dans Studio sous une forme plus simple ; son adaptation à cette v1
> est décrite dans [MIGRATION.md](MIGRATION.md), phase 2.
> Place Studio : placeId 73554632709592 (Team Create). Pas de Rojo, pas de VS Code : **Studio est la source de vérité**.

---

## 0. Décisions (validées le 2026-12-02)

| # | Décision | Recommandation | Pourquoi |
|---|---|---|---|
| D1 | Nom de « RunService » | **`RunSessionService`** | `RunService` est déjà un service Roblox (`game:GetService("RunService")`) : la confusion causerait des bugs. |
| D2 | Découpage sauvegarde | **SaveService** (DataStore, verrou, migrations) + **PlayerDataService** (données en mémoire, modifications, envoi au client) | Le code DataStore, délicat, reste isolé et ne bouge plus ; le reste du jeu ne parle qu'à PlayerDataService. |
| D3 | Piste | **Une piste partagée par zone**, les boules ne se percutent pas entre elles (CollisionGroup) | L'ancien jeu construisait une piste par joueur : beaucoup de pièces, mauvais pour le mobile. |
| D4 | Physique de la boule | **Possession réseau au client** + plafonds vérifiés par le serveur | Contrôle sans latence (mobile). L'ancien jeu simulait côté serveur : plus sûr mais moins fluide. |
| D5 | Animaux du Glacier | **Les 6 pingouins existants** + 1 pingouin **Uncommon** à créer dans Blender | Les modèles existent déjà (Common, Rare, Epic, Legendary, Mythic, Secret). |
| D6 | Interfaces | **ScreenGuis construites dans StarterGui** (à la main ou via ForgeGUI), comportement dans les contrôleurs, style via `UITheme` | Visible et modifiable dans Studio par ton collaborateur sans lire de code. |
| D7 | Variantes d'animaux | **Pas de nouveaux modèles** : Silver/Gold/Diamond/Rainbow = matériau, couleur et effet appliqués au chargement | 1 modèle par animal au lieu de 5. |

---

## 1. Arborescence Studio

```
ReplicatedStorage
├─ Shared
│  ├─ Config                       -- TOUTES les valeurs d'équilibrage (lecture seule, table.freeze)
│  │  ├─ GameConfig                -- sauvegarde, debug              (existe)
│  │  ├─ EconomyConfig             -- monnaie, plafonds              (existe)
│  │  ├─ LaunchConfig              -- jauge, fenêtres Weak/Good/Perfect, multiplicateurs
│  │  ├─ SnowballConfig            -- masse, vitesse max, contrôle latéral, fin de course
│  │  ├─ SnowTypeConfig            -- sortes de neige et leurs effets
│  │  ├─ UpgradeConfig             -- Leg Power, Snowball Power : coûts, effets par niveau
│  │  ├─ ZoneConfig                -- zones, distance de déblocage, multiplicateur de gains
│  │  ├─ ObstacleConfig            -- types d'obstacles / boosts / ralentisseurs
│  │  ├─ EggConfig                 -- œufs par zone, prix, chances
│  │  ├─ PetConfig                 -- animaux, raretés, variantes autorisées, revenus
│  │  ├─ BaseConfig                -- emplacements, coûts, plafond hors-ligne
│  │  └─ AssetIds                  -- tous les rbxassetid (icônes, sons) au même endroit
│  ├─ Modules                      -- code pur partagé, sans état
│  │  ├─ Remotes                   -- déclaration unique des remotes   (existe)
│  │  ├─ Signal                    -- événements internes (remplace BindableEvent, voir §4)
│  │  ├─ TrackMath                 -- position -> distance le long de la piste
│  │  ├─ WeightedRandom            -- tirages pondérés (œufs, variantes)
│  │  ├─ Formulas                  -- coûts d'upgrade, vitesse de lancement, revenus : MÊME calcul client et serveur
│  │  ├─ Format                    -- 1.2K, 3.4M, distances, durées
│  │  └─ Types                     -- types Luau partagés (PlayerData, Pet, ...)
│  └─ Assets                       -- modèles dont le CLIENT a besoin (aperçus UI, effets)
│     ├─ Pets  ├─ Eggs  ├─ Snowballs  └─ VFX
└─ Remotes (Folder)                -- créé au démarrage par Remotes.InitServer — ne pas éditer à la main

ServerScriptService
└─ Server
   ├─ Bootstrap (Script)           -- point d'entrée unique (actuel « Main »)
   ├─ Modules
   │  ├─ RemoteGuard               -- validation + limite de débit       (existe)
   │  ├─ DataTemplate              -- schéma des données                 (existe)
   │  └─ Migrations                -- conversions entre versions du schéma
   └─ Services
      ├─ Data       : SaveService, PlayerDataService
      ├─ Economy    : CurrencyService
      ├─ Gameplay   : RunSessionService, LaunchService, SnowballService, TrackService, ObstacleService
      ├─ Progression: ProgressionService, UpgradeService
      └─ Collection : EggService, PetService, PetIncomeService, BaseService

ServerStorage
├─ Builders                        -- code qui fabrique des objets du monde
│  ├─ BaseBuilder                  -- construit une base sur une parcelle
│  ├─ PetModelBuilder              -- clone un animal + applique sa variante
│  └─ EggModelBuilder              -- modèles d'œufs (reprise d'EggModels)
├─ Templates                       -- objets prêts à cloner
│  ├─ Snowball  ├─ BasePlot  └─ EggStand
└─ Assets                          -- modèles réservés au serveur
   ├─ Obstacles  ├─ Decor  └─ Pets (modèles complets)

StarterPlayer
└─ StarterPlayerScripts
   └─ Client
      ├─ Bootstrap (LocalScript)   -- point d'entrée client unique (actuel « Main »)
      ├─ Controllers
      │  ├─ InputController        -- clavier / tactile / manette -> intentions (gauche, droite, lancer)
      │  ├─ CameraController       -- caméra de course, caméra de base
      │  ├─ LaunchController       -- affiche la jauge, envoie l'appui
      │  ├─ SnowballController     -- applique la direction à la boule (possédée par le client)
      │  ├─ DataController         -- copie locale des données du joueur (reçue du serveur)
      │  ├─ HUDController          -- argent, distance, record
      │  ├─ ShopController         -- upgrades, sortes de neige
      │  ├─ EggController          -- ouverture d'œufs, animation de révélation
      │  ├─ BaseController         -- placement des animaux, collecte
      │  └─ VFXController          -- neige, traînées, effets de boost, ambiance par zone
      └─ UI
         └─ UITheme                -- style hiver (reprise de l'ancien projet)

StarterGui                         -- ScreenGuis (ResetOnSpawn = false) : HUD, LaunchGauge, Shop, Inventory, EggReveal, Base

Workspace
├─ Hub                             -- zone d'accueil, stands d'œufs
├─ Plots                           -- parcelles des bases (une par joueur du serveur)
└─ Tracks
   └─ Glacier, Volcano, ...
      ├─ Path      -- Parts invisibles « 001, 002… » : l'axe de la piste
      ├─ Surface   -- la piste
      └─ Features  -- obstacles / boosts / ralentisseurs (tags CollectionService)
```

**Règles**
- Un service = un ModuleScript = une responsabilité. Chaque service expose `:Init(services)` (récupérer ses dépendances, connecter les signaux) et `:Start()` (démarrer).
- Un champ de données appartient à **un seul** service : lui seul le modifie.
- Le client n'envoie que des **intentions**. Tout remote client→serveur passe par `RemoteGuard`.
- Toutes les valeurs ajustables vivent dans `Shared.Config`.

---

## 2. Systèmes

Notation des remotes : **C→S** = du client vers le serveur (toujours validé par RemoteGuard), **S→C** = du serveur vers le client.
« Signal » = événement interne au serveur (module `Signal`).

### 2.1 SaveService — sauvegarde
- **Responsabilité** : lire et écrire dans le DataStore de façon fiable. Verrou de session, nouvelles tentatives, migrations, sauvegarde automatique, `BindToClose`. Ne connaît rien au gameplay.
- **Scripts** : `Services/Data/SaveService`, `Modules/DataTemplate`, `Modules/Migrations`.
- **Dépendances** : `GameConfig`.
- **Événements** : Signals `ProfileLoaded(player, data)`, `ProfileReleasing(player, data)`, `LockLost(player)`. Aucun remote.
- **Données** : l'enregistrement complet `{ Meta = { Version, Lock }, Data = {...} }`.
- *État* : fait (Sprint 1, ex-« DataService »), testé. Voir [sprints/SPRINT-1.md](sprints/SPRINT-1.md).

### 2.2 PlayerDataService — données de session
- **Responsabilité** : seul accès aux données d'un joueur pendant la partie. API de modification par chemin (`Set`, `Increment`, `Update`) qui prévient les autres services **et** envoie au client uniquement ce qui a changé.
- **Scripts** : `Services/Data/PlayerDataService` ; côté client `Controllers/DataController`.
- **Dépendances** : SaveService.
- **Événements** :
  - Signal `Changed(player, path, value)`, `Ready(player, data)`.
  - S→C `DataSnapshot(data)` au chargement, `DataChanged(path, value)` à chaque modification.
- **Données** : la table `Data` en mémoire (lecture pour tous, écriture via l'API seulement).
- *État* : fait (Sprint 1), testé.

### 2.3 CurrencyService — monnaie
- **Responsabilité** : seul endroit qui ajoute ou retire de l'argent. Plafonds, refus des montants invalides, classement (leaderstats), journal des transactions en debug.
- **Scripts** : `Services/Economy/CurrencyService`.
- **Dépendances** : PlayerDataService, `EconomyConfig`.
- **Événements** : Signal `CurrencyChanged(player, newAmount, delta, reason)`. Réplication via PlayerDataService. Aucun remote C→S.
- **Données** : `Money`.
- *État* : fait (Sprint 1, ex-« EconomyService »), testé.

### 2.4 RunSessionService (« RunService » de la demande, voir D1)
- **Responsabilité** : chef d'orchestre d'une course. Machine à états par joueur : `Idle → Launching → Rolling → Finished → Idle`. Démarre la jauge, fait apparaître la boule, détecte la fin de course (vitesse trop faible pendant X s, chute hors piste, temps max, fin de piste), calcule et verse la récompense.
- **Scripts** : `Services/Gameplay/RunSessionService`.
- **Dépendances** : LaunchService, SnowballService, TrackService, ObstacleService, ProgressionService, CurrencyService, PetService (bonus).
- **Événements** :
  - C→S `RequestStartRun()`, `RequestEndRun()` (abandon).
  - S→C `RunStateChanged(state, info)`, `RunResult({ Distance, Coins, Launch, NewRecord })`.
  - Signals `RunStarted(player)`, `RunFinished(player, result)`.
- **Données** : état de course en mémoire uniquement ; écrit `TotalRuns` via ProgressionService.

### 2.5 LaunchService — jauge de lancement
- **Responsabilité** : jauge de timing. Le serveur fixe `startTime` (horloge serveur) et la période ; à l'appui, il calcule la phase avec **son** heure de réception, corrigée d'une tolérance de latence plafonnée → Weak / Good / Perfect → vitesse initiale = base × Leg Power × multiplicateur × bonus.
- **Scripts** : `Services/Gameplay/LaunchService`, `Config/LaunchConfig`, `Modules/Formulas` ; client `Controllers/LaunchController` + ScreenGui `LaunchGauge`.
- **Dépendances** : PlayerDataService (lecture de `Upgrades.LegPower`), PetService (bonus éventuel).
- **Événements** : S→C `LaunchGaugeStarted(startTime, period)`, C→S `LaunchPress()` (aucun argument : le client ne fournit pas de valeur), S→C `LaunchResult(grade, speed)`.
- **Données** : aucune persistée.
- **Réalisé (Sprint 3)** : `LaunchService:GetMultipliers(player, palier)` lit Leg Power, la neige équipée (`LaunchConfig.SnowMultipliers`) et les animaux (1 jusqu'au Sprint 5, plafonné par `MaxPetMultiplier`) dans les données du serveur ; `Formulas.LaunchMultipliers` donne le détail et le total, vitesse = `BaseSpeed × Total`. Le détail part au client dans l'état `Running` (remote `RunState`, pas de remote `LaunchResult` séparé) ; l'interface de jauge est dans `RunController` (pas de `LaunchController`). Appui hors jauge ou en double : ignoré et compté (`NoteIgnoredPress`).
- *Leçon de l'ancien projet* : il acceptait la valeur affichée par le client avec ±20 % de tolérance, ce qui suffit à transformer un Good en Perfect. Ici, la tolérance porte sur le **temps** (en ms, plafonnée dans la config), jamais sur la valeur envoyée.

### 2.6 SnowballService — boule de neige
- **Responsabilité** : créer la boule (Template `Snowball`), appliquer les stats (Snowball Power, sorte de neige), donner la possession réseau au client, puis **surveiller** : vitesse sous le plafond autorisé, progression plausible. En cas d'écart : correction ou fin de course. Supprime la boule en fin de course.
- **Scripts** : `Services/Gameplay/SnowballService`, `Config/SnowballConfig`, `Config/SnowTypeConfig` ; client `Controllers/SnowballController` (force latérale via contrainte, jamais de téléportation).
- **Dépendances** : PlayerDataService, TrackService, `Formulas`.
- **Événements** : Signals `SnowballSpawned(player, ball)`, `SnowballViolation(player, kind)`. Pas de remote de direction : le client applique la direction lui-même sur la boule qu'il possède ; le serveur ne fait que vérifier.
- **Données** : lit `Upgrades.SnowballPower`, `SnowTypes.Equipped`.

### 2.7 TrackService — pistes
- **Responsabilité** : lire les pistes du Workspace (`Tracks/<Zone>/Path`), construire la polyligne, convertir une position en distance (`TrackMath`), dire dans quelle zone se trouve une distance, fournir le point de départ.
- **Scripts** : `Services/Gameplay/TrackService`, `Modules/TrackMath`, `Config/ZoneConfig`.
- **Dépendances** : aucune autre (service de base).
- **Événements** : aucun remote. API : `GetDistance(position)`, `GetZoneAt(distance)`, `GetStartCFrame(zone)`.
- **Données** : aucune persistée.

### 2.8 ObstacleService — obstacles, boosts, ralentisseurs
- **Responsabilité** : enregistrer les éléments tagués (`Obstacle`, `Booster`, `SlowZone`) et leur position **en distance** sur la piste. Le serveur décide de ce qui a été touché à partir de la distance et de la position latérale de la boule ; il ajuste le plafond de vitesse autorisé (boost) et compte les chocs (bonus « sans faute »). Le client joue l'effet physique et visuel immédiatement pour la sensation.
- **Scripts** : `Services/Gameplay/ObstacleService`, `Config/ObstacleConfig` ; effets dans `VFXController`.
- **Dépendances** : TrackService, SnowballService.
- **Événements** : S→C `FeatureHit(kind, id)` pour l'effet confirmé ; Signal `FeatureHit(player, kind)`.
- **Données** : aucune persistée.

### 2.9 EggService — œufs
- **Responsabilité** : achat et ouverture d'œufs. Vérifie : zone débloquée, proximité du stand, prix (via CurrencyService), place dans l'inventaire. Tire la rareté puis la variante autorisée (`WeightedRandom`), puis crée l'animal via PetService.
- **Scripts** : `Services/Collection/EggService`, `Config/EggConfig`, `Builders/EggModelBuilder` ; client `Controllers/EggController` + ScreenGui `EggReveal`.
- **Dépendances** : CurrencyService, PetService, ProgressionService (zones), `WeightedRandom`.
- **Événements** : C→S `RequestOpenEgg(eggId, count)` ; S→C `EggOpened(results)`.
- **Données** : aucune propre (écrit via PetService et CurrencyService).
- *Note monétisation* : si des œufs s'achètent un jour avec des Robux, Roblox impose d'afficher les chances (politique des objets aléatoires payants). À prévoir dans l'UI dès le départ.

### 2.10 PetService — inventaire d'animaux
- **Responsabilité** : créer, supprimer, verrouiller les animaux ; taille max de l'inventaire ; calcul des stats d'un animal (rareté × variante).
- **Scripts** : `Services/Collection/PetService`, `Config/PetConfig`, `Builders/PetModelBuilder`.
- **Dépendances** : PlayerDataService, `Formulas`.
- **Événements** : C→S `RequestDeletePets(ids)`, `RequestLockPet(id, locked)` ; Signals `PetAdded`, `PetRemoved`. Réplication via PlayerDataService.
- **Données** : `Pets = { [id] = { Id, PetId, Rarity, Variant, Locked } }`, `NextPetId`.

### 2.11 PetIncomeService — revenus passifs
- **Responsabilité** : calculer le revenu/s des animaux placés et l'accumuler dans la réserve de la base (horloge serveur, toutes les N secondes). Au chargement : revenus hors-ligne = `min(temps absent, plafond) × revenu/s`.
- **Scripts** : `Services/Collection/PetIncomeService`, `Config/BaseConfig`.
- **Dépendances** : BaseService, PetService, PlayerDataService.
- **Événements** : Signal `IncomeTick(player, amount)` ; S→C via PlayerDataService (`Base.Stored`).
- **Données** : écrit `Base.Stored` ; lit `LastOnline`.

### 2.12 BaseService — base du joueur
- **Responsabilité** : attribuer une parcelle à chaque joueur du serveur, construire la base (`BaseBuilder`), débloquer des emplacements, placer / retirer un animal, collecter la réserve (vers CurrencyService), améliorer la base.
- **Scripts** : `Services/Collection/BaseService`, `Builders/BaseBuilder`, `Templates/BasePlot`, `Config/BaseConfig` ; client `Controllers/BaseController` + ScreenGui `Base`.
- **Dépendances** : PlayerDataService, PetService, CurrencyService.
- **Événements** : C→S `RequestPlacePet(slot, petId)`, `RequestRemovePet(slot)`, `RequestBuySlot()`, `RequestUpgradeBase()`, `RequestCollect()` ; S→C `BaseAssigned(plotName)`.
- **Données** : `Base = { Level, SlotsUnlocked, Placed = { [slot] = petId }, Stored }`.

### 2.13 UpgradeService — améliorations
- **Responsabilité** : acheter un niveau de Leg Power / Snowball Power, acheter et équiper une sorte de neige. Coût calculé par `Formulas` (identique côté client pour l'affichage).
- **Scripts** : `Services/Progression/UpgradeService`, `Config/UpgradeConfig`, `Config/SnowTypeConfig` ; client `Controllers/ShopController`.
- **Dépendances** : CurrencyService, PlayerDataService.
- **Événements** : C→S `RequestUpgrade(upgradeId)`, `RequestBuySnowType(id)`, `RequestEquipSnowType(id)`.
- **Données** : `Upgrades`, `SnowTypes`.

### 2.14 ProgressionService — progression
- **Responsabilité** : record de distance, nombre de courses, déblocage des zones selon la distance, calcul de la récompense d'une course (distance × multiplicateur de zone × bonus).
- **Scripts** : `Services/Progression/ProgressionService`, `Config/ZoneConfig`.
- **Dépendances** : PlayerDataService, CurrencyService.
- **Événements** : S→C `NewRecord(distance)`, `ZoneUnlocked(zoneId)` ; Signal `ZoneUnlocked(player, zoneId)`.
- **Données** : `BestDistance`, `TotalRuns`, `Zones`.

### Graphe des dépendances (ordre de démarrage)

```
SaveService → PlayerDataService → CurrencyService
                                 ├→ ProgressionService → UpgradeService
TrackService → ObstacleService   ├→ PetService → PetIncomeService ← BaseService
LaunchService, SnowballService ──┴→ RunSessionService (dernier : dépend de presque tout)
EggService (après PetService et ProgressionService)
```

Aucun cycle : un service ne dépend que de services démarrés avant lui. Si deux services doivent se parler dans les deux sens, l'un écoute un **Signal** de l'autre.

---

## 3. Données sauvegardées (schéma v2 proposé)

```lua
{
  Money = 0,
  BestDistance = 0, TotalRuns = 0,
  Upgrades  = { LegPower = 0, SnowballPower = 0 },
  SnowTypes = { Owned = { Basic = true }, Equipped = "Basic" },
  Zones     = { Glacier = true },
  Pets      = {},  NextPetId = 1,
  Base      = { Level = 1, SlotsUnlocked = 3, Placed = {}, Stored = 0 },
  LastOnline = 0,
}
```

Seul changement par rapport à la v1 actuelle : `Base` reçoit sa structure. Personne n'a encore de vraie sauvegarde, donc la migration v1→v2 est triviale, mais on l'écrira quand même pour tester le mécanisme.

---

## 4. Points techniques transverses

- **Signal au lieu de BindableEvent** : un BindableEvent **copie** les tables qu'on lui passe. Avec `Loaded:Fire(player, data)`, un service qui modifierait la table reçue modifierait une copie, et ses changements ne seraient jamais sauvegardés. Le module `Signal` passe la vraie table. À corriger pendant la migration du socle.
- **Horloge** : `workspace:GetServerTimeNow()` pour tout ce que le client doit afficher en synchro (jauge) ; `os.time()` pour les durées hors-ligne.
- **Possession réseau** : seule la boule du joueur est possédée par lui ; tout le reste est ancré ou possédé par le serveur.
- **Performance mobile** : pistes partagées, StreamingEnabled activé (les contrôleurs utilisent `WaitForChild` et tolèrent l'absence d'objets lointains), modèles d'animaux sans scripts, effets désactivables.
- **Remotes** : arguments simples (nombres, chaînes, ids) ; jamais d'Instance ni de table venant du client sans validation de chaque champ.
- **Tests** : `ServerStorage.DevBridge` (Studio uniquement) pour appeler un service pendant un playtest.

## 5. Outils

| Besoin | Outil |
|---|---|
| Code, objets, playtests | Roblox Studio, piloté par Claude via le MCP Studio |
| Modèles 3D (animaux, œufs, obstacles, décor) | Blender (MCP) → export FBX/GLB → import dans Studio |
| Génération d'interfaces, textures, sons, modèles rapides | ForgeGUI — chaque usage sera vérifié avant d'être promis |
| Historique, partage | GitHub Desktop : export lisible des scripts + docs (voir MIGRATION.md) |

## 6. Ordre de construction (après validation)

1. Migration du socle (MIGRATION.md, phase 2).
2. Prototype : TrackService + piste Glacier, LaunchService, SnowballService, RunSessionService, HUD minimal.
3. ObstacleService, ProgressionService (record, zones), UpgradeService.
4. PetService, EggService (pingouins du Glacier).
5. BaseService, PetIncomeService, revenus hors-ligne.
6. Zones suivantes, Snow Types, polish, optimisation mobile, monétisation.
