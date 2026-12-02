---
name: using-pdf-in-android
description: Guides PDF display on Android in Kotlin and Jetpack Compose with androidx.pdf (PdfViewerFragment, PdfViewer composable, EditablePdfViewerFragment) and the platform PdfRenderer—URI loading, SDK extension and minSdk backport, password-protected documents, annotations and form filling, untrusted-file safety. Use when a feature displays, searches or annotates PDF documents.
---

# Utiliser PDF (androidx.pdf, PdfRenderer) en Kotlin et Compose

## Objectif principal
Afficher des PDF dans l'app avec la bibliothèque Jetpack ou, pour un rendu bas niveau, `PdfRenderer`. Équivalent Swift : PDFKit.

## Déclencheurs
- Visionneuse de factures, notices, contrats ; recherche, sélection de texte, annotations, formulaires.
- Partage de PDF : `developer-android-lib-sharing`.

## Données d'entrée
- **Obligatoire :** source (URI `content://`/fichier privé, téléchargement), besoin d'édition.
- **Optionnel :** `minSdk`, mots de passe, grands documents, tablettes (deux pages).

## Disponibilité
- Gradle : `androidx.pdf:pdf-viewer-fragment` et autres `androidx.pdf:pdf-*` (`pdf-viewer`, `pdf-document-service`, `pdf-core`, `pdf-ocr-play-services`) — **1.0.0-beta01** (2026-08-26), **aucune version stable** ; API `PdfViewer`, `PdfViewerState`, `EditablePdfViewerFragment`, `AnnotationsView`, `OcrProvider` annotées `@ExperimentalPdfApi` (opt-in). Décision d'adoption bêta : à valider avec l'utilisateur.
- `minSdk` : lecture/rendu rétroportés jusqu'à **28** (alpha18, extensions SDK < 13 prises en charge) ; première alpha limitée à Android V (35) ; `ImageSelection` exige l'extension SDK 19. Détail par fonction : **à vérifier**.
- Compose : `compileSdk` 37 et AGP 9.2.0+ (alpha17) ; bytecode Java 11 (alpha15).
- Plateforme : `android.graphics.pdf.PdfRenderer` (API 21 ; API 35 : constructeur avec `LoadParams` pour mot de passe, `write`, formulaires).
- Aucune permission ; aucune clé d'API.

## Instructions de fonctionnement
- **Fragment :** `PdfViewerFragment` (`documentUri`, `isTextSearchActive`, callbacks `onDocumentLoadSuccess(pdfDocument)`/`onDocumentLoadError`, `StylingOptions`) ; bouton d'annotation lançant `android.intent.action.ANNOTATE` (viewer simple). `EditablePdfViewerFragment` : annotations (stylo, surligneur, gomme, annuler/rétablir via `androidx.ink`), formulaires (`isFormFillingEnabled`), `PdfWriteHandle` pour enregistrer.
- **Compose :** composable `PdfViewer` (+ `PdfViewerState`, `contentPadding`, `isFormFillingEnabled`, `isImageSelectionEnabled`, `pagesPerRow`, menu de sélection) ; signature exacte : **à vérifier** ; alternative : `AndroidFragment`/`FragmentContainerView` dans `AndroidView`.
- **Rendu manuel :** `PdfRenderer(parcelFileDescriptor)` (descripteur **seekable**, constructeur long : hors thread principal), `openPage(i)` → `render(bitmap, …)` → `close()` ; **une seule page ouverte à la fois** ; `close()` du renderer en dernier ; classe thread-safe mais sérialisée. `SecurityException` si mot de passe requis/incorrect.
- **Fichiers non fiables :** exécuter le rendu dans un processus isolé aux permissions minimales (recommandation de la référence) ; valider taille/type avant ouverture ; stocker en cache privé.
- **Kotlin :** chargement en `withContext(Dispatchers.IO)` ; erreur modélisée (sealed) ; bitmaps libérés.
- **Accessibilité :** le défileur rapide reste visible quand l'accessibilité est active (correctif alpha19) ; fournir un titre de document et une alternative (export texte/lien) ; supports clavier/souris disponibles (alpha14).

## Déroulé
1. Choisir `androidx.pdf` (bêta) ou `PdfRenderer` ; valider avec l'utilisateur.
2. Télécharger/mettre en cache le PDF (réseau : `developer-android-network`).
3. Afficher ; gérer mot de passe, erreurs, rotation.
4. Tester gros fichiers (> 250 Mo cités comme lents), documents protégés, appareils < Android 13.

## Format de sortie
Écran Compose/Fragment, gestion d'état, notes d'opt-in `@ExperimentalPdfApi`, limites.

## Règles de qualité
- **Cache local d'abord :** ouvrir immédiatement la copie locale du document, mettre à jour depuis le serveur ensuite ; invalider par version/ETag décidée par le serveur.
- Textes dans `strings.xml` ; autorisations d'accès au document décidées par le serveur ; jamais d'URL signée ou de jeton en dur ; pas d'API non listée.

## Gestion des exceptions
- **Document corrompu/protégé :** message + option de réessai/saisie du mot de passe.
- **Émulateur vs appareil :** dépend de l'extension SDK de l'image ; valider sur appareils réels.
- **Dépréciations :** `PdfViewerFragment.onLoadDocumentSuccess()` sans paramètre supprimé, `isLinearized` remplacé par `linearizationStatus`.
- **Alternatives :** intent `ACTION_VIEW` vers une app PDF externe ; `WebView` (non recommandé).

## Exemples pratiques (non compilés)
```kotlin
suspend fun renderFirstPage(file: File, width: Int, height: Int): Bitmap = withContext(Dispatchers.IO) {
    ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
        PdfRenderer(fd).use { renderer ->
            renderer.openPage(0).use { page ->
                Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also {
                    page.render(it, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                }
            }
        }
    }
}
```
`PdfRenderer` prend possession du descripteur (double fermeture à vérifier). Vérification (compilation, `use` sur `Page`) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/pdf (beta01, backport 28, opt-in, fonctions)
- https://developer.android.com/reference/android/graphics/pdf/PdfRenderer (rendu, API 35, sécurité)
- Référence : androidx.pdf 1.0.0-beta01.
