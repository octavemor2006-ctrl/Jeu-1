# Lot 1 — Kit piste Glacier

Style et règles : [docs/ASSETS.md](../../../docs/ASSETS.md). Aperçu : `preview_glacier_kit.png`.

| Fichier | Fichier `.fbx` | Objets → MeshParts | Triangles | Taille (studs) | Origine |
|---|---|---|---|---|---|
| Boule de neige | `export/SR_Snowball.fbx` | `SR_Snowball_Base` (Snow), `SR_Snowball_Crystals` (Glass) | 1 280 + 72 | 1 × 1 × 1 (à mettre à l'échelle 7) | centre |
| Bloc de glace | `export/SR_Obstacle_IceBlock.fbx` | `SR_Obstacle_IceBlock` (Glass), `..._Snow` (Snow) | 44 + 92 | 8 × 5 × 4 | centre du dessous |
| Rocher enneigé | `export/SR_Obstacle_Rock.fbx` | `SR_Obstacle_Rock` (Slate), `..._Snow` (Snow) | 320 + 352 | Ø 8 | centre |
| Accélérateur | `export/SR_Boost_Pad.fbx` | `SR_Boost_Pad_Frame` (SmoothPlastic), `..._Arrows` (Neon) | 236 + 60 | 1 × 0,02 × 1 (étiré à 12 × 26) | centre du dessous |
| Ralentisseur | `export/SR_Slow_Patch.fbx` | `SR_Slow_Patch` (Mud) | 204 | 1 × 0,04 × 1 (étiré à 24 × 30) | centre du dessous |

Sources : `glacier_kit.blend` (régénérable avec `build_glacier_kit.py`). Export : `../tools/export_roblox.py`.
Le nom de chaque matériau Blender donne le réglage à faire dans Studio : `RBX_<Matériau Roblox>_<teinte>`.

## Importer dans Roblox Studio

**Fait le 2026-12-03 (place v11).** Procédure réelle constatée : voir docs/ASSETS.md §6.2. Étapes d'origine ci-dessous, pour référence.

1. **Accueil → Importer 3D** (*Import 3D*), choisir `export/SR_Obstacle_IceBlock.fbx`.
2. Dans la fenêtre d'import :
   - **Échelle / unité du fichier** (*Scale Unit*, section *File Dimensions*) : **Stud**.
   - L'aperçu doit afficher environ **8 × 5 × 4**. C'est le fichier de calibrage : si Studio affiche environ 28 × 18 × 14 (ou 2,2 × 1,4 × 1,1), l'unité choisie n'est pas la bonne. Changer l'unité jusqu'à obtenir 8 × 5 × 4, puis garder ce réglage pour tous les fichiers.
   - *Anchored* : coché.
3. **Importer**. Recommencer pour les 4 autres `.fbx`.
4. Ranger les modèles importés :
   - `SR_Obstacle_IceBlock`, `SR_Obstacle_Rock`, `SR_Boost_Pad`, `SR_Slow_Patch` → **ServerStorage › Assets › Track** (créer le dossier `Track`) ;
   - `SR_Snowball` → **ReplicatedStorage › Assets › Snowballs** (créer les dossiers si besoin).
5. Régler les matériaux de chaque MeshPart (fenêtre Propriétés) :

| MeshPart | Material | Color | Autre |
|---|---|---|---|
| `SR_Snowball_Base` | Snow | 244, 250, 255 | |
| `SR_Snowball_Crystals` | Glass | 95, 184, 240 | Transparency 0,2 |
| `SR_Obstacle_IceBlock` | Glass | 95, 184, 240 | Transparency 0,1 |
| `..._Snow` (bloc et rocher) | Snow | 244, 250, 255 | |
| `SR_Obstacle_Rock` | Slate | 74, 90, 112 | |
| `SR_Boost_Pad_Frame` | SmoothPlastic | 240, 244, 250 | |
| `SR_Boost_Pad_Arrows` | Neon | 255, 210, 63 | |
| `SR_Slow_Patch` | Mud | 122, 92, 122 | |

6. Dire « modèles importés » : je lance alors `studio_dress_track.luau` sur la piste via MCP (ou bien : le coller dans la **barre de commande** de Studio, en mode Édition). Le script pose les meshes sur les obstacles et les zones, rend les Parts de collision invisibles sans les supprimer, et peut s'annuler avec Ctrl+Z.

## Boule de neige (fait : `SnowballService.attachVisual`)

La boule physique reste une **sphère Roblox** de diamètre 7 (collisions parfaites). Le mesh n'est qu'un habillage. À ajouter dans `SnowballService` (création de la boule), une fois la session du prototype terminée, pour ne pas modifier le même script en même temps :

```lua
local template = ReplicatedStorage.Assets.Snowballs:FindFirstChild("SR_Snowball")
if template then
	local visual = template:Clone()
	visual:ScaleTo(SnowballConfig.Diameter) -- modélisée avec un diamètre de 1
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = ball, d
			weld.Parent = d
		end
	end
	visual:PivotTo(ball.CFrame)
	visual.Parent = ball.Parent
	ball.Transparency = 1
end
```

## Vérifications à faire en jeu
- Le bloc de glace visible correspond à l'endroit où la boule le touche (pas de « mur invisible »).
- Les chevrons pointent vers le bas de la pente.
- La boule semble tourner (les mottes et les cristaux défilent).
- Fenêtre Sortie sans erreur ; statistiques de rendu stables (Shift+F5).
