---
name: using-avkit-in-swift
description: Guides the use of the native AVKit framework in Swift 6 and SwiftUI—VideoPlayer, AVPlayerViewController wrapped for SwiftUI, Picture in Picture, AVRoutePickerView (AirPlay), playback controls, Now Playing integration and audio session hand-off to AVFoundation. Use when a feature plays video or audio with system playback controls on iOS 17+.
---

# Utiliser AVKit en Swift 6

## Objectif principal
Fournir à `developer-swift` le lecteur vidéo avec contrôles système (plein écran, AirPlay, PiP) en SwiftUI et Swift 6 strict. Le moteur de lecture, la session audio et la capture restent dans AVFoundation (`developer-swift-lib-avfoundation`).

## Déclencheurs
- Lire une vidéo/un flux avec contrôles standard.
- Picture in Picture, AirPlay (`AVRoutePickerView`), informations « En lecture ».
- Remplacer un lecteur maison par `VideoPlayer`.

## Données d'entrée
- **Obligatoire :** source (URL distante signée ou fichier local) et besoin de contrôles/PiP.
- **Optionnel :** lecture en arrière-plan, sous-titres, iOS minimal (défaut : 17).

## Disponibilité
- `import AVKit` (+ `import AVFoundation`) ; `VideoPlayer` (SwiftUI) **iOS 14.0** ; `AVPlayerViewController` iOS 8.0 ; `AVPictureInPictureController` iOS 9.0 ; `AVRoutePickerView` iOS 11.0 ; `updatesNowPlayingInfoCenter` iOS 10.0 (confirmés).
- **Capacités/Info.plist :** PiP et audio en arrière-plan demandent `UIBackgroundModes` avec le mode audio (valeur à vérifier) et une session audio `.playback` (AVFoundation). Aucune permission pour la seule lecture.

## Instructions de fonctionnement
- **SwiftUI :** `VideoPlayer(player: AVPlayer(url:))` (`init(player:)` confirmé) ; créer le `AVPlayer` une fois (`@State`), jamais dans `body`. `play()`/`pause()` sur le `AVPlayer`.
- **Plus de contrôle :** envelopper `AVPlayerViewController` (`player`, `showsPlaybackControls`, `allowsPictureInPicturePlayback`, `delegate` : confirmés) dans un `UIViewControllerRepresentable`.
- **PiP :** `allowsPictureInPicturePlayback` + session audio `.playback` + mode d'arrière-plan ; restauration de l'interface via le délégué (méthode à vérifier).
- **AirPlay :** `AVRoutePickerView` (UIKit) enveloppé.
- **Now Playing :** `updatesNowPlayingInfoCenter` (confirmé) ; Remote Command Center : voir MediaPlayer (hors périmètre, à vérifier).
- **Swift 6 :** `AVPlayer` et vues AVKit s'utilisent depuis `@MainActor` ; observer l'état avec `AVPlayerItem.status` via `Observation`/`AsyncStream` et valeurs `Sendable` ; arrêter/relâcher le lecteur à la disparition de la vue (`onDisappear`).
- **Accessibilité :** les contrôles système sont accessibles ; fournir sous-titres/audio descriptions (pistes média), ne pas lancer la lecture automatique avec son, respecter *Réduire les animations* pour les transitions autour du lecteur.
- **Confidentialité :** contenus protégés (DRM/FairPlay) : voir AVFoundation « Streaming and AirPlay » ; ne pas journaliser les URL signées.

## Déroulé
1. Configurer la session audio (AVFoundation) si audio/PiP/arrière-plan.
2. Créer le `AVPlayer` à partir d'une URL fournie par le serveur.
3. Afficher `VideoPlayer` (ou `AVPlayerViewController`), gérer états de chargement/erreur.
4. Libérer le lecteur ; tester AirPlay/PiP sur appareil.

## Format de sortie
Vue SwiftUI de lecture + éventuel représentable + configuration de session audio.

## Règles de qualité
- Droits de lecture et URL signées décidés par le serveur ; pas de règle d'accès côté client.
- Afficher l'affiche/miniature en cache d'abord ; ne pas lancer le flux avant l'action de l'utilisateur sur réseau payant (`developer-swift-lib-network`).
- Aucun secret en dur (URL/jeton de flux fournis par l'API). Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Lecture en échec (réseau, format) :** observer l'erreur de l'`AVPlayerItem` et proposer Réessayer.
- **Simulateur :** PiP/AirPlay limités ; tester sur appareil.
- **Dépréciations :** aucune confirmée pour `VideoPlayer`.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import AVKit

struct VideoScreen: View {
    @State private var player: AVPlayer?
    let url: URL

    var body: some View {
        Group {
            if let player { VideoPlayer(player: player) } else { ProgressView() }
        }
        .task { player = AVPlayer(url: url) }
        .onDisappear { player?.pause() }
        .accessibilityLabel("Lecteur vidéo")
    }
}
```

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/avkit (+ `/videoplayer`, `/videoplayer/init(player:)`, `/avplayerviewcontroller`, `/avplayerviewcontroller/allowspictureinpictureplayback`, `/avplayerviewcontroller/showsplaybackcontrols`, `/avplayerviewcontroller/updatesnowplayinginfocenter`, `/avpictureinpicturecontroller`, `/avroutepickerview`, `/avplayerviewcontrollerdelegate`)
- https://developer.apple.com/documentation/avfoundation/avplayer
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
