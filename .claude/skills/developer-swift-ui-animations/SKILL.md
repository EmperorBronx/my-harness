---
name: building-swiftui-animations
description: Designs and implements fluid, accessible SwiftUI animations for page transitions, button taps, loading states, and graphic element changes following Apple Human Interface Guidelines for mobile motion. Use when adding or refactoring SwiftUI animations, transitions, micro-interactions, loading indicators, or Reduce Motion accessibility support.
---

# Building SwiftUI Animations

## Objectif principal
Concevoir et écrire des animations SwiftUI fluides, idiomatiques, performantes et conformes aux *Human Interface Guidelines* d'Apple (iOS), couvrant les transitions de pages, les retours tactiles sur boutons, les états de chargement et les transformations d'éléments graphiques, accompagnées d'une `#Preview` interactive.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer ou améliorer une animation SwiftUI : transition entre vues/pages (`NavigationStack`, `sheet`, `matchedGeometryEffect`, `.transition()`), micro-interaction de bouton (`ButtonStyle`), état de chargement (*skeleton/shimmer*, `ProgressView`, `PhaseAnimator`) ou morphing/variation d'élément graphique (`contentTransition`, `symbolEffect`, `KeyframeAnimator`).
- D'adapter une animation existante aux guidelines mobiles iOS (durée, ressort/courbe, hiérarchie visuelle, retour haptique) ou à l'accessibilité (`accessibilityReduceMotion`).
- D'utiliser `/swiftui-anim` ou de demander « anime cette vue SwiftUI / ajoute une animation SwiftUI... ».

## Données d'entrée
- **Obligatoire :** L'interaction ou l'élément à animer (changement de page, bouton, chargement ou élément graphique) et, si disponible, le code de la vue SwiftUI existante.
- **Optionnel (à utiliser directement si fourni) :** Version iOS cible (par défaut iOS 17+), identité/ton de l'app (sobre/utilitaire vs ludique/expressif), retour haptique souhaité (`sensoryFeedback`), contraintes de performance.

## Instructions de fonctionnement
- **Guidelines graphiques mobiles (Apple HIG Motion) :**
  - **Réactivité et brièveté :** Privilégier des durées courtes et naturelles (micro-interactions : `0.15s–0.25s` ; transitions d'éléments/pages : `0.25s–0.40s`). Ne jamais bloquer l'interaction utilisateur pendant une animation décorative.
  - **Physique et continuité spatiale :** Utiliser des courbes cohérentes (`.snappy`, `.smooth`, `.bouncy` ou `spring(response:dampingFraction:)`) plutôt que des mouvements linéaires brusques (sauf rotations continues de chargement). Maintenir la continuité visuelle lors des changements de page (`matchedGeometryEffect` ou transitions directionnelles cohérentes).
  - **Sobriété & hiérarchie :** Animer uniquement ce qui guide l'attention ou confirme une action (feedback tactile, changement d'état, progression) ; éviter les animations simultanées gratuites qui distraient.
- **Bonnes pratiques techniques SwiftUI :**
  - Toujours lier `.animation(_:value:)` à une valeur d'état `Equatable` explicite (ne jamais utiliser `.animation(_:)` déprécié sans `value:`) ou piloter les changements via `withAnimation`.
  - Privilégier les transformations performantes (`scaleEffect`, `opacity`, `offset`, `rotationEffect`, `matchedGeometryEffect`, `symbolEffect`, `contentTransition(.numericText())`) plutôt que d'animer des changements coûteux de mise en page en boucle.
  - Exploiter `ButtonStyle` (`configuration.isPressed`) pour les retours d'appui sur boutons, accompagné si pertinent de `.sensoryFeedback(...)`.
- **Accessibilité obligatoire (*Reduce Motion*) :**
  - Lire `@Environment(\.accessibilityReduceMotion) private var reduceMotion` dès qu'une animation impliquant un déplacement important, un zoom, une rotation continue ou un effet de parallaxe est créée.
  - Fournir un repli doux (fondu d'opacité simple ou transition instantanée) lorsque `reduceMotion == true`.

## Déroulé
1. **Classifier l'animation :** Identifier la catégorie (changement de page, clic bouton, chargement, élément graphique) et son intention UX (confirmation, orientation, attente, mise en valeur).
2. **Choisir les primitives SwiftUI & paramètres :** Sélectionner l'API la plus idiomatique (`ButtonStyle`, `.transition`, `matchedGeometryEffect`, `PhaseAnimator`, `KeyframeAnimator`, `symbolEffect`, `contentTransition`), la courbe et la durée adaptées au mobile.
3. **Intégrer l'accessibilité & le feedback :** Ajouter la gestion de `accessibilityReduceMotion` et, si pertinent sur bouton/action clé, un retour haptique discret.
4. **Rédiger le code complet et la `#Preview` :** Livrer une implémentation compilable avec un état simulé permettant de tester l'animation directement dans le Canvas Xcode.
5. **Vérifier & conclure brièvement :** Contrôler la fluidité, l'absence de conflit d'état et résumer les paramètres choisis sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Code SwiftUI animé** : vue(s) ou modificateur(s) complets prêts à copier-coller avec `#Preview` interactive.
2. **Choix Motion & Guidelines iOS** : courbe/durée retenue, intention UX et comportement *Reduce Motion* (3 à 5 puces maximum).
3. **Hypothèses & vérifications** : uniquement si une version iOS ou un comportement par défaut a été supposé (ou point à tester sur appareil réel).

## Règles de qualité
- Employer une terminologie SwiftUI exacte (`withAnimation`, `.transition`, `AnyTransition`, `Namespace`, `matchedGeometryEffect`, `ButtonStyle`, `PhaseAnimator`, `KeyframeAnimator`, `symbolEffect`, `sensoryFeedback`, `accessibilityReduceMotion`).
- Produire un code Swift propre, modulaire et sans animations implicites incontrôlées.
- Ne jamais inventer d'API SwiftUI ou de modificateurs inexistants.

## Gestion des exceptions
- **Demande ouverte (« anime mon écran / bouton » sans style précisé) :** Appliquer les réglages mobiles Apple HIG équilibrés par défaut (ressort `.snappy` / `.smooth`, durée courte, repli `reduceMotion`), l'indiquer dans **Hypothèses & vérifications** et livrer un code complet.
- **Animation existante saccadée ou mal déclenchée :** Diagnostiquer la cause (ex. `.animation` sans `value:`, modification de géométrie lourde, conflit de `zIndex` ou d'identifiant `matchedGeometryEffect`), corriger en priorité et expliquer brièvement.
- **Compatibilité version iOS inférieure à iOS 17 :** Si l'utilisateur précise iOS 15/16, remplacer les API récentes (`PhaseAnimator`, `.snappy`, `sensoryFeedback`) par leurs équivalents compatibles (`spring(response:dampingFraction:)`, `UIImpactFeedbackGenerator`, timers/états explicites).

## Exemples pratiques
- `/swiftui-anim Crée un ButtonStyle SwiftUI réactif au clic avec léger scaleEffect, changement d'état de chargement intégré et support Reduce Motion.`
- `Implémente une transition fluide entre une grille de cartes et une vue détail en SwiftUI avec matchedGeometryEffect.`
- `Crée un composant de chargement skeleton shimmer en SwiftUI respectant les guidelines iOS et accessibilityReduceMotion.`
