# Lancement « premium » — audit et plan de production

**Date** : 2026-12-03 · **Statut** : plan à valider, aucun code écrit pour ce chantier.
Demande : jauge, boule de neige, animations, caméra, effets et sons du lancement au niveau « premium », en 5 phases.

---

## 1. Audit du système actuel

### 1.1 Ce qui existe (place v41, Sprint 3 validé)

| Partie | Où | Ce que ça fait | Verdict |
|---|---|---|---|
| Décision du lancement | `Services/Gameplay/LaunchService`, `Modules/Formulas`, `Config/LaunchConfig` | Le serveur fixe l'heure de départ de la jauge, le client envoie `LaunchPress` **sans valeur**, le serveur calcule la position avec **son** horloge (latence compensée, plafond 0,15 s). Un seul appui ; les autres sont ignorés et comptés. Grades WEAK / GOOD / PERFECT, multiplicateurs côté serveur. | **On garde tel quel.** Déjà conforme à « serveur autoritaire, pas de timing exploitable ». |
| Déroulé | `Services/Gameplay/RunSessionService` | États `Hub → Preparing (2,6 s) → Launching → Running → …`, remote `RunState` avec les données (StartTime, Period, Grade, Multipliers, Speed). La boule est lancée **à l'instant de l'appui**. | On garde, avec un ajout : un **délai de lâcher** (le temps de la poussée) entre l'appui et le départ de la boule. |
| Jauge | `RunController.buildGaugeZones / setGaugeFill / showLaunchFeedback`, ScreenGui `LaunchGauge` | Barre horizontale, `UIGradient` rouge → vert, cache sombre, aiguille, repères. Réaction au résultat : le texte saute, flash, vibration. | **À refaire** (phase 1) : style « premium » à définir à partir de ta vidéo de référence. |
| Boule visible | `SnowballVisualController` (client) | Coque `Part` forme Ball, matériau `Snow`, rétrécit et devient translucide ; la boule physique (7 studs) est invisible dessous. | **À refaire** : mesh Blender + `SurfaceAppearance` (phase 2). La logique de taille et de transparence se garde. |
| Animation du personnage | `SnowballVisualController` | Copie locale de l'avatar animée **par code** (`Motor6D.Transform`, R15 + R6) : pousse la boule, saute dedans, court dedans. | **À remplacer** par des animations Blender (phase 3). Le code procédural reste en secours pour R6. |
| Caméra | `CameraController` | Suit la boule, anti-collision, champ de vision selon la vitesse. Pas de cadrage pendant la préparation. | À compléter : cadrage cinématique + secousse (phase 4). |
| Effets | `EffectsController` | Bris d'obstacle, neige qui tombe. Rien au lancement. | À compléter (phase 4). |
| Sons | — | **Aucun son dans le jeu.** | À créer (phase 4). |
| Avatars | Paramètres du jeu | Le code gère R15 et R6. Le type d'avatar imposé par les paramètres du jeu n'est pas vérifié. | **À décider** : imposer R15 (voir §6). |
| Direction artistique | D8, `docs/ASSETS.md §2.1` | Monde en **briques / jouet** (tenons Lego, couleurs unies). | **Conflit possible** avec une boule « PBR réaliste » (voir §6). |

### 1.2 Ce qui se réutilise
- Toute la partie serveur (LaunchService, Formulas, LaunchConfig, remotes) : aucune refonte, seulement des réglages (délai de lâcher, éventuellement position de la zone PERFECT).
- Les données envoyées au client (`Multipliers`, `Grade`, `Speed`) : elles suffisent pour l'affichage.
- Le principe « tout est visuel et local » de `SnowballVisualController` (copie de l'avatar, groupe de collision `Snowballs`, coque plus grosse que la boule physique).
- Les vibrations (`HapticEffect`) et l'adaptation à l'écran (`UIScale`).

### 1.3 Ce qui doit être refait
- La jauge (visuel complet), la boule visible (asset), les animations (assets + lecture synchronisée), la caméra de préparation, les effets et les sons du lancement.

---

## 2. Outils : évaluation

| Outil | Rôle | Coût | Compatibilité / risque | Avis |
|---|---|---|---|---|
| **Blender** (déjà installé, avec MCP) | Boule, textures, animations | Gratuit | Je peux le piloter directement. | **Indispensable** |
| **Import d'animation FBX de Studio** (Animation Clip Editor, réglage de type de rig R15) | Faire entrer les animations Blender dans Studio | Gratuit, officiel | Problème connu : si l'orientation au repos du rig Blender ne correspond pas à celle de Roblox, l'animation est déformée. Sans plugin tiers. | **Voie recommandée**, après un test d'une animation courte (étape 0 de la phase 3) |
| **Blender rig exporter / animation importer** (plugin Studio + add-on Blender, fork « Cautioned » pour Blender 4+) | Exporter le vrai rig R15 vers Blender et réimporter l'animation | Gratuit, communautaire | Très utilisé depuis des années, mais maintenu par la communauté (fork). | **Plan B** si l'import FBX officiel déforme les animations |
| **RBXMonkey** | Import/export Roblox dans Blender | ? | Je n'ai trouvé **aucune page qui décrit ce qu'il fait** (seulement un avis sur le site des extensions Blender). Compatibilité non vérifiable. | **Ne pas installer pour l'instant** ; à réévaluer si on trouve sa documentation |
| **Moon Animator 2** (plugin Studio) | Animer dans Studio (rigs, objets, caméra, interface) | Payant (≈ 30 $ d'après une seule source, non confirmé) | Bon pour les cinématiques de caméra et les retouches. | **Optionnel** ; pas nécessaire si Blender suffit |
| **IKControl** (fonction Roblox) | Garder les mains collées à la boule quelle que soit la taille de l'avatar | Gratuit | Intégré au moteur. | **À utiliser** (contact des mains) |
| **Material Maker** | Textures procédurales sans raccord | Gratuit | Exporte des PNG classiques. | Optionnel : Blender suffit pour la neige |
| **Adobe Substance** | Textures PBR | Payant (abonnement) | Excellent mais surdimensionné pour une boule de neige. | **Non** |
| **Outils IA de Studio** (`generate_mesh`, `generate_material`, `generate_texture`, `generate_animation`, accessibles par MCP) | Brouillons rapides | Inclus | Qualité inconnue ; on ne contrôle ni la topologie ni les raccords. | **Optionnel** : à tester pour des variantes, pas pour l'asset final |
| **Autre MCP de génération d'assets déjà connecté** (modèles 3D, animation, effets sonores) | Brouillons, sons | Inconnu | Licence et coût à lire avant tout usage. | **À évaluer** avant usage, surtout pour les sons |
| **Audacity** | Couper et normaliser les sons | Gratuit | — | Optionnel |
| **Sons de la boutique Roblox (Creator Store)** | Sons du lancement | Gratuit, droits réglés pour Roblox | Choix limité mais sans risque de licence. | **Recommandé** en premier |

**À installer** : rien d'obligatoire au départ. Seulement si le test d'import FBX échoue : le plugin « Blender rig exporter / animation importer » (fork Cautioned).
**Rien qui dépende de Rojo ou VS Code.**

---

## 3. Assets à créer dans Blender

Dossiers : sources dans `assets/blender/launch/` (`.blend`), exports dans `assets/blender/launch/export/` (FBX, PNG). Noms Roblox : préfixe `SR_`.

| Asset | Détail | Contraintes |
|---|---|---|
| `SR_Snowball_Premium` (MeshPart) | Icosphère subdivisée, bosses légères par bruit (pas de motif répété), environ 2 000 triangles. Cuisson des textures depuis une version très détaillée vers la version légère. | Pas de raccord visible : bruit 3D cuit, coutures UV cachées dans les creux. Rendu correct de 2 à 15 studs (la boule grossit puis rétrécit). |
| Textures de la boule | Couleur (blanc légèrement bleuté dans les creux, ombrage cuit), normales (format OpenGL, faible contraste), rugosité (proche du mat). 1024 px. | Roblox n'accepte que les normales en espace tangent OpenGL. Vérifier le rendu en qualité graphique basse. |
| `SR_SnowPile` | Petit tas de neige au sol où le personnage ramasse la neige (étapes A–B). | Même matériau que la boule. |
| Textures de particules | Planches d'images (2×2 ou 4×4) : bouffée de neige, éclats, poudre. Rendues dans Blender. | Petites (256–512 px), transparence propre. |

---

## 4. Animations à créer (rig R15)

Une animation par étape, enchaînées par le code, avec des **repères nommés** (marqueurs) pour synchroniser la boule, les effets et les sons.

| Animation | Étapes de ta liste | Durée visée | Marqueurs |
|---|---|---|---|
| `SR_Anim_Gather` | A–B : se prépare, s'accroupit, ramasse la neige | ≈ 1,0 s | `Scoop` (bouffée de neige) |
| `SR_Anim_Build` | C : façonne et roule la boule qui grossit | ≈ 1,4 s | `Grow1…GrowN` (taille de la boule) |
| `SR_Anim_Ready` | D–E : ajuste ses appuis, puis attend en boucle pendant la jauge (respiration, poids sur la jambe arrière) | 0,6 s + boucle | — |
| `SR_Anim_Push` | F–I : prise d'élan, poussée puissante, transfert du poids, mains sur la boule, lâcher | ≈ 0,5 s | `Contact`, `Release` |
| `SR_Anim_Recover` | J : se rétablit | ≈ 0,6 s | — |
| Variantes de poussée | WEAK (glissade, poussée molle), PERFECT (plus d'élan) | — | mêmes marqueurs |
| `SR_Anim_Run` (optionnel) | Course dans la boule | boucle | La vitesse de lecture suit la vitesse de la boule (comme aujourd'hui) |

Qualité visée : anticipation marquée, transfert de poids clair, pas de glissement des pieds, pas de mains qui flottent (IKControl pour coller les mains à la surface), transitions sans à-coup (fondus courts entre animations).

**Point important** : une animation doit être **publiée sur Roblox** par le propriétaire du jeu (toi ou ton groupe) pour être jouée en jeu. C'est une étape que tu fais toi-même dans l'éditeur d'animation ; je te guide.

---

## 5. Ce qui se programme dans Studio

| Module | Rôle |
|---|---|
| `LaunchConfig` (+ réglages) | Délai de lâcher (`ReleaseDelay` ≈ durée jusqu'au marqueur `Release`), éventuellement position de la zone PERFECT. Le grade reste décidé à l'instant de l'appui. |
| `RunSessionService` | Attendre `ReleaseDelay` entre l'appui et le départ de la boule ; `PrepareTime` = durée réelle des animations. |
| Nouveau `Controllers/LaunchGaugeController` | Jauge premium : un seul `UIGradient` continu, `UIStroke` épais et sombre, coins arrondis, indicateur blanc fluide, zone PERFECT lisible, animation de résultat. Sortie de la jauge de `RunController` (qui devient plus léger). |
| Nouveau `Controllers/LaunchSequenceController` | Chef d'orchestre visuel : lit les animations sur la copie de l'avatar, fait grossir la boule selon les marqueurs, lance effets, sons, caméra. Joue la poussée **dès l'appui** (pour la réactivité), le serveur garde la décision. |
| `SnowballVisualController` | Remplace la coque `Part` par `SR_Snowball_Premium` ; garde rétrécissement et transparence ; laisse l'animation au contrôleur de séquence. |
| `CameraController` | Cadrage de trois quarts pendant la préparation, léger rapprochement pendant la jauge, petite secousse à la poussée, transition douce vers la caméra de course. |
| `EffectsController` | Bouffées de neige (ramassage, compression, lâcher), traînée au départ. Peu de particules (mobile). |
| Nouveau `Config/LaunchFxConfig` | Identifiants des animations et des sons, volumes, intensité de la secousse : un seul endroit à modifier. |

Synchronisation : le serveur envoie l'heure de départ de la jauge (déjà fait) ; le client enchaîne les animations sur la **même horloge** (`GetServerTimeNow`) ; la boule part quand le serveur la libère, après `ReleaseDelay`. Aucun résultat ne dépend du client.

---

## 6. Décisions

### Prises le 2026-12-04
1. **Jauge horizontale** (dégradé vert → jaune → orange/rouge, indicateur blanc qui se déplace de gauche à droite).
2. **Le personnage saute dans la boule** après la poussée, comme aujourd'hui : la séquence devient poussée → lâcher → rétablissement → saut dans la boule → course dedans.
3. **Boule texturée, et translucide pendant la course** (« sûrement invisible ») : la coque garde une vraie texture de neige mais devient de plus en plus transparente, pour qu'on voie le personnage courir dedans. La boule physique reste invisible.
   **Référence visuelle** : [references/snowball-premium-ref.webp](references/snowball-premium-ref.webp) : neige stylisée douce (pas photo-réaliste), ombres bleutées dans les creux, grosses bosses arrondies, grain fin qui brille, petits paquets de neige et éclats autour de la boule.
4. **Ensuite** : retravailler les textures du jeu en général (chantier séparé, après le lancement).

### Encore ouvertes
- **Position de la zone PERFECT** sur la jauge horizontale (au bout à droite, ou au centre ?). Par défaut : à droite, là où le dégradé est orange/rouge.
- **Avatars R15 seulement** : les animations Blender sont faites pour R15. Je propose d'imposer R15 dans les paramètres du jeu (Avatar → R15) ; sinon R6 garde l'animation actuelle par code.
- **Transparence pendant la jauge** : la boule reste opaque pendant la construction et la jauge (pour bien voir la texture), et ne devient translucide qu'une fois le personnage dedans.

---

## 7. Phases, dépendances et critères de validation

```
Phase 1 Jauge ──────────────────────────────┐
Phase 2 Boule (mesh + textures) ──┐         │
                                  ├─ Phase 3 Animations (taille de la boule connue)
Test d'import FBX (étape 0) ──────┘         │
                                            └─ Phase 4 Caméra / effets / sons (calés sur les marqueurs)
                                                 └─ Phase 5 Intégration + contrôle qualité
```
Les phases 1 et 2 sont indépendantes. La phase 3 dépend de la taille finale de la boule et du test d'import. La phase 4 dépend des marqueurs de la phase 3.

| Phase | Validation (rien n'est déclaré fini avant) |
|---|---|
| 1 Jauge | Captures en 3 tailles d'écran (téléphone, tablette, 1080p) ; dégradé continu ; zone PERFECT lisible ; résultat animé ; le grade affiché = celui du serveur (tests WEAK/GOOD/PERFECT comme au Sprint 3). |
| 2 Boule | Captures de 2 à 15 studs, en qualité graphique basse et haute ; pas de raccord, pas de reflets plastiques ; mémoire des textures mesurée. |
| 3 Animations | Vidéo de la séquence complète ; pas de mains qui flottent ou traversent ; 2 tailles d'avatar ; pas d'à-coup entre animations. Étape 0 : une animation de test de 1 s importée et jouée correctement. |
| 4 Caméra / effets / sons | Vidéo ; secousse discrète ; nombre de particules limité ; volumes équilibrés. |
| 5 Intégration | 10 lancements de suite sans erreur ; latence simulée (réglage réseau de Studio) : la poussée reste synchronisée ; test à 2 joueurs (chacun voit l'autre) ; images/s sur le profil mobile ; tests anti-triche du Sprint 3 rejoués. |

## 8. Intégration avec notre façon de travailler
- **Blender** : je modélise, texture et anime via le MCP Blender ; sources `.blend` dans `assets/blender/launch/`.
- **Import dans Studio** : mesh et textures par l'importateur 3D (étape manuelle, je te guide) ; animations par l'éditeur d'animation → *Importer depuis FBX* → **publication par toi** ; les identifiants vont dans `LaunchFxConfig`.
- **Scripts** : modifiés dans Studio (source de vérité), exportés dans `studio-export/`, compte rendu dans `docs/sprints/`.
- **Versions** : GitHub Desktop (commit quand tu le demandes) ; les `.blend` et PNG sont versionnés, pas les gros rendus vidéo.
