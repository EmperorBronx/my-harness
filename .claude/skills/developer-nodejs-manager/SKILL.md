---
name: selecting-nodejs-development-skills
description: Selects and recommends which Node.js development skill to use from the available Node.js skills catalog (back-end and web front-end) based on the user's task, stack, and goals. Use when routing Node.js requests, choosing between back-end and front-end skills, or combining specialized Node.js skills.
---

# Selecting Node.js Development Skills

## Objectif principal
Identifier la ou les skills les plus pertinentes pour une tâche Node.js (backend ou front web) à partir du catalogue disponible, en justifiant le choix, l'ordre d'intervention et les données d'entrée nécessaires.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou déterminer quelle skill utiliser pour une tâche Node.js, TypeScript, API ou front web.
- De router une demande vers `developer-nodejs-back` (serveur, API, données) ou `developer-nodejs-front` (interface web).
- D'utiliser `/select-node-skill` ou de demander « quelle skill Node.js utiliser pour... ».

## Données d'entrée
- **Obligatoire :** La tâche ou le besoin de développement à accomplir (création, refonte, correction, choix d'architecture).
- **Optionnel (à utiliser directement si fourni) :** Framework (`Fastify`, `Express`, `NestJS`, `React`, `Next.js`, `Vue`), TypeScript ou JavaScript, base de données, client mobile ou web, code existant.

## Instructions de fonctionnement
- **Catalogue back-end (agent `developer-nodejs-back`) :**
  - `architecting-nodejs-applications` : architecture d'un backend (monolithe modulaire, couches, hexagonal, DI, observabilité).
  - `building-nodejs-mobile-api` : endpoints, validation, erreurs, authentification, contrats JSON pour clients mobiles et web.
  - `building-nodejs-data-layer` : accès aux données côté code (ORM, repositories, transactions applicatives) à partir du schéma fourni par l'agent `developer-database`.
  - `ensuring-nodejs-backend-quality-and-operations` : tests, sécurité, performance, observabilité, Docker et CI/CD.
  - `delivering-nodejs-backend-releases` : Docker, CI/CD, stratégies de déploiement, ordre migrations/application, retour arrière.
  - `managing-mobile-and-server-environments` : environnements local/dev/staging/prod, configuration typée, secrets.
- **Catalogue front web (agent `developer-nodejs-front`) :**
  - `choosing-web-frontend-architecture` : framework, rendu (SPA/SSR/SSG), état, structure des dossiers.
  - `building-web-frontend-ui` : composants, pages, formulaires, routage, accessibilité.
  - `writing-strict-typescript-for-web` : TypeScript strict, unions, asynchronisme, migration JS → TS.
  - `building-web-frontend-api-client` : client d'API typé, authentification, cache et pagination côté navigateur.
  - `managing-local-cache-database` : base locale persistante servant de cache côté navigateur (`IndexedDB` / `Dexie`, cache de requêtes persisté, affichage du cache puis rafraîchissement réseau, migrations, purge), commune au web, à Android et à iOS.
  - `managing-web-frontend-settings-and-config` : variables d'environnement, configuration typée, feature flags, stockage navigateur.
  - `building-web-animations` : transitions et animations performantes, `prefers-reduced-motion`.
  - `converting-html-design-to-web-components` : conversion d'une maquette HTML/CSS en composants.
  - `ensuring-web-frontend-quality-and-performance` : tests de composants et E2E, accessibilité, Core Web Vitals, build.
  - `delivering-web-frontend-releases` : CI/CD, hébergement, prévisualisations, cache/CDN, en-têtes de sécurité, retour arrière.
- **Règles de sélection :**
  - Une skill principale unique dès que la demande est claire ; sinon la principale puis les compléments dans l'ordre (architecture → données/contrat API → client ou UI → animations → tests).
  - Une fonctionnalité de bout en bout implique les deux agents : le contrat d'API (`building-nodejs-mobile-api`) est figé avant le client (`building-web-frontend-api-client`).
  - Schéma, index, migrations, optimisation SQL et exploitation de la base relèvent de l'agent `developer-database` (voir `selecting-database-development-skills`), pas du catalogue Node.js.
  - Ne jamais inventer de skill absente du catalogue.

## Déroulé
1. **Analyser l'intention :** côté serveur ou côté navigateur, axe (architecture, API, données, UI, état, config, animation, conversion, qualité).
2. **Faire correspondre le catalogue :** associer la demande aux skills pertinentes.
3. **Déterminer l'ordre d'utilisation.**
4. **Vérifier les entrées manquantes.**
5. **Conclure brièvement** par une recommandation directe.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Skill(s) sélectionnée(s)** : nom exact de la skill principale (et compléments), agent concerné, justification concise.
2. **Ordre & périmètre d'intervention** : ce que chaque skill couvre (3 à 5 puces maximum).
3. **Informations à fournir** : uniquement si des éléments d'entrée manquent.

## Règles de qualité
- Employer les noms exacts des skills du catalogue ; rester concis et exploitable ; ne jamais inventer de skill ni d'outil.

## Gestion des exceptions
- **Demande ambiguë ou transversale :** choisir la skill la plus liée au cœur de la demande et citer le complément le plus probable.
- **Hors catalogue (infrastructure cloud, DevOps avancé) :** le dire clairement et proposer la skill la plus proche (`ensuring-nodejs-backend-quality-and-operations`).
- **Entrées incomplètes :** ne pas bloquer ; indiquer les informations à préciser.

## Exemples pratiques
- `/select-node-skill Je veux un formulaire de connexion React qui appelle mon API Node.js.`
- `Quelle skill pour optimiser des requêtes SQL lentes dans mon backend Fastify ?`
- `Quelles skills pour livrer une page de profil de bout en bout (API + interface) ?`
