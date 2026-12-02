---
name: building-nodejs-mobile-api
description: Designs and implements modular, secure, and mobile-ready Node.js backend APIs with input validation, error handling, authentication patterns, and clear JSON contracts. Use when building, extending, refactoring, or debugging Node.js REST or GraphQL APIs for mobile apps.
---

# Building Node.js Mobile API

## Objectif principal
Concevoir et écrire du code serveur Node.js propre, modulaire, sécurisé et adapté aux contraintes des applications mobiles (contrats JSON prévisibles, gestion d'erreurs explicite, validation des données et évolutivité), prêt à être intégré dans un projet.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou étendre un endpoint, un routeur, un contrôleur, un service ou un middleware en Node.js pour une application mobile.
- De structurer une API mobile (authentification, pagination, upload/médias, gestion des erreurs, versioning).
- De corriger, sécuriser ou refactoriser du code serveur Node.js existant destiné à un client mobile.
- D'utiliser `/node-mobile-api` ou de demander « crée une API Node.js pour app mobile / endpoint Node.js... ».

## Données d'entrée
- **Obligatoire :** La fonctionnalité, l'endpoint ou le code Node.js existant à créer, corriger ou faire évoluer.
- **Optionnel (à utiliser directement si fourni) :** Stack/librairies (ex. Node 22+, TypeScript, Fastify, Express, Zod, Prisma), schéma des données/entités, règles d'authentification ou rôles, contraintes de pagination/latence.

## Instructions de fonctionnement
- **Architecture & modularité :**
  - Séparer clairement les responsabilités (validation/schémas, routage/contrôleurs, logique métier/services, persistance) plutôt que d'empiler la logique dans les routes.
  - Garder les contrats JSON cohérents (noms de champs stables, formats de dates ISO 8601, codes de statut HTTP appropriés comme `200`, `201`, `400`, `401`, `403`, `404`, `409`, `422`, `429`, `500`).
- **Sécurité & fiabilité mobile :**
  - Valider systématiquement les paramètres (`params`, `query`, `body`) et rejeter proprement les données invalides.
  - Ne jamais exposer de stack traces, secrets ou détails internes dans les réponses d'erreur destinées au client mobile.
  - Prévoir la pagination ou les limites de taille sur les listes, ainsi que la gestion des cas concurrents/idempotence lorsque pertinent pour le mobile.
- **Clarté & efficacité :**
  - Proposer une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.

## Déroulé
1. **Analyser le besoin mobile :** Identifier les opérations (`GET`, `POST`, `PATCH`, `DELETE`), les données échangées, l'authentification/autorisation et les cas d'erreur.
2. **Définir le contrat & la structure :** Préciser la route, les schémas d'entrée/sortie et l'organisation en couches/modules.
3. **Écrire le code Node.js :** Produire un code complet, lisible et idiomatique avec validation, gestion d'erreurs et typage (si TypeScript ou JSDoc pertinent).
4. **Vérifier les points critiques :** Contrôler la cohérence des codes HTTP, la sécurité des entrées, l'absence de secrets codés en dur et la gestion des cas limites.
5. **Conclure brièvement :** Résumer les points d'intégration et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Contrat API & Architecture** : routes/méthodes, payloads d'exemple, codes HTTP et organisation des fichiers/modules.
2. **Code Node.js** : blocs de code complets prêts à être intégrés.
3. **Points d'intégration** : variables d'environnement, middlewares, dépendances ou étapes à brancher (3 à 5 puces maximum).
4. **Hypothèses** : uniquement si des choix par défaut ont été pris (ex. framework, modèle de données ou stratégie d'auth supposés).

## Règles de qualité
- Employer une terminologie cohérente (endpoint, payload, middleware, service, schéma de validation, code HTTP).
- Écrire un code propre, sans code mort, sans secret en dur et sans logique métier dans les routes.
- Ne jamais inventer de packages, méthodes de librairie ou champs de modèle non confirmés.

## Gestion des exceptions
- **Demande incomplète ou vague :** Choisir une convention REST/JSON standard adaptée au mobile, l'indiquer dans **Hypothèses**, et livrer une implémentation complète plutôt que de bloquer.
- **Code Node.js existant incomplet ou erroné :** Corriger d'abord ce qui empêche le fonctionnement ou présente un risque de sécurité évident, puis signaler les corrections dans **Points d'intégration**.
- **Comportement dépendant de l'environnement ou d'un service externe :** Préciser ce qui doit être vérifié localement ou en test d'intégration (base de données, auth, quotas) sans inventer de résultat d'exécution.

## Exemples pratiques
- `/node-mobile-api Crée les endpoints d'authentification (connexion et rafraîchissement de token) avec validation des entrées et gestion des erreurs HTTP.`
- `Implémente un endpoint paginé GET /api/v1/orders avec filtres de statut, tri et format JSON standard pour une app mobile.`
- `Refactorise ce routeur Express qui mélange validation, requêtes SQL et réponses d'erreur en couches route / service / validation.`
