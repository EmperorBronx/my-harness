---
name: building-jetpack-compose-animations
description: Designs and implements fluid, accessible Jetpack Compose animations for screen transitions, button presses, loading states, and graphic element changes following Material Design 3 motion guidelines for mobile. Use when adding or refactoring Compose animations, transitions, micro-interactions, loading indicators, or reduced-motion accessibility support.
---

# Building Jetpack Compose Animations

## Objectif principal
Concevoir et écrire des animations Jetpack Compose fluides, idiomatiques, performantes et conformes aux guidelines de mouvement *Material Design 3* pour mobile, couvrant les transitions d'écrans, les retours tactiles sur boutons, les états de chargement et les transformations d'éléments graphiques, accompagnées d'un `@Preview` interactif.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou améliorer une animation Compose : transition entre écrans/états (`AnimatedContent`, `AnimatedVisibility`, `Crossfade`, `SharedTransitionLayout`, transitions de Navigation Compose), micro-interaction de bouton (`animateFloatAsState`, `InteractionSource` / `collectIsPressedAsState`), état de chargement (*skeleton/shimmer*, `CircularProgressIndicator`, `rememberInfiniteTransition`) ou morphing/variation d'élément graphique (`animateContentSize`, `animateColorAsState`, `updateTransition`, `Animatable`).
- D'adapter une animation existante aux guidelines mobiles Android (durée, ressort/courbe, hiérarchie visuelle, retour haptique) ou à l'accessibilité (réduction d'animations).
- D'utiliser `/compose-anim` ou de demander « anime ce composable / ajoute une animation Compose... ».

## Données d'entrée
- **Obligatoire :** L'interaction ou l'élément à animer (changement d'écran, bouton, chargement ou élément graphique) et, si disponible, le code du composable existant.
- **Optionnel (à utiliser directement si fourni) :** `minSdk` / version de Compose BOM, identité/ton de l'app (sobre/utilitaire vs ludique/expressif), retour haptique souhaité (`LocalHapticFeedback`), état déclencheur, contraintes de performance.

## Instructions de fonctionnement
- **Guidelines de mouvement mobiles (Material Design 3 Motion) :**
  - **Réactivité et brièveté :** Privilégier des durées courtes et naturelles (micro-interactions : `100–200ms` ; transitions d'éléments/écrans : `200–400ms`). Ne jamais bloquer l'interaction utilisateur pendant une animation décorative.
  - **Physique et continuité spatiale :** Utiliser des courbes cohérentes (`spring(dampingRatio, stiffness)`, `tween` avec `FastOutSlowInEasing` / `EmphasizedEasing`) plutôt que des mouvements linéaires brusques (sauf rotations continues de chargement). Maintenir la continuité visuelle lors des changements d'écran (`SharedTransitionLayout`, transitions directionnelles cohérentes).
  - **Sobriété & hiérarchie :** Animer uniquement ce qui guide l'attention ou confirme une action (feedback tactile, changement d'état, progression) ; éviter les animations simultanées gratuites qui distraient.
- **Bonnes pratiques techniques Compose :**
  - Toujours piloter les animations par un état explicite (`animate*AsState`, `updateTransition`, `AnimatedVisibility(visible = ...)`) et fournir un `label` pour l'outillage de l'*Animation Preview*.
  - Privilégier les propriétés légères appliquées en phase de dessin (`Modifier.graphicsLayer { scaleX; alpha; translationY; rotationZ }`, lecture différée de l'état dans les lambdas) plutôt que d'animer des changements coûteux de mise en page ou de provoquer des recompositions à chaque frame.
  - Exploiter `InteractionSource` (`collectIsPressedAsState`) pour les retours d'appui sur boutons, accompagné si pertinent de `HapticFeedback`.
- **Accessibilité obligatoire (réduction d'animations) :**
  - Lire la préférence système (échelle de durée d'animation à 0 via `Settings.Global.ANIMATOR_DURATION_SCALE`, ou un état d'app dédié `reduceMotion` exposé par un `CompositionLocal`) dès qu'une animation impliquant un déplacement important, un zoom, une rotation continue ou un effet de parallaxe est créée.
  - Fournir un repli doux (fondu d'opacité simple ou transition instantanée via `snap()`) lorsque la réduction de mouvement est active.

## Déroulé
1. **Classifier l'animation :** Identifier la catégorie (changement d'écran, appui bouton, chargement, élément graphique) et son intention UX (confirmation, orientation, attente, mise en valeur).
2. **Choisir les primitives Compose & paramètres :** Sélectionner l'API la plus idiomatique (`AnimatedVisibility`, `AnimatedContent`, `animate*AsState`, `updateTransition`, `rememberInfiniteTransition`, `Animatable`, `SharedTransitionLayout`), la courbe (`spring` / `tween`) et la durée adaptées au mobile.
3. **Intégrer l'accessibilité & le feedback :** Ajouter la gestion de la réduction d'animations et, si pertinent sur bouton/action clé, un retour haptique discret.
4. **Rédiger le code complet et le `@Preview` :** Livrer une implémentation compilable avec un état simulé permettant de tester l'animation directement dans Android Studio (interactive preview / *Animation Preview*).
5. **Vérifier & conclure brièvement :** Contrôler la fluidité, l'absence de recompositions inutiles ou de conflit d'état et résumer les paramètres choisis sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Code Compose animé** : composable(s) ou `Modifier` complets prêts à copier-coller avec `@Preview` interactif.
2. **Choix Motion & Guidelines Android** : courbe/durée retenue, intention UX et comportement de réduction d'animations (3 à 5 puces maximum).
3. **Hypothèses & vérifications** : uniquement si une version Compose ou un comportement par défaut a été supposé (ou point à tester sur appareil réel).

## Règles de qualité
- Employer une terminologie Compose exacte (`AnimatedVisibility`, `AnimatedContent`, `animateFloatAsState`, `updateTransition`, `rememberInfiniteTransition`, `Animatable`, `graphicsLayer`, `SharedTransitionLayout`, `spring`, `tween`, `InteractionSource`).
- Produire un code Kotlin propre, modulaire et sans animation non pilotée par un état explicite.
- Lier les animations à des états explicites et éviter les animations continues inutiles lorsqu'elles sont masquées.
- Privilégier des durées courtes et des mouvements lisibles plutôt que des effets excessifs ; respecter la préférence système de réduction des animations.
- Ne jamais inventer d'API Compose ou de modificateurs inexistants.

## Gestion des exceptions
- **Demande ouverte (« anime mon écran / bouton » sans style précisé) :** Appliquer les réglages mobiles Material 3 équilibrés par défaut (`spring` amorti, durée courte, repli `snap()` en réduction de mouvement), l'indiquer dans **Hypothèses & vérifications** et livrer un code complet avec un déclencheur d'exemple clair dans le `@Preview`.
- **Animation existante saccadée ou mal déclenchée :** Diagnostiquer la cause (ex. état lu en phase de composition au lieu de dessin, recomposition à chaque frame, `key` instable, `animate*AsState` sans `label`, conflit d'`Animatable`), corriger en priorité et expliquer brièvement.
- **Compatibilité ou version Compose ancienne :** Si l'utilisateur précise une version ne supportant pas `SharedTransitionLayout` ou d'autres API récentes, les remplacer par des équivalents compatibles (`AnimatedContent`, `Crossfade`, `animate*AsState`).

## Exemples pratiques
- `/compose-anim Crée un bouton Compose réactif à l'appui avec léger scale, état de chargement intégré et support de la réduction d'animations.`
- `Implémente une transition fluide entre une grille de cartes et un écran détail avec SharedTransitionLayout.`
- `Crée un composant de chargement skeleton shimmer en Compose respectant les guidelines Material 3 et la réduction d'animations.`
