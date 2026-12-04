# Sprint 1 — Fondation : compte rendu

**Date** : 2026-12-03 · **Place** : 73554632709592, version **14** (Team Create) · **Statut** : terminé, en attente de validation.

## Objectif
Toute donnée joueur passe par une seule API, arrive au client automatiquement et est sauvegardée sans risque ;
les services démarrent dans un ordre connu ; une erreur de démarrage est signalée clairement.

## Ce qui a été fait

| # | Tâche | Résultat |
|---|---|---|
| 1 | `DataService` → **SaveService** | Code DataStore conservé (verrou, UpdateAsync, retries, BindToClose). Signals `ProfileLoaded`, `ProfileReleasing`, `LockLost`. Plus aucun remote. Migrations sorties dans `Modules/Migrations`. |
| 2 | **PlayerDataService** (nouveau) | `Get`, `GetValue(path)`, `Set`, `Increment`, `Update`, `OnReady`, `GetLeaderstats`, `WaitFor`. Contrôle du chemin et du type contre `DataTemplate` ; tables vides du modèle (`Pets`, `Base`) = « maps libres ». Remotes S→C `DataSnapshot`, `DataChanged` ; C→S `RequestDataSnapshot` (RemoteGuard, 0,5/s). Attribut `DataLoaded` sur le joueur. |
| 3 | `EconomyService` → **CurrencyService** | Passe par PlayerDataService (`Money`), Signal `CurrencyChanged`, leaderstats `Coins`. L'attribut `Money` du joueur est supprimé (remplacé par `DataChanged`). |
| 4 | RunSessionService branché | `TotalRuns` (Increment), `BestDistance` (Set), lecture de `Upgrades.LegPower`, leaderstat `Record`. |
| 5 | **DataController** (client, nouveau) | Copie locale en lecture seule : `IsReady`, `Get(path)`, `OnReady`, Signals `Ready` / `Changed`. Redemande le snapshot au démarrage. Chargé en premier par le Bootstrap client. |
| 6 | Gestion des joueurs | RunSessionService : à la déconnexion, la session est invalidée (jeton + état `Left`) pour que les actions différées (`task.delay`) ne s'exécutent plus. LaunchService et SnowballService nettoyaient déjà. |
| 7 | **ConfigCheck** (nouveau) | ~30 contrôles : SchemaVersion ↔ migrations, `SessionLockTimeout ≥ 3 × AutosaveInterval`, paliers de jauge triés (Min et Multiplier décroissants, dernier Min = 0), valeurs positives, cohérences croisées (Parfait < limite serveur, StopSpeed < lancement Faible). En Studio : arrête le démarrage ; en jeu réel : avertit. |
| 8 | **Bootstrap** serveur et client | Ordre : SaveService → PlayerDataService → CurrencyService → Track → Launch → Snowball → Obstacle → RunSession. `require`/`Init`/`Start` protégés : message `ÉCHEC du service X pendant Y`. Temps total + services lents (> 100 ms). Client : ordre déterministe, un contrôleur en échec n'empêche pas les autres. |
| 9 | **`studio-export/`** | 28 scripts, un `.luau` par script (voir `studio-export/README.md`). |

## Tests (playtest Studio, vrai DataStore — l'accès API est activé sur cette place)

| Critère | Résultat |
|---|---|
| Démarrage serveur + client sans erreur | OK : `8 services`, `5 contrôleurs, 0 en échec`. Seul message restant : `rbxassetid://203785492` (ne vient pas de la place). |
| Client reçoit `DataSnapshot` puis `DataChanged` | OK : `[DataController] données reçues (Money = 130, TotalRuns = 10)` ; reçus côté client : `Money=130`, `Upgrades.LegPower=1`, `Pets.p9=nil`, `TotalRuns=10`. |
| `Set` / `Increment` refusent chemin inconnu / mauvais type | OK : `Unknown`, `Upgrades.Foo` (hors schéma), `Money="abc"`, fonction dans `Pets`, `Increment("Money","x")` refusés avec message. Maps libres : `Pets.p1 = {…}` puis `nil` acceptés. |
| Signal `Changed` transmet la vraie valeur | Vérifié **par lecture du code** (`Changed:Fire(player, path, value)` avec la valeur stockée ; `Signal` ne copie pas). Pas testable directement : l'outil MCP charge une copie séparée des modules. |
| CurrencyService | OK : +150 / −50 → 100 (leaderstats 100) ; −5, NaN, infini, dépense 1000 > solde refusés. |
| Une course met à jour les stats côté client | OK : course jouée (E puis Espace), `TotalRuns` 9 → 10 reçu par le client. Record non battu pendant le test (`BestDistance` passe par le même `Set`). |
| Rechargement après redémarrage | OK : arrêt puis relance → `Money = 130, TotalRuns = 10`. |
| Service en échec nommé | OK : `TrackService` renommé temporairement → `[Bootstrap] ÉCHEC du service TrackService pendant require : ModuleScript introuvable dans Server.Services — Démarrage interrompu.` Nom restauré ensuite. |
| ConfigCheck sur les configs actuelles | OK : aucun problème. |
| `studio-export/` complet | OK : 28 / 28 scripts. |

## Points d'attention
- **Démarrage ≈ 1,1–1,5 s, dû à SaveService** (premier appel DataStore pour choisir vrai DataStore / mode mémoire). Une fois par serveur, pas par joueur : acceptable.
- Les données de test de mon compte sont dans le vrai DataStore (`Money = 130`, `TotalRuns = 10`, `Record = 702`). Sans gravité (jeu non publié) ; on pourra repartir de zéro en changeant `GameConfig.DataStoreName` avant la sortie.
- Le contrôle du serveur Changed→client ne couvre que les écritures faites via l'API : tout service doit passer par PlayerDataService (règle de l'architecture).

## Vérifications manuelles proposées (facultatives)
1. Jouer une partie, battre le record : le leaderstat `Record` se met à jour.
2. Fenêtre **Sortie** : aucune ligne rouge au démarrage.

## Prochain sprint
Sprint 2 — Gameplay (voir [SPRINTS.md](../SPRINTS.md)). **Ne démarre qu'après ta validation.**
