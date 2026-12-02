---
name: using-workmanager-in-android
description: Guides the use of Jetpack WorkManager (androidx.work) in Kotlin and Jetpack Compose—CoroutineWorker, one-time, periodic, unique and expedited work, constraints, retry and backoff, input/output Data, long-running foreground workers, observing WorkInfo with Flow, on-demand initialization and Hilt injection. Use when a feature must run deferrable, guaranteed background work on Android such as sync, uploads, cleanup or scheduled refreshes.
---

# Utiliser WorkManager pour le travail en arrière-plan sur Android

## Objectif principal
Fournir à `developer-android` les API WorkManager confirmées par la documentation officielle pour planifier un travail différable et garanti (synchronisation, envoi, nettoyage), en Kotlin (`CoroutineWorker`, `Flow`) et Compose. Équivalent Android de `developer-swift-lib-backgroundtasks`.

## Déclencheurs
- Synchroniser la base locale avec le serveur, envoyer une file d'attente hors ligne, purger un cache.
- Tâche périodique (≥ 15 min), tâche unique sans doublon, tâche déclenchée par des contraintes (réseau, charge).
- Travail important pour l'utilisateur (expedited) ou long (> 10 min) avec notification.
- Injection de dépendances dans un worker (Hilt) ou initialisation à la demande.

## Données d'entrée
- **Obligatoire :** nature du travail (différable ou immédiat), garantie voulue (doit finir même si l'app est fermée ?), contraintes.
- **Optionnel :** `minSdk`/`compileSdk`, DI (Hilt), durée estimée, besoin de progression, type de service d'avant-plan (location, dataSync…).

## Disponibilité
- **Gradle :** `androidx.work:work-runtime` **2.12.0** (stable, 2026-09-23). Depuis 2.9.0, `CoroutineWorker` et les extensions Kotlin sont dans `work-runtime` ; **`work-runtime-ktx` est vide** (la page de démarrage le liste encore : inutile ≥ 2.9.0). Tests : `androidTestImplementation("androidx.work:work-testing:2.12.0")`. Optionnels : `work-multiprocess`, `work-rxjava2`, `work-gcm` (non couverts).
- **`minSdk` :** 2.12.0 passe de 23 à **24** (2.11.0 l'avait passé de 21 à 23) ; **`compileSdk` ≥ 33** (confirmé).
- **Hilt (optionnel) :** `androidx.hilt:hilt-work:1.0.0` + `ksp("androidx.hilt:hilt-compiler:1.4.0")` (versions de la page Hilt consultée ; à confirmer sur la page de versions AndroidX Hilt). **Koin est une bibliothèque tierce** : hors périmètre de cette skill ; le signaler au manager, la décision revient à l'utilisateur (alternative officielle : `WorkerFactory` personnalisée via `Configuration.Builder().setWorkerFactory(...)`, signature **à vérifier**).
- **Manifeste :** aucune entrée pour l'usage standard. À ajouter seulement pour : (a) initialisation personnalisée/à la demande — retirer `WorkManagerInitializer` : `<provider android:name="androidx.startup.InitializationProvider" android:authorities="${applicationId}.androidx-startup" android:exported="false" tools:node="merge"><meta-data android:name="androidx.work.WorkManagerInitializer" android:value="androidx.startup" tools:node="remove" /></provider>` (supprimer tout le provider seulement si App Startup n'est pas utilisé) ; (b) worker long : fusionner `<service android:name="androidx.work.impl.foreground.SystemForegroundService" android:foregroundServiceType="location|microphone" tools:node="merge" />` avec le(s) type(s) réel(s), **obligatoire(s) si `targetSdk` ≥ 34**, `location` dès Android 10 si le worker accède à la localisation, `camera`/`microphone` dès Android 11. Permissions d'avant-plan associées : `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_<TYPE>` (ex. `FOREGROUND_SERVICE_LOCATION`, `FOREGROUND_SERVICE_DATA_SYNC`) d'après la page des types de services ; déclaration des types dans la Play Console. `POST_NOTIFICATIONS` pour afficher la notification sur Android 13+ : **à vérifier** dans le contexte WorkManager.
- **Aucune clé d'API ni secret.**

## Instructions de fonctionnement
- **Définir le travail :** `class SyncWorker(ctx: Context, params: WorkerParameters) : CoroutineWorker(ctx, params) { override suspend fun doWork(): Result }`. `Result.success()`, `Result.failure()` (arrêt définitif), `Result.retry()` (nouvelle tentative selon le backoff). Le `Worker` synchrone existe aussi ; en Kotlin préférer `CoroutineWorker`.
- **Requêtes :** `OneTimeWorkRequestBuilder<MyWorker>()` ou `OneTimeWorkRequest.from(MyWorker::class.java)` ; `PeriodicWorkRequestBuilder<MyWorker>(repeatInterval, unit)` ; planifier avec `WorkManager.getInstance(context).enqueue(request)`. Toujours `getInstance(Context)` (la version sans paramètre est dépréciée).
- **Contraintes :** `Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED/UNMETERED…).setRequiresCharging(true).setRequiresBatteryNotLow(true).setRequiresDeviceIdle(true).setRequiresStorageNotLow(true).build()` puis `.setConstraints(...)`. (Noms des setters : `setRequiredNetworkType` et `setRequiresCharging` confirmés ; les autres suivent les propriétés listées par la doc : **à vérifier** à la compilation.) Toutes doivent être remplies ; si une contrainte cesse d'être vraie pendant l'exécution, le worker est arrêté puis relancé plus tard.
- **Périodique :** intervalle minimal **15 minutes** (`PeriodicWorkRequest.MIN_PERIODIC_INTERVAL_MILLIS`) ; l'intervalle est un minimum, l'heure exacte dépend des contraintes et du système (une exécution peut être retardée ou sautée). Fenêtre flexible : `PeriodicWorkRequestBuilder<W>(1, TimeUnit.HOURS, 15, TimeUnit.MINUTES)` (flex ≥ `MIN_PERIODIC_FLEX_MILLIS`). Le délai initial ne retarde que la première exécution.
- **Délai :** `setInitialDelay(10, TimeUnit.MINUTES)` (minimum, pas exact).
- **Retry / backoff :** `setBackoffCriteria(BackoffPolicy.LINEAR | EXPONENTIAL, delay, unit)` ; défaut exponentiel 30 s ; minimum 10 s (`WorkRequest.MIN_BACKOFF_MILLIS`).
- **Travail unique (évite les doublons) :** `enqueueUniqueWork(name, ExistingWorkPolicy.KEEP | REPLACE | APPEND | APPEND_OR_REPLACE, request)` ; `enqueueUniquePeriodicWork(name, ExistingPeriodicWorkPolicy.KEEP | REPLACE, request)`. **Toujours unique pour les synchronisations périodiques** (au lancement de l'app, `KEEP`).
- **Expedited (important, court, immédiat) :** `setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST | DROP_WORK_REQUEST)` (depuis 2.7.0). Soumis à un quota (hors quota en avant-plan). **Implémenter `getForegroundInfo()`** dans le worker (`CoroutineWorker`) ; sinon plantage possible avant Android 12 (WorkManager démarre alors un service d'avant-plan avec notification). Ne pas combiner avec des contraintes incompatibles (non détaillé : **à vérifier**).
- **Long (> 10 min) :** dans `doWork()`, `setForeground(ForegroundInfo(id, notification, type))` (suspend) ; `WorkManager.createCancelPendingIntent(id)` pour une action « Annuler » dans la notification. Entourer `setForeground` d'un `try/catch` (`IllegalStateException`, `ForegroundServiceStartNotAllowedException` Android 12+). **Android 16 :** les workers longs s'appuient sur `JobScheduler` et peuvent épuiser le quota ; pour un transfert déclenché par l'utilisateur, préférer un job de transfert initié par l'utilisateur (UIDT).
- **Données :** entrée `setInputData(workDataOf("KEY" to value))`, lecture `inputData.getString("KEY") ?: return Result.failure()` ; sortie `Result.success(outputData)`. Y mettre des identifiants, jamais de gros contenus ni de secrets (limite de taille : **à vérifier**).
- **Étiquettes et annulation :** `addTag("sync")`, `cancelWorkById(id)`, `cancelUniqueWork(name)`, `cancelAllWorkByTag(tag)`. Le worker doit coopérer : `isStopped` / `onStopped()` ; une exécution arrêtée voit son `Result` ignoré. Arrêts : annulation, `REPLACE`, contrainte perdue, délai de 10 minutes dépassé (reprogrammé).
- **Observer :** `getWorkInfoByIdFlow(id)`, `getWorkInfosForUniqueWorkFlow`/`getWorkInfosFlow(WorkQuery)` (`WorkQuery.Builder.fromTags(...).addStates(...).addUniqueWorkNames(...)`) ; `WorkInfo.State` : `ENQUEUED`, `RUNNING`, `SUCCEEDED`, `FAILED`, `BLOCKED`, `CANCELLED`. Compose : exposer le `Flow` depuis le `ViewModel` en `StateFlow` et le collecter par `collectAsStateWithLifecycle()` (lifecycle-runtime-compose, hors page WorkManager : **à vérifier**).
- **Initialisation personnalisée / à la demande :** retirer l'initialiseur par défaut (voir Manifeste), faire implémenter `Configuration.Provider` à l'`Application` : `override val workManagerConfiguration` / `getWorkManagerConfiguration() = Configuration.Builder().setMinimumLoggingLevel(Log.INFO).build()` (la doc montre `override fun getWorkManagerConfiguration()` ; forme propriété : **à vérifier** selon la version) ; sans retrait de l'initialiseur la configuration est ignorée.
- **Hilt :** `@HiltWorker class MyWorker @AssistedInject constructor(@Assisted appContext: Context, @Assisted params: WorkerParameters, private val repo: Repo) : CoroutineWorker(appContext, params)` ; l'`Application` (`@HiltAndroidApp`) implémente `Configuration.Provider`, injecte `HiltWorkerFactory` et le passe à `setWorkerFactory`. Seules les dépendances `@Singleton` ou sans portée sont permises dans un worker. Retirer l'initialiseur par défaut.
- **Tests :** `work-testing` (`WorkManagerTestInitHelper`, `TestDriver` ; `ExecutorsMode.PRESERVE_EXECUTORS`, `closeWorkDatabase()` depuis 2.9.0) ; tester la logique du worker via un dépôt injectable et un `Result` attendu.
- **Accessibilité :** la notification d'un worker long a un titre, un texte et une action localisés (ressources) ; les écrans de statut annoncent l'état (`liveRegion`) et ne reposent pas sur la couleur seule.
- **Confidentialité :** données minimales dans `Data` et dans la notification (visible sur l'écran verrouillé) ; pas de donnée personnelle en clair dans les étiquettes ou les noms de travaux.

## Déroulé
1. Choisir le mécanisme : WorkManager (différable et garanti) ; sinon service d'avant-plan, alarme exacte ou autre API (voir Exceptions).
2. Écrire le worker (idempotent, coopératif, sans UI) et le `Result`.
3. Construire la requête (contraintes, backoff, unique) ; l'enqueue depuis un dépôt/`ViewModel`, pas depuis un composable.
4. Exposer l'état par `Flow` ; écrire les résultats dans la base locale que l'UI observe.
5. Tester avec `work-testing` ; valider sur appareil (Doze, économiseur de batterie, app fermée).

## Format de sortie
Code Kotlin (worker + planificateur + `ViewModel`/écran Compose) + entrées de manifeste/Gradle + choix de contraintes justifiés + tests et points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord :** le worker écrit dans la base locale (Room) et l'UI lit la base ; l'état « synchronisation en cours / échec » est secondaire (voir `developer-front-cache`).
- Textes (notification, erreurs, statuts) dans `strings.xml`.
- Aucune règle métier dupliquée côté client : le worker transmet/consomme, le serveur décide (priorité, éligibilité, quotas).
- Travail **idempotent** (réexécutable sans effet double), aucune supposition d'exécution immédiate ni exacte, aucun secret en clair dans `Data` ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Pas d'exécution immédiate garantie :** Doze, App Standby et économiseur de batterie différent le travail ; pour une heure exacte utiliser `AlarmManager` (hors périmètre), pour du temps réel un service d'avant-plan.
- **Quota expedited épuisé :** le travail s'exécute en non-expedited ou est abandonné selon `OutOfQuotaPolicy`.
- **`setForeground` refusé :** `try/catch`, repli en travail normal ; type de service manquant ≥ Android 14 : plantage.
- **Contraintes jamais remplies :** un périodique peut être retardé ou sauté.
- **Dépréciations :** `WorkManager.getInstance()` sans `Context` ; `work-runtime-ktx` (vide depuis 2.9.0). Un `Result.retry()` en boucle sans condition d'arrêt : limiter via `runAttemptCount` (propriété non listée dans les pages consultées : **à vérifier**).
- **Émulateur vs appareil :** pour tester le périodique, les contraintes et Doze, utiliser un appareil et `adb shell dumpsys jobscheduler` (**à vérifier**).

## Exemples pratiques (non compilés)
```kotlin
class SyncWorker(ctx: Context, params: WorkerParameters) : CoroutineWorker(ctx, params) {
    override suspend fun doWork(): Result {
        val repo = (applicationContext as MyApp).syncRepository // ou @HiltWorker
        return try {
            repo.syncPending()                 // écrit dans la base locale ; idempotent
            Result.success()
        } catch (e: IOException) {
            Result.retry()
        }
    }
}

class SyncScheduler(private val context: Context) {
    fun schedulePeriodic() {
        val request = PeriodicWorkRequestBuilder<SyncWorker>(6, TimeUnit.HOURS)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, WorkRequest.MIN_BACKOFF_MILLIS, TimeUnit.MILLISECONDS)
            .build()
        WorkManager.getInstance(context)
            .enqueueUniquePeriodicWork("sync", ExistingPeriodicWorkPolicy.KEEP, request)
    }

    fun syncNow(): UUID {
        val request = OneTimeWorkRequestBuilder<SyncWorker>()
            .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
            .build() // SyncWorker doit alors implémenter getForegroundInfo()
        WorkManager.getInstance(context).enqueueUniqueWork("sync-now", ExistingWorkPolicy.KEEP, request)
        return request.id
    }

    fun observe(id: UUID): Flow<WorkInfo?> = WorkManager.getInstance(context).getWorkInfoByIdFlow(id)
}
```

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/work (première partie de la page, 100 000 premiers caractères)
- https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started ; `/getting-started/define-work` ; `/how-to/manage-work` ; `/how-to/long-running` ; `/configuration/custom-configuration`
- https://developer.android.com/training/dependency-injection/hilt-jetpack (section WorkManager)
- https://developer.android.com/develop/background-work/services/fgs/service-types
- Non consultés : pages « chaînage », « états et observation », `Data` (limites), tests, versions AndroidX Hilt, Koin (tiers). Référence : WorkManager 2.12.0, doc de novembre 2026. Exemple non compilé : à faire valider par `developer-android`.
