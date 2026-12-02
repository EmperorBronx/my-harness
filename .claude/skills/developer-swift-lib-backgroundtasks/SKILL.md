---
name: using-backgroundtasks-in-swift
description: Guides the use of the native BackgroundTasks framework in Swift 6 and SwiftUI—BGTaskScheduler registration, BGAppRefreshTaskRequest and BGProcessingTaskRequest scheduling, expiration handlers, setTaskCompleted, BGContinuedProcessingTask (iOS 26), Info.plist permitted identifiers, Background Modes and debugging. Use when a feature refreshes or syncs data, or runs maintenance, while the app is in the background on iOS 17+.
---

# Utiliser BackgroundTasks en Swift 6

## Objectif principal
Fournir à `developer-swift` les API BackgroundTasks confirmées pour planifier rafraîchissement et traitements différés, en Swift 6 strict. Le système **décide quand** exécuter : aucune garantie d'horaire.

## Déclencheurs
- Synchronisation/rafraîchissement périodique, maintenance de base locale, envoi différé.
- Travail démarré au premier plan qui doit se terminer en arrière-plan (iOS 26).
- Choix entre tâche planifiée, notification silencieuse, `URLSession` en arrière-plan.

## Données d'entrée
- **Obligatoire :** nature du travail (court/long), contraintes (réseau, alimentation).
- **Optionnel :** iOS minimal (défaut : 17), identifiants de tâches.

## Disponibilité
- `import BackgroundTasks` ; iOS 13.0 : `BGTaskScheduler`, `BGAppRefreshTaskRequest`, `BGProcessingTaskRequest`, `BGTask`, `BGAppRefreshTask`, `BGProcessingTask`. `BGHealthResearchTaskRequest` : iOS 17.0 (recherche santé uniquement). **`BGContinuedProcessingTaskRequest`/`BGContinuedProcessingTask` : iOS 26.0** (derrière `#available`).
- **Écart de disponibilité :** `BGTaskScheduler.submit(_:)` est **déprécié en iOS 27.0** (doc consultée) ; remplaçant `submitTaskRequest(_:completionHandler:)` / `async throws` : **iOS 27.0**. Avec un minimum de 17, utiliser `submit(_:)` et protéger `submitTaskRequest` par `#available(iOS 27, *)` (à valider dans Xcode).
- **Capacité Xcode :** *Background Modes* : cocher « Background fetch » (`BGAppRefreshTask`) et/ou « Background processing » (`BGProcessingTask`) (confirmé).
- **Info.plist :** `BGTaskSchedulerPermittedIdentifiers` (tableau des identifiants autorisés, ex. `com.exemple.app.refresh`). Sa présence désactive `application(_:performFetchWithCompletionHandler:)` et `setMinimumBackgroundFetchInterval(_:)` (confirmé). Le fichier `UIBackgroundModes` correspondant (`fetch`, `processing`) est généré par la capacité. Permission utilisateur : aucune, mais l'utilisateur peut désactiver l'actualisation en arrière-plan (erreur `unavailable`).

## Instructions de fonctionnement
- **Enregistrement :** `BGTaskScheduler.shared.register(forTaskWithIdentifier:using:launchHandler:) -> Bool` ; `false` si l'identifiant n'est pas dans `BGTaskSchedulerPermittedIdentifiers`. **Chaque identifiant exige un handler, enregistré une seule fois** (un second enregistrement tue l'app) **avant la fin du lancement** de l'app (`application(_:didFinishLaunchingWithOptions:)`/init de l'app, à vérifier pour le cycle SwiftUI `App`). Une extension peut planifier mais l'app principale enregistre.
- **Requêtes :** `BGAppRefreshTaskRequest(identifier:)` (courte, ~30 s selon la doc stratégies) ; `BGProcessingTaskRequest(identifier:)` avec `requiresExternalPower`, `requiresNetworkConnectivity` (longue, minutes, uniquement quand l'appareil est inactif ; interrompue à l'usage). `earliestBeginDate` (iOS 13). Une nouvelle soumission remplace la précédente ; **max. 1 refresh et 10 processing** en attente (`tooManyPendingTaskRequests`).
- **Exécution :** dans le handler, **replanifier d'abord**, définir `task.expirationHandler` (annuler le travail), puis appeler `task.setTaskCompleted(success:)` à la fin, sous peine de terminaison.
- **Erreurs (`BGTaskScheduler.Error.Code`) :** `notPermitted`, `tooManyPendingTaskRequests`, `unavailable`, `immediateRunIneligible`.
- **Annulation/inspection :** `cancel(taskRequestWithIdentifier:)`, `cancelAllTaskRequests()`, `pendingTaskRequests() async`.
- **Premier plan → arrière-plan (iOS 26) :** `BGContinuedProcessingTaskRequest(identifier:title:subtitle:)`, soumis **suite à une action de l'utilisateur** ; le système affiche la progression (Live Activity) et l'utilisateur peut annuler ; la tâche doit publier sa progression (`ProgressReporting`). GPU : droit d'accès dédié (détails : à vérifier).
- **Alternatives (doc « Choosing Background Strategies ») :** `beginBackgroundTask(withName:expirationHandler:)` pour finir un travail critique ; `URLSession` en arrière-plan pour transferts ; notification silencieuse (`content-available: 1`, max ~3/h) pour contenu serveur irrégulier ; extension de service de notification.
- **Swift 6 :** `launchHandler` n'est pas `@Sendable` dans la signature lue et reçoit `BGTask` (non `Sendable` confirmé) : ne pas le capturer dans une `Task` sans précaution ; passer par un acteur (`SyncService`) et un wrapper qui ne transfère que des valeurs `Sendable`. Annuler la `Task` dans `expirationHandler`. Appeler `setTaskCompleted` exactement une fois.
- **Accessibilité/UX :** pas d'interface en tâche de fond ; pour iOS 26, `title`/`subtitle` localisés et clairs. Informer l'utilisateur de la dernière synchronisation.
- **Confidentialité :** ne pas journaliser de données personnelles ; respecter le mode économie d'énergie.

## Déroulé
1. Choisir la stratégie (refresh, processing, continued, push silencieux).
2. Activer Background Modes, déclarer les identifiants dans `Info.plist`.
3. Enregistrer les handlers au lancement ; planifier à l'entrée en arrière-plan (`scenePhase == .background`).
4. Dans le handler : replanifier, travail annulable, `setTaskCompleted`.
5. Tester sur appareil avec le débogueur (voir exceptions).

## Format de sortie
Code Swift 6 + identifiants et modes à déclarer + stratégie de reprise + points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord :** la synchronisation de fond écrit dans le cache/la base locale (voir `developer-front-cache`) ; l'interface lit le cache ; serveur = source de vérité.
- **Aucune règle métier côté client** : la tâche appelle l'API serveur et stocke le résultat ; pas de calcul d'éligibilité ni de droits.
- **Aucun secret en clair** : jeton d'API lu dans le Keychain (accessibilité compatible arrière-plan, à vérifier : `kSecAttrAccessible...AfterFirstUnlock`).
- Travail idempotent et reprenable ; textes (notifications, `title`) dans `Localizable.xcstrings`. Swift 6 strict.

## Gestion des exceptions
- **Pas d'exécution garantie :** délai de plusieurs heures possible ; ne jamais en dépendre pour une règle fonctionnelle ; rafraîchir aussi au premier plan.
- **Actualisation désactivée / mode économie :** erreur `unavailable` ; ne pas insister.
- **Simulateur :** non fiable ; les fonctions de débogage ne fonctionnent que sur appareil : point d'arrêt après `submit`, puis `e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"ID"]` ; expiration : `_simulateExpirationForTaskWithIdentifier:`. **Jamais dans le code livré** (rejet App Store, confirmé).
- **Expiration :** sauvegarder l'état partiel, terminer par `setTaskCompleted(success: false)`.
- **Dépréciations :** `submit(_:)` (iOS 27) ; `application(_:performFetchWithCompletionHandler:)` désactivé par la clé d'identifiants.

## Exemples pratiques (non compilés)
```swift
import BackgroundTasks

enum BGIdentifiers { static let refresh = "com.exemple.app.refresh" }  // aussi dans Info.plist

@MainActor
func registerBackgroundTasks(sync: @escaping @Sendable () async -> Bool) {
    let ok = BGTaskScheduler.shared.register(forTaskWithIdentifier: BGIdentifiers.refresh, using: nil) { task in
        guard let task = task as? BGAppRefreshTask else { return }
        scheduleRefresh()                                   // replanifier d'abord
        let work = Task { task.setTaskCompleted(success: await sync()) }
        task.expirationHandler = { work.cancel() }
    }
    assert(ok, "Identifiant absent de BGTaskSchedulerPermittedIdentifiers")
}

func scheduleRefresh() {
    let request = BGAppRefreshTaskRequest(identifier: BGIdentifiers.refresh)
    request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
    try? BGTaskScheduler.shared.submit(request)             // déprécié iOS 27 : voir Disponibilité
}
```
Captures de `BGTask` dans une `Task` : erreurs de concurrence Swift 6 possibles, à vérifier à la compilation ; appel `setTaskCompleted` après annulation à encadrer pour n'être appelé qu'une fois.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/backgroundtasks (+ `/bgtaskscheduler`, `/register(fortaskwithidentifier:using:launchhandler:)`, `/submit(_:)`, `/submittaskrequest(_:completionhandler:)`, `/bgapprefreshtaskrequest`, `/bgprocessingtaskrequest`, `/bgtask`, `/bgprocessingtask`, `/bgcontinuedprocessingtaskrequest`, `/bgcontinuedprocessingtask`, `/bgtaskscheduler/error/code`)
- https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app ; `/starting-and-terminating-tasks-during-development` ; https://developer.apple.com/documentation/uikit/using-background-tasks-to-update-your-app
- Non lus : `performing-long-running-tasks-on-ios-and-ipados`, WWDC. Référence : iOS 17 cible, doc avec API iOS 26/27 ; Xcode non vérifié.
