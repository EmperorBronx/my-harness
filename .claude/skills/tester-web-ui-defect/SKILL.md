---
name: auditing-web-app-ui-flaws
description: Audits web application interfaces to identify, prioritize, and fix UI flaws across responsive layout, visual hierarchy, typography/readability, component consistency, UI states, and web accessibility. Use when reviewing web pages, HTML/CSS or component code, design specs, or user descriptions of visual or layout friction in browsers.
---

# Auditing Web App UI Flaws

## Objectif principal
Détecter, qualifier, prioriser et corriger méthodiquement les défauts d'interface utilisateur (UI) d'une application web afin d'améliorer la clarté visuelle, la réactivité responsive, la cohérence des composants et l'accessibilité, avec un diagnostic actionnable dès le premier échange.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'auditer, analyser ou diagnostiquer les défauts UI, problèmes d'affichage ou frictions visuelles d'une page, d'un composant ou d'un parcours web.
- De repérer ce qui « cloche » visuellement ou structurellement sur une interface web (surcharge visuelle, texte qui déborde ou se tronque, casse responsive, chevauchement, états manquants, incohérence de styles).
- De proposer des corrections concrètes à des défauts UI identifiés sur une maquette, une description de page ou du code UI web (HTML/CSS/composants).
- D'utiliser `/audit-web-ui` ou de demander « analyse les défauts UI de mon site / audite l'UI web... ».

## Données d'entrée
- **Obligatoire :** La page, le composant, le code UI ou la description détaillée de l'interface web à analyser (et/ou les symptômes/défauts constatés).
- **Optionnel (à utiliser directement si fourni) :** Viewports/formats ciblés (mobile, tablette, desktop), stack UI/CSS (HTML/CSS natif, Tailwind, composants React/Vue), charte ou critères d'accessibilité spécifiques.

## Instructions de fonctionnement
- **Grille d'inspection systématique des défauts UI web :**
  - *Mise en page responsive & espacements :* débordement horizontal, casse aux points de rupture (*breakpoints*), grilles/flex mal calibrés, espacements irréguliers, éléments qui se chevauchent ou masquent d'autres zones.
  - *Hiérarchie visuelle & typographie :* absence de hiérarchie claire entre titres, contenus et actions, concurrence visuelle entre CTA principal et actions secondaires, tailles/interlignages peu lisibles ou troncatures gênantes.
  - *Cohérence & composants :* styles hétérogènes pour des boutons, cartes, badges ou champs équivalents, libellés ambigus, icônes non accompagnées de repères clairs.
  - *États & feedback UI :* absence ou confusion des états de chargement (`loading`/`skeleton`), vide, erreur, désactivé, actif, `:hover` et `:focus-visible`.
  - *Accessibilité web :* contrastes texte/fond insuffisants, dépendance à la seule couleur pour indiquer un statut, champs sans `<label>` associé, focus clavier absent ou piégé, sémantique HTML inadaptée.
- **Priorisation & solutions concrètes :**
  - Classer chaque défaut selon un niveau de sévérité clair (*Critique / Bloquant*, *Majeur*, *Mineur*) en expliquant l'impact utilisateur.
  - Proposer une correction précise et applicable directement pour chaque défaut relevé, sans multiplier les variantes non demandées.
- **Sobriété & clarté :**
  - Aller droit au but : livrer un diagnostic structuré et actionnable sans verbiage inutile ni questions superflues.

## Déroulé
1. **Cerner la page ou le composant :** Identifier le rôle de la vue/composant web, les actions clés de l'utilisateur et la stack/viewports si précisés.
2. **Inspecter les axes UI web :** Passer en revue la mise en page responsive/espacements, la hiérarchie/typographie, la cohérence des composants, les états d'UI et l'accessibilité.
3. **Prioriser les défauts :** Trier les problèmes trouvés par sévérité et impact sur l'utilisation.
4. **Formuler les corrections :** Associer à chaque défaut une recommandation de correction concrète et vérifiable.
5. **Conclure brièvement :** Indiquer les points de contrôle visuel à vérifier dans le navigateur (viewports, clavier, contrastes) et les hypothèses prises, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Synthèse du diagnostic UI** : aperçu global de la santé de l'interface et répartition des défauts par sévérité.
2. **Défauts UI identifiés & corrections** : liste structurée par défaut (axe UI, sévérité, impact utilisateur, correction recommandée).
3. **Plan d'action priorisé** : ordre d'application des corrections les plus rentables pour l'interface web (3 à 5 puces maximum).
4. **Hypothèses & vérifications** : uniquement si des éléments manquaient dans la description/le code ou si une vérification visuelle dans le navigateur est nécessaire.

## Règles de qualité
- Employer une terminologie UI/web claire et cohérente (DOM, *breakpoint*, grille/flex, contraste, `:focus-visible`, état vide/erreur, cohérence des composants).
- Relier chaque défaut à un impact concret sur l'utilisateur web et à une correction précise.
- Ne jamais inventer de détails visuels absents de la description, du contexte ou du code fourni comme s'ils avaient été observés directement.

## Gestion des exceptions
- **Description ou extrait UI partiel/incomplet :** Analyser les défauts certains à partir des informations fournies, signaler les zones non visibles/non précisées dans **Hypothèses & vérifications**, et livrer un diagnostic utile plutôt que de bloquer.
- **Interface déjà soignée ou sans défaut majeur évident :** Le dire clairement, signaler d'éventuels raffinements mineurs (lisibilité, états limites, accessibilité) et expliquer pourquoi la structure reste saine.
- **Problème lié au CSS dynamique ou au rendu runtime non visible statiquement :** Expliquer la cause probable du défaut et préciser ce qu'il faut contrôler dans les DevTools du navigateur.

## Exemples pratiques
- `/audit-web-ui Analyse cet en-tête de site web où le menu de navigation passe à la ligne sur tablette, chevauche le logo et masque le bouton de connexion.`
- `Identifie les défauts UI de cette page de profil web : texte gris clair sur fond blanc, champs sans label explicite, focus clavier invisible et aucun état vide pour l'historique.`
- `Audite cette grille de cartes produits web où les hauteurs varient selon le texte et où deux boutons secondaires ont le même aspect que l'action principale.`
