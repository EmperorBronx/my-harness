---
name: using-speech-in-swift
description: Guides the use of the native Speech framework in Swift 6—SFSpeechRecognizer with authorization and on-device recognition (iOS 10+), and the new SpeechAnalyzer, SpeechTranscriber, DictationTranscriber and AssetInventory (iOS 26) for streaming transcription, plus microphone permission and Info.plist keys. Use when a feature transcribes speech to text from audio files or the microphone on iOS 17+.
---

# Utiliser Speech en Swift 6

## Objectif principal
Fournir à `developer-swift` la transcription vocale avec le framework Speech : l'API historique `SFSpeechRecognizer` (cible iOS 17) et la nouvelle API `SpeechAnalyzer` (iOS 26), en Swift 6 strict. La capture audio est dans AVFoundation (`developer-swift-lib-avfoundation`).

## Déclencheurs
- Dictée, sous-titres, notes vocales transcrites, commandes vocales dans l'app.
- Transcription d'un fichier audio ou en direct depuis le micro.

## Données d'entrée
- **Obligatoire :** source audio (fichier/micro), langue(s), besoin d'hors ligne.
- **Optionnel :** résultats partiels, iOS minimal (défaut : 17).

## Disponibilité
- `import Speech` ; `SFSpeechRecognizer`, `requestAuthorization(_:)`, `SFSpeechURLRecognitionRequest`, `SFSpeechAudioBufferRecognitionRequest`, `SFSpeechRecognitionTask` : **iOS 10.0** ; `supportsOnDeviceRecognition`, `requiresOnDeviceRecognition` : iOS 13.0 ; **`SpeechAnalyzer`, `SpeechTranscriber`, `DictationTranscriber`, `SpeechDetector`, `AssetInventory` : iOS 26.0** (tous confirmés).
- **Info.plist :** `NSSpeechRecognitionUsageDescription` (confirmé) + `NSMicrophoneUsageDescription` si micro. Aucune capacité Xcode.
- iOS 26 : les modèles de langue sont des **assets téléchargés** et gérés par le système (`AssetInventory`, confirmé).

## Instructions de fonctionnement
- **Autorisation (historique) :** `SFSpeechRecognizer.requestAuthorization(_:)` (confirmé) ; état `authorizationStatus()` (confirmé). La reconnaissance serveur peut envoyer l'audio à Apple : préférer `requiresOnDeviceRecognition = true` si `supportsOnDeviceRecognition` (confirmés) ; informer l'utilisateur.
- **Fichier :** `SFSpeechURLRecognitionRequest(url:)` + `recognitionTask(with:)` ; **flux micro :** `SFSpeechAudioBufferRecognitionRequest` alimenté par un tap `AVAudioEngine`.
- **iOS 26 :** vérifier `SpeechTranscriber.isAvailable` et `supportedLocales`/`installedLocales` (confirmés) ; installer les assets (`AssetInventory.assetInstallationRequest(supporting:)`, confirmé) ; créer `SpeechTranscriber(locale:preset:)` (confirmé) puis `SpeechAnalyzer(modules:)` (init : à vérifier), démarrer avec `start(inputSequence:)` (confirmé) et consommer `transcriber.results` (séquence asynchrone, confirmé). `DictationTranscriber` : repli si `SpeechTranscriber` n'est pas disponible (confirmé dans la doc).
- **Limites :** réservation de langues `AssetInventory.reserve(locale:)`, `maximumReservedLocales` (confirmés).
- **Swift 6 :** isoler dans un acteur `TranscriptionService` ; exposer un `AsyncStream<String>` de texte partiel/final ; annuler tâche et moteur audio en quittant l'écran. `SFSpeechRecognitionTask` : callbacks hors `@MainActor`.
- **Accessibilité :** la transcription améliore l'accessibilité ; fournir un retour visuel de l'écoute, texte éditable, ne pas dépendre de la voix seule.
- **Confidentialité :** deux permissions (micro + reconnaissance) ; justifier clairement ; reconnaissance sur appareil de préférence ; ne pas conserver l'audio ; ne pas journaliser les transcriptions.

## Déroulé
1. Déclarer les clés ; demander micro puis reconnaissance au moment du besoin.
2. Choisir API : `SpeechAnalyzer` si iOS 26 (`#available`), sinon `SFSpeechRecognizer`.
3. Produire un flux de texte, gérer refus/indisponibilité de langue.
4. Tester langues, bruit, hors ligne, sur appareil.

## Format de sortie
Service Swift 6 + `AsyncStream` + clés `Info.plist` + stratégie de repli.

## Règles de qualité
- Règles métier (commande vocale autorisée, validation) côté serveur ; le texte transcrit est une entrée non fiable.
- Dernier texte saisi/transcrit conservé localement ; l'app reste utilisable sans reconnaissance.
- Aucun secret en dur ; ne pas dicter de mots de passe. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Refus de permission :** saisie clavier ; lien Réglages.
- **Langue non supportée / assets absents :** proposer le téléchargement ou une autre langue.
- **Reconnaissance interrompue (réseau, limite) :** relancer proprement.
- **Simulateur :** micro/reconnaissance limités ; tester sur appareil.

## Exemples pratiques (non compilés)
```swift
import Speech

func requestSpeechAccess() async -> Bool {
    await withCheckedContinuation { continuation in
        SFSpeechRecognizer.requestAuthorization { status in
            continuation.resume(returning: status == .authorized)
        }
    }
}
```
Le flux `SpeechAnalyzer`/`SpeechTranscriber` (iOS 26) n'est pas illustré : signatures de `SpeechAnalyzer(modules:)` et du format audio d'entrée à vérifier dans la doc avant écriture.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/speech (+ `/sfspeechrecognizer`, `/sfspeechrecognizer/requestauthorization(_:)`, `/sfspeechrecognizer/supportsondevicerecognition`, `/sfspeechurlrecognitionrequest`, `/sfspeechaudiobufferrecognitionrequest`, `/speechanalyzer`, `/speechtranscriber`, `/dictationtranscriber`, `/speechdetector`, `/assetinventory`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nsspeechrecognitionusagedescription
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
