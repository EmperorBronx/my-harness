---
name: bridging-appkit-in-macos
description: Bridges SwiftUI and AppKit in macOS apps—NSViewRepresentable and NSViewControllerRepresentable, NSHostingView and NSHostingController, NSApplicationDelegateAdaptor, NSWindow access and customization, NSToolbar, NSTableView and NSOutlineView for large data, NSTextView, NSDocument, responder chain and first responder, NSPasteboard, NSOpenPanel and NSSavePanel, NSStatusItem, NSMenu and NSEvent monitoring. Use when SwiftUI alone cannot deliver a macOS behavior.
---

# AppKit pour macOS

## Objectif principal
Combler les limites de SwiftUI sur Mac avec AppKit, de façon sûre en Swift 6 (isolation `@MainActor`), sans réécrire l'app en AppKit.

## Déclencheurs
Active cette skill lorsque l'utilisateur demande :
- D'embarquer une vue AppKit dans SwiftUI (ou l'inverse) : `NSViewRepresentable`, `NSHostingView`, `NSHostingController`.
- De contrôler la fenêtre (`NSWindow` : titre, style, niveau, transparence, restauration, plein écran), la barre d'outils `NSToolbar`.
- D'un tableau/arbre volumineux (`NSTableView`, `NSOutlineView`), d'un éditeur de texte riche (`NSTextView`, TextKit 2), d'un document (`NSDocument`).
- Du délégué d'application (`NSApplicationDelegate`), de la chaîne de répondeurs, du presse-papiers, des panneaux fichier, de `NSStatusItem`, de menus dynamiques.

## Données d'entrée attendues
- **Obligatoire :** Le comportement manquant ou le code SwiftUI/AppKit existant.
- **Optionnel :** Version macOS minimale, volumétrie des données, contraintes de performance.

## Déroulé d'exécution
1. **Confirmer le besoin :** vérifier que SwiftUI (`developer-macos-ui`) ne couvre pas déjà le cas (macOS récent) ; sinon passer à AppKit.
2. **Choisir le pont :**
   - SwiftUI → AppKit : `NSViewRepresentable` (`makeNSView`, `updateNSView`, `makeCoordinator`), `NSViewControllerRepresentable`.
   - AppKit → SwiftUI : `NSHostingView` / `NSHostingController` ; `sizingOptions` pour la taille intrinsèque.
   - Cycle de vie : `@NSApplicationDelegateAdaptor(AppDelegate.self)` ; `applicationShouldTerminateAfterLastWindowClosed`, `applicationShouldHandleReopen`, ouverture d'URL/fichiers.
3. **Accéder à la fenêtre :** vue `NSViewRepresentable` invisible lisant `view.window` après insertion dans la hiérarchie ; ne pas stocker de référence forte cyclique.
4. **Coordonner l'état :** `Coordinator` pour les délégués/cibles-actions ; mises à jour idempotentes dans `updateNSView` ; pas de boucle SwiftUI ↔ AppKit (comparer avant d'écrire).
5. **Chaîne de répondeurs :** `NSResponder`, `validateMenuItem(_:)`, actions `@objc` ciblant `nil` (First Responder) ; `acceptsFirstResponder`, `performKeyEquivalent`.
6. **Fichiers et presse-papiers :** `NSOpenPanel` / `NSSavePanel` (modaux ou `beginSheetModal`), `NSPasteboard` avec types déclarés (UTType), glisser-déposer `NSDraggingDestination`.
7. **Swift 6 :** types AppKit en `@MainActor` ; callbacks asynchrones via `Task { @MainActor in … }` ; `Sendable` pour les données qui traversent les acteurs.

## Format de sortie standard
1. **Code** : représentables, coordinateur, délégué ou sous-classe AppKit, prêts à intégrer.
2. **Points d'intégration** : où brancher le pont, cycle de vie, isolation (3 à 5 puces).
3. **Hypothèses & limites** : version macOS, comportements à valider sur Mac.

## Règles de qualité
- Un pont = une responsabilité ; garder l'état de vérité côté SwiftUI/modèle.
- Aucune API privée ni appel non documenté ; pas de `NSApp.windows[0]` fragile.
- Libérer observateurs, moniteurs d'événements (`NSEvent.addLocalMonitorForEvents`) et notifications dans `dismantleNSView` / `deinit`.
- Textes localisés via `Localizable.xcstrings` (menus et panneaux compris).
- Ne jamais annoncer un résultat de build non observé.

## Gestion des exceptions
- **Mac Catalyst / UIKit :** si le code vient d'UIKit, signaler les équivalents AppKit (`UIViewRepresentable` → `NSViewRepresentable`) plutôt que d'utiliser Catalyst sauf demande explicite.
- **Fuite mémoire ou boucle de mise à jour :** diagnostiquer avec Instruments (voir `developer-macos-test`).
