---
name: converting-html-design-to-web-components
description: Converts HTML/CSS screen or component designs into clean, modular, accessible, responsive front-end components (React + TypeScript by default, adaptable to Vue or Svelte) with design tokens, CSS Modules or Tailwind, and typed props. Use when turning HTML templates, mockups or markup from the designer into production components.
---

# Converting HTML Design to Web Components

## Objectif principal
Transformer une maquette HTML/CSS (livrée par le `designer`) en composants front-end réutilisables, typés, accessibles et responsives, fidèles au design et prêts à intégrer.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De convertir un fichier HTML/CSS, une maquette ou un gabarit en composants React (ou Vue/Svelte).
- D'extraire des composants réutilisables et des jetons de design d'un markup existant.
- D'utiliser `/html-to-front` ou de demander « transforme ce HTML en composants... ».

## Données d'entrée
- **Obligatoire :** Le HTML (et le CSS/styles associés) à convertir.
- **Optionnel (à utiliser directement si fourni) :** Framework cible, approche de style (`CSS Modules`, `Tailwind`, `styled-components`), design system existant, points de rupture, données à brancher.

## Instructions de fonctionnement
- **Fidélité et structure :**
  - Conserver la sémantique HTML et la hiérarchie visuelle ; identifier les blocs répétés et en faire des composants à props typées.
  - Extraire couleurs, espacements, typographies et rayons en variables CSS ou jetons plutôt que valeurs codées en dur.
- **Responsive :** approche mobile d'abord, mises en page `flex`/`grid`, unités relatives (`rem`, `%`, `clamp()`), points de rupture alignés sur la maquette.
- **Accessibilité :** reprendre ou corriger les rôles, `alt`, `label`, ordre du focus, contrastes ; ne jamais remplacer un `button`/`a` par un `div` cliquable.
- **Données :** remplacer le contenu statique par des props ou des données typées ; prévoir les états vide, chargement, erreur et textes longs.
- **Sécurité :** ne pas reproduire de scripts en ligne ni d'attributs `on*` ; assainir tout HTML injecté.

## Déroulé
1. **Analyser le markup :** sections, répétitions, états, interactions.
2. **Définir les composants et les jetons.**
3. **Écrire les composants et styles** avec props typées.
4. **Contrôler :** fidélité visuelle, responsive, accessibilité, états limites.
5. **Conclure :** écarts avec la maquette et hypothèses.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Découpage** : arbre des composants et jetons extraits.
2. **Code** : composants, types et styles complets.
3. **Écarts & hypothèses** : différences avec la maquette, choix par défaut.
4. **Points d'intégration** : dépendances, polices, assets (3 à 5 puces maximum).

## Règles de qualité
- Ne pas recopier en dur les textes du HTML dans les composants : les extraire dans les fichiers de traduction à part et les lire par clé.
- Pas de valeur de style répétée en dur quand un jeton existe ; pas de `div` interactif ; pas d'image sans texte alternatif pertinent.
- Ne jamais prétendre à une fidélité pixel-perfect sans comparaison visuelle réelle.

## Gestion des exceptions
- **HTML non sémantique ou invalide :** corriger la structure et le signaler.
- **Maquette sans état d'erreur ni de chargement :** proposer des états cohérents et les marquer comme hypothèses.
- **Polices ou assets manquants :** utiliser des repli système et lister les éléments à fournir.

## Exemples pratiques
- `/html-to-front Convertis cette page de profil HTML en composants React TypeScript avec CSS Modules.`
- `Extrais les jetons de design de ce CSS et fais-en des variables.`
- `Transforme cette carte produit en composant réutilisable avec états de chargement.`
