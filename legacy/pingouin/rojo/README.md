# Monter sur un pingouin

Jeu Roblox : attraper des œufs de pingouin (façon Steal a Egg), les faire éclore, monter sur son pingouin et glisser le plus loin possible.

## Ce que Rojo gère
Seulement le **code** (dossier `src/`). Les décors (hub, bases, rivière d'œufs, modèles 3D, Remotes, Lighting) restent dans Studio : Rojo ne les touche pas (`$ignoreUnknownInstances`).

| Fichier | Dans Studio |
|---|---|
| `src/ServerScriptService/*.server.luau` | Scripts serveur (PenguinGame, EggService) |
| `src/ServerStorage/*.luau` | Modules serveur (PlayerData, PenguinBuilder, TrackBuilder, EggSystem) |
| `src/ReplicatedStorage/*.luau` | Modules partagés (Config, MapConfig, PenguinRarities, WorldStyle, EggAssets) |
| `src/StarterPlayerScripts/*.client.luau` | Scripts client (PenguinClient, EggClient, WorldFXClient) |

## Travailler avec Rojo
1. `rojo serve` dans ce dossier.
2. Studio → extension Rojo → **Connect**.
3. Modifie les fichiers `.luau` (VS Code, Claude, Codex…) : Rojo les envoie en direct dans Studio.
4. Ne modifie plus ces scripts directement dans Studio quand Rojo est connecté : ils seraient écrasés.
5. `git commit` après chaque étape qui marche.

## Plusieurs agents en même temps
- Un agent = une zone du jeu = ses propres fichiers (voir l'en-tête de chaque script : « Propriétaire »).
- Les contrats communs (`PenguinRarities.luau`, `PlayerData.luau`) ne se changent qu'à un seul endroit à la fois.
- Pour du vrai parallèle : une branche Git (ou un `git worktree`) par agent, puis fusion.
- Un seul playtest à la fois dans Studio.

Les anciens fichiers du modèle (`src/server`, `src/client`, `src/shared`) ne sont plus utilisés : tu peux les supprimer.
