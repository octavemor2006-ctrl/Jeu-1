# studio-export — copie lisible des scripts de la place

**Roblox Studio est la source de vérité.** Ce dossier sert uniquement à lire et comparer le code sur GitHub.
Il n'est **jamais réimporté** dans Studio (pas de Rojo, pas de synchronisation).

- Un fichier par script ; le chemin reproduit l'arborescence Studio.
- `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript.
- Contenu : `ServerScriptService`, `ReplicatedStorage`, `StarterPlayer`.

Régénéré à la fin de chaque sprint (dernier : Sprint 3, place version 41), via MCP :
lecture de `Source` de chaque script en mode Édition, puis écriture des fichiers.
Une modification faite ici n'a **aucun effet** sur le jeu : la faire dans Studio.
