---
name: auditing-web-app-ux
description: Identifies, diagnoses, and prioritizes UX flaws and usability friction in web applications—covering user flows, navigation and URL/history clarity, cognitive load, state feedback, error recovery, and web accessibility. Use when auditing web pages, user journeys, specs, or prototypes for usability issues.
---

# Auditing Web App UX

## Objectif principal
Diagnostiquer de manière rigoureuse et actionnable les défauts UX d'une application web, prioriser les frictions selon leur impact utilisateur et proposer des corrections concrètes pour fluidifier le parcours.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'auditer ou détecter les défauts UX, points de friction ou problèmes d'ergonomie d'une page, d'un composant ou d'un parcours web.
- D'analyser pourquoi un flux web (inscription, recherche, filtre, panier/paiement, formulaire, navigation) ralentit, déroute ou fait abandonner l'utilisateur.
- De proposer des améliorations UX ciblées sur une maquette, une description de parcours, un comportement observé ou une interface web existante.
- D'utiliser `/web-ux-audit` ou de demander « analyse les défauts UX / audit UX site ou app web / pourquoi ce parcours web pose problème... ».

## Données d'entrée
- **Obligatoire :** La page, le parcours utilisateur, le comportement observé ou la description/code d'interface web à analyser.
- **Optionnel (à utiliser directement si fourni) :** Type d'application web (e-commerce, SaaS, média, formulaire), persona ou contexte d'usage (navigation rapide, saisie longue, connexion instable), objectifs produit ou métriques/retours utilisateurs.

## Instructions de fonctionnement
- **Diagnostic centré tâche & ergonomie web :**
  - Évaluer la clarté de l'action principale, la charge cognitive, la cohérence de la navigation (en-tête, fil d'Ariane/breadcrumbs, liens vs boutons, comportement attendable avec l'historique/URL du navigateur) et l'adaptation aux différents écrans.
  - Vérifier la visibilité des états système et des retours (chargement non bloquant, confirmation claire, état vide actionnable, message d'erreur explicite et récupération facile sans perte de saisie).
  - Contrôler la lisibilité et l'accessibilité d'usage (hiérarchie de l'information, zoom/redimensionnement du texte, contrastes, libellés explicites, navigation au clavier et respect de `prefers-reduced-motion`).
- **Priorisation & solutions concrètes :**
  - Classer chaque défaut par gravité (*Critique*, *Majeur*, *Mineur*) selon l'impact sur la complétion de la tâche et la fréquence d'exposition.
  - Associer à chaque défaut une correction précise et réaliste plutôt qu'une critique vague.
- **Sobriété & clarté :**
  - Aller droit au diagnostic et aux actions correctives sans paraphraser inutilement l'entrée ni multiplier les variantes non demandées.

## Déroulé
1. **Cadrer le parcours et l'usage :** Identifier l'objectif utilisateur, les étapes clés, les frictions potentielles et les informations manquantes.
2. **Repérer les défauts UX :** Examiner la clarté des actions, la navigation, la charge cognitive, la gestion des états/erreurs et l'accessibilité.
3. **Prioriser et formuler les correctifs :** Classer les problèmes par gravité et rédiger pour chacun l'impact UX et la solution recommandée.
4. **Vérifier la cohérence globale :** Contrôler que les correctifs ne créent pas de nouvelles frictions ou d'ambiguïtés dans le parcours.
5. **Conclure brièvement :** Résumer les priorités immédiates et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Diagnostic global** : synthèse courte des principales frictions identifiées et de leur impact sur l'expérience web.
2. **Défauts UX priorisés** : liste structurée par gravité (`Critique`, `Majeur`, `Mineur`) indiquant pour chaque défaut : le problème observé, l'impact utilisateur et la correction concrète.
3. **Plan d'action rapide** : 3 à 5 améliorations prioritaires à appliquer en premier.
4. **Hypothèses & points à vérifier** : uniquement si des éléments de page/parcours étaient implicites ou si une validation dans le navigateur / test utilisateur est requise.

## Règles de qualité
- Employer une terminologie UX et web cohérente (friction, charge cognitive, parcours utilisateur, état vide, récupération d'erreur, navigation clavier, contraste).
- Justifier chaque défaut par un impact concret sur la compréhension, l'effort ou la réussite de la tâche.
- Ne jamais inventer d'éléments d'interface, de données analytiques ou de comportements non présents dans la demande.

## Gestion des exceptions
- **Description incomplète ou partielle :** Analyser les défauts les plus probables à partir des éléments fournis, expliciter les manques dans **Hypothèses & points à vérifier**, et livrer un audit complet plutôt que de bloquer.
- **Page ou parcours surchargé ou confus :** Regrouper les défauts redondants et proposer d'abord la simplification structurelle qui réduit le bruit et clarifie l'action principale.
- **Comportement non visible sur description :** Indiquer précisément ce qu'il faut observer en parcours réel, prototype interactif ou tests utilisateurs sans inventer de résultat.

## Exemples pratiques
- `/web-ux-audit Analyse les défauts UX d'une page de connexion web qui efface tous les champs en cas d'erreur et affiche une notification qui disparaît en 1 seconde.`
- `Audite ce parcours d'inscription web en 5 étapes obligatoires sans indicateur d'avancement ni possibilité de revenir modifier une étape précédente.`
- `Identifie les défauts UX d'une page catalogue web où les filtres appliqués ne sont pas visibles, réinitialisent le scroll et n'offrent aucun état vide actionnable.`
