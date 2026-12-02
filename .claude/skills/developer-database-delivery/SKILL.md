---
name: delivering-database-changes
description: Plans and automates the delivery of database changes—migration pipelines in CI/CD, environment promotion (local, staging, production), pre-deployment checks (lint, dry run, backup verification), ordering with application deployments, migration locking and idempotent execution, rehearsal on production-like data, post-migration verification, and rollback or roll-forward plans. Use when shipping schema or data changes to staging or production or automating migration execution.
---

# Delivering Database Changes

## Objectif principal
Livrer les évolutions de base de données en toute sécurité : migrations exécutées de façon automatisée, répétées avant la production, ordonnées avec l'application et assorties d'un plan de retour.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De déployer une migration en `staging` ou en production, ou d'automatiser son exécution dans la CI/CD.
- De répéter une migration sur des données représentatives ou de vérifier une sauvegarde avant intervention.
- De coordonner migration et déploiement applicatif avec `developer-nodejs-back-delivery`.
- D'utiliser `/db-delivery` ou de demander « livre cette migration / automatise les migrations... ».

## Données d'entrée
- **Obligatoire :** Les migrations à livrer (ou le besoin de pipeline) et l'environnement cible.
- **Optionnel (à utiliser directement si fourni) :** Outil de migration, plateforme CI, taille des tables, fenêtre de maintenance, stratégie de déploiement de l'application, RPO/RTO.

## Instructions de fonctionnement
- **Principe :** les migrations sont conçues avec `developer-database-migrations` ; cette skill organise leur **exécution** sur les environnements.
- **Pipeline :**
  - Contrôles préalables : lint des migrations, détection d'opérations destructrices ou verrouillantes, application sur une base éphémère vide puis sur un clone de données représentatif.
  - Promotion : `local` → `staging` → `production` avec la même migration, jamais modifiée après application.
  - Exécution : une seule instance à la fois (verrou de migration), idempotente, avec délai de verrou borné et arrêt en cas d'échec.
- **Sécurité de production :** sauvegarde récente **et restauration vérifiée** avant toute opération destructrice ; approbation humaine explicite ; compte de migration distinct du compte applicatif (voir `developer-database-ops`).
- **Ordre avec l'application :** migrations additives avant le déploiement, suppressions après la bascule complète ; compatibilité avec la version précédente et les clients mobiles en circulation.
- **Vérification :** requêtes de contrôle (volumétrie, contraintes, absence de lignes orphelines), suivi des verrous et de la durée, métriques applicatives après déploiement.
- **Retour arrière :** `down` éprouvé lorsqu'il existe ; sinon *roll-forward* par migration corrective ou restauration point dans le temps, avec critères de décision définis à l'avance.

## Déroulé
1. **Qualifier les migrations :** risque, durée, verrous, réversibilité.
2. **Concevoir le pipeline et la promotion.**
3. **Répéter** sur données représentatives et mesurer.
4. **Planifier l'ordre avec l'application** et l'approbation en production.
5. **Vérifier après exécution** et préparer le retour arrière.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Plan de livraison** : environnements, ordre migrations/application, approbations.
2. **Configuration & scripts** : workflow CI, commandes de migration, requêtes de contrôle.
3. **Répétition & vérifications** : ce qui a été exécuté et mesuré, ce qui reste à valider.
4. **Retour arrière** : procédure et critères de décision (3 à 5 puces maximum).

## Règles de qualité
- Aucune migration en production sans sauvegarde vérifiée et confirmation explicite de l'utilisateur ; aucune exécution sur une base partagée par défaut.
- Ne jamais annoncer une durée, un succès ou un plan de requête non observé ; aucune chaîne de connexion ni secret en clair.
- Ne jamais modifier une migration déjà appliquée : en créer une nouvelle.

## Gestion des exceptions
- **Pas de clone de production disponible :** répéter sur des données synthétiques volumineuses et signaler la limite de la mesure.
- **Migration non réversible :** exiger un plan de restauration testé avant d'autoriser la livraison.
- **Accès aux environnements indisponible :** fournir scripts et commandes à exécuter par l'utilisateur.

## Exemples pratiques
- `/db-delivery Automatise l'exécution des migrations Prisma dans la CI avec verrou, répétition sur staging et approbation avant production.`
- `Planifie la livraison d'une migration en trois étapes avec un backend déployé entre chaque.`
- `Définis les vérifications post-migration et le plan de roll-forward.`
