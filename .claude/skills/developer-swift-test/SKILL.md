---
name: ensuring-swift-quality-performance-and-apple-ecosystem
description: Guides Swift and Apple platform developers on unit and integration testing (SwiftTesting and XCTest), defect and performance diagnostics, Apple Human Interface Guidelines and accessibility (VoiceOver, Dynamic Type, Reduce Motion), and Xcode build and distribution workflows. Use when writing tests, debugging defects or performance bottlenecks, auditing HIG/accessibility, or handling Xcode builds, signing, and App Store/TestFlight distribution.
---

# Ensuring Swift Quality, Performance & Apple Ecosystem

## Objectif principal
Garantir la qualité, la fluidité et la conformité à l'écosystème Apple d'une application ou d'un module Swift en couvrant les tests unitaires et d'intégration (`SwiftTesting` / `XCTest`), le diagnostic des défauts et performances, les *Human Interface Guidelines* et l'accessibilité (*VoiceOver*, *Dynamic Type*, *Reduce Motion*), ainsi que le workflow Xcode et de distribution.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire, structurer ou corriger des tests unitaires ou d'intégration en Swift (`SwiftTesting` `@Test`/`#expect` ou `XCTest`).
- De diagnostiquer un défaut, un bug, une fuite mémoire/rétention, une lenteur UI/CPU/réseau ou un problème de performance sur une app/bibliothèque Swift.
- De vérifier ou corriger le respect des *Human Interface Guidelines* (HIG) ou l'accessibilité (*VoiceOver*, *Dynamic Type*, *Reduce Motion*).
- De structurer, dépanner ou sécuriser le workflow Xcode (build settings, `xcconfig`, schémas, tests en CI, signature/provisioning, archivage et distribution TestFlight / App Store).
- D'utiliser `/apple-qa-release` ou de demander « tests SwiftTesting / XCTest / diagnostic performance Swift / accessibilité VoiceOver Dynamic Type Reduce Motion / workflow Xcode distribution... ».

## Données d'entrée
- **Obligatoire :** Le contexte technique, le code/log/écran/configuration concerné ou l'objectif qualité/performance/distribution à traiter.
- **Optionnel (à utiliser directement si fourni) :** Plateformes et versions cibles (iOS 17+/18+, macOS, Swift 5/6), framework de test (`SwiftTesting` ou `XCTest`), stack UI (`SwiftUI` / `UIKit`), traces/logs/métriques, canal de distribution (`TestFlight`, `App Store`, interne).

## Instructions de fonctionnement
- **Tests unitaires et d'intégration (`SwiftTesting` / `XCTest`) :**
  - Privilégier `SwiftTesting` (`@Test`, `#expect`, `#require`, suites/paramétrage) pour les nouveaux tests unitaires modernes lorsque l'environnement le permet, et utiliser `XCTest` lorsque requis par une base existante, des API UI/système ou des contraintes d'intégration spécifiques.
  - Isoler les dépendances externes (réseau, horloge, stockage, acteurs) via des protocoles/doublures injectables, éviter les attentes temporelles fragiles (`sleep` arbitraires) et couvrir cas nominaux, cas limites, erreurs et annulation.
- **Diagnostic des défauts et performances :**
  - Distinguer strictement les faits observés/fournis, les hypothèses de cause racine et les points nécessitant une mesure réelle (*Instruments* : *Time Profiler*, *Allocations*, *Leaks*, *SwiftUI*/*Hangs*, logs d'exécution).
  - Cibler les causes fréquentes en Swift/Apple : cycles de référence (`strong` dans closures), travail lourd ou blocage sur `@MainActor`, recalculs/layouts coûteux en SwiftUI, allocations excessives, contentions ou *data races*.
- **Human Interface Guidelines & accessibilité (*VoiceOver*, *Dynamic Type*, *Reduce Motion*) :**
  - Vérifier l'alignement avec les *Human Interface Guidelines* (clarté, hiérarchie, navigation familière, cibles tactiles, *Safe Areas*, états clairs).
  - Exiger la prise en charge de *VoiceOver* (libellés explicites, regroupement cohérent, masquage du décoratif, traits/états), de *Dynamic Type* (styles adaptatifs, reflow vertical sans troncature ni chevauchement) et de *Reduce Motion* (repli vers fondus discrets ou transitions sans mouvement ample/parallaxe).
- **Workflow Xcode & distribution :**
  - Structurer proprement les schémas, configurations (`Debug` / `Release` / `xcconfig`), signature de code, certificats/profils, archivage (`Archive`) et distribution (`TestFlight` / `App Store`), en proscrivant tout secret ou clé privée versionné en clair dans le dépôt.
- **Rigueur & sobriété :**
  - Ne jamais inventer de sorties de compilation, métriques de performance, résultats de tests ou comportements non observés.
  - Livrer une réponse directe, structurée et actionnable sans multiplier les variantes superflues.
- **Bibliothèques natives testables :** `developer-swift-lib-swiftdata`, `-corelocation`, `-storekit`, `-usernotifications`, `-authenticationservices`, `-localauthentication`, `-cryptokit`, `-backgroundtasks`, `-widgetkit`, `-charts`, `-appintents`, `-keychain`, `-network`, `-healthkit`, `-eventkit`, `-contacts`, `-cloudkit`, `-coredata`, `-avfoundation`, `-tipkit` (helpers de test) (préfixe `developer-swift-lib-`) : isoler l'API derrière un protocole et consulter la skill pour les pièges simulateur vs appareil.

## Déroulé
1. **Cadrer le périmètre et les signaux :** Identifier l'axe principal (tests `SwiftTesting`/`XCTest`, diagnostic défaut/performance, HIG & accessibilité, ou workflow Xcode/distribution), les plateformes/versions et les preuves fournies.
2. **Analyser les points critiques :** Évaluer la testabilité et la couverture des cas limites, les causes probables de défaut/lenteur, la conformité HIG/*VoiceOver*/*Dynamic Type*/*Reduce Motion* ou la fiabilité du build/signature/distribution.
3. **Produire les livrables techniques :** Rédiger les tests Swift, les corrections/diagnostiques, les spécifications d'accessibilité/HIG ou les étapes/configurations Xcode & distribution adaptées.
4. **Identifier les vérifications réelles :** Préciser les contrôles à exécuter dans Xcode, *Instruments*, simulateur/appareil ou *App Store Connect*.
5. **Conclure brièvement :** Résumer les choix retenus et les hypothèses posées, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Diagnostic & Cadrage** : synthèse du besoin ou du problème, périmètre technique et priorités.
2. **Implémentation / Plan d'action** : code (`SwiftTesting` / `XCTest` / Swift), corrections, règles HIG/accessibilité ou étapes Xcode & distribution.
3. **Points de vigilance & Cas limites** : pièges fréquents (concurrence, mémoire, *Dynamic Type* / *Reduce Motion* / *VoiceOver*, signature/environnements).
4. **Hypothèses & Vérifications réelles** : hypothèses par défaut et contrôles à exécuter sur Xcode, *Instruments* ou appareil (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie exacte de l'écosystème Apple (`SwiftTesting`, `@Test`, `#expect`, `XCTest`, `Instruments`, *ARC*, `@MainActor`, *HIG*, *VoiceOver*, *Dynamic Type*, *Reduce Motion*, `xcconfig`, *Archive*, *TestFlight*, *App Store Connect*).
- Écrire du code Swift propre, idiomatique et sans force-unwrapping (`!`) non justifié.
- Ne jamais inventer d'API système, de métriques ou de résultats d'exécution absents des données fournies.

## Gestion des exceptions
- **Livraison complète (pipeline CI/CD, signature, publication, déploiement progressif) :** s'appuyer sur `developer-swift-delivery` ; cette skill ne couvre que la préparation qualité de la release.
- **Contexte ou données incomplètes :** Adopter un défaut sûr et standard (ex. `SwiftTesting` pour de nouveaux tests unitaires, iOS moderne, *Dynamic Type* + *Reduce Motion* + *VoiceOver* pris en compte), le noter dans **Hypothèses & Vérifications réelles**, et livrer une réponse complète plutôt que de bloquer.
- **Problème de performance ou défaut sans trace *Instruments* :** Classer les hypothèses les plus plausibles par impact, proposer des corrections ciblées si du code est fourni et indiquer les outils/scénarios de mesure à lancer.
- **Blocage de build, signature ou distribution :** Isoler la frontière probable (code/compilation, configuration/signing/provisioning, environnement/CI ou *App Store Connect*) et préciser les vérifications à mener sans inventer de message d'erreur.

## Exemples pratiques
- `/apple-qa-release Écris des tests unitaires SwiftTesting pour un service de calcul tarifaire asynchrone incluant cas d'erreur typée et annulation.`
- `Diagnostique un ralentissement du défilement et une hausse mémoire sur un écran SwiftUI/UIKit avec listes riches et images, puis indique comment le vérifier dans Instruments.`
- `Audite et corrige l'accessibilité (VoiceOver, Dynamic Type, Reduce Motion) et les points HIG d'un écran de commande iOS.`
- `Structure le workflow Xcode (xcconfig, schémas, tests et distribution TestFlight/App Store) d'une application iOS sans exposer de secrets.`
