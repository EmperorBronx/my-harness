---
name: architecting-nodejs-applications
description: Designs, structures, and refactors Node.js backend architectures—covering modular monoliths, layered/clean/hexagonal boundaries, event-driven flows, dependency injection, configuration, and observability. Use when designing Node.js system architecture, organizing folders/modules, choosing architectural patterns, or refactoring coupled Node.js codebases.
---

# Architecting Node.js Applications

## Objectif principal
Concevoir et proposer une architecture Node.js claire, modulaire, maintenable et adaptée au contexte réel du projet, avec un choix tranché, une arborescence concrète, les compromis et un plan d'évolution progressif.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De concevoir l'architecture d'un nouveau projet ou service Node.js (API, worker, backend web/mobile, traitement asynchrone).
- De structurer ou réorganiser les dossiers, modules ou couches d'une application Node.js existante.
- De choisir ou comparer des approches architecturales en Node.js (monolithe modulaire, architecture en couches, Clean/Hexagonal, event-driven, microservices).
- D'utiliser `/node-archi` ou de demander « architecture Node.js / structure un projet Node.js / comment organiser mon backend Node.js... ».

## Données d'entrée
- **Obligatoire :** Le contexte du projet ou du système Node.js (périmètre fonctionnel, type de charge/trafic, taille d'équipe ou codebase existante à structurer/refactoriser).
- **Optionnel (à utiliser directement si fourni) :** Runtime/langage (Node.js LTS, TypeScript/JavaScript), frameworks/librairies (Fastify, Express, NestJS, Prisma, Drizzle, BullMQ, Kafka, etc.), contraintes de latence/temps réel/fiabilité, stratégie de déploiement.

## Instructions de fonctionnement
- **Découpage & dépendances :**
  - Séparer strictement la couche transport (HTTP/gRPC/CLI/consumers), la logique métier/cas d'usage et l'infrastructure (base de données, cache, files d'attente, SDK tiers).
  - Faire pointer les dépendances vers le cœur métier (interfaces/ports ou services de domaine) plutôt que de coupler la logique métier à un framework HTTP ou à un ORM.
  - Privilégier un **monolithe modulaire** bien découpé par domaine avant de recommander des microservices, sauf contrainte explicite d'échelle/organisation justifiant la distribution.
- **Fiabilité, configuration & exploitation :**
  - Centraliser et valider la configuration d'environnement au démarrage (`fail-fast`), sans secrets en dur ni lecture éparse de `process.env` dans les modules profonds.
  - Prévoir dès la conception la gestion centralisée des erreurs, la journalisation structurée/corrélation, l'arrêt gracieux (*graceful shutdown*) et la testabilité des couches.
- **Pragmatisme & clarté :**
  - Livrer une recommandation principale unique et tranchée par défaut, sans sur-ingénierie (éviter d'imposer une architecture hexagonale lourde ou un bus d'événements distribué pour un CRUD simple).

## Déroulé
1. **Analyser le contexte :** Identifier le type de charge, les frontières métier, la taille d'équipe, la testabilité requise et les couplages existants.
2. **Choisir l'architecture :** Retenir l'approche la plus proportionnée et cohérente (organisation par domaine/couches, modularité, synchrone/asynchrone).
3. **Définir l'arborescence et les flux :** Concevoir l'organisation des modules/dossiers, le sens des dépendances et les interactions entre composants.
4. **Évaluer les compromis et risques :** Identifier les limites du choix, les alternatives conditionnelles et les points d'attention (couplage ORM/framework, erreurs, configuration).
5. **Conclure brièvement :** Résumer les points clés d'intégration et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Architecture recommandée** : choix principal tranché, organisation des couches/modules et justification directe.
2. **Arborescence & flux** : structure de dossiers/fichiers type et sens des interactions/dépendances.
3. **Compromis & alternatives** : avantages/limites du choix et cas de bascule vers une alternative (3 à 5 puces maximum).
4. **Hypothèses & points d'intégration** : uniquement si des hypothèses par défaut ont été prises ou si des vérifications/ajustements d'environnement sont nécessaires.

## Règles de qualité
- Employer une terminologie Node.js et architecturale cohérente (module, couche, domaine, port/adaptateur, contrôleur/handler, service/use case, repository, middleware, worker).
- Proposer une organisation concrète et lisible, sans code mort ni abstractions gratuites.
- Ne jamais inventer de packages, fonctionnalités de framework ou métriques de performance non confirmées.

## Gestion des exceptions
- **Contexte incomplet ou vague :** Retenir par défaut une architecture modulaire par domaine avec séparation claire transport / métier / données et injection explicite, l'indiquer dans **Hypothèses & points d'intégration**, et livrer une proposition complète.
- **Codebase existante fortement couplée :** Proposer un plan de découpage incrémental (isolation des frontières, extraction des services et repositories) plutôt qu'une réécriture complète risquée.
- **Exigence dépendante de l'environnement ou de la charge :** Indiquer ce qui doit être validé par tests d'intégration, profilage ou benchmark réel sans inventer de résultats.

## Exemples pratiques
- `/node-archi Propose une architecture Node.js TypeScript pour une plateforme SaaS multi-tenant avec API REST, jobs asynchrones et équipe de 4 devs.`
- `Comment structurer un monolithe modulaire en Node.js avec Fastify et PostgreSQL pour qu'il reste évolutif ?`
- `Voici l'arborescence de mon projet Express actuel où routes, SQL et logique métier sont mélangés : propose une architecture propre et un plan de refactoring.`
