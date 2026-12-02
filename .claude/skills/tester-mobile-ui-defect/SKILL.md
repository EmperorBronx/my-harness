---
name: auditing-mobile-app-ui-flaws
description: Audits mobile application interfaces to identify, prioritize, and fix UI flaws across layout, touch ergonomics, visual hierarchy, typography/readability, navigation, state handling, consistency, and accessibility. Use when reviewing mobile screens, UI code, design specs, or user descriptions of interface friction on phones.
---

# Auditing Mobile App UI Flaws

## Objectif principal
Détecter, qualifier, prioriser et corriger méthodiquement les défauts d'interface utilisateur (UI) d'une application mobile afin d'améliorer la clarté, l'ergonomie tactile, la cohérence et l'accessibilité, avec un diagnostic actionnable dès le premier échange.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'auditer, analyser ou diagnostiquer les défauts UI, problèmes d'affichage ou frictions visuelles d'un écran ou d'un parcours d'application mobile.
- De repérer ce qui « cloche » visuellement ou ergonomiquement sur une interface mobile (surcharge visuelle, texte illisible ou tronqué, boutons mal placés ou trop petits, chevauchement, états manquants, incohérence).
- De proposer des corrections concrètes à des défauts UI identifiés sur une maquette, une description d'écran ou du code UI mobile.
- D'utiliser `/audit-mobile-ui` ou de demander « analyse les défauts UI de mon app mobile / audite l'UI mobile... ».

## Données d'entrée
- **Obligatoire :** L'écran, le parcours, le code UI ou la description détaillée de l'interface mobile à analyser (et/ou les symptômes/défauts constatés).
- **Optionnel (à utiliser directement si fourni) :** Plateforme ou framework cible (iOS/SwiftUI, Android, cross-platform), contexte d'usage (mobilité rapide, saisie, consultation longue), charte ou règles d'accessibilité spécifiques.

## Instructions de fonctionnement
- **Grille d'inspection systématique des défauts UI mobiles :**
  - *Ergonomie tactile & zones d'interaction :* cibles tactiles trop petites ou trop proches, actions primaires difficiles d'accès, gestes ambigus ou conflit avec le défilement/bords d'écran.
  - *Mise en page, espacements & bords d'écran :* surcharge d'éléments, densités mal calibrées, débordement/troncature de texte, non-respect des zones sûres (*safe areas*) ou adaptations d'orientation.
  - *Hiérarchie visuelle & typographie :* absence de point focal clair, concurrence visuelle entre actions secondaires et CTA principal, tailles/poids de police peu lisibles ou rigides face à l'agrandissement du texte.
  - *Cohérence & composants :* styles hétérogènes pour des contrôles équivalents, libellés ambigus, icônes sans repère clair.
  - *États & feedback UI :* absence ou confusion des états de chargement, vide, erreur, désactivé ou sélectionné, et manque de retour visuel après une action.
  - *Accessibilité :* contrastes insuffisants, dépendance à la seule couleur pour signaler un état, libellés peu explicites pour les lecteurs d'écran.
- **Priorisation & solutions concrètes :**
  - Classer chaque défaut selon un niveau de sévérité clair (ex. *Critique / Bloquant*, *Majeur*, *Mineur*) en expliquant l'impact utilisateur.
  - Proposer une correction précise et applicable directement pour chaque défaut relevé, sans multiplier les variantes non demandées.
- **Sobriété & clarté :**
  - Aller droit au but : livrer un diagnostic structuré et actionnable sans verbiage inutile ni questions superflues.
- **Graphiques :** `developer-swift-lib-charts` (lisibilité, axes, accessibilité des `Chart`) comme référence pour les défauts d'interface sur graphiques.
- **Widgets :** pour un widget, contrôler chaque taille x état (vide, hors ligne, erreur, non connecté), la police maximale et le mode avion, selon `designer-mobile-widgets`.

## Déroulé
1. **Cerner l'écran et le contexte :** Identifier le rôle de l'écran/composant mobile, les actions clés de l'utilisateur et la plateforme/stack si précisée.
2. **Inspecter les axes UI mobiles :** Passer en revue l'ergonomie tactile, le layout/espacements, la hiérarchie/typographie, la cohérence des composants, les états d'UI et l'accessibilité.
3. **Prioriser les défauts :** Trier les problèmes trouvés par sévérité et impact sur le parcours utilisateur.
4. **Formuler les corrections :** Associer à chaque défaut une recommandation de correction concrète et vérifiable.
5. **Conclure brièvement :** Indiquer les points de contrôle visuel à vérifier sur appareil/simulateur et les hypothèses prises, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Synthèse du diagnostic UI** : aperçu global de la santé de l'interface et répartition des défauts par sévérité.
2. **Défauts UI identifiés & corrections** : liste structurée par défaut (axe UI, sévérité, impact utilisateur, correction recommandée).
3. **Plan d'action priorisé** : ordre d'application des corrections les plus rentables pour l'expérience mobile (3 à 5 puces maximum).
4. **Hypothèses & vérifications** : uniquement si des éléments manquaient dans la description/le code ou si une vérification visuelle sur écran/simulateur est nécessaire.

## Règles de qualité
- Employer une terminologie UI/UX mobile claire et cohérente (cible tactile, hiérarchie visuelle, contraste, *safe area*, état vide/erreur, cohérence des composants).
- Relier chaque défaut à un impact concret sur l'utilisateur mobile et à une correction précise.
- Ne jamais inventer de détails visuels absents de la description, du contexte ou du code fourni comme s'ils avaient été observés directement.

## Gestion des exceptions
- **Description ou extrait UI partiel/incomplet :** Analyser les défauts certains à partir des informations fournies, signaler les zones non visibles/non précisées dans **Hypothèses & vérifications**, et livrer un diagnostic utile plutôt que de bloquer.
- **Interface déjà soignée ou sans défaut majeur évident :** Le dire clairement, signaler d'éventuels raffinements mineurs (lisibilité, états limites, accessibilité) et expliquer pourquoi la structure reste saine.
- **Problème lié au code ou au layout dynamique non visible statiquement :** Expliquer la cause probable du défaut et préciser ce qu'il faut contrôler en exécution sur simulateur ou appareil mobile.

## Exemples pratiques
- `/audit-mobile-ui Analyse cet écran de checkout mobile où le prix, le code promo, trois boutons d'action et les mentions légales s'empilent sans hiérarchie claire.`
- `Identifie les défauts UI de cet écran de profil mobile : texte gris clair sur fond blanc, icônes sans texte, bouton principal tout en haut et aucun état vide pour l'historique.`
- `Audite cette vue de liste d'articles mobiles où les titres se coupent sur une ligne et où deux boutons secondaires ont le même style que l'action principale.`
