---
name: using-avfoundation-in-swift
description: Guides the use of the native AVFoundation framework in Swift 6—camera capture (AVCaptureSession, AVCapturePhotoOutput, movie and metadata outputs, RotationCoordinator), camera and microphone permissions, AVAudioSession, AVAudioEngine/recorder/player, AVPlayer playback, AVAsset export and speech synthesis. Use when a feature takes photos, records video or audio, scans codes, plays media or configures system audio on iOS 17+.
---

# Utiliser AVFoundation en Swift 6

## Objectif principal
Fournir à `developer-swift` les API AVFoundation confirmées pour capturer (photo, vidéo, audio, codes), lire et traiter des médias, en Swift 6 strict, avec les permissions et les pièges de concurrence (la session de capture n'est pas liée au thread principal). Le serveur reste la source de vérité des médias distants ; le client ne duplique aucune règle métier (durées maximales, quotas, droits).

## Déclencheurs
- Prévisualisation caméra, prise de photo, enregistrement vidéo ou audio, lecture de QR/codes-barres.
- Lecture audio/vidéo (`AVPlayer`), configuration de la session audio (lecture en arrière-plan, mixage, interruptions).
- Export/compression d'un média (`AVAssetExportSession`), synthèse vocale (`AVSpeechSynthesizer`).
- Lecteur prêt à l'emploi avec contrôles : voir `developer-swift-lib-avkit`. Sélection depuis la photothèque : `developer-swift-lib-photosui`.

## Données d'entrée
- **Obligatoire :** type de média (photo, vidéo, audio, lecture) et sources (caméra, micro, fichier, URL).
- **Optionnel :** iOS minimal (défaut : 17), contraintes de format/durée, besoin d'arrière-plan.

## Disponibilité
- `import AVFoundation` ; framework iOS 2.2+. `AVCaptureSession`, `AVCapturePhotoOutput` (iOS 10), `AVCaptureMovieFileOutput`, `AVCaptureMetadataOutput` (iOS 6), `AVCaptureVideoPreviewLayer` : disponibles bien avant iOS 17.
- `AVCaptureDevice.RotationCoordinator` et `AVCaptureConnection.videoRotationAngle` : **iOS 17.0** (confirmé).
- `AVAudioApplication` et `requestRecordPermission(completionHandler:)` : **iOS 17.0** ; `AVAudioSession.requestRecordPermission(_:)` : **déprécié iOS 17.0** (confirmé) → utiliser `AVAudioApplication`.
- **Info.plist :** `NSCameraUsageDescription` (caméra), `NSMicrophoneUsageDescription` (micro, y compris vidéo avec son), `NSPhotoLibraryAddUsageDescription` (enregistrer dans la photothèque) : confirmés. Textes d'usage localisables (`InfoPlist.xcstrings`). Lecture audio en arrière-plan : mode `audio` de `UIBackgroundModes` (clé confirmée, valeur à vérifier).
- Simulateur : **pas de caméra** ; tester sur appareil.

## Instructions de fonctionnement
- **Permission caméra :** `AVCaptureDevice.authorizationStatus(for: .video)` (confirmé) puis `AVCaptureDevice.requestAccess(for: .video)` (`async` importé depuis `requestAccess(for:completionHandler:)`, confirmé iOS 7). États : `.notDetermined`, `.denied`, `.restricted`, `.authorized` ; sur refus, proposer l'ouverture des Réglages, ne pas redemander en boucle.
- **Permission micro :** `AVAudioApplication.requestRecordPermission` ; état via `AVAudioApplication.recordPermission` (confirmé iOS 17). Forme `async` : à vérifier à la compilation.
- **Chaîne de capture :** `AVCaptureSession` + `AVCaptureDeviceInput(device:)` + sorties (`AVCapturePhotoOutput`, `AVCaptureMovieFileOutput`, `AVCaptureVideoDataOutput`, `AVCaptureMetadataOutput`). Appareil : `AVCaptureDevice.default(_:for:position:)` (confirmé) ou `AVCaptureDevice.DiscoverySession`. Configuration entre `beginConfiguration()`/`commitConfiguration()` ; `sessionPreset` pour la qualité.
- **`startRunning()` est bloquant** : l'appeler hors du thread principal (file série dédiée ou acteur). `stopRunning()` à la disparition de la vue.
- **Photo :** `AVCapturePhotoSettings` + `capturePhoto(with:delegate:)` ; résultats via `AVCapturePhotoCaptureDelegate` (callbacks sur file système, pas `@MainActor`). Convertir en `Data` avant de repasser à l'UI.
- **Orientation :** `AVCaptureDevice.RotationCoordinator(device:previewLayer:)` fournit les angles ; appliquer `videoRotationAngle` à la connexion de prévisualisation et de sortie (signature du coordinateur : à vérifier).
- **Prévisualisation SwiftUI :** pas de vue SwiftUI native pour la caméra ; envelopper `AVCaptureVideoPreviewLayer` dans un `UIViewRepresentable` (`layerClass` surchargée). Passer la session via un type isolé (voir ci-dessous).
- **Audio :** `AVAudioSession.sharedInstance().setCategory(_:mode:options:)` (`.playback`, `.playAndRecord`…) puis `setActive`. Observer `AVAudioSession.interruptionNotification` (appel, Siri) et reprendre proprement. Enregistrement : `AVAudioRecorder` ; traitement temps réel : `AVAudioEngine` ; lecture simple : `AVAudioPlayer`.
- **Lecture :** `AVPlayer`/`AVPlayerItem` (iOS 4) ; contrôles prêts à l'emploi via `VideoPlayer` ou `AVPlayerViewController` (skill `developer-swift-lib-avkit`). Streaming hors ligne : « Offline playback and storage » (page non détaillée, à vérifier).
- **Export :** `AVAssetExportSession` pour recompresser/convertir ; vérifier le statut et `error`.
- **Synthèse vocale :** `AVSpeechSynthesizer` (iOS 7).
- **Swift 6 :**
  - `AVCaptureSession` et ses sorties ne sont pas liés à `@MainActor` ; leur conformité `Sendable` n'est pas confirmée (à vérifier). Encapsuler la session dans une classe interne `final class CameraController: @unchecked Sendable` avec **une file série unique** qui sérialise tous les accès (documenter l'invariant), ou un acteur dont seules des valeurs `Sendable` (`Data`, `URL`) sortent.
  - Les délégués AVFoundation s'exécutent hors `@MainActor` : marquer les méthodes `nonisolated` et rebasculer vers le principal avec `Task { @MainActor in … }` ou `AsyncStream`.
  - Exposer l'état (`isRunning`, erreur, dernière photo) via un `@Observable @MainActor`.
- **Accessibilité :** libellé VoiceOver du déclencheur (« Prendre une photo »), retour sonore/haptique de confirmation, ne pas dépendre de la couleur seule, alternative à la caméra (import depuis la photothèque), sous-titres pour les vidéos lues.
- **Confidentialité :** indicateurs système caméra/micro obligatoires ; ne capturer qu'avec une action explicite ; ne pas journaliser les médias ni leurs métadonnées de localisation ; purger les fichiers temporaires.

## Déroulé
1. Choisir le flux (capture, lecture, audio) et déclarer les clés `Info.plist` correspondantes.
2. Vérifier/demander la permission avant de construire la session.
3. Construire la session sur la file dédiée, brancher la prévisualisation, démarrer/arrêter avec le cycle de vie de la vue.
4. Gérer interruptions (`AVCaptureSession.wasInterruptedNotification`, nom à vérifier), rotation, erreurs.
5. Tester sur appareil réel (caméra, micro, interruptions, AirPods).

## Format de sortie
Code Swift 6 (service de capture isolé + vue SwiftUI) + liste des clés `Info.plist` + cas d'erreur couverts.

## Règles de qualité
- Règles métier et données faisant autorité côté serveur ; aucune règle de durée/quota dupliquée côté client ; médias distants : afficher le cache local (miniature/fichier) d'abord, voir `developer-front-cache`.
- Aucun secret en dur (jetons d'upload, clés de streaming) ; URLs signées fournies par le serveur.
- Textes (permissions, erreurs, libellés) dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Permission refusée/restreinte :** écran explicatif + lien vers les Réglages ; ne pas planter.
- **Aucun appareil (simulateur, iPad sans caméra) :** `default(...)` renvoie `nil` : message d'indisponibilité.
- **Interruption (appel, Split View, caméra utilisée ailleurs) :** observer et reprendre/arrêter.
- **Dépréciations :** `AVAudioSession.requestRecordPermission(_:)` (iOS 17) → `AVAudioApplication`.

## Exemples pratiques (non compilés)
```swift
import AVFoundation

func requestCameraAccess() async -> Bool {
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized: return true
    case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
    default: return false
    }
}

final class CameraController: @unchecked Sendable {   // accès sérialisés par `queue`
    private let queue = DispatchQueue(label: "camera.session")
    let session = AVCaptureSession()

    func start() {
        queue.async { [session] in
            session.beginConfiguration()
            session.sessionPreset = .photo
            if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
               let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) {
                session.addInput(input)
            }
            session.commitConfiguration()
            session.startRunning()   // bloquant : jamais sur le thread principal
        }
    }
    func stop() { queue.async { [session] in session.stopRunning() } }
}
```
Ajout des sorties, prévisualisation `UIViewRepresentable` et `RotationCoordinator` : à écrire et valider sur appareil.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/avfoundation (+ `/avcapturesession`, `/avcapturephotooutput`, `/avcapturedevice`, `/avcapturedevice/rotationcoordinator`, `/avcapturemoviefileoutput`, `/avcapturevideopreviewlayer`, `/avcapturemetadataoutput`, `/avcapturedevice/authorizationstatus(for:)`, `/avcapturedevice/requestaccess(for:completionhandler:)`, `/avassetexportsession`, `/avplayer`)
- https://developer.apple.com/documentation/avfaudio (+ `/avaudioapplication`, `/avaudiosession`, `/avaudioengine`, `/avaudiorecorder`, `/avaudioplayer`, `/avspeechsynthesizer`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nscamerausagedescription (+ microphone, photolibraryadd)
- Non lus : guides de capture détaillés, WWDC. Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
