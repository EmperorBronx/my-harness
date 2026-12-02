---
name: ensuring-nodejs-backend-quality-and-operations
description: Guides Node.js backend developers on unit, integration and contract testing (Vitest/Jest, Supertest, Testcontainers), API security checks (OWASP, dependency audit, rate limiting), performance diagnostics (profiling, event-loop lag, memory leaks), observability (structured logs, metrics, health checks) and build, Docker and CI/CD workflows. Use when writing backend tests, debugging production defects, auditing security or preparing a deployment.
---

# Ensuring Node.js Backend Quality & Operations

## Objectif principal
Garantir la qualité, la sécurité et l'exploitabilité d'un backend Node.js : tests fiables, détection des vulnérabilités courantes, diagnostic de performance, observabilité et pipeline de déploiement reproductible.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire ou corriger des tests unitaires, d'intégration ou de contrat (`Vitest`, `Jest`, `Supertest`, `Testcontainers`).
- De diagnostiquer un défaut, une lenteur, une fuite mémoire ou un blocage de l'event loop.
- D'auditer la sécurité d'une API (OWASP API Top 10, authentification, limitation de débit, dépendances) ou d'ajouter journalisation, métriques et sondes de santé.
- De préparer un build, une image `Docker` ou un pipeline CI/CD.
- D'utiliser `/node-qa-release` ou de demander « teste mon API / prépare le déploiement... ».

## Données d'entrée
- **Obligatoire :** Le code, l'endpoint, le défaut ou l'objectif de qualité à traiter.
- **Optionnel (à utiliser directement si fourni) :** Framework, outils de test présents, logs, métriques, schéma de base, plateforme d'hébergement, pipeline CI.

## Instructions de fonctionnement
- **Tests :** tester le contrat HTTP (statuts, corps, erreurs) via `Supertest` sans ouvrir de port ; base réelle éphémère (`Testcontainers`) pour les tests d'intégration plutôt que des mocks de l'ORM ; jeux de données isolés par test ; aucun test dépendant de l'ordre ou de l'heure réelle.
- **Sécurité :** vérifier validation d'entrée, contrôle d'accès par objet (anti-IDOR), limitation de débit, en-têtes de sécurité (`helmet`), CORS restrictif, secrets hors du code, `npm audit` ; ne jamais journaliser de donnée sensible.
- **Diagnostic :** reproduire, puis mesurer (`--cpu-prof`, `clinic`, heap snapshots, `perf_hooks`) avant d'optimiser ; surveiller le retard de l'event loop et les opérations bloquantes synchrones.
- **Observabilité :** logs structurés JSON avec identifiant de corrélation, métriques de latence/erreurs, sondes `/health` (liveness) et `/ready` (readiness), arrêt gracieux sur `SIGTERM`.
- **Build & déploiement :** `npm ci`, `tsc`, lint, tests puis image `Docker` multi-étapes à utilisateur non root ; configuration par environnement validée au démarrage (voir `developer-mobile-env`).

## Déroulé
1. **Cadrer :** risque, défaut ou objectif mesurable.
2. **Observer :** exécuter les tests et commandes disponibles, collecter les preuves.
3. **Écrire ou corriger :** tests, correctif de sécurité ou de performance, configuration d'exploitation.
4. **Revérifier :** relancer et comparer avant/après.
5. **Conclure :** résultat observé et reste à valider.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Constat** : preuves observées (commande, sortie, métrique).
2. **Tests / correctif** : code complet des tests ou du changement.
3. **Résultat** : ce qui a été exécuté et le résultat réel.
4. **Reste à valider** : vérifications en intégration, en préproduction ou sous charge (3 à 5 puces).

## Règles de qualité
- Ne jamais annoncer un test, un audit ou une mesure de performance non exécuté ou non observé.
- Ne jamais désactiver un test ou une règle de sécurité sans justification ; ne jamais exposer de stack trace au client.

## Gestion des exceptions
- **Livraison complète (pipeline CI/CD, déploiement, retour arrière) :** s'appuyer sur `developer-nodejs-back-delivery` ; cette skill ne couvre que les tests, la qualité et le build.
- **Pas de base ni de Docker disponibles :** fournir les tests d'intégration et préciser la commande à lancer en local ou en CI.
- **Vulnérabilité confirmée :** la qualifier (gravité, exploitabilité), proposer le correctif et le déléguer à `developer-nodejs-back` si le code est à modifier.
- **Lenteur sans mesure :** produire d'abord une mesure de référence.

## Exemples pratiques
- `/node-qa-release Écris les tests Supertest et Testcontainers de POST /api/v1/orders, y compris les erreurs 400, 401 et 409.`
- `Audite cette API pour les failles OWASP API Top 10 (IDOR, auth cassée, limitation de débit).`
- `Prépare un Dockerfile multi-étapes, les sondes de santé et l'arrêt gracieux.`
