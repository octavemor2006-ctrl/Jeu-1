# Snowball Rush — Plan de migration

> Statut (2026-12-02) : plan **validé**. Phase 0 ✅ (commit `22bc79e` + tag `legacy-pingouin` poussés ; l'ancienne place Studio n'existe plus → ses objets Studio sont perdus, rien d'indispensable). Phase 1 ✅ (voir §3).
> Principe : **on ne supprime rien**. On archive d'abord, on réorganise ensuite, on vérifie à chaque étape.

## 1. Inventaire de départ

### Ce qui existe

| Élément | Où | Contenu |
|---|---|---|
| Ancien jeu « Monter sur un pingouin » | dépôt Git, `src/` (non commité) | ~6 300 lignes Luau, organisées pour Rojo |
| Fichiers Rojo | `default.project.json`, `rokit.toml`, `README.md` | Workflow Rojo (interdit désormais) |
| Fichiers vides du modèle Rojo | `src/server`, `src/client`, `src/shared` | 5 lignes au total, inutiles |
| Pingouins 3D | `assets/penguins/` | 6 `.glb` (200–430 Ko) + `pingouins.blend` |
| Pingouins texturés | `assets/penguins2/` | `pingouins_textures.blend`, 12 textures `T_<rareté>_A/B.png`, 6 aperçus |
| Icônes UI | `assets/ui/` | 14 `.png` : coin, egg, lock, shop, star, map, home, flag, lightning, crystal, arrow, 3 × penguin |
| `Place1.rbxl` | racine du dépôt (créé le 2026-12-02 à 17:07, 89 Ko) | Copie locale de la place Snowball Rush (contient `Baseplate`, `SpawnLocation`, `DataService`). Instantané sans risque → à ranger en `place/SnowballRush_2026-12-02.rbxl` en phase 1 |
| Socle Snowball Rush | Studio, place 73554632709592 | 9 scripts, testés (voir SOCLE.md) |
| Docs | `docs/` | ARCHITECTURE, SOCLE, MIGRATION |

### Ce qui manque (risque de perte)

- **Les objets de l'ancien jeu qui ne vivaient que dans Studio** : le README dit que « décors, hub, bases, rivière d'œufs, modèles 3D, Remotes, Lighting restent dans Studio ». `TrackBuilder` clone des modèles rangés dans `script.Assets` (sapin, bonhomme de neige, igloo, cristal, rocher, pics, lampadaire, stand) et `WorldStyle` utilise un dossier `Skies`. **Rien de tout ça n'est dans le dépôt.** Il faut retrouver la place Studio de l'ancien jeu pour les sauvegarder.
- **Données joueurs de l'ancien jeu** : les DataStores sont propres à chaque expérience. Snowball Rush est une **nouvelle expérience** (universeId 10780503494) : elle ne lit pas et ne peut pas écraser les données de l'ancien jeu (`PenguinSlide_v1`). Il n'y a donc aucune donnée joueur à migrer, et rien à risquer de ce côté.
- **« Jeu Sam et moi »** (place 73233885102699) : autre projet, **hors migration**, on n'y touche pas.

## 2. Que garder ? (tri de l'ancien code)

L'ancien code n'est **jamais copié tel quel** dans Snowball Rush : il est archivé, puis réécrit dans la nouvelle architecture quand il est utile.

| Ancien fichier | Verdict | Devient |
|---|---|---|
| `UITheme.luau` (661 l.) — kit d'interface « hiver » | **Reprendre** presque tel quel après relecture | `Client/UI/UITheme` |
| `EggModels.luau` (265 l.) — œufs procéduraux | **Reprendre** et adapter (un style par zone) | `ServerStorage/Builders/EggModelBuilder` |
| `PenguinRarities.RollRarity` — tirage pondéré | **Reprendre l'algorithme** | `Shared/Modules/WeightedRandom` |
| `WorldStyle` + `WorldFXClient` — ambiance, ciel, aurore, neige | **Reprendre l'idée et les réglages** de couleurs/lumière | `Config/ZoneConfig` (ambiance) + `VFXController` |
| `PenguinClient` — jauge, caméra de glisse, effets | **S'inspirer** (caméra, sensations), réécrire | `LaunchController`, `CameraController`, `VFXController` |
| `PenguinGame` — logique de course | **S'inspirer** (fin de course, chocs) ; ne pas reprendre la validation de la jauge (±20 % sur la valeur client) | `RunSessionService`, `LaunchService` |
| `TrackBuilder` — piste générée par joueur | **Archiver** ; idées de placement du décor seulement | (D3 : piste partagée) |
| `MapConfig` — 5 maps | **Archiver** ; couleurs réutilisables pour le Glacier | `ZoneConfig` |
| `PlayerData` — sauvegarde sans verrou de session | **Ne pas reprendre** (remplacé par SaveService, plus sûr) | — |
| `EggService` / `EggClient` / `EggShared` — rivière d'œufs, vol d'œufs | **Archiver** (mécanique absente du concept Snowball Rush) | — |
| `PenguinBuilder` — pingouin-monture construit en pièces | **Archiver** (on utilisera les vrais modèles 3D) | — |
| `Config.Furs` — fourrures cosmétiques | **Archiver** ; idée possible plus tard pour les skins de boule | — |

| Asset | Verdict | Devient |
|---|---|---|
| 6 pingouins `.glb` + `.blend` + textures | **Garder** : animaux de la zone Glacier (D5) | `ReplicatedStorage/Shared/Assets/Pets/Glacier/*` |
| Pingouin **Uncommon** | **À créer** dans Blender à partir de `pingouins_textures.blend` | idem |
| 14 icônes UI | **Garder** : uploadées sur Roblox, ids dans `AssetIds` | `Config/AssetIds` |
| 6 aperçus `.png` | **Garder** comme référence (pas dans le jeu) | `assets/reference/` |

Correspondance des raretés : `commun → Common`, `rare → Rare`, `epique → Epic`, `legendaire → Legendary`, `mythique → Mythic`, `secret → Secret`, Uncommon = nouveau.

## 3. Phases

Chaque phase se termine par une vérification. Rien ne passe à la phase suivante sans ton accord.

### Phase 0 — Sécuriser (aucune modification)

1. **Commit d'archive** dans Git, sur `main`, de l'état actuel **tel quel** (ancien code, assets, fichiers Rojo, docs), puis tag `legacy-pingouin`. On peut ainsi tout récupérer à tout moment.
2. **Ancienne place Studio** : tu m'indiques quelle place contient l'ancien jeu. Je liste ce qu'elle contient (lecture seule). Tu fais ensuite, dans Studio, clic droit → *Save to File* sur les dossiers utiles (modèles du TrackBuilder, Skies, hub, bases). Ils seront rangés dans `legacy/studio/*.rbxm`.
3. **`Place1.rbxl`** : je vérifie son contenu avant toute décision (ni suppression ni déplacement sans ton accord).
4. **Place Snowball Rush** : je note le numéro de la version actuelle dans l'historique Roblox (retour arrière possible).

✅ Vérification : `git log` montre le commit et le tag ; les `.rbxm` existent et s'ouvrent dans Studio.

### Phase 1 — Réorganiser le dépôt (déplacements uniquement, rien de supprimé)

```
/                                   (racine du dépôt)
├─ README.md                        -- réécrit : workflow Snowball Rush sans Rojo
├─ docs/                            -- ARCHITECTURE, MIGRATION, SOCLE, puis une page par système
├─ studio-export/                   -- copie LISIBLE des scripts de la place (jamais réimportée)
├─ place/                          -- instantanés .rbxl (SnowballRush_2026-12-02.rbxl = ex-Place1.rbxl)
├─ assets/
│  ├─ blender/
│  │  ├─ pingouins/                 -- pingouins.blend + 6 .glb (dossier déplacé en entier)
│  │  └─ pingouins_textures/        -- pingouins_textures.blend + tex/ + aperçus (dossier déplacé en entier)
│  └─ ui/                           -- icônes
└─ legacy/
   ├─ pingouin/src/                 -- ancien code, intact
   └─ pingouin/rojo/                -- default.project.json, rokit.toml, ancien README
```

*Réalisé* : les dossiers Blender ont été déplacés **en entier** plutôt qu'éclatés en `export/`, `textures/`, `reference/`.
Les `.blend` sont compressés et Blender n'était pas accessible en ligne de commande pour vérifier leurs liens vers
les textures ; garder chaque `.blend` à côté de ses fichiers évite de casser un chemin relatif. Le tri fin se fera
en phase 3, Blender ouvert. `studio-export/` sera créé en phase 2. Pas de `legacy/studio/` (ancienne place disparue).

- Déplacements faits avec `git mv` : l'historique de chaque fichier est conservé.
- `.gitignore` : ajouter `*.rbxl.lock`, `*.rbxlx.lock`, `sourcemap.json` (déjà là).
- Les 3 fichiers vides `src/server`, `src/client`, `src/shared` partent eux aussi dans `legacy/` : rien n'est supprimé.

✅ Vérification : `git status` ne montre que des renommages ; le tag `legacy-pingouin` pointe toujours sur l'état d'origine.

### Phase 2 — Mettre le socle au format v1 (dans Studio)

> **Faite au Sprint 1** (2026-12-03, place v14) : voir [sprints/SPRINT-1.md](sprints/SPRINT-1.md). Point 6 sans objet : `Base` existe déjà dans le schéma v1, aucune migration nécessaire.

Seulement 9 scripts et aucune vraie donnée joueur : c'est le meilleur moment.

1. Ajouter `Shared/Modules/Signal`.
2. `DataService` → **SaveService** (même code, branché sur Signal) + nouveau **PlayerDataService** (API de modification, `DataSnapshot` / `DataChanged`).
3. `EconomyService` → **CurrencyService** (passe par PlayerDataService).
4. `Main` → **Bootstrap** (serveur et client), chargement des services rangés en sous-dossiers, ordre explicite.
5. Créer les dossiers vides de l'arborescence v1 (`Builders`, `Templates`, `Assets`, `Controllers`…).
6. Schéma de données v2 + première vraie migration v1→v2 (`Base`).
7. Rejouer les 8 tests de SOCLE.md, plus : migration v1→v2 sur une sauvegarde v1, `DataChanged` reçu par le client, Signal qui transmet la vraie table.
8. Enregistrer la place, mettre à jour `studio-export/`, commit.

✅ Vérification : tous les tests passent ; aucune erreur dans la console serveur ni client.

### Phase 3 — Importer les assets

1. **Icônes UI** : upload sur Roblox (gestionnaire d'assets de Studio, import groupé, ou outil MCP `upload_image` si disponible au moment voulu) ; ids notés dans `Config/AssetIds`.
2. **Pingouins** : dans Blender, je contrôle chaque modèle (polygones, échelle, origine, matériaux) et je prépare l'export. **Import dans Studio par toi** via *Import 3D* (Studio ne permet pas d'importer un mesh par script ; on vérifiera si ForgeGUI ou Open Cloud peut le faire, sans le promettre).
3. Création du pingouin **Uncommon** dans Blender.
4. Rangement dans `ReplicatedStorage/Shared/Assets/Pets/Glacier/`, avec les attributs `PetId` et `Rarity`.
5. Test : chaque modèle s'affiche, garde la bonne taille, aucune pièce non ancrée ne tombe.

✅ Vérification : capture d'écran des 7 pingouins dans Studio ; `AssetIds` complet.

### Phase 4 — Reprendre le code utile, au fil des fonctionnalités

On ne migre pas tout d'un coup : chaque élément du tableau §2 est repris **au moment où la fonctionnalité qui l'utilise est développée** (UITheme avec le premier HUD, WeightedRandom avec les œufs, etc.). Chaque reprise est relue (sécurité, API dépréciées, performances) avant d'entrer dans la place.

## 4. Workflow Git sans Rojo

- Studio (Team Create) reste la source de vérité. Toi et ton collaborateur travaillez dans la même place.
- À chaque étape validée : je génère `studio-export/` (un `.luau` par script, chemins = arborescence Studio) à partir de la place, je mets à jour la doc, puis tu fais le commit dans GitHub Desktop (ou moi si tu me le demandes).
- `studio-export/` sert à lire les changements sur GitHub. **Il n'est jamais réimporté** dans Studio.
- Optionnel : un `.rbxl` complet exporté aux grandes étapes (`place/SnowballRush_<date>.rbxl`), pour pouvoir restaurer même sans l'historique Roblox.

## 5. Risques

| Risque | Gravité | Parade |
|---|---|---|
| Perte des objets de l'ancien jeu qui ne vivaient que dans Studio | Haute | Phase 0.2 : retrouver la place et sauvegarder en `.rbxm` **avant** tout le reste |
| Rien n'est commité aujourd'hui (un effacement du disque = tout perdu) | Haute | Phase 0.1 en premier |
| Deux personnes modifient le même script en même temps dans Team Create | Moyenne | Un système = un propriétaire à la fois ; brouillons de scripts collaboratifs activés |
| Renommage des services du socle | Faible | 9 scripts seulement, re-tests complets en phase 2 |
| Import 3D : mauvaise échelle / matériaux | Faible | Vérification dans Blender avant export, capture après import |
| Changer le nom du DataStore efface la progression | Faible aujourd'hui | Nom figé dans `GameConfig` ; toute évolution passe par une migration |

## 6. Ce dont j'ai besoin de toi

1. Valider les décisions D1 à D7 (ARCHITECTURE.md §0) ou les modifier.
2. Me dire **quelle place Studio contient l'ancien jeu** pingouin (ou si elle n'existe plus).
3. Accord pour le commit d'archive (phase 0.1).
