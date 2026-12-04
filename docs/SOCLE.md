# Étape 1 — Socle technique

> **Historique.** Depuis le Sprint 1 : `Main` → `Bootstrap`, `DataService` → `SaveService` + `PlayerDataService`,
> `EconomyService` → `CurrencyService` (rangés en sous-dossiers `Data/`, `Economy/`). État actuel : [sprints/SPRINT-1.md](sprints/SPRINT-1.md).

Implémenté dans Studio le 2026-12-02 (place 73554632709592, version 4).

## Contenu

| Instance Studio | Type | Rôle |
|---|---|---|
| `ReplicatedStorage.Shared.Config.GameConfig` | ModuleScript | Réglages sauvegarde / debug |
| `ReplicatedStorage.Shared.Config.EconomyConfig` | ModuleScript | Nom de la monnaie, argent de départ, plafond |
| `ReplicatedStorage.Shared.Modules.Remotes` | ModuleScript | Déclaration unique des remotes (`Notify` pour l'instant) |
| `ServerScriptService.Server.Main` | Script | Démarrage : Remotes → Init → Start ; DevBridge en Studio |
| `ServerScriptService.Server.Modules.RemoteGuard` | ModuleScript | Limite de débit + validation + pcall pour tout remote client→serveur |
| `ServerScriptService.Server.Modules.DataTemplate` | ModuleScript | Schéma des données, Reconcile, migrations |
| `ServerScriptService.Server.Services.DataService` | ModuleScript | Sauvegarde avec verrou de session |
| `ServerScriptService.Server.Services.EconomyService` | ModuleScript | Seul point de modification de l'argent, leaderstats |
| `StarterPlayer.StarterPlayerScripts.Client.Main` | LocalScript | Démarrage client, charge `Client.Controllers` |
| `ServerStorage.Assets` | Folder | Modèles à venir |

## Choix

- **Sauvegarde maison** (pas ProfileStore) : `UpdateAsync` + verrou de session + migrations, ~250 lignes,
  aucune dépendance externe à insérer. Peut être remplacée plus tard sans toucher aux autres services
  (ils n'utilisent que `Get`, `WaitFor`, `Loaded`, `Releasing`).
- **DevBridge** : `ServerStorage.DevBridge` (BindableFunction) n'est créée qu'en Studio ; elle permet d'appeler
  un service depuis la barre de commande ou les outils de test :
  `game.ServerStorage.DevBridge:Invoke("EconomyService", "Add", game.Players.Nom, 100, "test")`.

## Tests réalisés en playtest Studio (vrai DataStore)

| Test | Résultat |
|---|---|
| Démarrage serveur + client sans erreur | OK |
| Chargement des données, leaderstats `Coins`, attribut `Money` | OK |
| Add 150 / TrySpend 50 → 100 | OK |
| TrySpend > solde, Add négatif, NaN, infini → refusés | OK |
| Arrêt → sauvegarde → redémarrage : 100 rechargé | OK |
| Verrou libéré après arrêt propre | OK |
| Verrou volé par un « autre serveur » → sauvegarde refusée (pas d'écrasement) | OK |
| Chargement avec verrou actif ailleurs → 5 tentatives puis expulsion (~17 s) | OK |

Non testé à ce stade : `RemoteGuard` en conditions réelles (aucun remote client→serveur n'existe encore,
il sera testé avec la jauge de lancement), le mode mémoire (Studio sans accès API), le verrou expiré
après 600 s, la sauvegarde automatique (120 s).

Note : l'avertissement console `rbxassetid://203785492 ... Asset type does not match` ne vient pas de la
place (aucune référence trouvée) mais du moteur ou d'un plugin. Il est sans effet.

## Ajouter un service

1. Créer un ModuleScript dans `ServerScriptService.Server.Services` avec `:Init(services)` et/ou `:Start()`.
2. L'ajouter dans `SERVICE_ORDER` de `Main`.
3. Remotes client→serveur : déclarer dans `Remotes`, écouter **uniquement** via `RemoteGuard.OnEvent/OnInvoke`.
