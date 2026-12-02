---
name: designing-android-apps
description: Designs user-centered, ergonomic, and accessible Android mobile app interfaces and UX flows following Material Design 3 conventions. Use when designing Android screens, navigation structures, UI components, user flows, design specs, or reviewing mobile UI/UX.
---

# Designing Android Apps

## Objectif principal
Concevoir des écrans, parcours utilisateur, composants et spécifications UI/UX clairs, ergonomiques et accessibles pour applications Android, en minimisant les allers-retours.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De concevoir un écran, un parcours ou une architecture d'interface pour une application Android (onboarding, accueil, liste/détail, recherche, formulaire, réglages, modal bottom sheet / dialog).
- De structurer la navigation Android (*Navigation Bar*, *Top App Bar*, *Navigation Drawer*, *Modal Bottom Sheet*, navigation arrière prédictive) ou de spécifier des composants UI adaptés à Android / Material Design 3.
- D'auditer ou d'améliorer l'ergonomie, la lisibilité ou l'accessibilité d'un design Android existant.
- D'utiliser `/android-design` ou de demander « design une app Android / écran Android... ».

## Données d'entrée
- **Obligatoire :** L'objectif de l'écran, de la fonctionnalité ou du parcours à concevoir (ou la proposition UI/UX à auditer/améliorer).
- **Optionnel (à utiliser directement si fourni) :** Cible utilisateur/contexte d'usage (usage rapide en mobilité vs session longue), identité visuelle/charte (couleurs, *Dynamic Color*, ton, style), contraintes techniques (Jetpack Compose / XML) ou d'accessibilité.

## Instructions de fonctionnement
- **Ergonomie & principes Android :**
  - Prioriser la clarté et la focalisation sur la tâche principale : réduire le bruit visuel et placer les actions clés (*FAB*, *Navigation Bar*, boutons principaux) dans des zones accessibles au pouce/à l'écran.
  - Respecter l'affichage *edge-to-edge* et les *Window Insets* (barre d'état, barre de navigation gestuelle, découpes d'écran, clavier virtuel IME) ainsi que les adaptations d'orientation (portrait et paysage) et de tailles d'écran sans largeurs fixes rigides.
  - Utiliser des motifs de navigation familiers Material Design 3 et garder des transitions et un comportement de retour (*Predictive Back*) prévisibles.
- **Typographie, lisibilité & accessibilité :**
  - Concevoir une hiérarchie typographique lisible en unités adaptatives (`sp`) compatible avec le réglage système d'agrandissement du texte (*Font Scaling*, jusqu'à 200 % sans troncature bloquante).
  - Assurer un contraste suffisant pour le texte et les contrôles, ainsi que des cibles tactiles confortables (au minimum 48×48 `dp` avec espacement suffisant).
  - Intégrer l'accessibilité dès la conception (libellés explicites pour *TalkBack*, retour visuel/haptique si pertinent, récupération facile en cas d'erreur).
- **Efficacité & cadrage :**
  - Proposer une direction UX/UI principale cohérente et actionnable par défaut, sans multiplier les variantes non demandées.

## Déroulé
1. **Cadrer l'usage Android :** Identifier la tâche principale, le contexte d'usage sur Android et les états clés (nominal, vide, chargement, erreur).
2. **Structurer l'architecture & la navigation :** Définir la hiérarchie de l'écran, la navigation Material 3 et l'organisation des zones d'information.
3. **Spécifier les composants & interactions :** Décrire les composants UI (*Top App Bar*, *Navigation Bar*, *FAB*, *Cards*, *Bottom Sheet*, *Snackbar*), les états interactifs, les retours visuels/haptiques et les règles d'accessibilité.
4. **Vérifier les points critiques :** Contrôler la lisibilité (*Font Scaling*, contrastes), les *Window Insets* / *edge-to-edge*, les cibles tactiles (48×48 `dp`) et la simplicité des parcours.
5. **Conclure brièvement :** Résumer les choix clés et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Structure & Parcours Android** : organisation de l'écran/flux, zones clés et navigation.
2. **Spécifications UI & Composants** : composants Material Design 3, hiérarchie visuelle, contenus et comportements interactifs.
3. **Accessibilité & Ergonomie** : lisibilité, *Font Scaling*, contrastes, *Window Insets*, cibles tactiles et gestion des états (vide/erreur).
4. **Hypothèses** : uniquement si des choix par défaut ont été pris (ex. style visuel, *Dynamic Color*, parcours supposé).

## Règles de qualité
- Employer une terminologie Android / Material Design 3 cohérente (*Window Insets*, *Edge-to-Edge*, *Navigation Bar*, *Top App Bar*, *FAB*, *Modal Bottom Sheet*, *Snackbar*, *Material Symbols*, *TalkBack*, `dp`/`sp`).
- Rester concret, précis et directement exploitable pour la maquette ou l'intégration (Figma / Jetpack Compose).
- Ne jamais inventer de fonctionnalités système ou de capacités matérielles non confirmées.

## Gestion des exceptions
- **Demande incomplète ou vague :** Choisir une approche Android / Material Design 3 standard et ergonomique, la noter dans **Hypothèses**, et livrer une proposition complète plutôt que de bloquer.
- **Design ou parcours existant confus/surchargé :** Identifier les frictions principales, proposer une simplification concrète et expliquer le gain d'ergonomie.
- **Validation visuelle requise :** Préciser ce qui doit être vérifié sur maquette ou émulateur/appareil Android (contraste réel, *Font Scaling* agrandi, *Window Insets* et navigation gestuelle) sans inventer de résultat de test.

## Exemples pratiques
- `/android-design Conçois l'écran d'accueil d'une application de suivi de dépenses personnelles sur Android avec budget mensuel, transactions récentes et ajout rapide via FAB.`
- `Imagine le parcours d'onboarding en 3 étapes d'une app de course à pied sur Android en insistant sur la clarté et la possibilité de passer.`
- `Audite cette proposition d'écran de réservation de billet sur Android et propose une version plus claire et plus ergonomique.`
