---
name: using-health-connect-in-android
description: Guides Health Connect (androidx.health.connect:connect-client) in Kotlin and Jetpack Compose—availability via getSdkStatus, health permissions, privacy-policy activity, read/insert/aggregate records, 30-day read limit, feature availability and Play declaration. Use when a feature reads or writes health and fitness data such as steps, heart rate or sleep.
---

# Utiliser Health Connect en Kotlin et Compose

## Objectif principal
Lire et écrire des données santé/forme via Health Connect avec consentement par type de donnée. Équivalent Swift : HealthKit.

## Déclencheurs
- Pas, fréquence cardiaque, sommeil, séances d'exercice, nutrition.
- Capteurs bruts de l'appareil : voir `developer-android-lib-sensors`.

## Données d'entrée
- **Obligatoire :** types de données lus/écrits (justifiés), usage.
- **Optionnel :** historique > 30 jours, lecture en arrière-plan, `minSdk`/`compileSdk`.

## Disponibilité
- Gradle : `androidx.health.connect:connect-client`. Stable **1.1.0** ; pré-version 1.2.0-alpha06 (2026-08-26) citée par le guide de démarrage. Décision de version (stable/alpha) à valider avec l'utilisateur. Test : `androidx.health.connect:connect-testing:1.0.0-alpha04` (`FakeHealthConnectClient`).
- `compileSdk = 36` et AGP 8.9.1+ pour ≥ 1.1.0. `minSdk` : 24 depuis 1.2.0-alpha05 ; le guide dit « SDK Android 8 (API 26)+ » et l'app Health Connect Android 9+ : **à vérifier**.
- Android 14+ : Health Connect est un module du framework ; Android 13 et moins : app Health Connect à installer depuis Play.
- Manifeste : `<uses-permission android:name="android.permission.health.READ_STEPS"/>` (etc. par type), `<queries><package android:name="com.google.android.apps.healthdata"/></queries>`, activité de politique de confidentialité (`androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE`) + `activity-alias` `ViewPermissionUsageActivity` (Android 14+, `VIEW_PERMISSION_USAGE`, catégorie `HEALTH_PERMISSIONS`, permission `START_VIEW_PERMISSION_USAGE`). Activité d'onboarding optionnelle.
- Play : déclaration des types d'accès dans Play Console et formulaire santé (obligatoire). Aucune clé d'API.

## Instructions de fonctionnement
- **Disponibilité :** `HealthConnectClient.getSdkStatus(context)` (`SDK_UNAVAILABLE`, `SDK_AVAILABLE`, mise à jour requise : **à vérifier**) puis `HealthConnectClient.getOrCreate(context)`.
- **Fonctions récentes :** `client.features.getFeatureStatus(HealthConnectFeatures.FEATURE_…)` (`FEATURE_STATUS_AVAILABLE`) avant lecture en arrière-plan, etc.
- **Permissions :** `HealthPermission.getReadPermission(StepsRecord::class)` / `getWritePermission`, vérifier avec `PermissionController.getGrantedPermissions()`, demander via `PermissionController.createRequestPermissionResultContract()` et `rememberLauncherForActivityResult`. Vérifier avant **chaque** usage (révocables à tout moment).
- **Écrire :** `healthConnectClient.insertRecords(listOf(StepsRecord(count, startTime, endTime, startZoneOffset, endZoneOffset, metadata = Metadata.autoRecorded(Device(type = Device.TYPE_WATCH)))))` ; métadonnées : méthode d'enregistrement et type d'appareil obligatoires.
- **Lire :** `readRecords(ReadRecordsRequest(HeartRateRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end)))` ; pour les cumuls (pas) utiliser `aggregate(AggregateRequest(metrics = setOf(StepsRecord.COUNT_TOTAL), …))` pour éviter les doublons multi-sources. Lecture limitée à 30 jours avant l'octroi, sauf permission `READ_HEALTH_DATA_HISTORY`.
- **Changements :** jeton de changements (`getChanges`) pour synchroniser ; quotas de débit/mémoire par opération.
- **Matchmaking (1.2.0-alpha04) :** `checkIfMatchmakingIsPossible`, `createMatchmakingIntent` (pré-version).
- **Kotlin :** fonctions `suspend`, exposer en `Flow`/`StateFlow` via le `ViewModel` ; Compose : état hissé, permission en contexte.
- **Accessibilité :** valeurs avec unités lues par TalkBack (`contentDescription`), graphiques avec alternative texte ; ne jamais transmettre d'information santé par couleur seule.

## Déroulé
1. Définir types et justification ; déclarer permissions et activité de confidentialité.
2. Vérifier disponibilité ; demander les permissions en contexte.
3. Lire/écrire/agréger ; envoyer au serveur uniquement avec consentement.
4. Tester avec `connect-testing` ; valider sur appareil Android 13 et 14+.

## Format de sortie
Manifeste, dépôt Kotlin (suspend/Flow), écran de permission Compose, matrice des types demandés, notes Play Console.

## Règles de qualité
- **Cache local d'abord :** afficher les agrégats en cache (Room) pendant la lecture ; Health Connect n'est pas une base de l'app ; si des données santé sont envoyées au serveur, base légale/consentement et minimisation (`security-data-privacy`).
- Textes dans `strings.xml` ; seuils/objectifs/diagnostics décidés côté serveur ou pas du tout (jamais d'avis médical dans le client) ; aucun secret.
- Demander uniquement les types nécessaires (examen Play).

## Gestion des exceptions
- **Health Connect absent/obsolète :** inviter à l'installer/mettre à jour (lien Play) ; fonction dégradée.
- **Permissions révoquées :** `SecurityException` possible (**à vérifier**) → réafficher la demande.
- **Émulateur vs appareil :** installer Health Connect sur l'émulateur Android ≤ 13 ; données réelles sur appareil.
- **Dépréciations :** `isProviderAvailable`/`isApiSupported` supprimés, remplacés par `getSdkStatus` ; anciennes méthodes de permission supprimées.
- **Alternatives :** Health Services (Wear OS, non consulté).

## Exemples pratiques (non compilés)
```kotlin
suspend fun HealthConnectClient.stepsBetween(start: Instant, end: Instant): Long =
    aggregate(
        AggregateRequest(
            metrics = setOf(StepsRecord.COUNT_TOTAL),
            timeRangeFilter = TimeRangeFilter.between(start, end),
        )
    )[StepsRecord.COUNT_TOTAL] ?: 0L
```
Vérification (compilation, test appareil) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/health-and-fitness/guides/health-connect/develop/get-started (SDK, manifeste, permissions, lecture/écriture)
- https://developer.android.com/jetpack/androidx/releases/health-connect (1.1.0, 1.2.0-alpha06, minSdk 24, testing)
- Référence : connect-client 1.1.0, Android 14 (module framework).
