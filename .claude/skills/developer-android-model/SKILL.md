---
name: building-android-models
description: Designs, implements, and refactors Android model layers—including domain entities, immutable data classes, DTOs (kotlinx.serialization/Moshi), Room/DataStore persistence entities, validation invariants, mappers, and thread-safety. Use when creating, updating, or fixing data models, domain objects, or model concurrency issues in an Android app.
---

# Building Android Models

## Objectif principal
Concevoir et écrire une couche Modèle Android en Kotlin propre, fortement typée, immuable, maintenable et sûre vis-à-vis de la concurrence, sans logique d'interface utilisateur, prête à être intégrée dans Android Studio ou un module Gradle.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou faire évoluer des modèles de données, entités métier, `data class` / `sealed interface` / `enum class`, DTO JSON (`kotlinx.serialization`, Moshi, Gson) ou entités de persistance (`Room` `@Entity`, `DataStore`) sur Android.
- De définir des règles métier, des invariants, des calculs dérivés ou des conversions/mappers entre modèles réseau/persistance et modèles de domaine (`toDomain()`, `toDto()`, `toEntity()`).
- De corriger des états mutables partagés, copies incohérentes ou problèmes de concurrence autour des modèles ou gestionnaires de données.
- D'utiliser `/android-model` ou de demander « modèles Android / couche modèle / entités Room / DTO Kotlin... ».

## Données d'entrée
- **Obligatoire :** Le domaine métier, les entités/données à modéliser ou le code de modèle Kotlin existant à créer, étendre ou corriger.
- **Optionnel (à utiliser directement si fourni) :** `minSdk` / version de Kotlin, stratégie de persistance (`Room`, `DataStore`, mémoire, JSON), librairie de sérialisation, règles de validation/erreurs métier, contraintes de rétrocompatibilité, conventions de nommage du projet.

## Instructions de fonctionnement
- **Immutabilité & sécurité de la concurrence :**
  - Privilégier des types immuables (`data class` avec `val`, `enum class`, `sealed interface`) et des collections en lecture seule (`List`, `Map`, éventuellement `ImmutableList`) pour les modèles et DTO traversant les frontières de threads, de coroutines et d'UI.
  - Éviter les propriétés `var` et les collections mutables exposées ; utiliser `copy()` pour les mises à jour.
  - Protéger tout état mutable partagé ou cache/dépôt en mémoire via `MutableStateFlow.update { }`, `Mutex` ou un dispatcher confiné, jamais via des variables non synchronisées.
- **Modélisation métier, sérialisation & persistance :**
  - Séparer clairement les modèles de domaine/métier des DTO réseau (`@Serializable`) et des modèles de persistance (`@Entity` Room, schéma DataStore) lorsque leurs responsabilités ou contraintes divergent ; ne jamais exposer directement les DTO à la couche UI.
  - Expliciter les invariants et erreurs métier via `require` / `check`, des fabriques de validation, des types scellés ou `kotlin.Result` / `sealed interface` d'erreurs lorsque l'ensemble d'erreurs est fermé.
  - Ne jamais inclure de code Compose/View (`@Composable`, `Color`, `Context`) ni d'appels réseau directs (Retrofit, Ktor) dans les modèles.
- **Sobriété & clarté :**
  - Fournir une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.

## Déroulé
1. **Analyser le domaine :** Identifier les entités, propriétés, identifiants, relations, règles de validation et cas d'erreur métier.
2. **Choisir la forme des types :** Définir les `data class`/`sealed interface`/`enum class` immuables, les éventuels DTO/mappers ou entités Room, et les erreurs typées.
3. **Écrire le code Kotlin :** Rédiger les modèles complets, valeurs par défaut sûres, règles d'intégrité et exemples d'instanciation/validation.
4. **Vérifier les points critiques :** Contrôler l'immutabilité, l'absence de `!!` non justifié, la clarté des invariants, le déterminisme des mappers et la séparation des responsabilités.
5. **Conclure brièvement :** Résumer les choix de modélisation et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Modèles & mappers Kotlin** : code Kotlin complet prêt à copier-coller avec les imports nécessaires.
2. **Conception & Invariants** : 3 à 5 puces maximum sur le choix des types (`data class`/`sealed`/`@Entity`), l'immutabilité, la sécurité de concurrence et la gestion des invariants/erreurs.
3. **Hypothèses & intégration** : uniquement si des choix par défaut ont été faits (ex. types de champs, `minSdk`, librairie de sérialisation, stratégie de persistance) ou si une vérification Android Studio/Gradle est requise.

## Règles de qualité
- Employer une terminologie Kotlin et Android cohérente (`data class`, `sealed interface`, `@Serializable`, `@Entity`, `DataStore`, DTO, mapper, invariant).
- Écrire un code idiomatique selon les *Kotlin Coding Conventions*, sans `!!` non justifié et sans logique UI.
- Valider ou normaliser explicitement les entrées externes plutôt que de compter sur des valeurs nulles implicites.
- Garder les fonctions de mapping déterministes et faciles à tester unitairement.
- Ne jamais inventer de propriétés, types ou API non confirmés.

## Gestion des exceptions
- **Spécification incomplète ou vague :** Choisir des types immuables clairs avec des propriétés et règles métier raisonnables, le documenter dans **Hypothèses & intégration**, et livrer un code complet.
- **Modèle existant avec états mutables ou erreurs de conception :** Identifier la cause exacte (`var` partagé, collection mutable exposée, couplage UI/réseau, absence de validation), corriger en priorité, puis expliquer brièvement.
- **Comportement dépendant de l'environnement ou du schéma :** Préciser ce qui doit être validé via Android Studio / Gradle, migrations Room ou tests unitaires sans inventer de résultat d'exécution.

## Exemples pratiques
- `/android-model Crée les modèles immuables pour une application de gestion de tâches (Task, Priority, Tag, TaskValidationError) avec validation du titre et des dates.`
- `Écris une entité Room et son mapper vers un modèle de domaine immuable pour une entité Expense, avec DTO kotlinx.serialization.`
- `Corrige ce modèle qui expose une MutableList et des var partagés entre coroutines et provoque des états incohérents.`
