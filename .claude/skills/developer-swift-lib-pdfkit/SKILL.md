---
name: using-pdfkit-in-swift
description: Guides the use of the native PDFKit framework in Swift 6 and SwiftUI—PDFView wrapped in UIViewRepresentable, PDFDocument loading and password unlock, PDFPage thumbnails and text, search, annotations, display modes and saving. Use when a feature displays, searches, annotates or generates PDF documents on iOS 17+.
---

# Utiliser PDFKit en Swift 6

## Objectif principal
Fournir à `developer-swift` l'affichage et la manipulation de PDF avec PDFKit en SwiftUI et Swift 6 strict. PDFKit n'a pas de vue SwiftUI native : on enveloppe `PDFView`. Un PDF distant est une entrée non fiable.

## Déclencheurs
- Afficher un document PDF (facture, contrat, notice), le rechercher, le paginer.
- Miniatures de pages, annotations, remplissage/ sauvegarde.
- Déverrouiller un PDF protégé par mot de passe.

## Données d'entrée
- **Obligatoire :** source du PDF (fichier local, URL, `Data`) et interactions voulues.
- **Optionnel :** annotations, impression/partage, iOS minimal (défaut : 17).

## Disponibilité
- `import PDFKit` ; framework **iOS 11.0** ; `PDFView`, `PDFDocument`, `PDFPage`, `PDFThumbnailView`, `PDFSelection`, `PDFAnnotation` : iOS 11.0 (confirmés).
- Aucune permission, aucune clé `Info.plist`, aucune capacité Xcode.

## Instructions de fonctionnement
- **Vue :** `UIViewRepresentable` (iOS) autour de `PDFView` ; propriétés confirmées : `document`, `displayMode`, `autoScales`, `scaleFactor`, `usePageViewController(_:withViewOptions:)`. `PDFThumbnailView` pour la barre de miniatures.
- **Document :** `PDFDocument(url:)` ou `PDFDocument(data:)` (initialiseurs optionnels : retournent `nil` si illisible ; forme exacte à vérifier) ; `pageCount`, `page(at:)` ; `write(to:)` (confirmé) pour sauvegarder.
- **Protégé :** tester `isLocked` (nom à vérifier) puis `unlock(withPassword:)` (confirmé) ; ne jamais stocker le mot de passe en clair.
- **Recherche :** `findString(_:withOptions:)` (confirmé) → `[PDFSelection]` ; mettre en évidence via `highlightedSelections`.
- **Texte et miniature :** `PDFPage.string`, `thumbnail(of:for:)` (confirmés).
- **Annotations :** `PDFAnnotation` ajoutées à une `PDFPage` ; les changements se sauvegardent avec `write(to:)`.
- **Chargement :** parser/charger **hors du thread principal** (gros fichiers) ; les PDF téléchargés viennent d'une source non fiable (taille limitée, type MIME vérifié).
- **Swift 6 :** `PDFView`/`PDFDocument` sont des classes de l'UI : à manipuler depuis `@MainActor` (sendabilité non confirmée). Charger le fichier en `Data` hors principal, créer `PDFDocument` sur le principal. Le `Coordinator` est `@MainActor` s'il observe `PDFViewPageChanged` (nom à vérifier).
- **Accessibilité :** PDFKit expose le texte aux technologies d'assistance si le PDF est balisé ; fournir un titre de vue, une alternative texte/téléchargement, taille de texte ajustable par zoom.
- **Confidentialité :** documents sensibles : stockage protégé (`FileProtection`), ne pas journaliser le contenu, purger les temporaires ; ne pas envoyer le PDF à un tiers sans consentement.

## Déroulé
1. Obtenir le PDF (cache local sinon téléchargement signé du serveur).
2. Créer le `PDFDocument`, l'afficher dans le `PDFView` enveloppé.
3. Ajouter recherche, miniatures, déverrouillage si besoin.
4. Tester gros documents, documents protégés, mode sombre, rotation.

## Format de sortie
Vue SwiftUI `PDFKitView` + service de chargement Swift 6 + cas d'erreur.

## Règles de qualité
- Droits d'accès au document décidés par le serveur (URL signée à durée limitée) ; aucune règle d'accès côté client.
- **Fichier en cache local affiché d'abord** pendant le téléchargement/rafraîchissement.
- Aucun secret en dur (URL signée reçue, jamais construite en dur). Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **PDF corrompu/illisible :** `PDFDocument` nul → message + réessayer.
- **Protégé :** demander le mot de passe, limiter les essais côté UX.
- **Très gros fichier :** mémoire ; ne pas dupliquer les `Data`.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import PDFKit

struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = document
        return view
    }
    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document !== document { uiView.document = document }
    }
}
```
Valeur `.singlePageContinuous` et initialiseur de `PDFDocument` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/pdfkit (+ `/pdfview`, `/pdfview/displaymode`, `/pdfview/autoscales`, `/pdfview/scalefactor`, `/pdfview/usepageviewcontroller(_:withviewoptions:)`, `/pdfdocument`, `/pdfdocument/findstring(_:withoptions:)`, `/pdfdocument/write(to:)`, `/pdfdocument/unlock(withpassword:)`, `/pdfdocument/pagecount`, `/pdfpage`, `/pdfpage/thumbnail(of:for:)`, `/pdfpage/string`, `/pdfthumbnailview`, `/pdfannotation`, `/pdfselection`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
