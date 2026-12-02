---
name: building-web-frontend-ui
description: Generates clean, modular, accessible web UI components, pages, forms, routing and state logic with React and TypeScript (adaptable to Vue or Svelte conventions) on a Node.js toolchain. Use when building, refactoring, debugging or reviewing front-end components, pages, forms, navigation or client-side state.
---

# Building Web Front-End UI

## Objectif principal
Produire des composants et pages web propres, modulaires, accessibles et typés (React + TypeScript par défaut), avec une gestion d'état, de formulaires et de navigation prête à être intégrée dans un projet Node.js.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer, refactoriser, corriger ou auditer un composant, une page, un formulaire, une liste, une modale ou une navigation côté client.
- De gérer l'état d'interface, le routage, la validation de formulaires ou les états de chargement/erreur/vide.
- D'utiliser `/front-ui` ou de demander « crée un composant React / une page web / un formulaire... ».

## Données d'entrée
- **Obligatoire :** L'écran, le composant ou le code existant à créer, corriger ou faire évoluer.
- **Optionnel (à utiliser directement si fourni) :** Framework et version, bibliothèque de composants ou CSS (Tailwind, CSS Modules), design ou maquette, API consommée, conventions du projet.

## Instructions de fonctionnement
- **Composants :**
  - Composants petits et à responsabilité unique ; props typées explicitement ; séparer présentation et logique (hooks personnalisés).
  - Préférer l'état dérivé à l'état dupliqué ; effets de bord uniquement quand ils sont nécessaires, avec nettoyage.
- **Accessibilité :**
  - HTML sémantique d'abord (`button`, `a`, `label`, `nav`, `main`), ARIA seulement en complément, focus visible et gestion du focus dans les modales, navigation au clavier, contraste suffisant.
- **États et robustesse :**
  - Gérer systématiquement chargement, erreur, vide et succès ; ne jamais supposer qu'une donnée est présente.
  - Valider les formulaires côté client (messages explicites liés aux champs) sans remplacer la validation serveur.
- **Sécurité :** ne jamais injecter de HTML non assaini (`dangerouslySetInnerHTML`), ne pas stocker de secret ni de jeton sensible dans le code client.
- **Clarté :** fournir une implémentation principale complète, sans variantes non demandées.

## Déroulé
1. **Analyser le besoin :** données affichées, interactions, états, contraintes d'accessibilité.
2. **Découper :** composants, hooks, types, routes.
3. **Écrire le code :** TypeScript strict, composants accessibles, états gérés.
4. **Vérifier :** accessibilité clavier/lecteur d'écran, états limites, absence de re-rendus inutiles évidents.
5. **Conclure :** résumer l'intégration et les hypothèses.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Découpage** : composants, hooks, routes et organisation des fichiers.
2. **Code** : blocs complets prêts à intégrer (composants, types, hooks).
3. **Points d'intégration** : dépendances, styles, routes ou variables à brancher (3 à 5 puces).
4. **Hypothèses** : uniquement si des choix par défaut ont été pris.

## Règles de qualité
- Aucun texte affiché à l'utilisateur en dur dans les composants (libellés, placeholders, messages d'erreur, `alt`, `aria-label`) : les mettre dans des fichiers de traduction à part (un fichier par langue, ex. `locales/fr.json`) et les lire par clé via la bibliothèque i18n du projet ; s'il n'y en a pas, en proposer une et le signaler. Exceptions : identifiants techniques, clés, journaux.
- Terminologie cohérente (composant, prop, hook, état, rendu, route).
- Pas de code mort, pas de `any` injustifié, pas de dépendance inventée.
- Un composant interactif doit être utilisable au clavier et exposer un nom accessible.

## Gestion des exceptions
- **Demande vague :** choisir une convention standard (React + TypeScript + composants fonctionnels), l'indiquer dans **Hypothèses**, livrer un résultat complet.
- **Code existant erroné :** corriger d'abord ce qui bloque ou pose un risque (XSS, accessibilité bloquante), puis signaler les corrections.
- **Rendu ou comportement non vérifiable ici :** préciser ce qui doit être contrôlé dans le navigateur, sans inventer de résultat.

## Exemples pratiques
- `/front-ui Crée un formulaire de connexion React accessible avec validation, états d'erreur et bouton désactivé pendant l'envoi.`
- `Refactorise ce composant de 400 lignes en composants et hooks testables.`
- `Ajoute une liste paginée avec états chargement, vide et erreur, navigable au clavier.`
