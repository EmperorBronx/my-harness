---
name: using-coreimage-in-swift
description: Guides the use of the native Core Image framework in Swift 6—CIImage, CIContext reuse, built-in CIFilter via CoreImage.CIFilterBuiltins, rendering to CGImage or JPEG data, custom CIKernel and performance on GPU. Use when a feature applies filters, adjustments or image processing on device on iOS 17+.
---

# Utiliser Core Image en Swift 6

## Objectif principal
Fournir à `developer-swift` le traitement d'images (filtres, retouche, flou, correction de couleur) avec Core Image, en Swift 6 strict. Le traitement est local ; ne pas réencoder inutilement les images sensibles.

## Déclencheurs
- Appliquer des filtres/ajustements à une photo, générer des vignettes, flouter.
- Rendre une chaîne de filtres en `CGImage`/`UIImage`/données JPEG.

## Données d'entrée
- **Obligatoire :** image source, effet souhaité.
- **Optionnel :** noyau personnalisé, taille de sortie, iOS minimal (défaut : 17).

## Disponibilité
- `import CoreImage` (+ `import CoreImage.CIFilterBuiltins` pour les filtres typés) ; framework **iOS 5.0** ; `CIContext`, `CIImage` iOS 5.0 ; `CIKernel`, `CIColorKernel` iOS 8.0 ; `CIContext.jpegRepresentation(of:colorSpace:options:)` iOS 10.0 (confirmés). Nom exact des pages `CIFilter`/`CIFilterBuiltins` : non retrouvées dans l'API JSON consultée (à vérifier).
- Aucune permission ni clé `Info.plist`.

## Instructions de fonctionnement
- **Contexte :** créer **un `CIContext` réutilisé** (`init(options:)`, confirmé) ; en créer un par image est coûteux.
- **Filtres typés :** `let filter = CIFilter.gaussianBlur()` ; `filter.inputImage = ciImage`, `filter.radius = 8` ; `filter.outputImage` (filtres intégrés via `CIFilterBuiltins` ; noms à vérifier). Chaîner les filtres avant le rendu : l'évaluation est **paresseuse**.
- **Rendu :** `context.createCGImage(_:from:)` (confirmé, iOS non indiqué), `jpegRepresentation(of:colorSpace:options:)` (confirmé). Utiliser `ciImage.extent` pour la zone, recadrer l'image floutée sur l'extent d'origine.
- **Noyaux personnalisés :** `CIKernel`/`CIColorKernel` (Core Image Kernel Language ou Metal : approche exacte à vérifier).
- **Swift 6 :** `CIImage` est immuable ; le partage de `CIContext` entre isolations : sendabilité non confirmée → l'encapsuler dans un acteur `ImageProcessor` et retourner des `Data`/`CGImage` (conformité `Sendable` de `CGImage` à vérifier). Traitement hors `@MainActor` ; UI via `Image(decorative:scale:)`.
- **Accessibilité :** une image traitée garde son `accessibilityLabel` ; ne pas altérer le contraste de contenu essentiel sans contrôle utilisateur ; effets (flou, mouvements) à désactiver avec Réduire la transparence quand ils sont décoratifs.
- **Confidentialité :** les métadonnées EXIF (lieu) peuvent persister : les retirer avant partage si nécessaire.

## Déroulé
1. Charger l'image en `CIImage`, vérifier orientation.
2. Construire la chaîne de filtres.
3. Rendre avec un contexte partagé, hors principal ; afficher le résultat.
4. Profiler (Instruments) sur appareil.

## Format de sortie
Acteur `ImageProcessor` Swift 6 + liste de filtres et paramètres.

## Règles de qualité
- Aucune règle métier ; images distantes : afficher d'abord la miniature en cache, traiter après.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Sortie nulle :** filtre mal configuré/entrée manquante → ne pas afficher d'image vide.
- **Très grandes images :** réduire avant traitement (mémoire).
- **Simulateur :** rendu CPU plus lent ; valider sur appareil.
- **Dépréciations :** aucune confirmée dans les pages lues.

## Exemples pratiques (non compilés)
```swift
import CoreImage
import CoreImage.CIFilterBuiltins

actor ImageProcessor {
    private let context = CIContext()

    func blurred(_ input: CIImage, radius: Float) -> CGImage? {
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = input
        filter.radius = radius
        guard let output = filter.outputImage?.cropped(to: input.extent) else { return nil }
        return context.createCGImage(output, from: output.extent)
    }
}
```
Passage de `CIImage` dans l'acteur (sendabilité) : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/coreimage (+ `/cicontext`, `/cicontext/init(options:)`, `/cicontext/createcgimage(_:from:)`, `/cicontext/jpegrepresentation(of:colorspace:options:)`, `/ciimage`, `/cikernel`, `/cicolorkernel`)
- Non retrouvés : pages `CIFilter` et `CIFilterBuiltins` (chemin JSON introuvable). Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
