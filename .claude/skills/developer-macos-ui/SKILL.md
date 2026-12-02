---
name: building-swiftui-macos-apps
description: Builds native macOS apps with SwiftUI—scenes (WindowGroup, Window, Settings, MenuBarExtra, DocumentGroup), multi-window, menu bar commands and keyboard shortcuts, sidebars, inspectors, tables, toolbars, drag and drop, file panels, window sizing and styling, and multiplatform adaptation. Use when creating, refactoring or reviewing the macOS interface of a Swift app.
---

# SwiftUI macOS Developer

## Objectif principal
Produire une interface macOS native en SwiftUI (Swift 6), qui respecte les conventions du Mac (fenêtres multiples, barre de menus, raccourcis clavier, souris/trackpad, redimensionnement) et non une simple copie de l'écran iOS.

## Déclencheurs
Active cette skill lorsque l'utilisateur demande :
- De créer ou refactoriser une app, une fenêtre, une scène ou un écran macOS en SwiftUI.
- Des menus, commandes, raccourcis clavier, barre d'outils, barre latérale, inspecteur, tableau, fenêtre Réglages, extra de barre de menus.
- De l'adaptation d'une app iOS vers macOS ou d'une cible multiplateforme (`#if os(macOS)`).
- Du glisser-déposer, des panneaux d'ouverture/enregistrement, des documents.

## Données d'entrée attendues
- **Obligatoire :** La fonctionnalité, la fenêtre ou le code existant à traiter.
- **Optionnel :** Version macOS minimale (ex. macOS 14/15/26), type d'app (document, utilitaire de barre de menus, app à fenêtre unique), architecture, maquette.

## Déroulé d'exécution
1. **Choisir les scènes :** `WindowGroup` (fenêtres multiples), `Window` (fenêtre unique, ex. Activité), `Settings` (Cmd+,), `MenuBarExtra` (`.menuBarExtraStyle(.window)` pour une vue riche), `DocumentGroup` (documents), `UtilityWindow` (macOS 15+). Ouvrir par `@Environment(\.openWindow)` / `\.dismissWindow` / `\.openSettings` (macOS 14+) ; identifier chaque scène par un `id`.
2. **Structurer la navigation :** `NavigationSplitView` (barre latérale → liste → détail), `.inspector(isPresented:)` (macOS 14+), `Table` avec colonnes triables et sélection multiple, `List` avec `selection`. Sauvegarder l'état de scène avec `@SceneStorage`.
3. **Commandes et clavier :** `.commands { CommandGroup(replacing:…) / CommandMenu }`, `.keyboardShortcut`, valeurs de focus (`@FocusedValue`, `focusedSceneValue`) pour que les menus agissent sur la fenêtre active. Chaque action importante a une commande de menu et, si pertinent, un raccourci standard.
4. **Fenêtre et barre d'outils :** `.defaultSize`, `.windowResizability`, `.frame(minWidth:minHeight:)`, `.toolbar` avec placements (`.navigation`, `.primaryAction`), `.searchable`, `.windowToolbarStyle`, `.containerBackground(_:for: .window)`. macOS 26 : Liquid Glass (skill `liquid-glass` si disponible), à garder derrière une condition de disponibilité.
5. **Interactions Mac :** `.contextMenu`, survol (`.onHover`, `.help`), `draggable` / `dropDestination`, `.fileImporter` / `.fileExporter`, `NSOpenPanel` via AppKit si besoin (voir `developer-macos-appkit`), sélection au clavier, flèches, Tab, Espace/Entrée.
6. **Adapter le multiplateforme :** isoler le code propre à macOS par `#if os(macOS)` ou fichiers dédiés ; ne pas réutiliser telles quelles les tailles tactiles iOS.
7. **Vérifier :** `#Preview` avec tailles de fenêtre réalistes, accessibilité, navigation 100 % clavier, aucune action réservée au toucher.

## Format de sortie standard
1. **Code SwiftUI macOS** : blocs Swift prêts à intégrer (`App`, scènes, vues, commandes), avec `#Preview`.
2. **Points d'intégration** : scènes, commandes, entitlements ou réglages Xcode à connecter (3 à 5 puces).
3. **Hypothèses & limites** : version macOS supposée, éléments à valider dans Xcode sur Mac.

## Règles de qualité
- Aucun texte affiché en dur : tout passe par `Localizable.xcstrings` (libellés de menus, de commandes, d'infobulles et d'accessibilité inclus).
- Swift 6 : `@MainActor` pour l'UI, pas de `@unchecked Sendable` injustifié.
- Respecter les *Human Interface Guidelines* macOS : menu Fichier/Édition/Présentation/Fenêtre/Aide standards, Cmd+, pour les Réglages, Cmd+W / Cmd+Q cohérents, fenêtres redimensionnables avec une taille minimale.
- Densité adaptée à la souris (contrôles `.controlSize`), pas de cibles surdimensionnées héritées d'iOS.
- Afficher le cache local puis rafraîchir depuis le serveur ; aucune règle métier dupliquée côté client.
- Ne jamais inventer une API ni annoncer une compilation non observée.

## Gestion des exceptions
- **API disponible seulement sur macOS récent :** protéger par `if #available` / `@available` et proposer un repli.
- **Besoin non couvert par SwiftUI** (table très volumineuse, édition de texte riche, accès à `NSWindow`) : basculer vers `developer-macos-appkit`.
- **Demande ambiguë :** choisir le comportement Mac standard, l'indiquer dans **Hypothèses & limites**.
