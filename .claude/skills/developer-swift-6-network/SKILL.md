---
name: building-swift6-network-layer
description: Designs, implements, and refactors Swift 6 API networking code with strict concurrency safety, Sendable models, typed/explicit error handling, URLSession async/await, and testable protocols. Use when building API clients, endpoints, DTOs, decoders, auth headers, or fixing Swift 6 network concurrency issues.
---

# Building Swift 6 Network Layer

## Objectif principal
Concevoir et écrire du code réseau Swift 6 propre, modulaire, testable et sûr vis-à-vis de la concurrence (*data-race free*) pour interfacer une application avec une API, prêt à être intégré dans Xcode ou Swift Package Manager.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou étendre un client réseau, un service API, un routeur/endpoint, des modèles DTO (`Codable` / `Sendable`) ou un décodeur JSON en Swift 6.
- D'ajouter l'authentification (Bearer token, headers, refresh), la pagination, l'upload/download ou la gestion des erreurs HTTP/API.
- De refactoriser ou corriger des erreurs de concurrence Swift 6 (`Sendable`, isolation d'acteur, captures non `Sendable`) dans la couche réseau.
- D'utiliser `/swift6-network` ou de demander « couche réseau Swift 6 / client API Swift 6 / appel API Swift 6... ».

## Données d'entrée
- **Obligatoire :** L'endpoint, la fonctionnalité API ou le code réseau Swift existant à créer, étendre ou corriger.
- **Optionnel (à utiliser directement si fourni) :** Spécification API (URL, méthodes HTTP, paramètres, payloads JSON d'exemple, format d'erreur serveur), stratégie d'auth, plateformes/versions cibles (`iOS 18+`, `macOS 15+`, etc.), dépendances autorisées (par défaut : `Foundation` natif / `URLSession`).

## Instructions de fonctionnement
- **Concurrence Swift 6 & sécurité :**
  - Rendre les modèles de requête/réponse (`struct`, `enum`) et les erreurs conformes à `Sendable` ; éviter `@unchecked Sendable` ou `nonisolated(unsafe)` sans justification explicite et synchronisation prouvée.
  - Protéger tout état mutable partagé (ex. gestionnaire de session/token) via un `actor` ou des types immuables `Sendable`.
  - Respecter l'annulation coopérative (`Task.checkCancellation()`) et propager proprement les erreurs sans avaler silencieusement les échecs.
- **Contrat API, sérialisation & erreurs :**
  - Séparer clairement la construction de requête (`URLRequest` / endpoint), l'exécution réseau (`URLSession`), le décodage (`JSONDecoder`) et le mapping des erreurs.
  - Valider le statut HTTP (`200..<300` ou code attendu) avant de décoder le payload succès, et parser les erreurs structurées de l'API lorsque le format est connu.
  - Utiliser `async throws` ou des *typed throws* (`throws(NetworkError)`) lorsque le domaine d'erreur est fermé et clair.
- **Testabilité & sobriété :**
  - Exposer un protocole léger (ex. `APIClient` / `HTTPTransport`) permettant l'injection de mocks/stubs dans les tests unitaires sans dépendre d'un appel réseau réel.
  - Fournir une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.
- **Bibliothèques natives liées au réseau :** `developer-swift-lib-authenticationservices` (jetons d'identité à transmettre au serveur), `developer-swift-lib-backgroundtasks` (requêtes réseau en arrière-plan), `developer-swift-lib-photosui` (envoi de médias sélectionnés).

## Déroulé
1. **Analyser le contrat API :** Identifier la méthode HTTP, le chemin/paramètres, les headers, le corps de requête, le payload de réponse et les cas d'erreur HTTP/métier.
2. **Définir les types & l'interface :** Spécifier les modèles `Sendable` (`Encodable`/`Decodable`), l'enum d'erreur et le protocole de service/client.
3. **Écrire l'implémentation Swift 6 :** Rédiger le code complet avec `URLRequest`, `URLSession`, gestion des statuts HTTP, décodage et conformité Swift 6.
4. **Vérifier les points critiques :** Contrôler la conformité `Sendable` des types et closures, la gestion des codes HTTP non-2xx, l'absence de secrets en dur et la gestion de l'annulation.
5. **Conclure brièvement :** Résumer les points d'intégration et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Code Network Swift 6** : types, protocole, client/service et exemple d'appel prêts à copier-coller avec les imports nécessaires.
2. **Architecture & Concurrence** : 3 à 5 puces maximum sur le découpage, l'isolation `Sendable`/`actor` et la gestion des erreurs HTTP/JSON.
3. **Hypothèses & intégration** : uniquement si des choix par défaut ont été faits (ex. URL de base, format d'erreur JSON, auth) ou si une vérification Xcode/SPM est requise.

## Règles de qualité
- Quand c'est possible, stocker les données reçues en local (cache : SwiftData, fichier ou `URLCache` selon le besoin) et afficher d'abord les données en cache, puis les remplacer par le résultat de la requête ; en cas d'échec réseau, conserver l'affichage du cache et signaler l'erreur sans vider l'écran. Prévoir l'invalidation (durée, version, déconnexion) et ne jamais mettre en cache de donnée sensible sans protection.
- Employer une terminologie Swift et réseau cohérente (`URLRequest`, `URLSession`, `Decodable`, `Encodable`, `Sendable`, `actor`, statut HTTP, DTO).
- Écrire un code propre, sans force-unwrapping (`!`) non justifié, sans secret codé en dur et sans logique UI dans la couche réseau.
- Ne jamais inventer d'endpoints, champs JSON, headers ou API système non confirmés.

## Gestion des exceptions
- **Spécification API partielle ou absente :** Adopter une convention REST/JSON standard (ex. `application/json`, `JSONDecoder`, enum `NetworkError` `Sendable`), le documenter dans **Hypothèses & intégration**, et livrer une implémentation complète.
- **Code réseau Swift 5/6 avec erreurs de concurrence ou de décodage :** Identifier la cause précise (type non `Sendable`, capture mutée, mauvais mapping de clés ou statut HTTP non vérifié), corriger en priorité, puis expliquer brièvement.
- **Comportement dépendant de l'environnement ou du serveur :** Préciser ce qui doit être validé via `swift build` / Xcode ou tests d'intégration sans inventer de résultat d'exécution.

## Exemples pratiques
- `/swift6-network Crée un client API générique en Swift 6 avec URLSession, models Sendable, gestion des codes HTTP 401/404/500 et protocole injectable.`
- `Implémente le service Swift 6 pour GET /v1/articles avec query items de pagination et décodage JSON en snake_case.`
- `Corrige ce service réseau Swift 5 qui déclenche des erreurs "Sending 'self' risks causing data races" en Swift 6.`
