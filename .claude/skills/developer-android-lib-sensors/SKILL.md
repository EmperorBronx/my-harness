---
name: using-sensors-in-android
description: Guides device sensors on Android with SensorManager in Kotlin and Jetpack Compose—getDefaultSensor, SensorEventListener, sampling delays, Android 12 rate limiting (HIGH_SAMPLING_RATE_SENSORS), background restrictions, callbackFlow, and Activity Recognition (ACTIVITY_RECOGNITION, transitions). Use when a feature reads accelerometer, gyroscope, light, pressure, step data or detects user activity.
---

# Utiliser les capteurs Android (SensorManager, Activity Recognition)

## Objectif principal
Lire les capteurs sans vider la batterie ni violer les restrictions système, et détecter des activités utilisateur. Équivalent Swift : CoreMotion.

## Déclencheurs
- Accéléromètre, gyroscope, magnétomètre, lumière, pression, proximité.
- Compteur de pas, marche/course/vélo (transitions d'activité).
- Données de santé agrégées : `developer-android-lib-health-connect`.

## Données d'entrée
- **Obligatoire :** capteurs/activités visés, fréquence nécessaire.
- **Optionnel :** besoin d'arrière-plan, `minSdk`/`targetSdk`.

## Disponibilité
- Capteurs : API plateforme (`android.hardware`), sans dépendance. Les constructeurs ne garantissent aucun capteur : toujours vérifier.
- Manifeste : `<uses-feature android:name="android.hardware.sensor.accelerometer" android:required="false"/>` (filtre Play, `true` seulement si indispensable) ; `HIGH_SAMPLING_RATE_SENSORS` (non runtime) pour dépasser 200 Hz (accéléromètre, gyroscope, magnétomètre) sur `targetSdk` ≥ 31, sinon `SecurityException`.
- Activity Recognition : `android.permission.ACTIVITY_RECOGNITION` (runtime, Android 10+/API 29) ; `com.google.android.gms.permission.ACTIVITY_RECOGNITION` pour ≤ 28 ; `ActivityRecognitionClient` dans `com.google.android.gms:play-services-location` (19.0.1 dans le codelab ; voir `developer-android-lib-play-services-location`). Lien entre `TYPE_STEP_COUNTER` et cette permission : **à vérifier**. `BODY_SENSORS` : non consulté.
- Aucune clé d'API.

## Instructions de fonctionnement
- **Accès :** `getSystemService(SensorManager::class.java)` ; `getDefaultSensor(Sensor.TYPE_…)` ≠ `null` avant usage ; `getSensorList(TYPE_ALL)`, `Sensor.getMinDelay/getResolution/getMaximumRange/getPower`.
- **Écoute :** `SensorEventListener` (`onSensorChanged`, `onAccuracyChanged`) ; `registerListener(listener, sensor, delay)` avec `SENSOR_DELAY_NORMAL` (200 ms), `UI` (60 ms), `GAME` (20 ms), `FASTEST` ; choisir le **plus lent** acceptable. Ne pas bloquer `onSensorChanged` (filtrer ailleurs).
- **Cycle de vie :** enregistrer/désenregistrer en `onResume/onPause` (Compose : `DisposableEffect` + `LifecycleEventEffect`/`collectAsStateWithLifecycle`) ; le système ne coupe **pas** les capteurs à l'extinction de l'écran.
- **Arrière-plan (API 28+) :** capteurs en mode continu/on-change/one-shot ne reçoivent pas d'événements en arrière-plan ; utiliser le premier plan ou un service de premier plan.
- **Limitation (API 31+) :** 200 Hz via `registerListener`, ~50 Hz (`RATE_NORMAL`) via `SensorDirectChannel` sans permission ; toujours limité si le micro est coupé par l'utilisateur.
- **Obsolètes :** `TYPE_ORIENTATION` → `getRotationMatrix`/`getOrientation` ; `TYPE_TEMPERATURE` → `TYPE_AMBIENT_TEMPERATURE`.
- **Coordonnées :** axes liés à l'orientation naturelle de l'appareil ; `remapCoordinateSystem` si besoin.
- **Activity Recognition :** `ActivityRecognitionClient` fournit Transition API (recommandée : plus précise, moins gourmande), Sampling API, Sleep API ; l'ancien `ActivityRecognitionApi` est déprécié. Détails de la Transition API (`ActivityTransitionRequest`, `PendingIntent`) : page `guide/topics/location/transitions` **non consultée**, à vérifier.
- **Flow :** `callbackFlow { registerListener…; awaitClose { unregisterListener } }`, `conflate()`.
- **Accessibilité :** retours de mouvement (secouer pour annuler) doivent avoir une alternative tactile ; ne pas forcer le geste.

## Déroulé
1. Vérifier présence du capteur ; prévoir l'absence.
2. Déclarer permissions ; demander `ACTIVITY_RECOGNITION` en contexte.
3. Enregistrer selon le cycle de vie ; exposer en `Flow`.
4. Tester : émulateur (capteurs virtuels), appareil réel, arrière-plan.

## Format de sortie
Observateur de capteur en `Flow`, composable avec effets de cycle de vie, matrice de permissions.

## Règles de qualité
- **Cache local d'abord :** afficher les derniers cumuls locaux (Room) ; synchroniser en lot, pas en continu.
- Textes dans `strings.xml` ; interprétation (objectifs, alertes) côté serveur ; pas de donnée de capteur brute envoyée sans besoin/consentement (`security-data-privacy`) ; aucun secret.

## Gestion des exceptions
- **Capteur absent :** désactiver la fonction, message clair.
- **Émulateur vs appareil :** capteurs virtuels limités ; précision/consommation à valider sur appareil.
- **Dépréciations :** voir « Obsolètes » ; `ActivityRecognitionApi`.
- **Alternatives :** Health Connect pour les pas agrégés, WorkManager pour un échantillonnage différé (non adapté aux capteurs continus).

## Exemples pratiques (non compilés)
```kotlin
fun SensorManager.sensorEvents(type: Int, delayUs: Int = SensorManager.SENSOR_DELAY_NORMAL): Flow<FloatArray> =
    callbackFlow {
        val sensor = getDefaultSensor(type) ?: run { close(); return@callbackFlow }
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) { trySend(event.values.clone()) }
            override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
        }
        registerListener(listener, sensor, delayUs)
        awaitClose { unregisterListener(listener) }
    }.conflate()
```
Vérification (compilation, appareil) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/sensors-and-location/sensors/sensors_overview (cadre capteurs, limitation, arrière-plan, bonnes pratiques)
- Recherche : `ActivityRecognitionClient` (developers.google.com/android/reference/com/google/android/gms/location/ActivityRecognitionClient) et codelab transitions (permissions).
- Référence : Android 12 (API 31) pour la limitation de débit.
