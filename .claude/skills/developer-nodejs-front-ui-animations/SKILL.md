---
name: building-web-animations
description: Designs and implements fluid, performant and accessible web animations—CSS transitions and keyframes, the Web Animations API, View Transitions, Motion (Framer Motion) for React—with compositor-friendly properties, sensible durations and easing, and prefers-reduced-motion support. Use when adding or refactoring web transitions, micro-interactions, loading states or page transitions, or fixing janky animations.
---

# Building Web Animations

## Objectif principal
Ajouter des animations web qui clarifient l'interface, restent fluides (60 fps) et respectent les utilisateurs sensibles au mouvement, avec l'outil le plus simple qui convient.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'animer un composant, une transition de page, l'ouverture d'une modale, un chargement ou un retour visuel d'interaction.
- De corriger une animation saccadée ou coûteuse (layout thrashing, repaint).
- De prendre en charge `prefers-reduced-motion`.
- D'utiliser `/front-anim` ou de demander « anime ce composant / ajoute une transition... ».

## Données d'entrée
- **Obligatoire :** L'élément ou l'interaction à animer, et son intention (feedback, hiérarchie, continuité).
- **Optionnel (à utiliser directement si fourni) :** Framework, bibliothèque d'animation déjà présente (`Motion`, `GSAP`), contraintes de performance, charte de mouvement.

## Instructions de fonctionnement
- **Choix de l'outil :** CSS (`transition`, `@keyframes`) par défaut ; Web Animations API ou `View Transitions` pour l'orchestration native ; `Motion` seulement pour les animations pilotées par l'état React (layout, présence/sortie, gestes).
- **Performance :**
  - Animer uniquement `transform` et `opacity` (compositeur) ; éviter `width`, `height`, `top`, `left`, `box-shadow` animés.
  - `will-change` ponctuel et retiré après usage ; pas d'animation continue hors écran.
- **Mouvement :**
  - Durées courtes (150–300 ms pour les micro-interactions, jusqu'à 500 ms pour les transitions de page), courbes d'accélération à la sortie (`ease-out`) pour les entrées, cohérence dans toute l'application.
  - Une animation doit avoir un but fonctionnel ; pas de décoration gratuite.
- **Accessibilité :** `@media (prefers-reduced-motion: reduce)` : remplacer le mouvement par un fondu ou supprimer l'animation ; ne jamais faire dépendre une information de l'animation seule ; éviter les clignotements (plus de 3 par seconde).

## Déroulé
1. **Cerner l'intention :** pourquoi animer, quelle propriété change.
2. **Choisir l'outil et les propriétés :** CSS d'abord, compositeur uniquement.
3. **Écrire l'animation :** durée, courbe, états de départ/fin, annulation/interruption.
4. **Ajouter la réduction de mouvement.**
5. **Vérifier :** fluidité (panneau Performance), absence de décalage de mise en page.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Intention & choix technique** : outil, propriétés animées, durée et courbe.
2. **Code** : CSS/JS/composant complet, y compris le repli `prefers-reduced-motion`.
3. **Vérifications** : points à contrôler dans le navigateur (3 à 5 puces).

## Règles de qualité
- Ne jamais animer des propriétés déclenchant le layout sans justification ; ne jamais ignorer `prefers-reduced-motion`.
- Ne jamais inventer d'API de bibliothèque ; ne pas affirmer qu'une animation est fluide sans l'avoir mesurée.

## Gestion des exceptions
- **Animation de sortie d'un élément démonté :** utiliser la présence (`AnimatePresence`) ou garder l'élément jusqu'à `transitionend`.
- **Navigateur ne prenant pas en charge `View Transitions` :** prévoir un repli sans animation.
- **Jank observé :** diagnostiquer avec le profileur avant de modifier ; signaler la cause probable.

## Exemples pratiques
- `/front-anim Anime l'ouverture d'une modale avec fondu et léger zoom, et sans mouvement si prefers-reduced-motion.`
- `Cette liste saccade quand j'anime sa hauteur, corrige-la.`
- `Ajoute une transition de page avec View Transitions et un repli.`
