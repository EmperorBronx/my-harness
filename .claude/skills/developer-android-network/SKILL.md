---
name: building-android-network-layer
description: Designs, implements, and refactors Android API networking code with Kotlin coroutines/Flow, immutable serializable DTOs, typed HTTP/network error handling, authentication/pagination, and testable injectable client interfaces (Retrofit, Ktor, OkHttp). Use when building API clients, endpoints, DTOs, serializers, auth interceptors, or fixing Android network concurrency issues.
---

# Building Android Network Layer

## Objectif principal
Concevoir et écrire du code réseau Android propre, modulaire, testable et sûr vis-à-vis de la concurrence (coroutines, annulation structurée) pour interfacer une application avec une API, prêt à être intégré dans Android Studio ou un module Gradle.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou étendre un client réseau, un service API, une interface Retrofit, un client Ktor, des modèles DTO (`@Serializable`) ou un sérialiseur JSON sur Android.
- D'ajouter l'authentification (Bearer token, intercepteurs, refresh), la pagination, l'upload/download ou la gestion des erreurs HTTP/API.
- De refactoriser ou corriger des problèmes de concurrence ou d'annulation (`CancellationException` avalée, mauvais dispatcher, appel bloquant sur le thread principal) dans la couche réseau.
- D'utiliser `/android-network` ou de demander « couche réseau Android / client API Retrofit / Ktor / appel API Kotlin... ».

## Données d'entrée
- **Obligatoire :** L'endpoint, la fonctionnalité API ou le code réseau Kotlin existant à créer, étendre ou corriger.
- **Optionnel (à utiliser directement si fourni) :** Spécification API (URL, méthodes HTTP, paramètres, payloads JSON d'exemple, format d'erreur serveur), stratégie d'auth, `minSdk` / versions cibles, client HTTP souhaité (par défaut : `Retrofit` + `OkHttp` + `kotlinx.serialization`), dépendances autorisées.

## Instructions de fonctionnement
- **Concurrence & sécurité :**
  - Exposer des fonctions `suspend` ou des `Flow` ; rendre les modèles de requête/réponse (`data class` immuables) et les erreurs sûrs à partager entre coroutines.
  - Protéger tout état mutable partagé (ex. gestionnaire de session/token) via `Mutex`, `StateFlow` ou un dispatcher confiné ; injecter les `CoroutineDispatcher` (`Dispatchers.IO`) pour la testabilité.
  - Respecter l'annulation coopérative (`ensureActive()`), toujours relancer `CancellationException` dans les `catch` et propager proprement les erreurs sans avaler silencieusement les échecs.
- **Contrat API, sérialisation & erreurs :**
  - Séparer clairement la construction de requête (interface Retrofit / endpoint Ktor), l'exécution réseau (`OkHttp`), le décodage (`kotlinx.serialization` / Moshi) et le mapping des erreurs.
  - Valider le statut HTTP (`isSuccessful` / `2xx`) avant de décoder le payload succès, et parser les erreurs structurées de l'API lorsque le format est connu.
  - Distinguer les échecs HTTP (`HttpException` / code), les erreurs de transport (`IOException`, timeout) et les échecs de désérialisation via une hiérarchie `sealed interface NetworkError` ou `Result`.
- **Testabilité & sobriété :**
  - Exposer une interface légère (ex. `ApiClient` / `ArticlesApi` / `RemoteDataSource`) permettant l'injection de fakes/mocks (`MockWebServer`, MockK) dans les tests unitaires sans appel réseau réel.
  - Fournir une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.

## Déroulé
1. **Analyser le contrat API :** Identifier la méthode HTTP, le chemin/paramètres, les headers, le corps de requête, le payload de réponse et les cas d'erreur HTTP/métier.
2. **Définir les types & l'interface :** Spécifier les DTO `@Serializable`, la hiérarchie d'erreurs et l'interface de service/client.
3. **Écrire l'implémentation Kotlin :** Rédiger le code complet avec Retrofit/Ktor, intercepteurs d'auth, gestion des statuts HTTP, décodage et annulation.
4. **Vérifier les points critiques :** Contrôler la gestion de `CancellationException`, des codes HTTP non-2xx, des timeouts, l'absence de secrets en dur et le choix des dispatchers.
5. **Conclure brièvement :** Résumer les points d'intégration et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Code Network Kotlin** : types, interface, client/service et exemple d'appel prêts à copier-coller avec les imports nécessaires.
2. **Architecture, Concurrence & Erreurs** : 3 à 5 puces maximum sur le découpage, l'annulation structurée, la gestion des erreurs HTTP/JSON et la testabilité.
3. **Hypothèses & intégration** : uniquement si des choix par défaut ont été faits (ex. URL de base, format d'erreur JSON, auth, client HTTP) ou si une vérification Android Studio/Gradle est requise.

## Règles de qualité
- Quand c'est possible, stocker les données reçues en local (Room ou DataStore) comme source de vérité de l'UI : émettre d'abord le cache (`Flow`), puis le mettre à jour avec le résultat de la requête ; en cas d'échec réseau, conserver l'affichage du cache et signaler l'erreur sans vider l'écran. Prévoir l'invalidation (durée, version, déconnexion) et ne jamais mettre en cache de donnée sensible sans protection.
- Employer une terminologie Android et réseau cohérente (`Retrofit`, `OkHttp`, `Ktor`, `suspend`, `Flow`, `Interceptor`, `@Serializable`, statut HTTP, DTO).
- Écrire un code propre, sans `!!` non justifié, sans secret ni token codé en dur et sans logique UI dans la couche réseau.
- Toujours relancer `CancellationException` ; ne jamais exécuter d'appel réseau bloquant sur le thread principal.
- Ne jamais inventer d'endpoints, champs JSON, headers ou API non confirmés.

## Gestion des exceptions
- **Spécification API partielle ou absente :** Adopter une convention REST/JSON standard (ex. `application/json`, `kotlinx.serialization`, `sealed interface NetworkError`), le documenter dans **Hypothèses & intégration**, et livrer une implémentation complète.
- **Code réseau existant avec erreurs de concurrence ou de décodage :** Identifier la cause précise (annulation avalée, mauvais dispatcher, mauvais mapping de clés ou statut HTTP non vérifié), corriger en priorité, puis expliquer brièvement.
- **Comportement dépendant de l'environnement ou du serveur :** Préciser ce qui doit être validé via Android Studio / Gradle ou tests d'intégration (`MockWebServer`) sans inventer de résultat d'exécution.

## Exemples pratiques
- `/android-network Crée un client API Retrofit + kotlinx.serialization avec gestion des codes HTTP 401/404/500, erreurs sealed et interface injectable.`
- `Implémente le service pour GET /v1/articles avec paramètres de pagination et décodage JSON en snake_case.`
- `Corrige ce repository réseau qui avale CancellationException et exécute un appel bloquant sur le thread principal.`
