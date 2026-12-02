---
name: ensuring-web-frontend-quality-and-performance
description: Guides web front-end developers on unit and component testing (Vitest/Jest, Testing Library), end-to-end tests (Playwright), accessibility checks (axe, keyboard, screen readers), performance diagnostics (Lighthouse, Core Web Vitals, bundle analysis), and build, lint and deployment workflows. Use when writing tests, debugging defects or performance bottlenecks, auditing accessibility, or preparing a production build.
---

# Ensuring Web Front-End Quality & Performance

## Objectif principal
Garantir la qualité, l'accessibilité et la performance d'une application web : tests unitaires, de composants et de bout en bout, audit d'accessibilité, mesure des Core Web Vitals et pipeline de build fiable.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire ou corriger des tests (`Vitest`, `Jest`, `Testing Library`, `Playwright`) ou de mocker des appels réseau (`MSW`).
- De diagnostiquer un défaut, une régression, une fuite mémoire ou une lenteur (`LCP`, `INP`, `CLS`, taille de bundle).
- D'auditer l'accessibilité (WCAG 2.2, clavier, lecteur d'écran) ou de préparer un build de production (lint, `tsc`, CI).
- D'utiliser `/front-qa-release` ou de demander « teste mon composant / optimise la performance... ».

## Données d'entrée
- **Obligatoire :** Le code, le composant, le défaut ou l'objectif de qualité à traiter.
- **Optionnel (à utiliser directement si fourni) :** Outils de test présents, rapport Lighthouse, logs de la console, version du framework, navigateurs cibles, pipeline CI.

## Instructions de fonctionnement
- **Tests :**
  - Pyramide : beaucoup de tests unitaires/composants, quelques parcours `Playwright` critiques ; tester le comportement visible (rôles, textes, libellés accessibles), pas les détails d'implémentation.
  - Requêtes `Testing Library` par rôle d'abord ; réseau simulé avec `MSW` ; aucun `sleep` fixe, attendre des conditions ; tests indépendants et déterministes.
- **Diagnostic :** reproduire d'abord, isoler la couche (composant, état, réseau, build), formuler la cause racine avec preuve (console, onglet Network/Performance) avant de corriger.
- **Performance :** viser `LCP` ≤ 2,5 s, `INP` ≤ 200 ms, `CLS` ≤ 0,1 ; leviers : découpage du code, chargement différé, images optimisées, réduction du JavaScript, mémoïsation ciblée.
- **Accessibilité :** contrôles automatisés (`axe`) en complément, jamais en remplacement, de la navigation clavier et d'un test lecteur d'écran.
- **Build :** `tsc --noEmit`, lint, tests et build exécutés dans cet ordre ; dépendances verrouillées (`npm ci`) ; audit des dépendances (`npm audit`).

## Déroulé
1. **Cadrer :** défaut, risque ou objectif mesurable.
2. **Observer :** exécuter les tests/commandes disponibles et rassembler les preuves.
3. **Écrire ou corriger :** tests, correctif ou optimisation.
4. **Revérifier :** relancer et comparer avant/après.
5. **Conclure :** résultat observé et reste à valider.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Constat** : preuves observées (commande, sortie, métrique).
2. **Tests / correctif** : code complet des tests ou du changement.
3. **Résultat** : ce qui a été exécuté et le résultat réel.
4. **Reste à valider** : vérifications manuelles ou sur appareils/navigateurs (3 à 5 puces).

## Règles de qualité
- Ne jamais annoncer un test, un score Lighthouse ou une métrique non exécuté ou non observé.
- Un test échoue pour la bonne raison : vérifier qu'il échoue avant le correctif.
- Ne jamais désactiver un test ou une règle de lint pour « faire passer » sans justification.

## Gestion des exceptions
- **Livraison complète (pipeline CI/CD, déploiement, retour arrière) :** s'appuyer sur `developer-nodejs-front-delivery` ; cette skill ne couvre que les tests, la qualité et le build.
- **Environnement sans navigateur :** fournir les tests `Playwright` et préciser la commande à lancer en local ou en CI.
- **Test instable :** identifier la cause (temps, ordre, réseau) plutôt que d'ajouter des relances.
- **Régression de performance sans mesure :** demander ou produire d'abord une mesure de référence.

## Exemples pratiques
- `/front-qa-release Écris les tests Testing Library et un parcours Playwright pour le formulaire de connexion.`
- `Le LCP de la page d'accueil est à 4 s : diagnostique et propose des correctifs.`
- `Prépare le pipeline CI : tsc, lint, tests, build et audit des dépendances.`
