---
name: building-swift6-ios-models
description: Designs, implements, and refactors Swift 6 iOS model layers—including domain entities, value types, DTOs, validation invariants, SwiftData/Codable models, and strict concurrency Sendable safety. Use when creating, updating, or fixing data models, domain objects, or model concurrency issues in a Swift 6 iOS app.
---

# Building Swift 6 iOS Models

## Objectif principal
Concevoir et écrire une couche Modèle iOS en Swift 6 propre, fortement typée, maintenable et sûre vis-à-vis de la concurrence (*data-race free*), sans logique d'interface utilisateur, prête à être intégrée dans Xcode ou un Swift Package.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou faire évoluer des modèles de données, entités métier, `struct`/`enum` modèles, DTO (`Codable`) ou modèles persistants (`SwiftData` `@Model`) en Swift 6 pour iOS.
- De définir des règles métier, des invariants, des calculs dérivés ou des conversions/mappers entre modèles réseau/persistance et modèles de domaine.
- De corriger des erreurs ou avertissements de concurrence Swift 6 (`Sendable`, isolation d'acteur, captures non `Sendable`) sur des modèles ou gestionnaires de données.
- D'utiliser `/swift6-model` ou de demander « modèle Swift 6 / couche modèle iOS / entités Swift 6... ».

## Données d'entrée
- **Obligatoire :** Le domaine métier, les entités/données à modéliser ou le code de modèle Swift existant à créer, étendre ou corriger.
- **Optionnel (à utiliser directement si fourni) :** Version iOS cible (ex. iOS 17+ / iOS 18+), stratégie de persistance (`SwiftData`, mémoire, `Codable` JSON), règles de validation/erreurs métier, conventions de nommage du projet.

## Instructions de fonctionnement
- **Concurrence Swift 6 & sécurité des modèles :**
  - Privilégier des types valeur immuables (`struct`, `enum`) conformes à `Sendable` pour les modèles et DTO traversant les frontières d'isolation (`async/await`, tâches, acteurs, UI).
  - Éviter `@unchecked Sendable` ou `nonisolated(unsafe)` sans justification explicite et garantie de synchronisation prouvée.
  - Protéger tout état mutable partagé ou cache/dépôt en mémoire via un `actor` ou une isolation explicite (`@MainActor` uniquement lorsque requis par l'UI ou le contexte d'exécution).
- **Modélisation métier, sérialisation & persistance :**
  - Séparer clairement les modèles de domaine/métier des DTO réseau (`Decodable`/`Encodable`) et des modèles de persistance (`@Model` `SwiftData`) lorsque leurs responsabilités ou contraintes divergent.
  - Expliciter les invariants et erreurs métier via des types `Sendable` et des *typed throws* (`throws(ModelError)`) lorsque l'ensemble d'erreurs est fermé.
  - Ne jamais inclure de code SwiftUI (`View`, couleurs/polices d'UI) ni d'appels `URLSession` directs dans les modèles.
- **Sobriété & clarté :**
  - Fournir une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.

## Déroulé
1. **Analyser le domaine :** Identifier les entités, propriétés, identifiants (`Identifiable`), relations, règles de validation et cas d'erreur métier.
2. **Choisir la forme des types :** Définir les `struct`/`enum` `Sendable`, les éventuels DTO/mappers ou modèles `@Model`, et les erreurs typées.
3. **Écrire le code Swift 6 :** Rédiger les modèles complets, initialiseurs, règles d'intégrité et exemples d'instanciation/validation.
4. **Vérifier les points critiques :** Contrôler la conformité `Sendable`, l'absence de force-unwrapping (`!`) non justifié, la clarté des invariants et la séparation des responsabilités.
5. **Conclure brièvement :** Résumer les choix de modélisation et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Modèles Swift 6** : code Swift complet prêt à copier-coller avec les imports nécessaires.
2. **Conception & Concurrence** : 3 à 5 puces maximum sur le choix des types (`struct`/`enum`/`@Model`), la conformité `Sendable` et la gestion des invariants/erreurs.
3. **Hypothèses & intégration** : uniquement si des choix par défaut ont été faits (ex. types de champs, iOS cible, stratégie de persistance) ou si une vérification Xcode/SPM est requise.

## Règles de qualité
- Employer une terminologie Swift et iOS cohérente (`struct`, `enum`, `Sendable`, `Codable`, `Identifiable`, `@Model`, `SwiftData`, DTO, invariant).
- Écrire un code idiomatique selon les *Swift API Design Guidelines*, sans force-unwrapping (`!`) non justifié et sans logique UI.
- Ne jamais inventer de propriétés, types ou API système non confirmés.

## Gestion des exceptions
- **Spécification incomplète ou vague :** Choisir des types valeur `Sendable` clairs avec des propriétés et règles métier raisonnables, le documenter dans **Hypothèses & intégration**, et livrer un code complet.
- **Modèle Swift 5/6 avec erreurs de concurrence ou de conception :** Identifier la cause exacte (propriété mutable non `Sendable`, couplage UI/réseau, absence de validation), corriger en priorité, puis expliquer brièvement.
- **Comportement dépendant de l'environnement ou du schéma :** Préciser ce qui doit être validé via Xcode / `swift build` ou tests unitaires sans inventer de résultat d'exécution.

## Exemples pratiques
- `/swift6-model Crée les modèles Sendable pour une application iOS de gestion de tâches (Task, Priority, Tag, TaskValidationError) avec validation du titre et dates.`
- `Écris un modèle SwiftData (@Model) et son mapper vers un modèle de domaine Sendable pour une entité Expense en Swift 6.`
- `Corrige ce modèle de données Swift 5 qui provoque des erreurs "stored property ... of 'Sendable'-conforming struct 'User' does not conform to 'Sendable'" en Swift 6.`
