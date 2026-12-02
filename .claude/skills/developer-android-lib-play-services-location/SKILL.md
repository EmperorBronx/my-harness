---
name: using-play-services-location-in-android
description: Guides the use of the Google Play services Location APIs (FusedLocationProviderClient, LocationRequest, GeofencingClient) in Kotlin and Jetpack Compose—approximate and precise location permissions, last and current location, location updates as a Flow, geofencing, foreground-service and background location rules. Use when a feature needs the user's position, distance, tracking or geofence alerts on Android.
---

# Utiliser la localisation Google Play services (FusedLocationProviderClient, géorepérage) sur Android

## Objectif principal
Fournir à `developer-android` les API de localisation confirmées par la documentation officielle : demande de permissions (approximative/précise, avant-plan puis arrière-plan), position ponctuelle, mises à jour continues exposées en `Flow`, géorepérage et règles d'arrière-plan, avec un minimum de données collectées. Équivalent Android de `developer-swift-lib-corelocation`.

## Déclencheurs
- Position actuelle, suivi en direct, distance, partage de position.
- Demande de permission, précision approximative uniquement, refus ou restriction.
- Alertes d'entrée/sortie de zone (géorepérage), suivi en arrière-plan ou avec service d'avant-plan.

## Données d'entrée
- **Obligatoire :** fonctionnalité visée et niveau d'accès (avant-plan par défaut ; approximatif si suffisant).
- **Optionnel :** `minSdk`/`targetSdk`, précision requise, besoin d'arrière-plan, rayon et nombre de zones, destination des données (serveur).

## Disponibilité
- **Gradle :** `com.google.android.gms:play-services-location` **21.4.0** (dernière version sur Google Maven, notes de version du 2026-06-25 : `IMPLICIT_MIN_UPDATE_INTERVAL` représente désormais la moitié de l'intervalle demandé). `minSdk` de cette bibliothèque : **à vérifier** (non relevé). Google Play services doit être présent sur l'appareil.
- **Permissions (manifeste) :** `ACCESS_COARSE_LOCATION` (toujours) ; `ACCESS_FINE_LOCATION` seulement si la précision est indispensable ; `ACCESS_BACKGROUND_LOCATION` seulement pour l'arrière-plan réel (géorepérage, partage continu) sur Android 10+ ; service d'avant-plan : `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_LOCATION` (Android 14+) et `android:foregroundServiceType="location"` (obligatoire dès Android 10, recommandé avant). Pour le géorepérage : récepteur `<receiver android:name=".GeofenceBroadcastReceiver" />` dans `<application>`.
- **Aucune clé d'API requise** pour l'API de localisation fusionnée. Aucun secret.
- **Politique Google Play :** l'accès en arrière-plan est limité aux fonctions essentielles de l'app ; si l'app cible Android 17 (API 37) et n'a que des fonctions à accès ponctuel par session, la politique impose le **bouton de localisation** (location button). Déclarations dans la Play Console à prévoir.

## Instructions de fonctionnement
- **Client :** `val fusedLocationClient = LocationServices.getFusedLocationProviderClient(context)` ; `LocationServices.getGeofencingClient(context)`.
- **Permissions à l'exécution :** demander au moment où l'utilisateur active la fonction (en contexte). **Toujours demander `ACCESS_FINE_LOCATION` avec `ACCESS_COARSE_LOCATION` dans la même requête** (`ActivityResultContracts.RequestMultiplePermissions`) ; sur Android 12+ l'utilisateur peut n'accorder que l'approximatif (≈ 3 km²) : l'app doit rester utilisable. Recommandation officielle : ne demander que `ACCESS_COARSE_LOCATION` si possible. Passer de l'approximatif au précis : redemander les deux ensemble. Rétrograder la précision dans les réglages **redémarre le processus**. **Arrière-plan : demande incrémentale** — avant-plan d'abord, puis `ACCESS_BACKGROUND_LOCATION` dans une demande séparée plus tard ; ciblant Android 11+, une demande conjointe est ignorée (aucune permission accordée). Avant Android 10, l'avant-plan donne aussi l'arrière-plan.
- **Dernière position :** `fusedLocationClient.lastLocation` (`Task<Location>`) rapide et peu coûteux mais peut être ancienne ou `null` (localisation désactivée, appareil neuf, Play services redémarré) : vérifier l'horodatage.
- **Position fraîche (recommandé) :** `getCurrentLocation(priority, cancellationToken)` ou `getCurrentLocation(CurrentLocationRequest, cancellationToken)` ; une seule demande, plus sûre que gérer soi-même `requestLocationUpdates` (risque de forte consommation si non arrêté). Annuler via `CancellationTokenSource`. Constantes de priorité : `Priority.PRIORITY_PASSIVE` confirmée ; `PRIORITY_HIGH_ACCURACY`, `PRIORITY_BALANCED_POWER_ACCURACY`, `PRIORITY_LOW_POWER` : **à vérifier** sur la page `Priority`. Résultat `null` possible (aucune position avant le délai).
- **Mises à jour continues :** `LocationRequest.Builder(priority, intervalMillis)` (+ `setMinUpdateIntervalMillis`, `setMaxUpdateDelayMillis` pour regrouper, `setDurationMillis`, `setMaxUpdates`, `setMinUpdateDistanceMeters`, `setWaitForAccurateLocation`, `setGranularity`) ; `requestLocationUpdates(request, callback, Looper)` ou `(request, Executor, callback)` ; **`removeLocationUpdates(callback)` obligatoire** à l'arrêt (`onPause`/fin du `Flow`). Variante `requestLocationUpdates(request, PendingIntent)` pour l'arrière-plan (survit à la mort de l'app). Priorité passive recommandée plutôt que d'appeler `getLastLocation` en boucle. Avec seulement l'approximatif, les mises à jour sont limitées.
- **En `Flow` (Kotlin) :** envelopper dans `callbackFlow { … awaitClose { removeLocationUpdates(callback) } }`, vérifier la permission avant, convertir `Location` en modèle immuable (latitude, longitude, précision, horodatage), collecter côté UI avec le cycle de vie (`collectAsStateWithLifecycle`) pour arrêter la collecte hors écran. Signature de `LocationCallback.onLocationResult` : paramètre nullable dans la doc ancienne, non nul dans les versions récentes : **à vérifier**.
- **Paramètres système :** `SettingsClient` pour vérifier/proposer d'activer la localisation (page « Changing Location Settings » non consultée : API **à vérifier**).
- **Géorepérage :** limite **100 géorepères par app et par utilisateur** ; permissions `ACCESS_FINE_LOCATION` + `ACCESS_BACKGROUND_LOCATION` (cible ≥ Android 10). `Geofence.Builder().setRequestId().setCircularRegion(lat, lng, rayon).setExpirationDuration().setTransitionTypes(GEOFENCE_TRANSITION_ENTER or GEOFENCE_TRANSITION_EXIT [or DWELL]).build()` ; `GeofencingRequest.Builder().setInitialTrigger(INITIAL_TRIGGER_ENTER).addGeofences(list).build()` ; `geofencingClient.addGeofences(request, pendingIntent)` ; `removeGeofences(pendingIntent | ids)`. **PendingIntent** vers un `BroadcastReceiver` avec `FLAG_UPDATE_CURRENT` et **`FLAG_MUTABLE` dès Android 12 (S)**. Dans le récepteur : `GeofencingEvent.fromIntent(intent)`, `hasError()`/`errorCode` (`GeofenceStatusCodes`), `geofenceTransition`, `triggeringGeofences` ; ne pas démarrer d'activité (déléguer à `WorkManager` / notification : voir `developer-android-lib-workmanager`). Bonnes pratiques : rayon ≥ 100–150 m, `DWELL` + `setLoiteringDelay` contre le spam, `setNotificationResponsiveness` plus grand pour économiser la batterie, latence typique < 2 min (2–3 min avec limites d'arrière-plan, jusqu'à 6 min à l'arrêt). **Re-enregistrer** après redémarrage de l'appareil (écouter `BOOT_COMPLETED`), réinstallation, effacement des données de l'app ou de Play services, ou `GEOFENCE_NOT_AVAILABLE` ; pas nécessaire après mise à jour de Play services. Non recommandé sur Wear.
- **Arrière-plan :** Android 8+ limite les mises à jour en arrière-plan à **quelques fois par heure**. Alternatives : service d'avant-plan de type `location` (notification persistante ; ne peut pas démarrer depuis l'arrière-plan sans `ACCESS_BACKGROUND_LOCATION`) ou géorepérage plutôt que suivi continu. Justifier chaque usage ; expliquer à l'utilisateur pourquoi (écran d'explication avant la demande).
- **Compose :** état d'écran hissé (`LocationUiState` : `PermissionNeeded`, `Denied`, `ApproximateOnly`, `Loading`, `Located(position)`, `Unavailable`) ; permission via `rememberLauncherForActivityResult(RequestMultiplePermissions())` ou accompanist-like non officiel (à éviter) ; effet `LaunchedEffect`/collecte liée au cycle de vie pour démarrer et arrêter les mises à jour.
- **Accessibilité :** ne jamais rendre la position obligatoire : saisie manuelle d'adresse ou de ville en alternative ; écran « permission refusée » lisible (taille de texte, contraste), annoncé par TalkBack, avec bouton vers les paramètres de l'app ; ne pas dépendre d'une carte seule.
- **Confidentialité :** minimiser (approximatif suffisant ? ponctuel suffisant ?), pas de journalisation ni d'envoi de position sans nécessité, durée de conservation côté serveur ; la position est une donnée personnelle sensible (voir `security-data-privacy`). Contrôler les SDK tiers qui demandent la localisation.

## Déroulé
1. Choisir précision, fréquence et besoin d'arrière-plan (justifié).
2. Déclarer permissions et service/récepteur ; préparer la déclaration Play Console.
3. Isoler la localisation derrière une interface injectable (`LocationSource`) renvoyant `Flow`/`suspend` ; implémentation `callbackFlow`.
4. Gérer tous les états : non demandé, refusé (définitif ou non), approximatif seul, localisation désactivée, Play services absents, position `null`.
5. Tester la logique d'état via un faux `LocationSource` ; valider sur appareil (émulateur : position simulée via les contrôles étendus, précision et arrière-plan non représentatifs).

## Format de sortie
Code Kotlin (`LocationSource` + `ViewModel` + écran Compose avec permissions) + manifeste/Gradle + textes `strings.xml` + points à valider sur appareil (arrière-plan, géorepérage, Android 12+ approximatif).

## Règles de qualité
- **Cache local d'abord** pour toute donnée serveur dépendant de la position (dernier résultat affiché pendant l'attente, position précédente en base) ; voir `developer-front-cache`.
- Tous les textes (justifications de permission, erreurs, notifications) dans `strings.xml`.
- Aucune règle métier dupliquée côté client (zone de livraison, tarif au kilomètre, éligibilité : serveur) ; le client envoie la position et affiche.
- Aucun secret en clair ; aucune API non listée ici sans vérification ; ne jamais demander plus de permissions que nécessaire.

## Gestion des exceptions
- **Refus / restriction :** fonctionnalité dégradée, expliquer puis proposer l'ouverture des paramètres ; ne pas redemander en boucle. `SecurityException` si la permission manque : vérifier avant chaque appel.
- **Localisation désactivée, mode avion, `lastLocation` nul :** repli sur saisie manuelle ou dernière position en cache.
- **Sans Google Play services (Huawei, AOSP, émulateur sans services) :** `FusedLocationProviderClient` indisponible ; alternative AOSP `LocationManager` (citée par la doc des accès d'arrière-plan, usage **à vérifier**) ; détection de la disponibilité de Play services : API **à vérifier**.
- **Géorepères perdus :** ré-enregistrer après redémarrage ou effacement ; `GEOFENCE_NOT_AVAILABLE`.
- **Simulateur/émulateur vs appareil :** précision, arrière-plan, Doze et géorepérage à valider sur appareil.
- **Dépréciations :** `requestDeviceOrientationUpdates` (remplacé par `FusedOrientationProviderClient`) ; `LocationRequest.create()`/setters anciens au profit de `LocationRequest.Builder` (déprécation exacte : **à vérifier**).

## Exemples pratiques (non compilés)
```kotlin
data class UserPosition(val latitude: Double, val longitude: Double, val accuracy: Float, val timeMillis: Long)

interface LocationSource { fun updates(): Flow<UserPosition> }

class FusedLocationSource(private val client: FusedLocationProviderClient) : LocationSource {
    @SuppressLint("MissingPermission") // permission vérifiée avant l'appel par la couche UI/ViewModel
    override fun updates(): Flow<UserPosition> = callbackFlow {
        val request = LocationRequest.Builder(Priority.PRIORITY_BALANCED_POWER_ACCURACY, 10_000L)
            .setMinUpdateDistanceMeters(25f)
            .build()
        val callback = object : LocationCallback() {
            override fun onLocationResult(result: LocationResult) {
                result.locations.forEach {
                    trySend(UserPosition(it.latitude, it.longitude, it.accuracy, it.time))
                }
            }
        }
        client.requestLocationUpdates(request, callback, Looper.getMainLooper())
        awaitClose { client.removeLocationUpdates(callback) }
    }
}

// Compose : demande des deux permissions ensemble, puis collecte liée au cycle de vie.
@Composable
fun LocationScreen(viewModel: LocationViewModel = viewModel()) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { grants ->
        viewModel.onPermissionResult(
            fine = grants[Manifest.permission.ACCESS_FINE_LOCATION] == true,
            coarse = grants[Manifest.permission.ACCESS_COARSE_LOCATION] == true,
        )
    }
    // Bouton : launcher.launch(arrayOf(ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION)) ; textes via stringResource.
}
```

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/sensors-and-location/location/permissions ; `/permissions/runtime` ; `/background` ; `/retrieve-current` ; `/request-updates` ; `/geofencing`
- https://developer.android.com/develop/background-work/services/fgs/service-types (type `location`)
- https://developers.google.com/android/reference/com/google/android/gms/location/FusedLocationProviderClient ; `/LocationRequest.Builder`
- https://developers.google.com/android/guides/releases (début de page) ; https://dl.google.com/android/maven2/com/google/android/gms/play-services-location/maven-metadata.xml
- Non consultés : `Priority`, `CurrentLocationRequest`, `SettingsClient`/changement de paramètres, `LocationCallback`, page « background-location-limits », Play Console (politique), `minSdk` de `play-services-location`. Référence : play-services-location 21.4.0, doc mentionnant Android 17 (API 37), novembre 2026. Exemple non compilé : à faire valider par `developer-android`.
