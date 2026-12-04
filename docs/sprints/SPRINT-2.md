# Sprint 2 — Gameplay principal : compte rendu

**Date** : 2026-12-03 · **Place** : 73554632709592, version **37** (Team Create) · **Statut** : **validé le 2026-12-03** (« PARFAIT … commence le sprint 3 »). Les 3 vérifications manuelles restent à faire.

## Objectif
La boule se contrôle bien sur PC, mobile et manette ; aucune course ne casse (chute, blocage, traversée) ;
la piste ne flotte plus dans le vide.

## Ce qui a été fait

| # | Tâche | Résultat |
|---|---|---|
| 1 | **Contrôles tactiles** (`InputController`) | Glisser pour diriger : le point de départ suit le doigt pour qu'un changement de sens réagisse tout de suite (zone morte et course réglées dans `RunConfig.Controls`). Un appui qui ne touche pas l'interface déclenche l'action principale (lancer). `ResetTouch()` quand les boutons de direction se cachent ou que la fenêtre perd le focus. |
| 2 | **Manette** | Stick gauche avec zone morte (`Controls.StickDeadzone`), boutons A/X. `RunController` affiche les bonnes touches selon l'appareil (`UserInputService.PreferredInput`) : clavier, manette ou tactile. |
| 3 | **Interface adaptée à l'écran** | `UIScale` sur le bouton Jouer, les infos de course, la jauge, les résultats (référence 720 px de haut, minimum ×0,6). |
| 4 | **Caméra** (`CameraController`) | Rayon anti-collision (murs, Terrain) : la caméra se rapproche tout de suite puis revient en douceur (`Camera.CollisionReturn`, `CollisionPadding`, `MinDistance`). Ignore les boules, personnages et obstacles. |
| 5 | **Effet de bris diffusé** | `ObstacleService` envoie `ObstacleHit` (obstacle, userId) à tous les joueurs ; nouveau `EffectsController` : éclats + nuage, couleur de l'obstacle, ignoré au-delà de 400 studs ; le joueur qui casse voit l'effet tout de suite (local), les autres via le serveur. |
| 6 | **Contrôle serveur après un choc** (`RunSessionService`) | Après chaque obstacle touché, le serveur vérifie 0,3 s plus tard que la vitesse a bien baissé (tolérance ×1,15 + 25 studs/s), seulement si la boule est vraiment passée à travers (distance mini ≤ ½ rayon, mesurée à chaque image). 3 infractions → course annulée « Vitesse anormale ». Sortie de piste (> demi-largeur + 12) → « Sortie de piste ». |
| 7 | **Terrain sous la piste** (`Builders/TrackDecorBuilder.BuildTerrain`) | Relief calculé à partir de l'axe de la piste : crête enneigée sous la piste (3 studs sous le sol), vallée, sommets au loin, sommet derrière le départ, colline après l'arrivée, glace sur les pentes raides. Construit en 15 s, enregistré dans la place. |
| 8 | **Décor lot 4** (`BuildProps`) | 4 modèles Blender (`assets/blender/glacier_decor/`) dans `ServerStorage.Assets.Decor`. Placement automatique (graine fixe) : **120 sapins, 31 cristaux, 2 bonshommes de neige, 8 panneaux** (100 m à 600 m + 2 « ARRIVÉE »), sans collision, dans `Workspace.Decor.Glacier`. 0,12 s. |
| 9 | **ConfigCheck** | Nouveaux contrôles : valeurs `Hit*`, `Controls`, `UiMinScale`, caméra, `OffTrackMargin`. |
| 10 | **`studio-export/`** | 30 scripts (nouveaux : `Builders/TrackDecorBuilder`, `Controllers/EffectsController`). |
| 11 | **Correction : zigzag** | Signalé par toi : en alternant gauche/droite, la boule ne s'arrêtait plus (la direction ajoutait 120 studs/s² contre 18 de résistance de la neige). Client : la direction oriente la vitesse sans en ajouter, braquage limité à basse vitesse (`SteerTurnRate`). Serveur : arrêt si moins de 12 studs gagnés en 3 s (`StallProgress`, `StallTime`), ce qui bloque aussi la triche. |
| 12 | **Style briques** | Tout le Glacier en briques (docs/ASSETS.md §2.1) : décor (1 254 Parts), obstacles et zones, sol et murs, relief en terrasses, boule. Rien de supprimé sans moyen de retour. Course test : 167 m, aucune erreur (la physique ne change pas). |
| 13 | **Murs hauts + Pères Noël** | Demandé à la validation : murs 10 → 24 studs (couloir simple), panneaux et 5 Pères Noël en briques debout sur les murs. Course test sans erreur, place v28. |
| 14 | **Canyon en blocs + détails** | Sur capture de référence : canyon de colonnes en blocs coiffées de neige, sol en damier, boule ronde, arbres cubes, stalactites, cailloux, sucres d'orge, cadeaux, neige qui tombe. ≈ 6 500 Parts de décor (à vérifier sur mobile). Course test sans erreur, place v31. |
| 15 | **Piste plus large + gradins + tenons** | Piste 44 → 60 studs ; canyon en 3 gradins (mur bas, puis plus larges et plus hauts) ; tenons Lego sur murs et sol ; Terrain et objets hors du canyon retirés (invisibles depuis la piste). Détail : ASSETS.md §2.1 v3.2. Place v34. |
| 16 | **Zone des 4 bases = début de la course** | `Builders/BaseBuilder` (nouveau) : zone de neige derrière la plateforme de départ, 4 parcelles « BASE 1–4 » (visuel seulement : attribution, animaux et revenus au Sprint 6). Le joueur apparaît dans la zone (SpawnLocation déplacée = hub) et **marche sur la plaque « COURSE »** pour lancer sa course : le serveur vérifie la position (`RunConfig.StartPad`, `StartPadCheck`), le bouton Jouer est caché et la touche E ne lance plus. Barrière invisible `HubGate` (groupe de collision, cf. `SnowballService`) : les personnages ne descendent pas la piste, les boules passent. Place v36. |
| 17 | **Jeu en anglais + apparition dans sa base** | Tous les textes vus par le joueur passent en anglais (interface, grades PERFECT/GOOD/WEAK, raisons de fin, messages d'expulsion, panneaux FINISH / START / PLAY) ; les raisons de fin restent des identifiants internes, traduits par `RunController`. Bouton Jouer **supprimé** (instance et code). Nouveau `Services/Base/BaseService` : chaque joueur reçoit la 1re base libre (attribut `Owner`, panneau = son nom), apparaît et revient après chaque course devant sa cabane (`SpawnPoint`). SpawnLocation rendue invisible (repli au-delà de 4 joueurs). Corrections : poteaux du panneau derrière le texte ; parois superposées qui scintillaient au départ ; vide entre la zone et la plateforme ; damier sur la plateforme. Place v37. |

### Décision : Terrain au lieu de la falaise modulaire
Le plan prévoyait une falaise de glace en modules. Le Terrain la remplace : il épouse la pente de la piste,
ferme tout le vide sans trou et coûte moins cher sur mobile que des centaines de MeshParts.
Mémoire mesurée : TerrainVoxels 29 Mo, GraphicsTerrain 70 Mo.

## Tests (playtest Studio)

| Critère | Résultat |
|---|---|
| 10 courses d'affilée sans erreur | OK : 10 / 10, aucune erreur en console. |
| Aucune traversée à 180 studs/s | OK : boule forcée à 180 studs/s jusqu'à l'arrivée. Écart latéral max 19,5 (murs à 22), jamais sous le sol ; 8 chocs comptés par le serveur pour 3 traversées franches ; course finie à la ligne d'arrivée. |
| Contrôle serveur anti-triche | OK : vitesse remise de force après des chocs → 3 infractions détectées, course annulée « Vitesse anormale ». Aucun faux positif sur les courses normales. |
| Manette (boutons) | OK via touches simulées : A et X pilotent tout le parcours Résultats → Hub → Jouer → Lancement. |
| Caméra contre un mur | OK : mur de test placé derrière la boule → caméra à 10 studs devant le mur, puis retour en douceur. |
| Terrain jamais sur la piste | OK : vérification des voxels + 3 945 rayons le long de la piste, aucun Terrain au-dessus du sol. |
| Décor | OK (captures) : sapins et cristaux posés sur le Terrain, panneaux lisibles et tournés vers les joueurs qui arrivent, aucun objet dans la piste (distance mini 34 studs de l'axe, murs à 24). |
| Zigzag (correction) | Avant : course toujours en cours après 25 s de zigzag (≈ 290 m, vitesse 4,7 juste au-dessus du seuil). Après : arrêt à 133 m pendant le zigzag ; course droite inchangée (167 m) ; la direction dévie toujours la boule (x de −16 à +13). |
| Course avec le décor | OK : 168 m, 1 obstacle touché, arrêt normal ; démarrage `8 services`, `6 contrôleurs, 0 en échec`. |
| Piste élargie (v3.2) | OK : 31 320 rayons, aucun Terrain au-dessus du sol (une bosse de 0,8 stud trouvée puis creusée). Forcée à 180 studs/s en zigzag : écart latéral max 24,6 (murs à 30), aucune sortie ; l'anti-triche annule bien la course (3 chocs sans ralentissement). Courses normales : 142 m puis 70 m (« Arrêt » après un obstacle), aucune erreur. |
| Base + anglais (v37) | OK : apparition dans la base 1 (panneau = nom du joueur), plaque PLAY → course (168 m, « Launch: GOOD … Stopped »), BACK TO BASE → retour dans la base, réapparition (`LoadCharacter`) dans la base ; `9 services`, aucune erreur. |
| Zone des bases | OK : apparition dans la zone, marche jusqu'à la plaque → `Launching`, course normale, retour au hub dans la zone, bouton Jouer absent. Personnage poussé vers la piste à côté de la plaque : arrêté par `HubGate` (z −1267). |

## Vérifications manuelles à faire (impossibles avec mes outils)
Les outils MCP simulent des touches, pas les sticks, la croix directionnelle ni le toucher.

1. **Tactile** : Studio → onglet *Test* → *Appareil* → choisir un téléphone, lancer le test. Appuyer sur Jouer, toucher l'écran pour lancer, glisser à gauche / droite : la boule doit tourner, et réagir tout de suite quand on change de sens.
2. **Stick et croix de la manette** (si tu as une manette) : le stick gauche dirige, de petits mouvements ne font rien (zone morte).
3. **Fluidité sur profil mobile** : même émulateur, `Ctrl+Maj+F1` pour afficher les images/s pendant une course. Ma mesure à 15 images/s n'est pas valable : Studio était en arrière-plan pendant la mesure.

## Points d'attention
- **Toutes les courses s'arrêtent vers 163–168 m**, à la première zone lente. C'est de l'équilibrage, prévu aux Sprints 3–4 (Leg Power, améliorations).
- Dans les tests automatiques, **la première touche envoyée après le démarrage est parfois perdue** : envoyer une touche sans effet d'abord. N'affecte pas les vrais joueurs.
- `require` d'un module depuis la barre de commande ou MCP **garde une ancienne copie en cache** : après modification de `TrackDecorBuilder`, le lancer depuis une copie fraîche (`:Clone()`) ou redémarrer Studio.
- Import FBX : le bouton « Importer » de la file d'attente ne fait rien ; double-cliquer chaque ligne puis *Importer* dans l'aperçu (cliquer deux fois : le premier clic active la fenêtre).

## Prochain sprint
Sprint 3 — Lancement : voir [SPRINT-3.md](SPRINT-3.md).
