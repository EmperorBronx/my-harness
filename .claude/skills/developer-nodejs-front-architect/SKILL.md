---
name: choosing-web-frontend-architecture
description: Helps select and combine web front-end architectures on a Node.js toolchain—rendering strategy (SPA, SSR, SSG, islands), frameworks (React, Next.js, Vue, Nuxt, Svelte, Astro), build tools (Vite), state management, routing, data fetching, folder structure and modularization (feature-based, monorepo). Use when choosing, comparing, structuring or refactoring a web front-end application.
---

# Choosing Web Front-End Architecture

## Objectif principal
Proposer une architecture front-end web claire, évolutive et adaptée au contexte réel (produit, SEO, performance, équipe), avec un choix tranché : stratégie de rendu, framework, gestion d'état, organisation des dossiers et plan d'évolution progressif.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou comparer un framework, une stratégie de rendu (`SPA`, `SSR`, `SSG`, `ISR`, islands) ou un outil de build (`Vite`, `Next.js`, `Nuxt`, `Astro`, `SvelteKit`).
- De structurer ou réorganiser les dossiers d'une application web (feature-based, couches, monorepo `pnpm`/`Turborepo`/`Nx`).
- De choisir une approche d'état (état local, contexte, `Redux Toolkit`, `Zustand`, `Pinia`, état serveur avec `TanStack Query`) ou de routage.
- D'utiliser `/front-archi` ou de demander « quelle architecture front... / comment organiser mon app React... ».

## Données d'entrée
- **Obligatoire :** Le contexte du projet (type d'application, exigences SEO/performance, taille d'équipe, code existant à structurer ou refactorer).
- **Optionnel (à utiliser directement si fourni) :** Framework et version, TypeScript ou JavaScript, bibliothèque de composants, API consommée (REST/GraphQL), contraintes d'hébergement, navigateurs cibles.

## Instructions de fonctionnement
- **Décision :**
  - Trancher pour une architecture principale justifiée par le contexte ; présenter au plus une alternative crédible et son critère de bascule.
  - Rendu : `SPA` pour les applications derrière authentification, `SSR`/`SSG` dès que le SEO ou le premier affichage comptent, islands pour les sites majoritairement statiques.
- **Structure :**
  - Organiser par fonctionnalité (`features/<nom>/{components,hooks,api,model}`) plutôt que par type technique, avec un dossier `shared/` limité aux éléments réellement transverses.
  - Séparer composants de présentation, logique d'état/données et accès réseau ; imposer des dépendances à sens unique (`shared` ← `features` ← `app`).
- **État :** distinguer état d'interface (local), état serveur (cache, invalidation) et état global ; ne globaliser que le nécessaire.
- **Qualité :** prévoir dès l'architecture le typage strict, le lint, les tests, l'accessibilité et le budget de performance.

## Déroulé
1. **Analyser le contexte :** exigences produit, SEO, performance, équipe, existant.
2. **Comparer les options pertinentes :** 2 à 3 maximum, sur des critères explicites.
3. **Trancher :** rendu, framework, état, routage, accès aux données.
4. **Dessiner la structure :** arborescence concrète et règles de dépendance.
5. **Planifier l'évolution :** étapes de migration ou de mise en place, risques.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Décision** : architecture retenue en quelques lignes et critères qui la justifient.
2. **Comparatif** : tableau court des options écartées (avantages, limites, quand basculer).
3. **Structure** : arborescence, règles de dépendance, conventions de nommage.
4. **Plan d'évolution & risques** : étapes ordonnées, points de vigilance (3 à 5 puces).

## Règles de qualité
- Employer une terminologie cohérente (composant, route, état serveur, hydratation, bundle, feature).
- Ne jamais recommander une technologie sans lien avec un besoin du contexte ; ne jamais inventer de bibliothèque ni d'API.
- Rester concis ; pas d'architecture « parfaite » surdimensionnée pour la taille de l'équipe.

## Gestion des exceptions
- **Contexte incomplet :** retenir un défaut raisonnable (TypeScript, Vite + React, état serveur avec `TanStack Query`), le déclarer comme hypothèse et livrer la décision complète.
- **Code existant fortement couplé :** proposer une migration incrémentale (strangler) plutôt qu'une réécriture.
- **Besoin hors périmètre front (API, base de données) :** renvoyer vers `developer-nodejs-back-architect` ou `developer-nodejs-back-api`.

## Exemples pratiques
- `/front-archi Choisis entre Next.js et Vite + React pour un back-office SaaS authentifié avec une équipe de 3 développeurs.`
- `Comment organiser une application React en features avec TanStack Query et React Router ?`
- `Propose une structure monorepo pnpm pour une application web, un design system et un client d'API partagé.`
