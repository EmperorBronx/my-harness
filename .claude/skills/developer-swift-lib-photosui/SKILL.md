---
name: using-photosui-in-swift
description: Guides the use of the native PhotosUI framework in Swift 6 and SwiftUI—PhotosPicker, PhotosPickerItem, selection behavior, filters (PHPickerFilter), Transferable loading, picker styles and accessibility. Use when a feature lets people choose photos or videos from their library on iOS 17+.
---

# Utiliser PhotosUI (PhotosPicker) en Swift 6

## Objectif principal
Fournir à `developer-swift` les API PhotosUI confirmées par la documentation Apple pour sélectionner des photos/vidéos via `PhotosPicker` et les charger de façon sûre en Swift 6 strict.

## Déclencheurs
- Choisir une ou plusieurs photos/vidéos de la photothèque (avatar, pièces jointes, import).
- Charger l'image sélectionnée, filtrer par type, limiter le nombre, gérer l'ordre de sélection.

## Données d'entrée
- **Obligatoire :** sélection simple ou multiple, types attendus (images, vidéos).
- **Optionnel :** iOS minimal (défaut : 17), nombre maximal, destination (affichage, envoi serveur), contraintes de poids/format.

## Disponibilité
- `import PhotosUI` (+ `import SwiftUI`). `PhotosPicker`, `PhotosPickerItem`, `PhotosPickerSelectionBehavior`, `EncodingDisambiguationPolicy` : **iOS 16.0** (confirmé). `photosPickerStyle(_:)` et `photosPickerDisabledCapabilities(_:)` : **iOS 17.0**. Non disponible sur visionOS (plateforme sans version indiquée dans la page consultée). Aucun écart par rapport à l'hypothèse iOS 17.
- Capacité Xcode : aucune. Clés `Info.plist` : **aucune citée** dans les pages consultées ; la doc de `PHPickerViewController` indique que des objets sont disponibles « sans accès à la bibliothèque » (confirmé), mais l'absence de `NSPhotoLibraryUsageDescription` pour `PhotosPicker` n'est pas affirmée mot pour mot : **à vérifier**. La clé reste nécessaire dès que l'on utilise `PHPhotoLibrary`/`PHAsset` directement (hors périmètre, à vérifier). `NSPhotoLibraryAddUsageDescription` : seulement pour enregistrer dans la photothèque (à vérifier).

## Instructions de fonctionnement
- **Sélection unique :** `PhotosPicker(selection: Binding<PhotosPickerItem?>, matching: PHPickerFilter? = nil, preferredItemEncoding: .automatic, label:)`. **Multiple :** `selection: Binding<[PhotosPickerItem]>`, `maxSelectionCount: Int?`, `selectionBehavior:` (`.default`, `.ordered`, `.continuous`, `.continuousAndOrdered`). Variante avec titre : `PhotosPicker("Titre", selection:matching:)`. (signatures confirmées ; `@MainActor`, label `@Sendable`.)
- **Filtres :** `.images`, `.videos`, `.livePhotos`, combinaisons `.any(of:)`, exclusion `.not(.screenshots)` (exemple de la doc).
- **Chargement :** `PhotosPickerItem` est un `Transferable` « placeholder » ; `func loadTransferable<T: Transferable>(type: T.Type) async throws -> sending T?` (confirmé) ou variante `completionHandler` (retourne `Progress`). Le résultat peut être `nil` (valeur vide) ; l'échec est possible (ex. iCloud Photos hors ligne). `Image` ne supporte que PNG/JPEG via `Transferable` ; pour d'autres formats, définir un `Transferable` personnalisé (ou charger `Data.self`, à vérifier).
- **Style (iOS 17) :** `.photosPickerStyle(_:)` (mode, ex. incorporé : valeurs de `PhotosPickerStyle` à vérifier), `.photosPickerDisabledCapabilities(_:)` (`PHPickerCapabilities`).
- **Swift 6 :** la vue est `@MainActor` ; charger dans une `Task` (`.onChange(of: selection)` ou `.task(id:)`) et **annuler/ignorer le résultat obsolète** si la sélection a changé ; convertir `Image`/`UIImage` en `Data` ou en type `Sendable` avant de franchir une frontière d'acteur ; ne pas stocker de `PhotosPickerItem` sur un acteur sans vérifier sa `Sendable` (à vérifier). Compresser/redimensionner hors du thread principal.
- **Accessibilité :** le libellé du bouton doit décrire l'action (« Choisir une photo », localisé) ; annoncer le résultat (nombre de photos choisies) ; fournir un `accessibilityLabel` alternatif pour les images affichées (description saisie par l'utilisateur ou serveur, jamais le nom de fichier) ; cible tactile ≥ 44 pt ; Dynamic Type dans le label.
- **Confidentialité :** le sélecteur ne donne accès qu'aux éléments choisis ; ne conserver que ce qui est nécessaire, retirer les métadonnées (position GPS EXIF) avant envoi si non requises ; ne pas journaliser le contenu.

## Déroulé
1. Choisir simple/multiple, filtre, limite.
2. Ajouter `PhotosPicker` ; observer la sélection ; charger avec `loadTransferable` dans une tâche annulable.
3. Valider format/poids côté client pour l'ergonomie, mais **règles de validation officielles côté serveur**.
4. Gérer états : chargement, échec (iCloud hors ligne), valeur `nil`, annulation.
5. Tester sur appareil réel (iCloud Photos, vidéos, Live Photos) ; VoiceOver.

## Format de sortie
Code SwiftUI/Swift 6 + éventuelles clés `Info.plist` (a priori aucune pour le sélecteur seul) + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord :** une photo choisie puis envoyée est conservée localement (file d'envoi) jusqu'à confirmation serveur ; afficher l'état local, puis synchroniser (voir `developer-front-cache`).
- Textes (libellés, erreurs) dans `Localizable.xcstrings`.
- Aucune règle métier dupliquée côté client (taille maximale, formats acceptés, modération : serveur) ; le client pré-vérifie seulement.
- Aucun secret en clair ; Swift 6 strict ; pas de dépendance tierce.

## Gestion des exceptions
- **`loadTransferable` renvoie `nil` ou échoue :** message localisé, possibilité de réessayer.
- **Sélection modifiée pendant le chargement :** ignorer le résultat ancien.
- **Image volumineuse :** redimensionner avant affichage/envoi, hors thread principal.
- **Simulateur vs appareil :** comportement iCloud et formats (HEIC, vidéos) à valider sur appareil.
- **Alternatives :** `PHPickerViewController` (UIKit, via `UIViewControllerRepresentable`) si besoin d'API non exposées ; `UIImagePickerController` est supplanté (doc `PHPickerViewController`) ; appareil photo : AVFoundation (autre skill).

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import PhotosUI

struct AvatarPicker: View {
    @State private var item: PhotosPickerItem?
    @State private var imageData: Data?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) {
            Text("Choisir une photo")
        }
        .task(id: item) {
            guard let item else { return }
            imageData = try? await item.loadTransferable(type: Data.self)
        }
    }
}
```
Non compilé ; `Data` comme `Transferable` chargeable et `PhotosPickerItem: Hashable` pour `task(id:)` : à vérifier.

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/photosui/photospicker ; `/photospickeritem` ; `/photospickeritem/loadtransferable(type:)` ; `/photospickeritem/encodingdisambiguationpolicy` ; `/photospickerselectionbehavior` ; `/phpickerviewcontroller`
- https://developer.apple.com/documentation/swiftui/view/photospickerstyle(_:) ; `/view/photospickerdisabledcapabilities(_:)`
- Article « Bringing Photos picker to your SwiftUI app » : page non récupérable (non consultée). Sessions WWDC non consultées. Xcode non vérifié.
