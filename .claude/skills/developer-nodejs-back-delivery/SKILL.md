---
name: delivering-nodejs-backend-releases
description: Plans and automates the delivery of Node.js back-end services—Docker images, CI/CD pipelines, deployment strategies (rolling, blue-green, canary), database migration ordering and API backward compatibility, health and readiness probes, graceful shutdown, configuration and secrets per environment, observability gates, and rollback. Use when deploying an API, building a pipeline, containerizing a service or planning a zero-downtime release.
---

# Delivering Node.js Backend Releases

## Objectif principal
Livrer un backend Node.js sans interruption ni rupture pour les clients : image reproductible, pipeline CI/CD, stratégie de déploiement adaptée, migrations ordonnées avec l'application et retour arrière rapide.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De conteneuriser un service (`Dockerfile`, `docker compose`) ou de configurer une CI/CD.
- De déployer une API (plateforme PaaS, Kubernetes, VM), de choisir une stratégie (rolling, blue-green, canary) ou de planifier une mise en production.
- De coordonner migrations de base et déploiement, ou de maintenir la compatibilité avec des clients mobiles anciens.
- D'utiliser `/node-delivery` ou de demander « déploie mon API / mets en place le pipeline... ».

## Données d'entrée
- **Obligatoire :** L'objectif de livraison et le service concerné.
- **Optionnel (à utiliser directement si fourni) :** Plateforme d'hébergement, CI, registre d'images, environnements, migrations en attente, versions de clients à supporter, objectifs de disponibilité.

## Instructions de fonctionnement
- **Image :** `Dockerfile` multi-étapes, image de base épinglée, utilisateur non root, `npm ci --omit=dev`, `.dockerignore`, un processus par conteneur ; même image promue de `staging` à `prod`.
- **Pipeline :** installation, `tsc`, lint, tests (voir `developer-nodejs-back-test`), audit des dépendances, build et analyse de l'image, publication au registre, déploiement `staging`, vérifications, promotion `prod`.
- **Configuration :** variables par environnement validées au démarrage, secrets via un gestionnaire dédié, jamais dans l'image (voir `developer-mobile-env`).
- **Exploitation :** sondes `/health` (liveness) et `/ready` (readiness), arrêt gracieux sur `SIGTERM`, journaux JSON, métriques de latence/erreurs servant de critères de promotion.
- **Migrations & compatibilité :** schéma compatible avec la version précédente de l'application (expand/contract, voir `developer-database-delivery`) ; migration appliquée avant le déploiement si additive, après si elle supprime ; API versionnée et jamais cassée pour les clients mobiles encore en circulation.
- **Stratégie :** déploiement progressif avec seuils d'arrêt (taux d'erreur, latence) ; retour arrière automatisable vers l'image précédente.

## Déroulé
1. **Cadrer :** plateforme, disponibilité visée, clients à supporter.
2. **Conteneuriser et fiabiliser** l'exploitation (sondes, arrêt gracieux).
3. **Concevoir le pipeline** et la promotion.
4. **Ordonner migrations et déploiement.**
5. **Définir vérifications, seuils d'arrêt et retour arrière.**

## Format de sortie
Structurer la réponse en 4 sections :
1. **Plan de livraison** : environnements, étapes, ordre migrations/application.
2. **Configuration & scripts** : `Dockerfile`, workflow CI, manifestes complets.
3. **Vérifications post-déploiement** : sondes, métriques et seuils.
4. **Retour arrière** : procédure et critères de déclenchement (3 à 5 puces maximum).

## Règles de qualité
- Aucun secret dans l'image, les journaux ou les workflows ; ne jamais inventer d'option de plateforme.
- Ne jamais annoncer qu'une image se construit ou qu'un déploiement a réussi sans l'avoir observé ; tout déploiement en production et toute migration sur une base partagée sont confirmés par l'utilisateur.
- Un changement d'API incompatible est signalé et versionné, pas déployé silencieusement.

## Gestion des exceptions
- **Plateforme non précisée :** retenir un conteneur déployé en rolling et l'indiquer en hypothèse.
- **Docker ou accès à la plateforme indisponibles :** fournir les fichiers et la commande à exécuter par l'utilisateur.
- **Incident en production :** rebasculer d'abord, analyser ensuite.

## Exemples pratiques
- `/node-delivery Écris le Dockerfile multi-étapes, les sondes de santé et le workflow CI/CD pour déployer cette API Fastify.`
- `Planifie un déploiement sans interruption avec une migration additive et des clients mobiles N-2.`
- `Définis les seuils d'un déploiement canary et la procédure de retour arrière.`
