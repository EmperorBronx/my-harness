---
name: selecting-macos-development-skills
description: Selects and recommends which macOS development skill to use (SwiftUI for Mac, AppKit bridging, system integration and sandbox, quality and testing, delivery and notarization) and which shared Swift skills to combine, based on the user's task. Use when routing macOS requests or combining macOS skills.
---

# Selecting macOS Development Skills

## Objectif principal
Identifier la ou les skills les plus pertinentes pour une demande de développement Swift sur macOS, avec l'ordre d'intervention et les données d'entrée nécessaires.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande de choisir ou de router une tâche macOS (app Mac, fenêtre, menu, sandbox, notarisation, barre de menus, AppKit) ou utilise `/select-macos-skill`.

## Données d'entrée
- **Obligatoire :** La tâche macOS.
- **Optionnel :** Version macOS minimale, canal de distribution (Mac App Store / Developer ID), cible multiplateforme, code existant.

## Instructions de fonctionnement
- **Skills macOS spécifiques :**
  - `building-swiftui-macos-apps` (skill `developer-macos-ui`) : scènes, fenêtres multiples, menus et raccourcis, barre latérale, inspecteur, tableaux, Réglages, barre de menus, glisser-déposer, adaptation multiplateforme.
  - `bridging-appkit-in-macos` (skill `developer-macos-appkit`) : `NSViewRepresentable`, `NSHostingView`, `NSWindow`, `NSTableView`/`NSTextView`, `NSDocument`, chaîne de répondeurs, panneaux fichier, `NSStatusItem`.
  - `integrating-macos-system-features` (skill `developer-macos-system`) : sandbox, entitlements, bookmarks, TCC, `SMAppService`, XPC, extensions, URL schemes, Keychain Mac.
  - `ensuring-macos-quality-and-hig` (skill `developer-macos-test`) : tests macOS, accessibilité clavier/VoiceOver, HIG Mac, Instruments, diagnostics.
  - `delivering-macos-apps` (skill `developer-macos-delivery`) : signature, notarisation, DMG/PKG, Sparkle, Mac App Store, CI/CD.
- **Skills Swift partagées (valables aussi sur Mac) :**
  - `writing-swift-6-code` (`developer-swift-6-ios`), `choosing-swift-architecture` (`developer-swift-architect`), `building-swift6-ios-models` (`developer-swift-6-model`), `building-swift6-network-layer` (`developer-swift-6-network`), `managing-swift-app-settings-and-schemas` (`developer-swift-params`), `building-swiftui-animations` (`developer-swift-ui-animations`), `converting-html-design-to-swiftui` (`developer-swift-html-to-ui`), `managing-local-cache-database` (`developer-front-cache`), `managing-mobile-and-server-environments` (`developer-mobile-env`).
  - Bibliothèques `developer-swift-lib-*` compatibles macOS (SwiftData, Core Data, CloudKit, Keychain, CryptoKit, AppIntents, AVFoundation, PDFKit, Charts, WebKit, Network, MapKit, Vision, Core ML, Speech, Foundation Models…). Vérifier la disponibilité macOS dans la skill ; les frameworks propres à iOS (ActivityKit, HealthKit, CoreMotion, CoreHaptics…) ne s'appliquent pas.
  - Skill de plugin complémentaire si disponible : `liquid-glass` (macOS 26), `swiftui-macos-skill:swiftui-macos`.
- **Règles de sélection :** une skill principale unique quand le domaine est clair ; sinon ordre architecture → modèle/réseau → UI (`developer-macos-ui`) → AppKit si nécessaire → système/sandbox → tests → livraison.
- Si une bibliothèque native n'est pas couverte, recommander l'agent `developer-swift-libs-<type>` responsable (table dans `developer-swift-manager`).
- Ne jamais inventer de skill absente des sources.

## Déroulé
1. Analyser l'intention (UI, pont AppKit, système/sandbox, qualité, livraison) et le canal de distribution.
2. Associer la demande au catalogue ci-dessus.
3. Déterminer l'ordre d'utilisation.
4. Signaler les entrées manquantes.
5. Conclure par une recommandation directe.

## Format de sortie
1. **Skill(s) sélectionnée(s)** : nom exact et justification concise.
2. **Ordre & périmètre d'intervention** : 3 à 5 puces.
3. **Informations à fournir** : uniquement si nécessaire.

## Règles de qualité
- Employer les noms exacts des skills ; rester concis et actionnable.
- Demande hors périmètre macOS (iOS pur, Android, web) : le dire et renvoyer vers `developer-swift`, `developer-android` ou `developer-nodejs-front`.
