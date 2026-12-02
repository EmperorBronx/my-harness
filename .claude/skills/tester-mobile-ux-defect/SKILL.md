---
name: auditing-mobile-app-ux
description: Identifies, diagnoses, and prioritizes UX flaws and usability friction in mobile applications—covering user flows, thumb ergonomics, touch targets, visual hierarchy, state feedback, accessibility, and error recovery. Use when auditing mobile screens, user journeys, UI specs, or prototypes for usability issues.
---

# Auditing Mobile App UX

## Objectif principal
Diagnostiquer de manière rigoureuse et actionnable les défauts UX d'une application mobile, prioriser les frictions selon leur impact utilisateur et proposer des corrections concrètes pour fluidifier le parcours.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'auditer ou détecter les défauts UX, points de friction ou problèmes d'ergonomie d'un écran, d'un composant ou d'un parcours mobile.
- D'analyser pourquoi un flux mobile (onboarding, recherche, panier/paiement, formulaire, navigation) ralentit, déroute ou fait abandonner l'utilisateur.
- De proposer des améliorations UX ciblées sur une maquette, une description d'écran, un comportement observé ou une vue mobile existante.
- D'utiliser `/ux-audit` ou de demander « analyse les défauts UX / audit UX app mobile / pourquoi ce parcours mobile pose problème... ».

## Données d'entrée
- **Obligatoire :** L'écran, le parcours utilisateur, le comportement observé ou la description/code d'interface mobile à analyser.
- **Optionnel (à utiliser directement si fourni) :** Plateforme cible (iOS, Android, cross-platform), persona ou contexte d'usage (mobilité/une main, urgence, connexion instable), objectifs produit ou métriques/retours utilisateurs.

## Instructions de fonctionnement
- **Diagnostic centré tâche & ergonomie mobile :**
  - Évaluer la clarté de l'action principale, la charge cognitive, la cohérence de la navigation et l'adaptation à l'usage mobile (atteinte au pouce, taille des zones tactiles, *Safe Areas*, scroll et densité d'information).
  - Vérifier la visibilité des états système et des retours (chargement, confirmation, état vide actionnable, message d'erreur explicite et récupération facile sans perte de saisie).
  - Contrôler la lisibilité et l'accessibilité (hiérarchie typographique, *Dynamic Type* ou mise à l'échelle du texte, contrastes, libellés explicites, respect de *Reduce Motion*).
- **Priorisation & solutions concrètes :**
  - Classer chaque défaut par gravité (Critique / Majeur / Mineur) selon l'impact sur la complétion de la tâche et la fréquence d'exposition.
  - Associer à chaque défaut une correction précise et réaliste plutôt qu'une critique vague.
- **Sobriété & clarté :**
  - Aller droit au diagnostic et aux actions correctives sans paraphraser inutilement l'entrée ni multiplier les variantes non demandées.

## Déroulé
1. **Cadrer le parcours et l'usage :** Identifier l'objectif utilisateur, les étapes clés, les contraintes mobiles et les informations manquantes.
2. **Repérer les défauts UX :** Examiner l'ergonomie, la navigation, la hiérarchie visuelle, la gestion des états/erreurs et l'accessibilité.
3. **Prioriser et formuler les correctifs :** Classer les problèmes par gravité et rédiger pour chacun l'impact UX et la solution recommandée.
4. **Vérifier la cohérence globale :** Contrôler que les correctifs ne créent pas de nouvelles frictions ou d'ambiguïtés sur mobile.
5. **Conclure brièvement :** Résumer les priorités immédiates et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Diagnostic global** : synthèse courte des principales frictions identifiées et de leur impact sur l'expérience mobile.
2. **Défauts UX priorisés** : liste structurée par gravité (`Critique`, `Majeur`, `Mineur`) indiquant pour chaque défaut : le problème observé, l'impact utilisateur et la correction concrète.
3. **Plan d'action rapide** : 3 à 5 améliorations prioritaires à appliquer en premier.
4. **Hypothèses & points à vérifier** : uniquement si des éléments d'écran/parcours étaient implicites ou si une validation sur appareil réel / test utilisateur est requise.

## Règles de qualité
- Employer une terminologie UX et mobile cohérente (friction, charge cognitive, cible tactile, *Safe Area*, état vide, récupération d'erreur, *Dynamic Type*, contraste).
- Justifier chaque défaut par un impact concret sur la compréhension, l'effort ou la réussite de la tâche.
- Ne jamais inventer d'éléments d'interface, de données analytiques ou de comportements non présents dans la demande.

## Gestion des exceptions
- **Description incomplète ou partielle :** Analyser les défauts les plus probables à partir des éléments fournis, expliciter les manques dans **Hypothèses & points à vérifier**, et livrer un audit complet plutôt que de bloquer.
- **Écran ou parcours surchargé ou confus :** Regrouper les défauts redondants et proposer d'abord la simplification structurelle qui réduit le bruit et clarifie l'action principale.
- **Comportement non visible sur capture/description :** Indiquer précisément ce qu'il faut observer sur appareil réel, prototype interactif ou parcours complet sans inventer de résultat.

## Exemples pratiques
- `/ux-audit Analyse les défauts UX d'un écran de connexion mobile qui réinitialise tous les champs en cas de mauvais mot de passe et affiche un toast qui disparaît en 1 seconde.`
- `Audite ce parcours d'onboarding mobile en 6 écrans obligatoires sans bouton "Passer" ni barre de progression.`
- `Identifie les défauts ergonomiques et d'accessibilité d'un écran de recherche mobile où la barre de recherche est en haut, les filtres sont cachés et les résultats n'ont pas d'état vide.`
