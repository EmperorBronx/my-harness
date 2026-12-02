---
name: ensuring-macos-quality-and-hig
description: Guides macOS app quality—unit and UI tests with Swift Testing and XCTest on the macOS destination, keyboard-only and VoiceOver accessibility, Human Interface Guidelines for Mac, window and menu behavior checks, Instruments profiling, crash and hang diagnostics, and multi-version macOS validation. Use when testing, auditing or debugging a macOS app.
---

# Qualité et tests macOS

## Objectif principal
Vérifier qu'une app Mac est correcte, performante, accessible et conforme aux conventions de la plateforme, avec des preuves observées.

## Déclencheurs
Active cette skill lorsque l'utilisateur demande :
- Des tests unitaires ou UI pour une app macOS, un diagnostic de bug, de lenteur, de fuite mémoire ou de blocage.
- Un audit HIG/accessibilité Mac (clavier, VoiceOver, contraste, Dynamic Type macOS, Reduce Motion).
- Une validation multi-versions macOS ou Apple silicon/Intel.

## Données d'entrée attendues
- **Obligatoire :** Le périmètre à tester ou le défaut à diagnostiquer.
- **Optionnel :** Schéma Xcode, version macOS cible, critères d'acceptation.

## Déroulé d'exécution
1. **Tests automatisés :** Swift Testing / XCTest ; cible `-destination 'platform=macOS'` (`xcodebuild test -scheme <S> -destination 'platform=macOS'`). Tests UI avec `XCUIApplication` : identifiants d'accessibilité stables, menus (`app.menuBars`), fenêtres multiples, raccourcis (`typeKey`). Isoler le réseau par protocole injectable.
2. **Accessibilité et HIG :** parcourir l'app entièrement au clavier (Tab, flèches, Espace, Échap), vérifier ordre du focus, libellés VoiceOver, Accessibility Inspector, contrastes, mode sombre/clair, tailles de fenêtre minimales, menus standards et raccourcis sans conflit.
3. **Comportements Mac :** fermeture/réouverture de fenêtre, restauration d'état, plein écran, Stage Manager, multi-écrans, Cmd+Q / Cmd+W, glisser-déposer, persistance après relance.
4. **Performance et défauts :** Instruments (Time Profiler, Allocations, Leaks, SwiftUI), détection de blocages du fil principal, rapports de plantage (`~/Library/Logs/DiagnosticReports`), journaux (`os.Logger`).
5. **Concurrence Swift 6 :** vérifier l'absence d'avertissements d'isolation ; Thread Sanitizer sur les parties concurrentes.
6. **Rapport :** pour chaque défaut : étapes, attendu/observé, sévérité, cause racine, agent chargé du correctif.

## Format de sortie standard
1. **Tests écrits ou résultats** : code de test et commande lancée avec sa sortie observée.
2. **Défauts constatés** : tableau trié par sévérité.
3. **Reste à valider** : ce qui exige un Mac réel, une autre version de macOS ou un humain.

## Règles de qualité
- N'affirmer un succès de build ou de test qu'avec la sortie observée.
- Un test = un comportement ; pas de test dépendant de l'ordre ou de l'horloge réelle.
- Les permissions TCC et le sandbox se testent sur build signé, pas seulement en Debug.
- Si les outils MCP `xc-mcp` sont disponibles (`xcodebuild-test`, `screenshot`, `accessibility-audit`), les préférer à la ligne de commande brute ; sinon utiliser `xcodebuild`.

## Gestion des exceptions
- **Environnement sans Xcode ni Mac :** décrire les tests à lancer sans inventer de résultat.
- **Défaut de conception ou d'ergonomie :** le renvoyer à `designer` via le manager.
