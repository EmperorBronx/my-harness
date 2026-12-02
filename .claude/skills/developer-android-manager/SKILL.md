---
name: selecting-android-development-skills
description: Selects and recommends which Android development skill to use from the available Android skills catalog based on the user's task, stack, and goals. Use when routing Android development requests, choosing between Android skills, or combining specialized Android skills.
---

# Selecting Android Development Skills

## Objectif principal
Identifier et sélectionner la ou les skills les plus pertinentes pour développer sur Android à partir des skills Android disponibles dans les sources, en justifiant le choix et en précisant les données d'entrée nécessaires.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou déterminer quelle skill utiliser pour une tâche de développement Android / Kotlin / Jetpack Compose.
- De router une demande Android vers la bonne compétence spécialisée (architecture, écrans Compose, modèles, réseau, paramètres/schémas, animations Compose, conversion HTML → Compose, code Kotlin/concurrence ou qualité/performance/Google Play).
- D'utiliser `/select-android-skill` ou de demander « quelle skill utiliser pour... / choisis la bonne skill Android... ».

## Données d'entrée
- **Obligatoire :** La tâche ou le besoin de développement Android à accomplir (création, refonte, migration, correction ou choix d'architecture).
- **Optionnel (à utiliser directement si fourni) :** Version Kotlin / `minSdk` cible, framework UI (`Jetpack Compose` / `XML Views`), stack (Coroutines/Flow, Room, Retrofit/Ktor, Hilt), code existant ou contraintes particulières.

## Instructions de fonctionnement
- **Référentiel des skills Android disponibles dans les sources :**
  - `designing-android-apps` : cadrer et concevoir une application Android de bout en bout (périmètre fonctionnel, parcours, découpage en fonctionnalités) avant de choisir une skill technique spécialisée.
  - `choosing-android-architecture` : choisir, comparer ou combiner des architectures d'application Android (`MVC`, `MVP`, `MVVM`, `MVI`, `UDF`, `Clean Architecture`, `Hexagonal`, `Onion`, `Layered`, architecture recommandée par Google, `DDD`, Compose-first, multi-module Gradle, `Hilt` / `Koin`, `Navigation`, `Repository`, `Service Locator`).
  - `building-jetpack-compose-screens` : créer, structurer ou découper des écrans/composants Jetpack Compose (`@Composable`, listes, formulaires, *ModalBottomSheet*, états d'UI, `@Preview`, accessibilité / *Font Scaling*).
  - `converting-html-design-to-jetpack-compose` : convertir un design/fichier HTML (et son CSS/styles si fourni) en composable Jetpack Compose (`Column`/`Row`/`Box`, Material 3, `@Preview`, accessibilité Android).
  - `building-android-models` : concevoir, faire évoluer ou corriger la couche modèle Android (entités, `data class` immuables, DTO `@Serializable`, persistance `Room` / `DataStore`, invariants/validation, mappers).
  - `building-android-network-layer` : concevoir, implémenter ou corriger la couche réseau API Android (`Retrofit` / `Ktor` / `OkHttp`, coroutines/`Flow`, codes HTTP, erreurs typées, authentification/pagination, interfaces injectables).
  - `managing-local-cache-database` : mettre en place une base locale persistante servant de cache (`Room` + `Flow`, affichage du cache puis rafraîchissement réseau, migrations, purge), commune à Android, iOS et web.
  - `managing-android-app-settings-and-schemas` : gérer les paramètres d'application (`DataStore`, `SharedPreferences`, feature flags), la configuration d'environnement/build (flavors, `BuildConfig`, validation, secrets via Android Keystore) et les schémas/migrations (Room).
  - `building-jetpack-compose-animations` : développer des animations Compose conformes aux guidelines mobiles (`AnimatedVisibility`, `AnimatedContent`, `animate*AsState`, `updateTransition`, `SharedTransitionLayout`, `InteractionSource`, réduction d'animations).
  - `writing-idiomatic-kotlin-code` : écrire, refactoriser ou migrer du code Kotlin idiomatique avec sécurité de concurrence (coroutines, `StateFlow`/`SharedFlow`, annulation structurée, types `sealed`, tests `runTest`).
  - `ensuring-android-quality-performance-and-google-ecosystem` : tests (JUnit, Compose UI Test, Espresso), diagnostic de performance (*Android Profiler*, *ANR*, recomposition), Material 3 & accessibilité (*TalkBack*, *Font Scaling*), build Gradle, signature et distribution *Google Play*.
  - `delivering-android-apps-to-google-play` : signature, AAB, CI/CD, pistes Google Play, déploiement par étapes, retour arrière.
  - `using-shortcuts-in-android` : Raccourcis d'application (`ShortcutManagerCompat`) : statiques, dynamiques, épinglés, App Actions. (skill `developer-android-lib-shortcuts`).
  - `using-credential-manager-in-android` : Credential Manager : passkeys, mots de passe, Sign in with Google, Digital Asset Links, déconnexion. (skill `developer-android-lib-credentials`).
  - `using-workmanager-in-android` : WorkManager : `CoroutineWorker`, travaux uniques/périodiques, contraintes, reprise, suivi par `Flow`. (skill `developer-android-lib-workmanager`).
  - `using-play-services-location-in-android` : Play Services Location : `FusedLocationProviderClient`, permissions, mises à jour en `Flow`, geofencing. (skill `developer-android-lib-play-services-location`).
  - `using-android-keystore-in-android` : Android Keystore : clés matérielles, AES-GCM, clés protégées par authentification, abandon de `security-crypto`. (skill `developer-android-lib-keystore`).
  - `using-biometric-in-android` : AndroidX Biometric : `BiometricManager`, `BiometricPrompt`, `CryptoObject` lié au Keystore. (skill `developer-android-lib-biometric`).
  - `using-maps-compose-in-android` : Maps Compose et Maps SDK : `GoogleMap`, caméra, marqueurs, clustering, clé d'API via Secrets Gradle Plugin. (skill `developer-android-lib-maps-compose`).
  - `using-photo-picker-in-android` : Photo Picker (`androidx.activity`) : `PickVisualMedia`, sélection multiple, rétroportage, accès persistant, sans permission de stockage. (skill `developer-android-lib-photo-picker`).
  - `using-play-billing-in-android` : Play Billing Library : `BillingClient`, produits, achats, acknowledge/consume, vérification serveur. (skill `developer-android-lib-play-billing`).
  - `using-room-in-android` : Room (KSP) : entités, DAO en `Flow`, migrations, cache local ; choix Room 2.x / Room 3 à valider. (skill `developer-android-lib-room`).
  - `using-notifications-in-android` : Notifications locales : `NotificationCompat`, canaux, permission `POST_NOTIFICATIONS`, `PendingIntent` ; FCM signalé seulement. (skill `developer-android-lib-notifications`).
  - `using-glance-in-android` : Jetpack Glance : widgets d'écran d'accueil, `SizeMode`, actions, mises à jour avec WorkManager. (skill `developer-android-lib-glance`).
  - `using-camerax-in-android` : CameraX : `ProcessCameraProvider`, `Preview`, `ImageCapture`, `CameraXViewfinder` Compose, permission `CAMERA`. (skill `developer-android-lib-camerax`).
  - `using-live-updates-in-android` : Live Updates Android 16 : notifications promues, `POST_PROMOTED_NOTIFICATIONS`, `setRequestPromotedOngoing`, puce de statut. (skill `developer-android-lib-live-updates`).
  - `using-connectivity-in-android` : ConnectivityManager : `NetworkCallback`, `NET_CAPABILITY_VALIDATED`, exposition en `Flow`, mode hors ligne. (skill `developer-android-lib-connectivity`).
  - `using-webview-in-android` : WebView et `androidx.webkit` : navigation contrôlée, pont JS, état, mémoire, sécurité. (skill `developer-android-lib-webview`).
  - `using-custom-tabs-in-android` : Custom Tabs et Auth Tab (`androidx.browser`) : `CustomTabsIntent`, repli, redirections. (skill `developer-android-lib-custom-tabs`).
  - `using-health-connect-in-android` : Health Connect : permissions santé, lecture/écriture/agrégation, déclaration Play. (skill `developer-android-lib-health-connect`).
  - `using-google-wallet-in-android` : Google Wallet : `PayClient`, `savePassesJwt`, bouton, JWT signé côté serveur. (skill `developer-android-lib-google-wallet`).
  - `using-bluetooth-le-in-android` : Bluetooth LE et CDM : permissions par version, GATT, appairage sans localisation. (skill `developer-android-lib-bluetooth-le`).
  - `using-sensors-in-android` : SensorManager et Activity Recognition : écoute, limitation 200 Hz, `ACTIVITY_RECOGNITION`. (skill `developer-android-lib-sensors`).
  - `using-haptics-in-android` : Haptique : `LocalHapticFeedback`, `HapticFeedbackType`, `VibrationEffect`, repli. (skill `developer-android-lib-haptics`).
  - `using-device-providers-in-android` : Calendar et Contacts Provider : permissions, intents sans permission, requêtes en coroutines. (skill `developer-android-lib-device-providers`).
  - `using-pdf-in-android` : PDF : `androidx.pdf` (bêta), `PdfViewer`, `PdfRenderer`, documents non fiables. (skill `developer-android-lib-pdf`).
  - `using-backup-and-blockstore-in-android` : Auto Backup (`dataExtractionRules`), Block Store ; pas d'équivalent CloudKit, synchro côté serveur. (skill `developer-android-lib-backup-blockstore`).
  - `using-ml-kit-in-android` : ML Kit (texte, codes, document, traduction) et `SpeechRecognizer`. (skill `developer-android-lib-ml-kit`).
  - `using-litert-and-genai-in-android` : LiteRT et ML Kit GenAI (Gemini Nano/AICore) : inférence locale, repli obligatoire. (skill `developer-android-lib-litert-genai`).
  - `using-arcore-in-android` : ARCore et ARCore for Jetpack XR : disponibilité, session, limites mobiles. (skill `developer-android-lib-arcore`).
  - `using-play-integrity-in-android` : Play Integrity : requête standard, `requestHash`, vérification serveur. (skill `developer-android-lib-play-integrity`).
  - `using-nearby-in-android` : Nearby Connections : stratégies, permissions de proximité, charges utiles. (skill `developer-android-lib-nearby`).
  - `using-sharing-in-android` : Partage : `ACTION_SEND`, `createChooser`, `FileProvider`, actions Android 14. (skill `developer-android-lib-sharing`).
  - `using-datastore-in-android` : Jetpack DataStore : Preferences et DataStore typé (JSON/Proto), singleton, corruption, remplacement de `SharedPreferences`. (skill `developer-android-lib-datastore`).
  - `using-media3-in-android` : Jetpack Media3 : ExoPlayer, `media3-ui-compose`, `MediaSessionService`, lecture audio/vidéo en arrière-plan. (skill `developer-android-lib-media3`).
  - `using-navigation-compose-in-android` : Navigation Compose : `NavHost`, routes typées (Kotlin Serialization), arguments, deep links, pile arrière. (skill `developer-android-lib-navigation-compose`).
  - `developer-android-lib-*` (une skill par bibliothèque Android officielle, ex. `developer-android-lib-maps-compose`) : utiliser une bibliothèque précise (API, version, permissions, Kotlin/Compose). Lister `.claude/skills/developer-android-lib-*` pour connaître les bibliothèques couvertes ; si la bibliothèque n'est pas couverte, recommander l'agent de type concerné (skill `building-android-library-skills`) pour créer la skill avant l'implémentation. Routage lib → agent responsable (création, mise à jour, conseil à `developer-android`) : `developer-android-libs-security` (biometric, credentials, keystore, play-integrity) ; `developer-android-libs-data` (room, datastore, backup-blockstore, workmanager) ; `developer-android-libs-media` (media3, camerax, photo-picker, pdf) ; `developer-android-libs-intelligence` (ml-kit, litert-genai) ; `developer-android-libs-device` (play-services-location, maps-compose, sensors, bluetooth-le, nearby, connectivity, haptics, arcore, device-providers) ; `developer-android-libs-system` (glance, live-updates, notifications, shortcuts, sharing, custom-tabs, webview, navigation-compose) ; `developer-android-libs-commerce-health` (play-billing, google-wallet, health-connect).
- **Règles de sélection et de combinaison :**
  - Sélectionner une skill principale unique dès que la demande correspond clairement à un domaine précis.
  - Si la demande couvre plusieurs axes (ex. modèle immuable + appel API Retrofit, ou écran Compose + animations), désigner la skill principale et lister les skills complémentaires utiles dans l'ordre d'intervention.
  - Pour une fonctionnalité reposant sur une bibliothèque Android officielle, combiner la skill `developer-android-lib-<nom>` avec les skills d'architecture, UI, réseau ou tests utiles.
  - Chevauchements entre bibliothèques : `developer-android-lib-play-services-location` ↔ `developer-android-lib-maps-compose` (carte et position), `developer-android-lib-notifications` → `developer-android-lib-workmanager` (travail déclenché en arrière-plan), `developer-android-lib-glance` ↔ `developer-android-lib-workmanager` (mise à jour des widgets), `developer-android-lib-biometric` ↔ `developer-android-lib-keystore` (clé liée à l'authentification), `developer-android-lib-credentials` → `developer-android-lib-keystore` (stockage de session), `developer-android-lib-notifications` → `developer-android-lib-live-updates` (notification ongoing promue), `developer-android-lib-camerax` → `developer-android-lib-ml-kit` (analyse d'images), `developer-android-lib-webview` ↔ `developer-android-lib-custom-tabs` (contenu maîtrisé ou externe), `developer-android-lib-bluetooth-le` ↔ `developer-android-lib-nearby`, `developer-android-lib-sensors` ↔ `developer-android-lib-health-connect`.
  - Ne jamais inventer de skill absente des sources.

## Déroulé
1. **Analyser l'intention et la stack :** Repérer l'objectif (architecture, UI/Compose, conversion HTML, modèle, réseau, paramètres/schémas, animation, Kotlin/concurrence ou qualité/distribution) et les indices techniques (`Coroutines`, `StateFlow`, `Retrofit`, `Room`, `DataStore`, HTML, `@Preview`, `TalkBack`, Gradle, etc.).
2. **Faire correspondre le catalogue :** Associer la demande aux skills pertinentes parmi celles listées dans les sources.
3. **Déterminer l'ordre d'utilisation :** Identifier la skill prioritaire et, si besoin, les skills complémentaires.
4. **Vérifier les entrées manquantes :** Signaler brièvement les informations obligatoires ou optionnelles utiles pour lancer la skill retenue.
5. **Conclure brièvement :** Livrer une recommandation directe et actionnable, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Skill(s) Android sélectionnée(s)** : nom exact de la skill principale (et éventuelles skills complémentaires) avec justification concise.
2. **Ordre & périmètre d'intervention** : ce que chaque skill couvre pour la demande (3 à 5 puces maximum).
3. **Informations à fournir** : uniquement si des éléments d'entrée sont manquants ou à préciser pour démarrer.

## Règles de qualité
- Employer les noms exacts des skills présentes dans les sources (`designing-android-apps`, `choosing-android-architecture`, `building-android-models`, `building-android-network-layer`, `managing-android-app-settings-and-schemas`, `building-jetpack-compose-screens`, `converting-html-design-to-jetpack-compose`, `building-jetpack-compose-animations`, `writing-idiomatic-kotlin-code`, `ensuring-android-quality-performance-and-google-ecosystem`, `using-shortcuts-in-android`, `using-credential-manager-in-android`, `using-workmanager-in-android`, `using-play-services-location-in-android`, `using-android-keystore-in-android`, `using-biometric-in-android`, `using-maps-compose-in-android`, `using-photo-picker-in-android`, `using-play-billing-in-android`, `using-room-in-android`, `using-notifications-in-android`, `using-glance-in-android`, `using-camerax-in-android`, `using-live-updates-in-android`, `using-connectivity-in-android`, `using-webview-in-android`, `using-custom-tabs-in-android`, `using-health-connect-in-android`, `using-google-wallet-in-android`, `using-bluetooth-le-in-android`, `using-sensors-in-android`, `using-haptics-in-android`, `using-device-providers-in-android`, `using-pdf-in-android`, `using-backup-and-blockstore-in-android`, `using-ml-kit-in-android`, `using-litert-and-genai-in-android`, `using-arcore-in-android`, `using-play-integrity-in-android`, `using-nearby-in-android`, `using-sharing-in-android`).
- Rester concis, objectif et directement exploitable.
- Ne jamais inventer de compétences ou d'outils non présents dans les sources.

## Gestion des exceptions
- **Demande ambiguë ou transversale :** Choisir la skill la plus directement liée au cœur de la demande, mentionner l'alternative ou la skill complémentaire la plus probable, et indiquer comment affiner.
- **Demande hors du périmètre des skills Android des sources :** Indiquer clairement qu'aucune skill Android des sources ne couvre ce besoin exact et proposer la skill la plus proche si pertinente (par exemple `choosing-android-architecture` pour la structure globale).
- **Entrées incomplètes :** Ne pas bloquer la sélection ; indiquer quelle skill utiliser et quelles informations préciser dans **Informations à fournir**.

## Exemples pratiques
- `/select-android-skill Je veux créer un client Retrofit avec modèles immuables et gestion des erreurs HTTP en Kotlin.`
- `Quelle skill utiliser pour transformer une maquette HTML en écran Jetpack Compose avec animation au clic sur un bouton ?`
- `J'ai des fuites de coroutines et un CancellationException avalé dans un ViewModel, quelle skill activer ?`
