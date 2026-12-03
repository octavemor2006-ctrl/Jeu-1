# Snowball Rush

Jeu Roblox : une boule de neige dévale une piste ; le but est d'aller le plus loin possible, d'améliorer son équipement, de débloquer des zones, de collectionner des animaux et de faire grandir sa base.

## Où est le jeu ?

**Le jeu vit dans Roblox Studio**, place `73554632709592` (Team Create). C'est la seule source de vérité.
Pas de Rojo, pas de VS Code : on modifie les scripts et les objets directement dans Studio.

Ce dépôt GitHub sert à :
- garder la **documentation** (`docs/`) ;
- garder les **sources des assets** (Blender, textures, icônes) ;
- garder une **copie lisible des scripts** (`studio-export/`) pour voir les changements sur GitHub ;
- garder des **instantanés de la place** (`place/`) aux grandes étapes.

## Organisation

| Dossier | Contenu |
|---|---|
| `docs/` | [ARCHITECTURE](docs/ARCHITECTURE.md), [MIGRATION](docs/MIGRATION.md), [SOCLE](docs/SOCLE.md), [PROTOTYPE](docs/PROTOTYPE.md) |
| `studio-export/` | Copie des scripts de la place, générée automatiquement. **Ne jamais la réimporter dans Studio.** |
| `place/` | Instantanés `.rbxl` de la place (restauration d'urgence) |
| `assets/blender/` | Fichiers Blender sources par lot (`glacier_kit/`…) avec leurs exports `.fbx` ; `tools/` = scripts d'export |
| `assets/ui/` | Icônes d'interface |
| `legacy/` | Ancien projet « Monter sur un pingouin » (code Rojo d'origine), conservé pour référence. Non utilisé. Tag Git : `legacy-pingouin`. |

## Travailler à deux

1. Ouvrir la place dans Studio (Team Create).
2. Un système = une personne à la fois (voir les services dans `docs/ARCHITECTURE.md`).
3. Après chaque étape validée : enregistrer la place, régénérer `studio-export/`, mettre la doc à jour, commit + push avec GitHub Desktop.
