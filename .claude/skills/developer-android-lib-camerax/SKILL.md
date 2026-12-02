---
name: using-camerax-in-android
description: Guides the use of CameraX (androidx.camera) in Kotlin and Jetpack Compose—ProcessCameraProvider, Preview, ImageCapture, ImageAnalysis, VideoCapture, CameraXViewfinder composable, CAMERA permission, lifecycle binding and Camera2 interop. Use when a feature takes photos, records video, scans a camera feed or shows a camera preview.
---

# Utiliser CameraX en Kotlin et Compose

## Objectif principal
Fournir à `developer-android` les API confirmées pour afficher un aperçu caméra, capturer photo/vidéo et analyser les images, avec cycle de vie géré par CameraX. Équivalent Swift : AVFoundation (capture caméra).

## Déclencheurs
- Prise de photo, enregistrement vidéo, scan (QR, document, texte) depuis la caméra.
- Aperçu caméra dans un écran Compose.
- Analyse d'images en temps réel (voir `developer-android-lib-ml-kit`).
- Simple sélection d'une photo existante : utiliser plutôt `developer-android-lib-photo-picker`.

## Données d'entrée
- **Obligatoire :** cas d'usage (photo, vidéo, analyse), caméra avant/arrière.
- **Optionnel :** `minSdk`/`compileSdk`, extensions (HDR, portrait), stockage de sortie.

## Disponibilité
- Gradle (même version pour tous les artefacts) : `androidx.camera:camera-core`, `camera-camera2`, `camera-lifecycle`, `camera-view` (`PreviewView`, `LifecycleCameraController`), `camera-compose` (`CameraXViewfinder`), `camera-video`, `camera-extensions`, `camera-mlkit-vision`. Version stable consultée : **1.7.0** (2026-11-18). Déclarer une seule fois la version dans `libs.versions.toml`.
- `minSdk` : les notes de version indiquent API 23 depuis 1.5.0 ; la page d'architecture cite encore Android 7.0 (API 24) : **à vérifier** avant de fixer `minSdk`.
- 1.7.0 est compilé en bytecode Java 11 (cible JVM ≥ 11, désucrage possible). Notes 1.7.0-alpha02 : les utilisateurs de Compose ont besoin de `compileSdk` 37 et AGP 9.2.0+ (à revalider sur la 1.7.0 stable).
- `camera-viewfinder` : pas de version stable (1.3.0-beta02 / 1.4.0-alpha07) ; le composable `CameraXViewfinder` est dans `camera-compose`.
- Manifeste : `<uses-permission android:name="android.permission.CAMERA"/>` ; `<uses-feature android:name="android.hardware.camera" android:required="false"/>` si la caméra n'est pas indispensable (déclaration usuelle, **à vérifier** sur la doc). `WRITE_EXTERNAL_STORAGE` seulement avant Android 10 pour enregistrer en fichier ; préférer `MediaStore`/stockage app.
- Aucune clé d'API.

## Instructions de fonctionnement
- **Deux modèles :** `LifecycleCameraController` (le plus simple : gère initialisation, rotation, tap-to-focus, pinch-to-zoom ; cas par défaut `Preview`, `ImageCapture`, `ImageAnalysis`, `setEnabledUseCases()` pour activer `VideoCapture`) ou `ProcessCameraProvider` (plus de contrôle : `Preview.Builder().build()`, `ImageCapture.Builder()`, `bindToLifecycle(lifecycleOwner, cameraSelector, vararg useCases)`).
- **Cycle de vie :** tout lier en **un seul** appel `bindToLifecycle`. `unbindAll()` si cycle de vie personnalisé. Combinaisons : une instance de `Preview`, `VideoCapture`, `ImageAnalysis`, `ImageCapture` ; avec extensions seul `ImageCapture`+`Preview` garanti. Combinaison incompatible : erreur au premier `createCaptureSession()`.
- **Compose :** `CameraXViewfinder(surfaceRequest, modifier, implementationMode, coordinateTransformer, alignment, contentScale)` ; modèle courant : le `ViewModel` expose les `SurfaceRequest` du `Preview` en `StateFlow`, l'UI les collecte (`collectAsState`/`collectAsStateWithLifecycle`). Surcharge avec gestes (zoom, focus, flash écran) : à vérifier dans la référence. Alternative : `AndroidView` + `PreviewView`.
- **Permission :** `rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission())` avec `Manifest.permission.CAMERA`, demandée en contexte ; n'afficher l'aperçu qu'après octroi ; refus : écran explicatif + lien vers les réglages.
- **Capture :** `ImageCapture.takePicture(outputOptions, executor, OnImageSavedCallback)` (`CAPTURE_MODE_MINIMIZE_LATENCY` cité) ; l'API exacte des callbacks est **à vérifier** dans la référence ; encapsuler dans une fonction `suspend` avec `suspendCancellableCoroutine`.
- **Analyse / ML :** `ImageAnalysis` fournit des tampons CPU ; ne jamais bloquer le thread principal ; fermer chaque `ImageProxy`.
- **Interop Camera2 :** `Camera2CameraInfo`, `Camera2CameraControl`, `Camera2Interop.Extender` sont expérimentaux (`@ExperimentalCamera2Interop`) : à éviter sauf nécessité, tests supplémentaires.
- **Accessibilité :** libellé (`contentDescription`) sur les boutons déclencheur/bascule caméra, zone tactile ≥ 48 dp, retour sonore/haptique (voir `developer-android-lib-haptics`), alternative sans caméra (import photo).
- **Confidentialité :** indicateurs système de caméra actifs ; ne pas enregistrer ni envoyer d'image sans consentement ; images : stockage privé, EXIF (localisation) à retirer avant envoi (**à vérifier** selon besoin).

## Déroulé
1. Choisir contrôleur ou provider ; déclarer permission/feature.
2. Écran Compose : permission → aperçu → capture ; état hissé dans le `ViewModel`.
3. Sauvegarder (fichier privé ou `MediaStore`), envoyer au serveur via la couche réseau.
4. Tester : permission refusée, caméra absente, rotation, mise en arrière-plan, appareils bas de gamme.

## Format de sortie
Dépendances du catalogue, extraits manifeste, `ViewModel` + composable, fonction de capture `suspend`, points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord :** les médias capturés sont stockés localement et listés depuis le cache (Room) pendant l'envoi ; reprise d'envoi via `developer-android-lib-workmanager`.
- Tous les textes dans `strings.xml` ; aucune règle métier dupliquée côté client (validation/quotas côté serveur) ; aucun secret en dur.
- Aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Pas de caméra / émulateur :** l'émulateur fournit une caméra virtuelle ; comportements réels (capteurs, extensions, niveaux matériels) à valider sur appareil.
- **Permission refusée définitivement :** réglages de l'app.
- **Dépréciations :** non relevées dans les pages consultées (à vérifier).
- **Alternatives :** Photo Picker (import), intent `ACTION_IMAGE_CAPTURE` (sans permission caméra dans l'app, usage non consulté : à vérifier).

## Exemples pratiques (non compilés)
```kotlin
class CameraViewModel : ViewModel() {
    private val _surfaceRequest = MutableStateFlow<SurfaceRequest?>(null)
    val surfaceRequest: StateFlow<SurfaceRequest?> = _surfaceRequest

    private val preview = Preview.Builder().build().apply {
        setSurfaceProvider { request -> _surfaceRequest.value = request }
    }

    suspend fun bind(context: Context, owner: LifecycleOwner) {
        val provider = ProcessCameraProvider.awaitInstance(context) // à vérifier (camera-lifecycle)
        provider.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, preview)
    }
}

@Composable
fun CameraPreview(vm: CameraViewModel) {
    val request by vm.surfaceRequest.collectAsStateWithLifecycle()
    request?.let { CameraXViewfinder(surfaceRequest = it, modifier = Modifier.fillMaxSize()) }
}
```
Vérification (compilation, `awaitInstance`, test appareil) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/media/camera/camerax/architecture (use cases, contrôleur/provider, cycle de vie, permissions, dépendances, interop)
- https://developer.android.com/jetpack/androidx/releases/camera (1.7.0, minSdk 23, Java 11, Compose compileSdk 37)
- Résultat de recherche sur `CameraXViewfinder` (référence `androidx.camera.compose`, billet CameraX 1.4.0) — signature à revalider
- Référence : CameraX 1.7.0, Android 7.0+.
