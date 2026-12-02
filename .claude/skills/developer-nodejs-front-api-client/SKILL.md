---
name: building-web-frontend-api-client
description: Designs, implements and fixes the front-end data layer that consumes REST/JSON or GraphQL APIs—typed fetch client, runtime schema validation, typed HTTP errors, authentication and token refresh, pagination, caching and invalidation with TanStack Query, retries and cancellation. Use when building API clients, query hooks, auth handling or fixing data-fetching bugs in a web front-end.
---

# Building Web Front-End API Client

## Objectif principal
Concevoir une couche d'accès aux données côté navigateur fiable et testable : client HTTP typé, données validées à l'exécution, erreurs explicites, authentification, pagination et cache d'état serveur.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou corriger un client d'API, des hooks de requête (`useQuery`, `useMutation`) ou une couche de services côté front.
- De gérer l'authentification (jeton, rafraîchissement, déconnexion), la pagination/infinite scroll, le cache ou les mises à jour optimistes.
- De traiter les erreurs réseau/HTTP, les timeouts, les annulations ou les problèmes `CORS` côté client.
- D'utiliser `/front-api-client` ou de demander « appelle cette API depuis mon front... ».

## Données d'entrée
- **Obligatoire :** L'API à consommer (contrat, endpoints ou code existant) et le besoin côté interface.
- **Optionnel (à utiliser directement si fourni) :** Bibliothèque (`fetch`, `axios`, `TanStack Query`, `SWR`, Apollo), mode d'authentification (cookie `HttpOnly`, bearer), schémas `Zod`, base URL par environnement.

## Instructions de fonctionnement
- **Client :**
  - Isoler l'accès réseau dans un module dédié (jamais de `fetch` dispersé dans les composants) ; base URL issue de la configuration, pas du code.
  - Valider chaque réponse avec un schéma puis en inférer les types ; convertir les DTO en modèles d'interface via des mappers.
- **Erreurs :**
  - Modéliser des erreurs typées (réseau, `401`, `403`, `404`, `422` avec détails de champ, `5xx`) ; ne jamais afficher un message technique brut à l'utilisateur.
  - Timeouts et annulation via `AbortController` ; retries limités, uniquement pour les opérations idempotentes.
- **Authentification :**
  - Préférer les cookies `HttpOnly` à un jeton dans `localStorage` ; un seul rafraîchissement simultané du jeton (file d'attente des requêtes en échec) ; déconnexion propre sur échec définitif.
- **Cache :** clés de requête stables et hiérarchiques, invalidation ciblée après mutation, pagination par curseur quand le contrat le permet.

## Déroulé
1. **Lire le contrat :** endpoints, payloads, codes d'erreur, authentification.
2. **Concevoir le client :** modules, schémas, types d'erreur.
3. **Écrire les hooks/services :** requêtes, mutations, cache, états chargement/erreur.
4. **Vérifier :** erreurs, annulation, expiration de session, cas concurrents.
5. **Conclure :** variables de configuration et hypothèses.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Architecture du client** : modules, types d'erreur, stratégie de cache.
2. **Code** : client, schémas, hooks complets.
3. **Points d'intégration** : configuration, CORS, cookies, dépendances (3 à 5 puces).
4. **Hypothèses** : uniquement si des choix par défaut ont été pris.

## Règles de qualité
- Quand c'est possible, stocker les données reçues en local (cache de requêtes type stale-while-revalidate, IndexedDB ou stockage navigateur) et afficher d'abord les données en cache, puis les remplacer par le résultat de la requête ; en cas d'échec réseau, conserver l'affichage du cache et signaler l'erreur sans vider l'écran. Prévoir l'invalidation (durée, version, déconnexion) et ne jamais mettre en cache de donnée sensible dans un stockage lisible par un script tiers.
- Aucun secret ni URL d'environnement en dur ; aucune donnée non validée propagée à l'interface.
- Ne jamais inventer d'endpoint, de champ ni d'option de bibliothèque ; signaler tout écart avec le contrat de `developer-nodejs-back-api`.
- Ne jamais annoncer qu'un appel fonctionne sans l'avoir exécuté contre une API réelle ou simulée.

## Gestion des exceptions
- **Contrat absent ou ambigu :** poser des hypothèses explicites et isoler le mapping pour faciliter l'ajustement.
- **Problème CORS :** expliquer que la correction se fait côté serveur (en-têtes) et la déléguer au backend ; proposer un proxy de développement.
- **API non joignable depuis l'environnement :** fournir un mock (`MSW`) et préciser ce qui reste à valider.

## Exemples pratiques
- `/front-api-client Crée un client typé avec Zod et des hooks TanStack Query pour GET/POST /api/v1/orders.`
- `Implémente le rafraîchissement de jeton avec file d'attente des requêtes 401.`
- `Ajoute un infinite scroll par curseur avec invalidation après création.`
