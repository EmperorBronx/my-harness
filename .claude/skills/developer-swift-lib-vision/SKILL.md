---
name: using-vision-in-swift
description: Guides the use of the native Vision framework in Swift 6—text recognition (OCR), barcode detection, face detection, document segmentation and Core ML requests, using the modern Swift API (RecognizeTextRequest, ImageRequestHandler, iOS 18) and the legacy VN requests for iOS 17. Use when a feature analyzes an image or camera frame on device on iOS 17+.
---

# Utiliser Vision en Swift 6

## Objectif principal
Fournir à `developer-swift` l'analyse d'images sur l'appareil avec Vision (OCR, codes-barres, visages, segmentation de documents), en Swift 6 strict. Le traitement est local ; les résultats sont des suggestions à valider, la décision métier vient du serveur.

## Déclencheurs
- Lire du texte dans une image (OCR), un QR/code-barres, détecter des visages/documents.
- Exécuter un modèle Core ML sur une image (`CoreMLRequest`, voir `developer-swift-lib-coreml`).
- Alimenter Vision depuis la caméra (AVFoundation) ou la photothèque (PhotosUI).

## Données d'entrée
- **Obligatoire :** type d'analyse, source d'image (fichier, `Data`, `CGImage`, tampon vidéo).
- **Optionnel :** langues de reconnaissance, iOS minimal (défaut : 17).

## Disponibilité
- `import Vision` ; **API Swift moderne (iOS 18.0)** : `RecognizeTextRequest`, `ImageRequestHandler`, `DetectBarcodesRequest`, `RecognizedTextObservation`, `CoreMLRequest`, `DetectDocumentSegmentationRequest` ; `RecognizeDocumentsRequest` **iOS 26.0** (confirmés).
- **API historique (iOS 11 à 13)** : `VNRecognizeTextRequest` (iOS 13), `VNImageRequestHandler`, `VNDetectBarcodesRequest`, `VNCoreMLRequest`, `VNDetectFaceRectanglesRequest` (iOS 11) : non dépréciées d'après les pages consultées (aucun marquage rencontré) ; indispensables si le minimum reste iOS 17.
- Aucune permission pour traiter une image existante ; caméra : `NSCameraUsageDescription` (voir AVFoundation).

## Instructions de fonctionnement
- **iOS 17 :** `VNImageRequestHandler(cgImage:options:)` + `VNRecognizeTextRequest` (`recognitionLevel`, `recognitionLanguages`), `try handler.perform([request])` (synchrone, **hors `@MainActor`**) puis `request.results as? [VNRecognizedTextObservation]` et `topCandidates(_:)` (noms à vérifier).
- **iOS 18+ :** `ImageRequestHandler(_:orientation:)` (initialiseurs confirmés pour URL, `Data`, `CGImage`, tampons) puis `try await handler.perform(request)` (`perform(_:)` confirmé) avec `RecognizeTextRequest()` ; `recognitionLevel` (confirmé) ; résultats `[RecognizedTextObservation]` (forme exacte : à vérifier).
- **Orientation :** toujours fournir l'orientation correcte de l'image (sinon résultats faux).
- **Coordonnées :** Vision renvoie des rectangles normalisés (origine en bas à gauche) : convertir pour l'affichage SwiftUI.
- **Swift 6 :** requêtes et résultats (`VN…`) ne sont pas confirmés `Sendable` : créer et consommer dans la **même fonction**/acteur et retourner des `struct` `Sendable` (chaînes, rectangles). Traitements vidéo en continu : file dédiée + limiter la cadence.
- **Accessibilité :** le texte reconnu peut servir de description alternative ; présenter les résultats en texte sélectionnable, non seulement en surimpression.
- **Confidentialité :** analyser localement ; les images (pièces d'identité, documents) sont sensibles : ne pas les stocker ni les journaliser ; ne pas les envoyer au serveur sans consentement.

## Déroulé
1. Choisir l'API selon l'iOS minimal (`#available(iOS 18, *)`).
2. Préparer l'image (orientation, taille raisonnable).
3. Exécuter hors thread principal, convertir les résultats en types simples.
4. Valider (confiance, format) avant d'utiliser ; faire confirmer par l'utilisateur.

## Format de sortie
Service Swift 6 (acteur) + modèles `Sendable` + règle de seuil de confiance.

## Règles de qualité
- Règles métier (validité d'un code, d'un document) côté serveur ; le client n'extrait que des données brutes.
- Résultats mis en cache pour ne pas ré-analyser ; UI réactive pendant l'analyse.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Aucun résultat/confiance faible :** inviter à reprendre la photo.
- **Mémoire sur grandes images :** réduire avant analyse.
- **Simulateur :** certaines requêtes ML plus lentes/limitées ; valider sur appareil.
- **Dépréciations :** API `VN…` : pas de dépréciation confirmée ; migrer à terme vers l'API Swift (iOS 18+).

## Exemples pratiques (non compilés)
```swift
import Vision
import CoreGraphics

actor TextScanner {
    func recognize(in image: CGImage) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    }
}
```
Version iOS 18 (`RecognizeTextRequest` + `ImageRequestHandler.perform`) à écrire après lecture des pages de résultat.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/vision (+ `/recognizetextrequest`, `/imagerequesthandler`, `/detectbarcodesrequest`, `/recognizedtextobservation`, `/coremlrequest`, `/detectdocumentsegmentationrequest`, `/recognizedocumentsrequest`, `/vnrecognizetextrequest`, `/vnimagerequesthandler`, `/vndetectbarcodesrequest`, `/vncoremlrequest`, `/vndetectfacerectanglesrequest`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
