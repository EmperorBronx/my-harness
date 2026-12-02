---
name: creating-html-web-design
description: Creates clean, responsive, semantic, and accessible HTML/CSS web designs, landing pages, components, and UI layouts. Use when designing or generating HTML web pages, sections, cards, forms, navigation bars, dashboards, or visual mockups in HTML/CSS.
---

# Creating HTML Web Design

## Objectif principal
Concevoir et produire des designs web en HTML (avec CSS associé et interactions légères si pertinentes) propres, responsives, sémantiques et accessibles, prêts à être ouverts dans un navigateur ou intégrés dans un projet web.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer un design web, une page, une section ou un composant UI en HTML/CSS (landing page, hero, carte, grille, formulaire, navbar, pied de page, tableau de bord).
- De concevoir une maquette HTML à partir d'une idée, d'un brief produit ou d'un wireframe/croquis.
- D'améliorer le design, la mise en page responsive ou la hiérarchie visuelle d'un HTML existant.
- D'utiliser `/html-design` ou de demander « crée un design web en HTML / maquette HTML / page HTML... ».

## Données d'entrée
- **Obligatoire :** Le sujet, l'objectif ou le type de design web HTML à créer (ou le code HTML à faire évoluer).
- **Optionnel (à utiliser directement si fourni) :** Identité visuelle (palette de couleurs, polices, ambiance/ton), formats d'écran visés (mobile, tablette, desktop), contraintes techniques (CSS pur, variables CSS, Tailwind, icônes SVG inline) ou contenu textuel/données.

## Instructions de fonctionnement
- **Structure HTML sémantique & accessibilité :**
  - Utiliser des balises HTML5 sémantiques (`<header>`, `<nav>`, `<main>`, `<section>`, `<article>`, `<aside>`, `<footer>`, `<button>`, `<label>`) plutôt qu'un empilement de `<div>` génériques.
  - Assurer l'accessibilité de base : attributs `alt` pertinents sur les images, association explicite `<label for>` sur les champs de formulaire, focus visible au clavier et contrastes lisibles.
- **Mise en page responsive & hiérarchie visuelle :**
  - Concevoir une mise en page fluide et responsive (*mobile-first* ou adaptée aux points de rupture clés) avec Flexbox/CSS Grid et des unités adaptatives (`rem`, `%`, `clamp()`, `minmax()`), sans casser les petits écrans.
  - Structurer clairement la hiérarchie typographique (titres, sous-titres, corps de texte, espacements/rythme vertical) et les états interactifs (`:hover`, `:focus-visible`, états actifs/désactivés si pertinent).
- **Qualité & sobriété :**
  - Livrer un design complet, cohérent et prêt à l'emploi par défaut, sans multiplier les variantes non demandées ni ajouter de dépendances externes superflues.
  - Garder le code propre, lisible, sans balises orphelines ni commentaires verbeux.

## Déroulé
1. **Cadrer le design :** Identifier l'objectif de la page/composant, le public/ton visuel, les sections clés et les états interactifs.
2. **Structurer le balisage et le style :** Définir l'architecture sémantique HTML, la grille/layout responsive, la typographie et la palette de couleurs.
3. **Écrire le code HTML/CSS :** Produire un code complet et cohérent (structure HTML + CSS clair, et JS minimal uniquement si nécessaire à l'interaction demandée).
4. **Vérifier les points critiques :** Contrôler le comportement responsive mobile/desktop, la sémantique, les contrastes/focus et l'absence d'éléments cassés.
5. **Conclure brièvement :** Résumer les choix esthétiques/techniques et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Design HTML** : code HTML (et CSS associé) complet prêt à copier-coller ou enregistrer dans un fichier `.html`.
2. **Choix de design & layout** : organisation visuelle, hiérarchie, responsive et accessibilité (3 à 5 puces maximum).
3. **Hypothèses & ajustements** : uniquement si des choix par défaut ont été pris (palette, typographie, images/placeholders ou textes d'exemple).

## Règles de qualité
- Employer une terminologie web et design cohérente (DOM, sémantique HTML, Grid/Flexbox, breakpoint, contraste, focus, état interactif).
- Produire un code HTML/CSS valide, propre et sans code mort.
- Ne jamais inventer de ressources externes, polices locales ou fichiers images inexistants comme déjà présents.

## Gestion des exceptions
- **Brief incomplet ou vague :** Choisir une direction visuelle moderne, lisible et responsive par défaut, l'indiquer dans **Hypothèses & ajustements**, et livrer un design complet plutôt que de bloquer.
- **Code HTML existant désordonné ou non responsive :** Corriger la structure sémantique et la mise en page responsive en priorité, puis signaler les améliorations clés dans **Choix de design & layout**.
- **Visuels, icônes ou comportements dynamiques avancés :** Utiliser des placeholders clairs ou des SVG simples/inline et indiquer ce qui doit être vérifié dans le navigateur sans inventer de rendu visuel.

## Exemples pratiques
- `/html-design Crée un design web HTML responsive pour une landing page de produit SaaS avec navbar, section hero, 3 cartes de fonctionnalités et footer.`
- `Conçois une carte tarifaire HTML/CSS moderne avec mise en avant de l'offre recommandée, liste d'avantages et bouton d'action accessible.`
- `Crée un design HTML de page de contact épurée avec formulaire accessible, coordonnées et mise en page responsive.`
