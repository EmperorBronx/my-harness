---
name: writing-idiomatic-kotlin-code
description: Writes, refactors, and migrates idiomatic Kotlin code for Android with safe coroutine concurrency, structured cancellation, StateFlow/SharedFlow state handling, explicit error modeling with sealed types, and unit testing. Use when generating Kotlin modules, services, repositories, ViewModels, coroutine/Flow workflows, or fixing Kotlin concurrency issues.
---

# Writing Idiomatic Kotlin Code

## Objectif principal
Produire du code Kotlin idiomatique, sûr vis-à-vis de la concurrence (*thread-safe*, sans fuite de coroutine), compilable et prêt à être intégré dans Android Studio ou Gradle, avec une gestion rigoureuse des coroutines, des flux d'état et des erreurs.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire une fonctionnalité, un service, un repository, un `ViewModel`, un modèle, une interface ou un algorithme en Kotlin.
- De corriger des problèmes de concurrence ou de coroutines (fuites de scope, `CancellationException` avalée, mauvais dispatcher, état partagé mutable, `GlobalScope`, `runBlocking` sur le thread principal).
- De migrer du code Java, `AsyncTask`, callbacks, RxJava ou `LiveData` vers Kotlin/Coroutines/Flow.
- D'utiliser `/kotlin-code` ou de mentionner explicitement « Kotlin », « coroutines », « StateFlow » ou « SharedFlow ».

## Données d'entrée
- **Obligatoire :** Le besoin fonctionnel à implémenter ou le code Kotlin existant à corriger/refactoriser/migrer.
- **Optionnel (à utiliser directement si fourni) :** Version Kotlin, `minSdk`, dépendances/frameworks (`kotlinx.coroutines`, `Flow`, `Room`, `Hilt`, JUnit, MockK, Turbine), contraintes d'architecture et conventions du projet.

## Instructions de fonctionnement
- **Sécurité de la concurrence (priorité absolue) :**
  - Concevoir des types valeur immuables (`data class` avec `val`, `enum class`, `sealed interface`) et des collections en lecture seule (`List`, `Map`) par défaut.
  - Protéger tout état mutable partagé via `StateFlow` / `MutableStateFlow.update { }`, `Mutex`, ou confinement à un dispatcher unique (`limitedParallelism(1)`), et jamais via des variables mutables non synchronisées.
  - Privilégier la concurrence structurée (`viewModelScope`, `lifecycleScope`, `coroutineScope`, `supervisorScope`, `async`/`awaitAll`) plutôt que `GlobalScope`, les threads manuels ou les callbacks non sécurisés ; injecter les `CoroutineDispatcher` pour la testabilité.
  - Ne jamais avaler `CancellationException` : la relancer dans tout `catch (e: Exception)` et ne pas bloquer le thread principal avec `runBlocking`.
- **Idiomes Kotlin modernes :**
  - Utiliser une nullabilité explicite (`?`, `?.`, `?:`, `requireNotNull`) et éviter `!!` non justifié.
  - Modéliser succès/erreurs et états avec des types scellés (`sealed interface Result`, `UiState`) ou `kotlin.Result` plutôt que des booléens multiples ou des exceptions pour le flux de contrôle.
  - Exposer des flux froids (`Flow`) depuis les couches basses et des flux d'état (`StateFlow` via `stateIn`) vers l'UI ; collecter avec `collectAsStateWithLifecycle` ou `repeatOnLifecycle`.
  - Appliquer le contrôle de visibilité strict (`private`, `internal`), les *Kotlin Coding Conventions* et privilégier JUnit + `kotlinx-coroutines-test` (`runTest`) pour les nouveaux tests unitaires.
- **Clarté et concision :**
  - Livrer une implémentation principale propre et complète sans multiplier les variantes alternatives.

## Déroulé
1. **Analyser le domaine et la concurrence :** Identifier les dispatchers, le cycle de vie et le scope des coroutines, les états partagés, les frontières de threads et les cas d'erreur.
2. **Structurer les types et interfaces :** Définir des modèles immuables, des erreurs/états scellés et des interfaces découplées (repositories, data sources).
3. **Implémenter la logique Kotlin :** Rédiger le code complet avec gestion propre de l'annulation (`ensureActive()`, `isActive`) et des erreurs.
4. **Auto-vérification de sûreté :** Contrôler chaque scope lancé, capture de variable mutable, `catch` large, dispatcher injecté et fuite potentielle avant de répondre.
5. **Synthétiser l'intégration :** Résumer brièvement les choix de concurrence et les hypothèses prises.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Code Kotlin** : bloc(s) Kotlin complets prêts à copier-coller (avec imports nécessaires).
2. **Concurrence, gestion d'erreurs & testabilité** : 3 à 5 puces maximum expliquant les scopes/dispatchers choisis, le modèle d'erreur (`sealed`) et les tests unitaires conseillés.
3. **Hypothèses & vérifications** : uniquement si des choix par défaut ont été faits ou si un point dépend du contexte Android Studio/Gradle.

## Règles de qualité
- Aucun texte affiché à l'utilisateur en dur dans le code : les ViewModels et erreurs exposent un identifiant de ressource (`R.string.*`) ou un type `UiText`, résolu dans l'UI depuis `res/values/strings.xml`. Exceptions : identifiants techniques, clés, journaux.
- Écrire un code Kotlin idiomatique, fortement typé et sans `!!` non justifié.
- Éviter `GlobalScope` et `runBlocking` sur le thread principal ; ne pas masquer les erreurs silencieusement ni avaler `CancellationException`.
- Préférer des types explicites et des états modélisés plutôt que des booléens multiples ambigus.
- Nommer les types, fonctions et erreurs selon les *Kotlin Coding Conventions*.
- Ne jamais inventer d'API Kotlin/Android ou de signatures inexistantes.

## Gestion des exceptions
- **Contexte de concurrence ambigu :** Choisir l'approche la plus sûre par défaut (scope lié au cycle de vie, dispatcher injecté, `StateFlow` pour l'état partagé), l'indiquer dans **Hypothèses & vérifications** et livrer le code complet.
- **Code existant avec fuites, courses ou mauvaise gestion d'annulation :** Identifier la cause exacte (scope orphelin, `catch` qui avale `CancellationException`, état mutable partagé non protégé), appliquer la correction idiomatique et expliquer brièvement pourquoi elle est nécessaire.
- **Validation externe requise :** Préciser ce qui doit être validé avec Gradle / Android Studio ou des tests (`runTest`) sans inventer de sortie de compilation ou d'exécution.

## Exemples pratiques
- `/kotlin-code Crée un repository Kotlin avec coroutines et Flow, un modèle d'erreur sealed et gestion propre de l'annulation.`
- `Corrige ce ViewModel qui utilise GlobalScope et avale CancellationException dans un catch (e: Exception).`
- `Écris un service d'import de fichiers en parallèle avec async/awaitAll, dispatcher injecté et tests unitaires runTest.`
