---
name: using-maps-compose-in-android
description: Guides the use of Maps Compose (com.google.maps.android:maps-compose) and the Google Maps SDK for Android in Jetpack Compose—GoogleMap, camera state, markers, info windows, clustering, map properties and UI settings—plus Maps API key handling with the Secrets Gradle Plugin and key restrictions. Use when a feature displays an interactive Google map, markers or camera control on Android.
---

# Utiliser Maps Compose en Kotlin

## Objectif principal
Fournir à `developer-android` les API confirmées de Maps Compose pour afficher une carte Google, des marqueurs et piloter la caméra en Jetpack Compose, avec une gestion correcte de la clé d'API Maps (jamais en clair dans le dépôt). Le client **affiche** des lieux fournis par le serveur ; il ne calcule aucune règle métier (zones de livraison, tarification, éligibilité).

## Déclencheurs
- Carte interactive, marqueurs, regroupement de marqueurs (clustering), centrage de caméra.
- Affichage de lieux ou d'un itinéraire reçus de l'API.

## Données d'entrée
- **Obligatoire :** données à afficher (points, titres) et interaction voulue (sélection, déplacement de caméra).
- **Optionnel :** `minSdk`, besoin de position de l'utilisateur (voir `developer-android-lib-location` si elle existe), identifiant de carte (Map ID) pour `AdvancedMarker`.

## Disponibilité
- **Coordonnées :** `com.google.maps.android:maps-compose:9.0.1` (dernière version consultée, publiée le 2026-10-08) ; optionnels `maps-compose-utils:9.0.1` (Clustering, métadonnées Street View) et `maps-compose-widgets:9.0.1` (`ScaleBar`, `DisappearingScaleBar`). Le Maps SDK for Android et sa bibliothèque d'utilitaires arrivent **en transitif** : ne plus les déclarer séparément (confirmé).
- **Version majeure 9.0.0 (2026-10-01) : changement cassant**, migration de `android-maps-ktx` vers `android-maps-utils` (détails de migration non lus : à vérifier avant mise à jour depuis 8.x).
- **`minSdk` :** 24+ pour Maps Compose (confirmé). Maps SDK seul : `play-services-maps:20.1.0` d'après l'exemple du guide, `minSdk` 23+, `compileSdk` 34+, `buildFeatures { buildConfig = true }` (confirmé ; version « dernière » non confirmée).
- **Catalogue `libs.versions.toml` :** `maps-compose = "9.0.1"` et `maps-compose = { group = "com.google.maps.android", name = "maps-compose", version.ref = "maps-compose" }` ; plugin `com.google.android.libraries.mapsplatform.secrets-gradle-plugin` version `2.0.1` (confirmé). Ajout de dépendance : demander l'accord de l'utilisateur / ne pas modifier les fichiers Gradle ici (rôle de `developer-android`).
- **Clé d'API (jamais en clair) :** fichier `secrets.properties` **ignoré par Git** contenant `MAPS_API_KEY=...` ; fichier `local.defaults.properties` commitable avec une valeur factice `MAPS_API_KEY=DEFAULT_API_KEY` ; configuration du plugin `propertiesFileName = "secrets.properties"`, `defaultPropertiesFileName = "local.defaults.properties"` (confirmé). Le plugin fournit le placeholder `${MAPS_API_KEY}` au manifeste.
- **Manifeste :**
  ```xml
  <meta-data android:name="com.google.android.geo.API_KEY" android:value="${MAPS_API_KEY}" />
  ```
  (nom hérité `com.google.android.maps.v2.API_KEY` accepté, un seul des deux). Entrée `com.google.android.gms.version` = `@integer/google_play_services_version` (confirmé par le guide de configuration ; à vérifier si encore requise avec le dernier SDK).
- **Permissions :** aucune pour afficher la carte. `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` seulement pour la couche « ma position » (optionnelles, demandées à l'exécution ; voir `developer-android-params`). `WRITE_EXTERNAL_STORAGE` inutile (Play services récents).
- **Appareil :** Android 6.0+ avec **API Google / Google Play services** ; l'émulateur doit avoir une image « Google Play ». Sans Play services : la carte ne s'affiche pas (prévoir un état de repli).

## Instructions de fonctionnement
- **Carte (confirmé) :**
  ```kotlin
  val cameraPositionState = rememberCameraPositionState {
      position = CameraPosition.fromLatLngZoom(LatLng(1.35, 103.87), 10f)
  }
  GoogleMap(modifier = Modifier.fillMaxSize(), cameraPositionState = cameraPositionState)
  ```
- **Configuration :** `MapProperties(...)` et `MapUiSettings(...)` à privilégier ; valeurs figées à la création (ex. Map ID) via `googleMapOptionsFactory = { GoogleMapOptions().mapId("...") }` (confirmé).
- **Marqueurs :** le README consulté ne montre que `AdvancedMarker(state = MarkerState(position = ...), title = ...)` avec un `mapId` (ex. `"DEMO_MAP_ID"` en test) ; `rememberUpdatedMarkerState(position = ...)` pour mettre à jour la position ; `MarkerInfoWindow` / `MarkerInfoWindowContent` pour du contenu Compose. **`Marker`, `rememberMarkerState`, `MarkerComposable` : non confirmés par la page lue, à vérifier** avant usage.
- **Caméra :** `cameraPositionState.move(CameraUpdateFactory.zoomIn())` (confirmé). Les opérations de caméra doivent attendre le chargement : `onMapLoaded = { mapLoaded = true }` puis `LaunchedEffect` conditionné (confirmé). `animate(...)` suspendante : non confirmée par la page lue, à vérifier.
- **Clustering :** `Clustering(items = items, onClusterClick = ..., onClusterItemClick = ..., clusterContent = ..., clusterItemContent = ...)` (module `maps-compose-utils`, confirmé).
- **Données :** la liste de lieux vient du `ViewModel` en `StateFlow<List<Place>>` (collecte `collectAsStateWithLifecycle()`) ; **cache local d'abord** (Room via `developer-front-cache`), rafraîchi par le serveur. Ne pas recréer la `CameraPositionState` à chaque recomposition ; l'hisser/`rememberSaveable` si l'état doit survivre.
- **Coroutines :** `LaunchedEffect(places)` pour ajuster la caméra aux limites (`LatLngBounds`, à vérifier) après `onMapLoaded`.
- **Accessibilité (TalkBack) :** la carte est difficile d'accès ; toujours offrir une **liste équivalente** (même contenu, éléments focalisables avec libellés) et des alternatives aux gestes (boutons zoom). Titre/snippet des marqueurs et `contentDescription` de la carte dans `strings.xml` ; `contentDescription` du composable carte : non confirmé, à vérifier. Cibles tactiles ≥ 48 dp pour les contrôles propres.
- **Confidentialité :** la position utilisateur est une donnée personnelle ; ne l'activer que si utile, avec justification (voir `security-data-privacy`).

## Déroulé
1. Vérifier l'absence de dépendance déjà présente ; obtenir l'accord pour l'ajout.
2. Configurer la clé via le Secrets Gradle Plugin (fichiers ignorés par Git) et le placeholder du manifeste.
3. Afficher `GoogleMap` avec `cameraPositionState`, puis marqueurs depuis le `StateFlow`.
4. Ajouter clustering / info windows ; fournir la liste alternative accessible.
5. Restreindre la clé dans Google Cloud (voir ci-dessous) et tester sur appareil avec Play services.

## Format de sortie
Écran Compose + `ViewModel` + diff `libs.versions.toml`/manifeste/`secrets` (sans valeur de clé) + textes `strings.xml` + points à vérifier (Marker vs AdvancedMarker, clé restreinte).

## Règles de qualité
- **Clé d'API Maps :** jamais dans le code, le manifeste commité ni le dépôt ; `secrets.properties` dans `.gitignore`. Une clé embarquée reste extractible de l'APK : la **restreindre** (confirmé par les bonnes pratiques Google) :
  - restriction **Applications Android** : nom de paquet + empreinte **SHA-1** du certificat de signature (certificat de débogage pour les tests uniquement ; avec Play App Signing, utiliser l'empreinte fournie par Google) ;
  - restriction **API** : n'autoriser que les API réellement utilisées (ex. Maps SDK for Android) ;
  - prévoir la **rotation** (les apps mobiles ne remplacent la clé qu'à la mise à jour) ; examiner l'usage avant de supprimer l'ancienne clé.
  Pour la liste de contrôle sécurité : `security-supply-chain` (secrets), `security-mobile-audit`.
- Cache local d'abord pour les lieux ; serveur = source de vérité ; aucune règle métier (zones, prix, éligibilité) dupliquée côté client.
- Textes dans `strings.xml` ; aucune API inventée ; pas de bibliothèque de cartes tierce (Mapbox, OSM…) : décision de l'utilisateur.

## Gestion des exceptions
- **Carte grise / vide :** clé absente, mal restreinte (mauvais SHA-1 / paquet) ou API non activée ; vérifier Logcat (message du Maps SDK, non lu ici).
- **Play services absent ou ancien :** carte indisponible ; afficher la liste de repli.
- **Émulateur sans Google Play :** carte non fonctionnelle.
- **Mise à jour majeure (9.x) :** lire les notes de version avant de monter depuis 8.x.
- **Dépréciations :** non confirmées dans les pages lues ; `Marker` vs `AdvancedMarker` à vérifier.

## Exemples pratiques (non compilés)
```kotlin
@Composable
fun PlacesMap(places: List<Place>, modifier: Modifier = Modifier) {
    val cameraPositionState = rememberCameraPositionState {
        position = CameraPosition.fromLatLngZoom(LatLng(48.8566, 2.3522), 11f)
    }
    GoogleMap(
        modifier = modifier,
        cameraPositionState = cameraPositionState,
        googleMapOptionsFactory = { GoogleMapOptions().mapId("DEMO_MAP_ID") }, // Map ID réel via config
        uiSettings = MapUiSettings(mapToolbarEnabled = false),
    ) {
        places.forEach { place ->
            AdvancedMarker(
                state = MarkerState(position = LatLng(place.lat, place.lng)),
                title = place.name,
            )
        }
    }
}
```
`Place` est un modèle de l'app ; `MarkerState` dans une boucle non mémorisé : à optimiser/vérifier. À faire valider par `developer-android` (non compilé).

## Sources (consultées le 2026-11-28 ; Maps Compose 9.0.1, `play-services-maps` 20.1.0 cité par le guide)
- https://github.com/googlemaps/android-maps-compose (et README brut `main`)
- https://github.com/googlemaps/android-maps-compose/releases
- https://developers.google.com/maps/documentation/android-sdk/config
- https://developers.google.com/maps/api-security-best-practices
- Non lus : guide de démarrage Maps SDK complet, référence `GoogleMap`/`Marker`, détails de la migration 9.0.0, tarification/quotas.
