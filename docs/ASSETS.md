# Snowball Rush — Assets 3D : style, catalogue et pipeline Blender → Studio

Version 1 — 2026-12-03. Document de référence pour tout modèle 3D du jeu.

---

## 1. Ce qui existe déjà (analysé avant toute création)

| Asset | Où | État | Décision |
|---|---|---|---|
| 6 pingouins (Commun, Rare, Épique, Légendaire, Mythique, Secret) | `assets/blender/pingouins/pingouins.blend` + `.glb` | Très réussis visuellement. Mais trop lourds pour des animaux qui suivent le joueur : **15 000 à 25 000 triangles**, **~15 meshes séparés** chacun, 2 textures 2K par pingouin (`pingouins_textures/tex`). Taille ≈ 10 unités de long. | **On les garde tels quels comme sources « haute définition »** (aperçus, œuf de révélation, vitrine). On en dérive des versions `_rbx` optimisées (voir §5.2). Rien n'est remplacé. |
| Icônes d'interface | `assets/ui/*.png` | Utilisables | Gardées. |
| Place Studio | — | **Aucun MeshPart** pour l'instant : la piste du prototype est en Parts simples. | Les meshes remplaceront le visuel, **pas** les collisions (voir §4.6). |

---

## 2. Direction artistique : « Givre doux »

Le jeu doit être reconnaissable sur une vignette en 1 seconde. La signature :

1. **Tout a l'air d'un jouet doux** : formes rondes, arêtes très arrondies (biseaux larges), proportions trapues. Aucun angle vif, sauf pour les objets dangereux (obstacles), qui gardent des facettes nettes pour se lire comme « dur ».
2. **Les animaux sont des peluches** : grosse tête, gros yeux brillants avec reflet, joues roses, texture « laine / feutre » (comme les pingouins existants). Ce sont les seuls assets texturés en détail.
3. **Le décor est lisse et coloré** : couleurs unies + matériaux Roblox (Snow, Ice, Glass, Neon…), presque pas de textures. C'est léger sur mobile et ça fait ressortir la boule et les animaux.
4. **Une couleur signature par zone**, toujours associée au blanc de la neige (la boule reste blanche partout) :

| Zone | Couleur dominante | Accent | Matériaux Roblox clés |
|---|---|---|---|
| Glacier | bleu glacier `#8FD3FF` | blanc / cyan | Snow, Ice, Glass |
| Volcan | orange lave `#FF7A2F` | noir basalte | Basalt, CrackedLava, Neon |
| Cimetière | violet `#9B7BFF` | vert spectral | Slate, Cobblestone, Neon |
| Forêt maudite | vert mousse `#4FBF6A` | magenta | Grass, Wood, LeafyGrass |
| Dimension cosmique | indigo `#3B2F8F` | rose / cyan | Glass, ForceField, Neon |
| Royaume divin | or `#FFD36B` | blanc nacré | Marble, Foil, Glass |

5. **Code couleur de gameplay, identique dans toutes les zones** (le joueur apprend une fois) :
   - **Accélérateur** : flèches **jaune-or** lumineuses (Neon).
   - **Ralentisseur** : flaque **brun-violet** mate, texture « bouillasse ».
   - **Obstacle** : toujours plus **sombre / saturé** que la piste, avec un contour clair.
6. **Raretés** (couleur du cadre, des œufs, des effets) : Commun gris `#B8C0CC`, Peu commun vert `#5BD16B`, Rare bleu `#3FA9FF`, Épique violet `#A45BFF`, Légendaire or `#FFB627`, Mythique rouge `#FF4D6D`, Secret noir + arc-en-ciel.

### 2.1 Version 3 : style « briques » (décision du 2026-12-03, remplace la v2 « style simulateur »)

Demande : un style « jouet de construction », simple et que les joueurs reconnaissent. On reprend le **genre**
(briques, couleurs franches), pas les modèles ni l'ambiance d'un jeu précis.
Ces règles **remplacent** les points 1 à 3 quand elles les contredisent.

| Sujet | Règle v3 |
|---|---|
| **Formes** | Tout est fait de **blocs droits empilés** (Parts), arêtes nettes, pas de courbes. Un objet = 4 à 10 briques. |
| **Matière** | `Plastic`, couleurs **franches et unies** (vert, brun, blanc, bleu, cyan, orange, noir : table `BRICK` de `TrackDecorBuilder`). Translucide (0,25) pour la glace. |
| **Tenons** | `TopSurface = Studs` sur les briques du décor : visibles de près (vérifié sur les sapins), discrets de loin. Les habillages de piste restent lisses. |
| **Animaux** | À faire dans le même esprit : corps en blocs, tête carrée, yeux carrés noirs, accessoires de rareté en briques colorées. Les pingouins haute définition restent les sources (rien n'est supprimé). |
| **Décor** | Modèles créés **par code** (`TrackDecorBuilder.BuildBrickTemplates`) dans `ServerStorage.Assets.DecorBrick`. Les modèles Blender du lot 4 restent dans `Assets.Decor` (réglage `PROPS.TemplateFolder` pour revenir en arrière). |
| **Interface** | Inchangée (gros boutons arrondis, FredokaOne). |

**Tout le Glacier est converti** (place v31) — fonctions de `Server/Builders/TrackDecorBuilder`, lancées en mode Édition :

| Élément | Fonction | Résultat | Retour en arrière |
|---|---|---|---|
| Obstacles, accélérateurs, ralentisseurs | `DressTrackBricks` | 36 habillages « Visual » en briques (bloc de glace = 2 briques + neige, rocher = croix de blocs, chevrons Neon jaunes, flaque violette). Les Parts de collision ne bougent pas. | `assets/blender/glacier_kit/studio_dress_track.luau` |
| Sol et murs | `StyleSurfaceBricks` | 26 Parts : sol blanc, murs bleus, en Plastic. Matériau/couleur d'origine gardés en attributs `Orig*`. | `RestoreSurface` |
| Relief | `BuildTerrain` (`TERRAIN.Step = 16`) | Terrasses de 16 studs (un pas de 8 ne se voyait pas : le Terrain lisse les angles). Jamais sous la piste : 7 172 rayons, aucun dépassement. | `Step = 0` puis relancer |
| Boule | `BuildBrickSnowball` | `SR_Snowball_Brick` : cube + 3 barres en croix (une cyan, pour voir le roulement), 6,8 studs. | `SnowballConfig.VisualTemplate = "SR_Snowball"` |
| Décor | `BuildBrickTemplates` + `BuildProps` | Voir ci-dessus, + **Pères Noël** (`SR_Deco_Santa`, 13 studs, bras levé) debout sur les murs tous les 150 m. | `PROPS.TemplateFolder = "Decor"` |
| Murs hauts | `RaiseWalls(track, 24)` | Murs de 10 → 24 studs : la piste devient un couloir simple, décor réduit à l'essentiel. Panneaux et Pères Noël posés **sur** les murs. | `RestoreSurface` (attributs `OrigSize`, `OrigCFrame`) |

**Version 3.1 — canyon en blocs** (demandée avec une capture de référence d'un jeu du même genre : on reprend les principes, pas les modèles ni les couleurs) :

| Élément | Fonction | Détail |
|---|---|---|
| Canyon | `BuildCanyon` | Chaque mur → colonnes de roche bleu-gris (8 studs de large, hauteur 24 à 30 au hasard), empilées en blocs de 8 de teintes alternées (damier), pied plus sombre, neige qui déborde d'1 stud. Stalactites (35 % des colonnes, au-dessus de la boule), cailloux et tas de neige sur la crête (40 %). Murs d'origine = collision invisible. Résultat : `Workspace.Decor.GlacierCanyon`. |
| Sol | `BuildCanyon` | Damier blanc / bleu clair (cases de 8 studs, 1 007 dalles fines sans collision). |
| Boule | `BuildRoundSnowball` | `SR_Snowball_Round` : vraie sphère blanche + 4 petits cubes cyan (on voit qu'elle roule). |
| Bords | `BuildProps` | Arbres cubes `SR_Deco_TreeCube` tous les 30–50 studs, sucres d'orge `SR_Deco_CandyCane`, 2 cadeaux `SR_Deco_Gift` aux pieds de chaque Père Noël. |
| Neige qui tombe | `EffectsController` (client) | Un émetteur (45 flocons/s) placé devant la caméra, d'autant plus loin qu'elle va vite. |

**Budget v3.1** : ≈ 6 500 Parts de décor.

**Version 3.2 — piste large, gradins, tenons, zone des bases** (2026-12-03) :

| Élément | Fonction | Détail |
|---|---|---|
| Piste élargie | `WidenTrack(track, 30)` puis `RaiseWalls(track, 16)` | Sol 44 → 60 studs, murs de collision à ±31 (16 studs de haut), fin de piste 64. `StartFunnel` désactivé (attribut `Unused`). Tailles d'origine gardées (`BaseSize`, `BaseCFrame`, `BaseOrigCFrame`). |
| Gradins | `BuildCanyon` (`CANYON.Tiers`) | 3 gradins vers l'extérieur : mur bas au bord de la piste (6 de profondeur, 14–18 de haut, stalactites), puis 10 × 26–34, puis 12 × 40–52 (de plus en plus clair). Colonnes descendues 20 studs sous la piste (`CANYON.Below`). |
| Tenons « Lego » | `studs()` | Roche, neige des crêtes, damier et sol de la piste en `Plastic` avec `SurfaceType.Studs` (dessus + côtés des parois). Le frottement ne change pas : la piste a des `CustomPhysicalProperties`. |
| Hors du canyon | `PROPS.Scatter = false`, Terrain vidé | Invisibles depuis la piste (cachés par le 3e gradin) : objets dispersés coupés, Terrain effacé (`BuildTerrain` peut le reconstruire, `TERRAIN.CoreHalf = 60`). Vu de très haut, le canyon flotte : voulu. |
| Zone des bases | `Builders/BaseBuilder.Build(track)` | `Workspace.BaseHub` derrière la plateforme de départ (200 × 200) : sol en damier à tenons, parois en gradins (`Shared.buildTierWall`), 4 parcelles `Base1..4` (64 × 64, attributs `BaseIndex`, `Owner = 0`, cabane en briques, panneau « BASE n »), sucres d'orge, Père Noël, arche « START », plaque « PLAY », un `SpawnPoint` par parcelle (apparition, `Services/Base/BaseService`). Mur du fond du départ désactivé (`Unused`) : la zone **est** le début de la course. `RestoreSpawn()` remet la SpawnLocation et ce mur. |
| Panneaux de distance | `PROPS.SignBoardLateral` = 40,5 | Posés sur le 2e gradin (avant : à moitié dans le 1er). Pas de sapin à moins de 12 studs d'un panneau. |
| Boule visible (Sprint 3) | `Controllers/SnowballVisualController`, `SnowballConfig.Look` | Purement locale (`workspace.SR_ClientVisuals`, groupe `Snowballs`) : coque `Ball` en `Snow` + 4 points cyan, et copie de l'avatar animée par code. Construction 1,5 → 13 studs au départ, puis la coque fond jusqu'à 7,6 et devient translucide (0,72) avec la distance : on voit le personnage courir dedans. Pas d'asset Blender : l'animation s'adapte à chaque avatar. |

**Budget v3.2** : ≈ 7 000 Parts de décor sur la piste + ≈ 1 100 pour la zone des bases. **À vérifier sur le profil mobile** (vérification manuelle n° 3 du Sprint 2).

---|---|
| **Formes** | Très simples, « low poly » arrondi : peu de faces, gros volumes, silhouette reconnaissable en ombre chinoise. Proportions exagérées (objets plus gros que nature autour de la piste). |
| **Couleurs** | **Saturées et unies**, 2 à 3 couleurs par objet maximum, contraste fort entre objet et fond. Pas de dégradés, pas de textures sur le décor. |
| **Ombrage** | Faces bien visibles (shading à plat ou lissage léger, angle ≤ 30°) : effet « jouet en plastique ». |
| **Animaux** | **Ronds et trapus, tête = la moitié du corps**, grands yeux simples (cercle noir + reflet blanc), joues roses, petites pattes. **Couleurs unies au lieu de la texture laine** : plus lisible de loin et moins cher (pas de texture 1024²). La rareté se voit aux `Accents` (couronne, ailes, aura) et aux effets, comme prévu. |
| **Vie** | Tout bouge un peu : animaux qui rebondissent, pièces qui tournent, sapins qui se balancent légèrement, gros chiffres qui sautent à l'écran. Animations par code (léger). |
| **Retour visuel** | Gros et généreux : éclats colorés, chiffres flottants (« +25 »), flash de la couleur de rareté. |
| **Ciel et lumière** | Ciel bleu vif, lumière forte et franche, peu de brouillard : couleurs propres, ambiance gaie. |
| **Interface** | Gros boutons arrondis, police ronde (FredokaOne), contour sombre épais, icônes plutôt que du texte. Déjà le cas : on garde. |

**Effet sur l'existant** (analysé, rien n'est supprimé) :
- Lot 1 (piste) et lot 4 (décor) : compatibles ; il suffit de **saturer les couleurs** dans Studio et d'ajouter le balancement des sapins. Aucun nouveau modèle.
- Pingouins haute définition (`pingouins.blend`) : **gardés** comme sources. Les versions `_rbx` du lot 2 passent en **couleurs unies** (plus de bake de texture), ce qui simplifie §5.2.
- Interface : déjà dans ce style.

---

## 3. Contraintes techniques Roblox (s'appliquent à tous les assets)

| Sujet | Règle |
|---|---|
| **Unité** | Dans Blender, **1 unité = 1 stud**. À l'import dans Studio, choisir l'unité **Stud** (voir §6). |
| **Orientation** | Avant de l'objet = **-Y Blender** (vue de face de Blender), haut = **+Z Blender**. Avec l'export FBX `Forward = -Z`, `Up = Y`, le -Y Blender devient le -Z Roblox, c'est-à-dire le `LookVector` (vérifié à l'import du lot 1). Pour les objets de piste, « avant » = vers le bas de la pente. |
| **Origine** | **Au centre de la base** (au sol) pour les objets posés ; **au centre** pour la boule et les objets qui tournent. Transformations appliquées (Ctrl+A → All Transforms) avant export. |
| **Triangles** | Limite Roblox : 20 000 triangles par mesh. Nos budgets sont bien plus bas (§4). |
| **Nombre de meshes** | Le moins possible : 1 à 3 MeshParts par modèle. Chaque MeshPart = un appel de dessin de plus. |
| **Matériaux** | 1 matériau Blender = 1 MeshPart à l'import. Les couleurs unies se font **dans Studio** (Color + Material) : pas de texture pour le décor. |
| **Textures** | Uniquement animaux, œufs et effets. **1024 × 1024 max** (512 pour les petits objets), une seule texture regroupée (atlas) par modèle. PNG. |
| **Collisions** | Le visuel **ne sert jamais** de collision précise. Visuel : `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`. Collision : une Part simple invisible (boîte, sphère, cylindre). |
| **Rendu** | `RenderFidelity = Automatic` (niveaux de détail automatiques). `CastShadow = false` sur les petits objets répétés (pièces, cristaux). |
| **Normales** | Shade Auto Smooth (30–40°). Pas de faces inversées, pas de sommets en double (Merge by Distance). |
| **Noms** | `SR_<Catégorie>_<Nom>_<Variante>`, par ex. `SR_Obstacle_IceBlock_A`. Le même nom dans Blender, dans le fichier exporté et dans Studio. |

---

## 4. Catalogue des assets

Priorité : **P0** = nécessaire au prototype jouable, **P1** = boucle de jeu complète (œufs, animaux, base), **P2** = contenu des zones suivantes, **P3** = finitions.
Complexité : ★ simple (< 1 h), ★★ moyen, ★★★ élaboré.

### 4.1 Boules de neige

| | Boule de neige du joueur `SR_Snowball_Base` |
|---|---|
| Utilité | Le personnage principal. C'est l'objet le plus visible du jeu. |
| Priorité | **P0** |
| Style | Boule blanche un peu irrégulière, faite de « mottes » arrondies, avec quelques cristaux bleutés. Elle doit **montrer qu'elle tourne** (bosses visibles), sinon on ne perçoit pas le roulement. |
| Complexité | ★ |
| Contraintes | **Visuel seulement**, soudé (WeldConstraint) sur la sphère physique de diamètre 7 (`SnowballConfig.Diameter`). Le mesh ne doit **pas** dépasser la sphère de plus de 0,3 stud, sinon il traverse visuellement le sol. Massless, sans collision. |
| Dimensions | Diamètre 7 studs (sphère de 1 stud de diamètre dans Blender, mise à l'échelle dans Studio → réutilisable pour toutes les tailles). |
| Triangles | ≤ 1 300 (livré : 1 280 + 72 pour les cristaux) |
| Matériaux | Matériau Roblox **Snow**, couleur `#F4FAFF`. Cristaux : 2ᵉ MeshPart en **Ice** / **Glass** bleu clair. |
| Animations | Aucune (elle roule grâce à la physique). Effets : traînée de poudreuse (ParticleEmitter) selon la vitesse. |

| | Skins de boule (types de neige) `SR_Snowball_<Type>` |
|---|---|
| Utilité | Récompenses de l'amélioration « Types de neige » ; on doit voir sa progression. |
| Priorité | P1 |
| Style | Même forme de base ; ce qui change : matériau, couleur, petits ajouts (cristaux de glace, braises, étoiles…). |
| Complexité | ★ par skin |
| Contraintes | Réutilise le mesh `SR_Snowball_Base` + une « coquille » d'accessoires optionnelle. Les changements se font surtout dans Studio (Material, Color, particules). |
| Dimensions | Identiques à la boule de base. |
| Matériaux | Glace : Ice/Glass. Lave : Basalt + Neon orange. Cosmique : Glass indigo + particules étoiles. |
| Animations | Particules seulement. |

### 4.2 Animaux

Structure commune à **tous** les animaux, pour qu'un même modèle serve à toutes les variantes (décision D7) :

```
SR_Pet_<Espèce>            (Model, PrimaryPart = Root)
├─ Root        Part invisible 1×1×1, ancre de déplacement, CanCollide = false
├─ Body        MeshPart texturé (atlas 1024) — corps, ventre, bec, pattes : ce qui ne change JAMAIS
├─ Accents     MeshPart SANS texture — accessoires de rareté (couronne, cape, cornes…) :
│              c'est LUI que la variante recolore (Argent, Or, Diamant, Arc-en-ciel)
├─ Eyes        MeshPart — yeux brillants (Material SmoothPlastic, jamais recolorés)
└─ Attachments : HeadTop (étiquette nom/rareté), Aura (effets de variante), Ground (ombre)
```

- **Variantes** (Normal / Argent / Or / Diamant / Arc-en-ciel) : **aucun nouveau modèle**. Un module client applique un « profil de variante » : couleur + matériau des `Accents` (Foil argent, Foil or, Glass diamant, couleur animée arc-en-ciel), légère teinte sur `Body` via `SurfaceAppearance.Color`, et particules sur l'attachment `Aura`. → la texture du corps doit être peinte **assez claire** pour accepter une teinte.
- **Raretés** : pour le Glacier, chaque rareté est un pingouin différent (D5). On garde le même squelette de pingouin et la même texture de base partout où c'est possible ; ce sont les `Accents` qui distinguent les raretés.

| | Pingouins du Glacier `SR_Pet_Penguin_<Rareté>` (versions `_rbx`) |
|---|---|
| Utilité | Animaux qui suivent le joueur et produisent des revenus dans la base. |
| Priorité | **P1** (les 6 existent en haute définition ; Peu commun à créer) |
| Style | Celui des pingouins existants : peluche, gros yeux, joues roses, texture laine. |
| Complexité | ★★ par pingouin (optimisation d'un modèle existant) ; ★★★ pour le Peu commun (nouveau). |
| Contraintes | Jusqu'à ~6 animaux équipés par joueur × 20 joueurs = 120 animaux visibles → **budget strict**. 3 MeshParts max. Sans collision. Pas de squelette : animation par code (plus léger). |
| Dimensions | ~3 studs de long, ~2,5 studs de haut (environ la moitié d'un avatar). Les pingouins sources (10 unités) sont réduits ×0,3. |
| Triangles | **3 000 max** (Commun à Rare), **4 500 max** (Épique à Secret) — contre 15 000 à 25 000 aujourd'hui. |
| Matériaux | Body : 1 texture couleur 1024² regroupant les textures A et B actuelles (bake). Accents : couleur unie. Eyes : SmoothPlastic. |
| Animations | Par code (CFrame, client) : rebond en marchant, petit saut à l'arrêt, rotation vers le joueur. Pas d'AnimationController au départ (moins cher, pas d'upload d'animation). |

| | Animaux des autres zones `SR_Pet_<Espèce>` |
|---|---|
| Utilité | Collection, un thème par zone (ex. salamandres du Volcan, fantômes du Cimetière…). |
| Priorité | P2 |
| Style / contraintes / budgets | Identiques aux pingouins : même structure Body/Accents/Eyes, même taille, même budget. **Une espèce par zone, déclinée en 7 raretés par les Accents.** |
| Complexité | ★★★ par espèce, ★ par rareté supplémentaire. |

### 4.3 Œufs

| | Œuf de zone `SR_Egg_<Zone>` |
|---|---|
| Utilité | Stand d'achat dans le hub + animation d'ouverture. |
| Priorité | **P1** |
| Style | Œuf rebondi, coquille épaisse peinte aux couleurs de la zone (Glacier : coquille blanche à taches bleu glacier et petits cristaux), qui tremble avant d'éclore. |
| Complexité | ★ |
| Contraintes | **Un seul mesh d'œuf pour tout le jeu**, recoloré par zone. 2 MeshParts : `Shell` (coquille) et `Deco` (cristaux / braises…, propre à la zone). Pour l'ouverture : 2 demi-coquilles (`ShellTop`, `ShellBottom`) exportées à part. |
| Dimensions | 4 studs de haut sur le stand ; aperçu UI (ViewportFrame) avec le même modèle. |
| Triangles | 800 (coquille) + 300 (déco) |
| Matériaux | Coquille : SmoothPlastic + couleur de zone ; Deco : matériau de zone (Ice, Neon…). Texture 512² optionnelle pour les taches. |
| Animations | Par code (TweenService) : tremblement, gonflement, éclatement des demi-coquilles, flash de la couleur de rareté. |

| | Stand d'œufs `SR_EggStand_<Zone>` |
|---|---|
| Utilité | Point d'interaction (ProximityPrompt) du hub. |
| Priorité | P1 |
| Style | Socle rond en glace + arche avec le nom de la zone. |
| Complexité | ★★ |
| Contraintes | Collision : un cylindre invisible pour le socle. |
| Dimensions | Socle 10 × 10 studs, arche 12 studs de haut. |
| Triangles | 1 500 |
| Matériaux | Ice, Snow, Neon pour l'enseigne. |
| Animations | L'œuf exposé tourne lentement (code). |

### 4.4 Obstacles

Règle commune : **le joueur doit comprendre d'un coup d'œil, à 150 studs/s, que c'est un obstacle**. Silhouette nette, plus sombre que la piste. La collision est une Part simple invisible (déjà en place dans le prototype : `Features/IceBlock`, `Features/Rock`). Le mesh est un habillage soudé dessus.

| | Bloc de glace `SR_Obstacle_IceBlock` |
|---|---|
| Utilité | Obstacle principal du Glacier (remplace le visuel du bloc 8×5×4 du prototype). |
| Priorité | **P0** |
| Style | Bloc facetté, translucide, arêtes un peu biseautées, bleu plus soutenu que la piste, petite couche de neige sur le dessus. |
| Complexité | ★ |
| Contraintes | Collision = la Part boîte existante. Le mesh doit correspondre à la boîte à ±0,3 stud. |
| Dimensions | 8 × 5 × 4 studs |
| Triangles | 200 à 400 |
| Matériaux | Glace : **Glass** ou **Ice**, `#5FB8F0`, transparence 0,1. Neige du dessus : **Snow**. |
| Animations | Aucune. Effet d'éclats (particules) au choc. |

| | Rocher enneigé `SR_Obstacle_Rock` |
|---|---|
| Utilité | 2ᵉ obstacle du Glacier, forme ronde. |
| Priorité | **P0** |
| Style | Rocher arrondi gris-bleu foncé, calotte de neige. |
| Complexité | ★ |
| Contraintes | Collision = sphère existante (8 studs). |
| Dimensions | ~8 studs de diamètre |
| Triangles | 300 à 500 |
| Matériaux | Rocher **Slate** `#4A5A70`, calotte **Snow**. |
| Animations | Aucune. |

| | Obstacles des autres zones (pierre de lave, pierre tombale, souche maudite, astéroïde, colonne brisée) |
|---|---|
| Priorité | P2 |
| Règles | Mêmes tailles de collision que le Glacier (8×5×4 et sphère de 8) pour que la difficulté reste comparable. 300 à 600 triangles chacun. |

### 4.5 Accélérateurs et ralentisseurs

| | Accélérateur `SR_Boost_Pad` |
|---|---|
| Utilité | Zone qui ajoute de la vitesse (prototype : `Features/Boost`, 12 × 26 studs). |
| Priorité | **P0** |
| Style | Plaque plate avec 3 chevrons jaune-or lumineux pointant vers le bas de la piste, cadre arrondi. |
| Complexité | ★ |
| Contraintes | **Très plat** (≤ 0,3 stud) pour ne pas faire sauter la boule. Sans collision : la détection reste la Part plate du prototype. |
| Dimensions | 12 × 26 studs (mis à l'échelle dans Studio : le mesh est modélisé en 1 × 1 × 0,02). |
| Triangles | 100 à 200 |
| Matériaux | Chevrons **Neon** `#FFD23F` ; cadre **SmoothPlastic** blanc. |
| Animations | Défilement des chevrons (Beam ou Texture avec OffsetStudsV animé côté client). |

| | Ralentisseur `SR_Slow_Patch` |
|---|---|
| Utilité | Zone qui freine (prototype : `Features/SlowZone`). |
| Priorité | P0 |
| Style | Flaque de neige fondue brun-violet aux bords arrondis, quelques bulles. |
| Complexité | ★ |
| Contraintes | Plat, sans collision. |
| Dimensions | 24 × 30 studs (modélisé en 1 × 1). |
| Triangles | 100 à 200 |
| Matériaux | **Mud** ou **Sand** `#7A5C7A`. |
| Animations | Petites bulles (particules). |

| | Tremplin `SR_Ramp` |
|---|---|
| Utilité | Saut (prévu dans le concept). |
| Priorité | P2 |
| Contraintes | Collision : WedgePart invisible. Visuel : tremplin de neige tassée. 300 triangles. |

### 4.6 Décorations de zones

| | Kit de décor du Glacier `SR_Deco_Glacier_*` |
|---|---|
| Utilité | Habiller les bords de piste et le hub ; donner l'impression de vitesse (repères qui défilent). |
| Priorité | **P1** (la piste « flotte dans le vide » aujourd'hui) |
| Contenu | Sapin enneigé (3 tailles), cristal de glace (2), bonhomme de neige, congère, falaise de glace modulaire (pour fermer le vide sous la piste), panneau de distance (100 m, 200 m…). |
| Style | Formes rondes, couleurs unies, silhouette lisible de loin. |
| Complexité | ★ par objet, ★★ pour la falaise modulaire. |
| Contraintes | **Aucune collision** (hors de portée de la boule). `CastShadow = false` sur les petits. Placés par un script de construction à partir de la piste (une seule copie du mesh, beaucoup d'instances : Roblox mutualise le mesh). |
| Dimensions | Sapins 12 / 20 / 30 studs de haut ; cristaux 4 à 10 ; falaise par modules de 50 × 40 studs. |
| Triangles | Sapin 200 à 400, cristal 50 à 150, falaise 800 par module. |
| Matériaux | Snow, Ice, Glass, Wood (tronc), SmoothPlastic. Aucune texture. |
| Animations | Aucune (éventuellement des flocons globaux côté client). |

Les autres zones (P2) reprennent la même liste d'objets réinterprétée : arbre / rocher / cristal / falaise modulaire / panneau.

### 4.7 Éléments de base

| | Kit de base `SR_Base_*` |
|---|---|
| Utilité | La base du joueur : terrain, emplacements d'animaux, collecteur de revenus. |
| Priorité | P1 |
| Contenu | Socle de parcelle, igloo (bâtiment principal), niche/coussin d'animal (emplacement), collecteur de flocons (machine qui affiche les revenus), clôture modulaire, panneau du nom du joueur. |
| Style | Village d'igloos douillet : formes en blocs de neige arrondis, fenêtres chaudes (Neon orange). |
| Complexité | ★★ (igloo, collecteur), ★ pour le reste. |
| Contraintes | Collisions simples (boîtes, cylindres). Une base par joueur → budget **≤ 15 000 triangles par base complète**. Les améliorations de base = nouveaux modules qui s'ajoutent, pas un nouveau modèle complet. |
| Dimensions | Parcelle 60 × 60 studs ; igloo 20 studs de diamètre ; emplacement d'animal 5 × 5. |
| Matériaux | Snow, Ice, Wood, Neon. |
| Animations | Collecteur : rotation et pulsation par code ; flocons qui s'accumulent (particules). |

### 4.8 Objets de progression

| | Objets de progression `SR_Prog_*` |
|---|---|
| Utilité | Rendre la progression visible : portails de zone (débloqué / verrouillé), pièces et cristaux à ramasser, coffres de récompense, podium des records, drapeaux de distance. |
| Priorité | P1 (portail du Glacier → Volcan, pièces, drapeau d'arrivée), P2 (coffres, podium). |
| Style | Portail : arche massive de la couleur de la zone de destination, cadenas de glace quand c'est verrouillé. Pièce : flocon doré épais. Cristal : gemme bleue facettée. |
| Complexité | ★★ portail, ★ le reste. |
| Contraintes | Pièces et cristaux : **très nombreux** → ≤ 150 triangles, sans collision, détection par le serveur, pas d'ombre. Portail : collision boîte invisible + zone de détection. |
| Dimensions | Portail 24 studs de haut ; pièce 2 studs ; cristal 1,5 stud ; drapeau d'arrivée = largeur de la piste (44 studs). |
| Matériaux | Foil or (pièce), Glass bleu (cristal), Neon (inscriptions du portail). |
| Animations | Pièces et cristaux : rotation + flottement par code, côté client. Portail : surface ondulante (ForceField + texture qui défile). |

---

## 5. Ordre de production

| Lot | Contenu | Priorité | État |
|---|---|---|---|
| **Lot 1 — Kit piste Glacier** | Boule, bloc de glace, rocher, accélérateur, ralentisseur | P0 | **Intégré et testé** (place v11) : importé, rangé, piste habillée, boule habillée. Voir §7. |
| Lot 2 — Pingouins `_rbx` | 6 pingouins optimisés (structure Body/Accents/Eyes) + Peu commun, **en style briques (v3, §2.1)** | P1 | À faire |
| Lot 3 — Œuf + stand | Œuf unique recolorable, demi-coquilles, stand | P1 | À faire |
| Lot 4 — Décor Glacier | Sapins, cristaux, bonshommes de neige, panneaux (falaise remplacée par le Terrain) | P1 | Fait (Sprint 2) : `assets/blender/glacier_decor/`, `ServerStorage.Assets.Decor` |
| Lot 5 — Base | Parcelle, igloo, emplacements, collecteur | P1 | À faire |
| Lot 6 — Progression | Portail, pièce, cristal, drapeau | P1 | À faire |
| Lot 7+ | Zones suivantes (une zone = obstacles + décor + espèce animale + œuf recoloré) | P2 | — |

### 5.2 Optimisation des pingouins existants (lot 2)

Pour chaque pingouin, dans une **copie** du fichier (`pingouins_rbx.blend`), sans toucher à `pingouins.blend` :
1. Joindre les meshes en 3 groupes : `Body` (corps, ventre, bec, pattes, joues), `Accents` (couronne, cape, cornes, écharpe…), `Eyes` (yeux, pupilles, reflets).
2. Décimer `Body` jusqu'au budget (modificateur Decimate, puis vérifier visuellement la silhouette).
3. Recréer des UV propres et **baker** les textures A + B sur une seule texture 1024².
4. Réduire à ~3 unités de long, origine au sol sous le centre, face vers -Y.
5. Exporter en FBX (§6.1) → `pingouins/rbx/SR_Pet_Penguin_<Rareté>.fbx`.

---

## 6. Pipeline : de Blender à Roblox Studio

### 6.1 Exporter depuis Blender
1. Vérifier : transformations appliquées, origine correcte, normales propres, nom `SR_...`.
2. Fichier → Exporter → **FBX (.fbx)** :
   - *Limit to* : **Selected Objects**
   - *Object Types* : **Mesh** (+ Armature seulement si l'asset en a une)
   - *Apply Scalings* : **FBX All** ; *Forward* : **-Z Forward** ; *Up* : **Y Up**
   - *Apply Unit* : coché ; *Apply Transform* : coché
   - *Geometry* : *Smoothing* = **Face** ; *Apply Modifiers* coché
   - *Path Mode* : **Copy** + bouton **Embed Textures** (seulement pour les assets texturés)
3. Enregistrer dans le dossier de l'asset (`assets/blender/<lot>/export/`).

Le script `assets/blender/tools/export_roblox.py` fait tout ça pour les objets sélectionnés (voir §7).

### 6.2 Importer dans Roblox Studio (étapes manuelles)
1. Onglet **Accueil → Importer** → choisir un ou plusieurs `.fbx`. Ils arrivent dans le panneau **« Importer une file d'attente »** avec l'état « en attente » (horloge).
2. **Double-cliquer** sur une ligne pour ouvrir **« Aperçu de l'import »**. Vérifier :
   - *Géométrie du fichier → Unité d'échelle* : **Stud**, *Facteur d'échelle* : 1 (réglages par défaut constatés) ;
   - *Dimensions du fichier* : celles attendues (bloc de glace : 8,07 × 5,02 × 4,15) ;
   - *Ajouter à Workspace* : coché ; *Définir le pivot à l'origine de la scène* : coché.
3. Cliquer **Importer** dans cet aperçu (le bouton « Importer » du panneau seul n'a rien lancé lors du lot 1). La ligne passe en coche verte et le Model arrive dans le Workspace.
4. Le ranger : `ReplicatedStorage/Assets/<Catégorie>/` si le client en a besoin (animaux, œufs, boule, effets), sinon `ServerStorage/Assets/<Catégorie>/` (décor posé par le serveur).
5. Régler les propriétés selon le §3 (collisions, Massless, RenderFidelity, Material, Color).
6. Le brancher dans le jeu : remplacer le visuel de la Part correspondante (voir les instructions de chaque lot). **Ne jamais supprimer la Part de collision.**

### 6.3 Vérifier
- En jeu : l'asset est à la bonne taille, aucune erreur dans la fenêtre Sortie.
- Statistiques (Ctrl+F7 / Shift+F5) : triangles et appels de dessin raisonnables.
- Sur mobile (émulateur de Studio) : pas de baisse de fluidité.

---

## 7. Livraison du lot 1 — Kit piste Glacier

Fichiers : `assets/blender/glacier_kit/glacier_kit.blend` (source) et `assets/blender/glacier_kit/export/*.fbx`.

État (2026-12-03, place v11) : les 5 modèles sont importés ; `SR_Snowball` est dans `ReplicatedStorage.Assets.Snowballs`, les 4 autres dans `ServerStorage.Assets.Track`. Les 36 éléments de la piste Glacier sont habillés (`Visual`). `SnowballService` soude le mesh sur la sphère physique. `SnowballController` estompe localement le mesh d'un obstacle brisé et le restaure en fin de course. Course complète testée sans erreur de script.
Le détail des objets livrés et la procédure d'intégration sont dans `assets/blender/glacier_kit/README.md`.
