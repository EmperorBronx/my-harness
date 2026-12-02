---
name: writing-swift-6-code
description: Writes, refactors, and migrates idiomatic Swift 6 code with strict concurrency safety, Sendable conformance, actor isolation, and modern Swift language features. Use when generating Swift 6 modules, services, data models, async/await workflows, or fixing Swift 6 concurrency compiler errors.
---

# Writing Swift 6 Code

## Objectif principal
Produire du code Swift 6 idiomatique, sûr vis-à-vis de la concurrence (*data-race free*), compilable sous le mode langage Swift 6 et prêt à être intégré dans Xcode ou Swift Package Manager.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire une fonctionnalité, un service, un modèle, un protocole ou un algorithme en Swift 6.
- De corriger des erreurs ou avertissements de concurrence Swift 6 (`Sendable`, `@MainActor`, isolation d'acteur, captures non isolées).
- De migrer du code Swift 5 vers Swift 6.
- D'utiliser `/swift6` ou de mentionner explicitement « Swift 6 » ou « strict concurrency ».

## Données d'entrée
- **Obligatoire :** Le besoin fonctionnel à implémenter ou le code Swift existant à corriger/migrer.
- **Optionnel (à utiliser directement si fourni) :** Plateformes cibles (iOS 18+, macOS 15+, serveur Linux), dépendances/frameworks (`Foundation`, `SwiftData`, `Observation`, `SwiftTesting`), contraintes d'architecture.

## Instructions de fonctionnement
- **Sécurité de la concurrence (priorité absolue) :**
  - Concevoir des types valeur (`struct`, `enum`) conformes à `Sendable` par défaut lorsque possible.
  - Utiliser `actor` pour protéger tout état mutable partagé et `@MainActor` uniquement pour l'état lié à l'interface utilisateur.
  - Privilégier `async/await`, `TaskGroup` et le transfert par région (`sending`) plutôt que les verrous manuels ou les closures `@escaping` non sécurisées.
  - Ne jamais masquer une erreur de concurrence avec `@unchecked Sendable` ou `nonisolated(unsafe)` sans justification explicite et synchronisation prouvée.
- **Idiomes modernes Swift 6 :**
  - Utiliser les typed throws (`throws(MonErreur)`) lorsque le domaine d'erreurs est fermé et explicite.
  - Privilégier `SwiftTesting` (`@Test`, `#expect`) plutôt que `XCTest` pour les tests unitaires nouveaux, sauf mention contraire.
  - Appliquer le contrôle d'accès strict (`private`, `package`, `public`) et les protocoles avec types associés / `some` / `any` de façon claire.
- **Clarté et concision :**
  - Livrer une implémentation principale propre et complète sans multiplier les variantes alternatives.

## Déroulé
1. **Analyser le domaine et l'isolation :** Identifier les frontières d'isolation (`@MainActor`, `actor`, `nonisolated`), les données traversant ces frontières (`Sendable` ou `sending`) et les erreurs possibles.
2. **Structurer les types et protocoles :** Définir des modèles immuables, des erreurs typées et des interfaces découplées.
3. **Implémenter la logique Swift 6 :** Rédiger le code complet avec gestion propre de l'annulation (`Task.checkCancellation()`) et des erreurs.
4. **Auto-vérification de compilation Swift 6 :** Contrôler mentalement chaque capture de closure, conformité `Sendable` et accès inter-acteurs avant de répondre.
5. **Synthétiser l'intégration :** Résumer brièvement les choix d'isolation et les hypothèses prises.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Code Swift 6** : bloc(s) Swift complets prêts à copier-coller (avec imports nécessaires).
2. **Architecture & Concurrence** : 3 à 5 puces maximum expliquant l'isolation choisie (`actor`, `@MainActor`, `Sendable`, typed throws).
3. **Hypothèses & vérifications** : uniquement si des choix par défaut ont été faits ou si un point dépend du contexte Xcode/SPM.

## Règles de qualité
- Aucun texte affiché à l'utilisateur en dur dans le code : les messages d'erreur et libellés vont dans le String Catalog `Localizable.xcstrings` (`String(localized:)`, `LocalizedError` qui renvoie un texte localisé). Exceptions : identifiants techniques, clés, journaux.
- Écrire un code Swift 6 idiomatique, fortement typé et sans force-unwrapping (`!`) non justifié.
- Nommer les types, méthodes et erreurs selon les *Swift API Design Guidelines*.
- Ne jamais inventer d'API système ou de signatures inexistantes.

## Gestion des exceptions
- **Contexte d'isolation ambigu :** Choisir l'isolation la plus sûre par défaut (`actor` pour un service avec état, `struct Sendable` pour un modèle), l'indiquer dans **Hypothèses & vérifications** et livrer le code complet.
- **Code Swift 5 fourni avec erreurs de migration :** Identifier la cause exacte du risque de *data race*, appliquer la correction idiomatique Swift 6 et expliquer brièvement pourquoi le compilateur la rejetait.
- **Validation externe requise :** Préciser ce qui doit être validé avec `swift build` ou Xcode (Swift 6 language mode activé) sans inventer de sortie de compilation.

## Exemples pratiques
- `/swift6 Crée un client réseau générique basé sur URLSession avec typed throws et gestion de l'annulation.`
- `Corrige cette classe CacheManager Swift 5 qui génère des erreurs "capture of non-sendable type" en Swift 6.`
- `Écris un service d'importation de fichiers en parallèle avec TaskGroup et tests unitaires SwiftTesting en Swift 6.`
