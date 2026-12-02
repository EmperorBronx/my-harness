---
name: using-media3-in-android
description: Guides the use of Jetpack Media3 (ExoPlayer, media3-ui-compose, media3-session) for audio and video playback in Kotlin and Jetpack Compose—player lifecycle, Player composable, MediaItem, network stacks, caching, background playback with MediaSessionService, permissions and manifest. Use when a feature plays streamed or local audio/video on Android (minSdk 26).
---

# Utiliser Media3 (ExoPlayer) pour la lecture en Kotlin

## Objectif principal
Fournir à `developer-android` les API Media3 confirmées par la documentation officielle pour lire de l'audio/vidéo avec ExoPlayer, afficher le lecteur en Compose, gérer le cycle de vie, le réseau, le cache et la lecture en arrière-plan.

## Déclencheurs
- Lecteur vidéo ou audio, liste de lecture, sous-titres.
- Lecture en arrière-plan avec notification et contrôles système (écran verrouillé, Bluetooth, Wear OS).
- Choix de la pile réseau ou d'un cache de médias.

## Données d'entrée
- **Obligatoire :** type de média (audio/vidéo), source (réseau HTTP(S) ou local), formats (progressif, HLS, DASH).
- **Optionnel :** lecture en arrière-plan, hors ligne, sous-titres, authentification des flux, tailles d'écran (tablette, pliable).

## Disponibilité
- Version stable consultée : **`androidx.media3` 1.11.1** (10 septembre 2026). Candidate : 1.12.0-rc01 (25 novembre 2026), non stable. **Tous les modules doivent avoir la même version.**
- `minSdk` : 23 depuis 1.9.0 ; 1.12.0-alpha01 le passe à **24** ; compatible avec le `minSdk` 26 du projet.
- Artefacts (groupe `androidx.media3`) : `media3-exoplayer`, `media3-exoplayer-hls` / `-dash` (formats), `media3-ui` (Vues), `media3-ui-compose` (état + `PlayerSurface`/`ContentFrame`), `media3-ui-compose-material3` (composables `Player`, `MiniController` ; dépend du précédent : n'inclure qu'un des deux), `media3-session` (arrière-plan), `media3-common`, `media3-datasource-okhttp` (pile OkHttp optionnelle).
- Catalogue `libs.versions.toml` (à ajouter par `developer-android`) :
  ```toml
  [versions]
  media3 = "1.11.1"
  [libraries]
  androidx-media3-exoplayer = { group = "androidx.media3", name = "media3-exoplayer", version.ref = "media3" }
  androidx-media3-ui-compose-material3 = { group = "androidx.media3", name = "media3-ui-compose-material3", version.ref = "media3" }
  androidx-media3-session = { group = "androidx.media3", name = "media3-session", version.ref = "media3" }
  ```
- Java 8 minimum (`compileOptions`), plugin Compose pour l'UI.
- `compileSdk` : hypothèse = dernière version stable (à confirmer).
- **Permissions et manifeste :** lecture au premier plan en HTTPS : aucune permission propre à Media3 en dehors de `INTERNET` (**à vérifier**, non détaillé dans les pages consultées). Lecture en arrière-plan :
  ```xml
  <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
  <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
  <service android:name=".PlaybackService" android:foregroundServiceType="mediaPlayback" android:exported="true">
      <intent-filter>
          <action android:name="androidx.media3.session.MediaSessionService"/>
          <action android:name="android.media.browse.MediaBrowserService"/>
      </intent-filter>
  </service>
  ```
  `POST_NOTIFICATIONS` (Android 13+) pour la notification média : **à vérifier**. Reprise de lecture : récepteur `androidx.media3.session.MediaButtonReceiver` + `onPlaybackResumption` obligatoire. Aucune clé d'API.

## Instructions de fonctionnement
- **Création :** `val player = ExoPlayer.Builder(context).build()` ; l'instance doit être utilisée depuis **un seul thread** (le thread principal par défaut, obligatoire avec l'UI) ; sinon `IllegalStateException` « Player is accessed on the wrong thread ».
- **Lecture :** `player.setMediaItem(MediaItem.fromUri(uri)); player.prepare(); player.play()` ; liste de lecture via `addMediaItem` ; contrôles `play`, `pause`, `seekTo`, `next`, `setRepeatMode`, `setPlaybackParameters`. **Libérer** avec `player.release()` dès que le lecteur n'est plus utile (décodeurs limités).
- **Compose :** avec `media3-ui-compose-material3`, `Player(player = player, modifier = ..., contentScale = ContentScale.Fit)` (voir import : `androidx.media3.common.Player` pour l'instance, `androidx.media3.ui.compose.material3.Player` pour le composable). Slots `topControls`, `centerControls`, `bottomControls` avec `PlayerDefaults`. Avec `media3-ui-compose` seul : `PlayerSurface`, `ContentFrame`, holders d'état `PlayPauseButtonState`, `CurrentMediaItemState`, `PlaylistState`, `ErrorState` (fonctions `remember…State` : noms exacts **à vérifier**).
- **Cycle de vie (principe) :** créer le lecteur dans un `ViewModel`/état hissé ou un `DisposableEffect`, mettre en pause quand l'écran passe en arrière-plan (sauf service de lecture), appeler `release()` à la destruction. Le détail (API 24+ `onStart`/`onStop`) n'est pas dans les pages consultées : **à vérifier**.
- **Écouter l'état :** `Player.Listener` (`onPlaybackStateChanged`, `onPlayerError`, `onCues`) ; le convertir en `StateFlow` de l'UI dans le `ViewModel`.
- **Arrière-plan :** `class PlaybackService : MediaSessionService()` ; créer `ExoPlayer` + `MediaSession.Builder(this, player).build()` dans `onCreate`, les libérer dans `onDestroy`, `onGetSession` retourne la session ; l'UI se connecte via `MediaController`. La notification `MediaStyle` est automatique (métadonnées via `MediaItem.Builder().setMediaMetadata(...)`). Après 10 min en pause/arrêt/erreur, le service quitte le premier plan. Pour un catalogue : `MediaLibraryService`.
- **Sécurité des contrôleurs :** 1.11 : le `onConnect` par défaut donne un accès en lecture seule aux contrôleurs non fiables ; `MediaSession.Callback.onConnectAsync` ajouté ; ne jamais rejeter le contrôleur de notification multimédia. Identifier les contrôleurs de confiance avec `ControllerInfo.isTrusted()`.
- **Réseau :** `DefaultHttpDataSource` (pile intégrée) par défaut ; `HttpEngine` recommandé API 34+ ; Cronet via Play services ; OkHttp (`media3-datasource-okhttp`, < 1 Mo). Injecter via `DefaultMediaSourceFactory(context).setDataSourceFactory(...)`. Réutiliser un seul `OkHttpClient`/moteur dans toute l'app. En-têtes d'authentification : `ResolvingDataSource.Factory(...)` avec jeton lu au dernier moment (jamais codé en dur).
- **Cache :** `SimpleCache` (singleton, répertoire dédié) + `LeastRecentlyUsedCacheEvictor` + `StandaloneDatabaseProvider` + `CacheDataSource.Factory().setCache(cache).setUpstreamDataSourceFactory(...)`. Pour le hors ligne durable : guide « Downloading media » (non lu : **à vérifier**).
- **Mise en page :** `ContentScale.Fit` par défaut (lettre/pilier) ; `Crop` seulement sur choix de l'utilisateur ; appliquer `windowInsetsPadding(WindowInsets.safeDrawing…)` aux contrôles en edge-to-edge (Android 15+) ; mode immersif via `WindowInsetsControllerCompat` dans un `DisposableEffect`. Pour fenêtres variables, `derivedMediaQuery` est **expérimental** (opt-in).
- **Accessibilité :** libellés de contrôle (lecture/pause, avance/retour) via `strings.xml` si composables personnalisés ; les composables Material 3 de Media3 portent leurs descriptions (à confirmer pour la localisation : **à vérifier**) ; sous-titres/légendes via `onCues`/`PlayerView` (`SubtitleView`) ; ne pas lancer la lecture automatique sonore sans contrôle ; cibles ≥ 48 dp ; contrôles lisibles à police 200 % ; respecter le focus TalkBack et les réglages « réduire les animations ». `android:keepScreenOn="true"` pour la vidéo.

## Déroulé
1. Confirmer type de média, formats et besoin d'arrière-plan ; ajouter les modules nécessaires (même version).
2. Hisser le lecteur (ViewModel/service), exposer l'état en `StateFlow`.
3. Brancher l'UI Compose ; gérer insets, rotation, mode immersif.
4. Configurer pile réseau, en-têtes d'authentification, cache.
5. Ajouter service, permissions et manifeste si arrière-plan ; tester sur appareil réel (Bluetooth, écran verrouillé).

## Format de sortie
Code Kotlin (lecteur, composable, éventuel `PlaybackService`), fragments de manifeste, entrées `strings.xml`, lignes de catalogue Gradle à ajouter, points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord** : métadonnées (titre, pochette, durée) lues du cache local puis rafraîchies depuis le serveur (source de vérité) ; `onPlaybackResumption` doit utiliser des données locales (le réseau peut être indisponible au démarrage).
- Textes (titres, erreurs de lecture, descriptions des contrôles) dans `strings.xml`.
- Aucune règle métier dupliquée : droits d'accès au contenu, limites de qualité et DRM décidés par le serveur ; le client lit l'URL (idéalement signée et à courte durée) fournie par le serveur.
- Aucun secret en clair : pas de jeton ou clé de signature dans le dépôt ni dans les URL journalisées.
- Une seule instance de lecteur par session ; toujours `release()`.

## Gestion des exceptions
- **Retraits 1.11 :** `androidx.media3.exoplayer.MetadataRetriever` et `MediaExtractorCompat` supprimés (utiliser `androidx.media3.inspector`) ; `DummyTrackOutput`/`DummyExtractorOutput` supprimés (`DiscardingTrackOutput`, `NoOpExtractorOutput`) ; `C.generateAudioSessionIdV21` supprimé (`Util.generateAudioSessionId`). 1.10 : `FrameExtractor` déplacé vers `media3-inspector-frame` ; `LottieOverlay` vers `media3-effect-lottie`. À venir en 1.12 : `TextureAssetLoader` supprimé (`RawAssetLoader`), `DEFAULT_TRACK_BLACKLIST_MS` → `DEFAULT_TRACK_EXCLUSION_MS`.
- **Erreur de lecture :** écouter `onPlayerError`, afficher un état d'erreur localisé avec relance ; `LoadErrorHandlingPolicy` pour ajuster les tentatives.
- **Mauvais thread :** `IllegalStateException` ; centraliser les appels sur le thread du lecteur.
- **Émulateur vs appareil :** décodeurs matériels, DRM, HDR et Bluetooth à valider sur appareil.
- **Notification absente :** vérifier `POST_NOTIFICATIONS` et la liste de lecture non vide (la notification n'existe qu'avec des `MediaItem`).

## Exemples pratiques
- « Écran de lecture vidéo Compose avec `Player` Material 3, contrôles hors barres système, lecteur libéré à la sortie. »
- « Lecture audio en arrière-plan avec `MediaSessionService`, notification et reprise après redémarrage. »

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/media3 (1.11.1, minSdk, changements ; page partiellement lue : 100 000 premiers caractères)
- https://developer.android.com/media/media3/exoplayer/hello-world
- https://developer.android.com/media/media3/ui/compose
- https://developer.android.com/media/media3/ui/compose-scaling
- https://developer.android.com/media/media3/session/background-playback
- https://developer.android.com/media/media3/exoplayer/network-stacks
- https://developer.android.com/media/media3/exoplayer/customization
- https://developer.android.com/jetpack/androidx/versions (media3 stable/RC)
- Rédigée sur Media3 1.11.1 ; exemples **non compilés**.
