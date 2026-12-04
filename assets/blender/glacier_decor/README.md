# Lot 4 — Décor du Glacier

Style et règles : [docs/ASSETS.md](../../../docs/ASSETS.md) §4.6. Aperçu : `preview_glacier_decor.png`.
Sources : `glacier_decor.blend` (régénérable avec `build_glacier_decor.py`). Export : `../tools/export_roblox.py`.

| Modèle | Fichier `.fbx` | MeshParts | Triangles | Taille (studs) | Utilisation |
|---|---|---|---|---|---|
| Sapin | `export/SR_Deco_Tree.fbx` | `_Trunk` (Wood), `_Leaves` (SmoothPlastic vert), `_Snow` (Snow) | 28 + 144 + 144 | 20 de haut | mis à l'échelle 12 / 20 / 30 |
| Cristal | `export/SR_Deco_Crystal.fbx` | `SR_Deco_Crystal` (Glass) | 130 | 8 de haut | mis à l'échelle 4 à 10 |
| Bonhomme de neige | `export/SR_Deco_Snowman.fbx` | `_Body` (Snow), `_Accent` (orange), `_Coal` (noir) | 240 + 148 + 100 | 9 de haut | regarde la piste |
| Panneau de distance | `export/SR_Deco_Sign.fbx` | `_Posts` (Wood), `_Board` (SmoothPlastic bleu), `_Snow` (Snow) | 56 + 60 + 60 | 10 × 16 | texte ajouté par SurfaceGui sur `_Board` (face avant) |

**Falaise de glace modulaire : remplacée par le Terrain** (`Builders/TrackDecorBuilder.BuildTerrain`) :
le relief épouse la pente de la piste, ferme tout le vide et coûte moins cher sur mobile que des centaines de modules.

## Importer dans Roblox Studio
1. **Accueil → Importer**, sélectionner les 4 fichiers de `export/`.
2. Dans la file d'attente, **double-cliquer chaque ligne** → *Aperçu de l'import* : unité **Stud** → **Importer**
   (le bouton « Importer » de la file d'attente ne fait rien ; procédure constatée au lot 1, docs/ASSETS.md §6.2).
3. Ranger les 4 modèles dans **ServerStorage › Assets › Decor** (créer `Decor`).
4. Régler Material / Color (couleurs saturées du style v2, docs/ASSETS.md §2.1) :

| MeshPart | Material | Color | Autre |
|---|---|---|---|
| `SR_Deco_Tree_Trunk`, `SR_Deco_Sign_Posts` | Wood | 150, 92, 52 | |
| `SR_Deco_Tree_Leaves` | SmoothPlastic | 46, 170, 98 | |
| `*_Snow`, `SR_Deco_Snowman_Body` | Snow | 244, 250, 255 | |
| `SR_Deco_Crystal` | Glass | 70, 190, 255 | Transparency 0,2 |
| `SR_Deco_Snowman_Accent` | SmoothPlastic | 255, 120, 30 | |
| `SR_Deco_Snowman_Coal` | SmoothPlastic | 40, 44, 52 | |
| `SR_Deco_Sign_Board` | SmoothPlastic | 35, 130, 255 | |

5. Placement automatique (mode Édition) :
   `require(game.ServerScriptService.Server.Builders.TrackDecorBuilder).BuildProps(workspace.Tracks.Glacier)`
   → `Workspace.Decor.Glacier` (remplacé à chaque appel, même graine = même décor).
