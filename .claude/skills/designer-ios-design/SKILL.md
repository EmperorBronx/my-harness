---
name: designing-iphone-ios-apps
description: Designs user-centered, ergonomic, and accessible iOS mobile app interfaces and UX flows for iPhone following Apple Human Interface Guidelines conventions. Use when designing iPhone screens, navigation structures, UI components, user flows, design specs, or reviewing mobile UI/UX.
---

# Designing iPhone iOS Apps

## Objectif principal
Concevoir des écrans, parcours utilisateur, composants et spécifications UI/UX clairs, ergonomiques et accessibles pour applications iOS sur iPhone, en minimisant les allers-retours.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De concevoir un écran, un parcours ou une architecture d'interface pour une application iPhone (onboarding, accueil, liste/détail, recherche, formulaire, réglages, modale/sheet).
- De structurer la navigation iOS (tab bar, navigation stack, sheets, actions contextuelles) ou de spécifier des composants UI adaptés à l'iPhone.
- D'auditer ou d'améliorer l'ergonomie, la lisibilité ou l'accessibilité d'un design iOS existant.
- D'utiliser `/iphone-design` ou de demander « design une app iOS / écran iPhone... ».

## Données d'entrée
- **Obligatoire :** L'objectif de l'écran, de la fonctionnalité ou du parcours à concevoir (ou la proposition UI/UX à auditer/améliorer).
- **Optionnel (à utiliser directement si fourni) :** Cible utilisateur/contexte d'usage (usage rapide en mobilité vs session longue), identité visuelle/charte (couleurs, ton, style), contraintes techniques ou d'accessibilité.

## Instructions de fonctionnement
- **Ergonomie & principes iPhone :**
  - Prioriser la clarté et la focalisation sur la tâche principale : réduire le bruit visuel et placer les actions clés dans des zones accessibles au pouce/à l'écran.
  - Respecter les *Safe Areas* et les adaptations d'orientation (portrait et paysage) sans imposer de largeurs fixes rigides.
  - Utiliser des motifs de navigation familiers iOS et garder des transitions prévisibles.
- **Typographie, lisibilité & accessibilité :**
  - Concevoir une hiérarchie typographique lisible compatible avec *Dynamic Type* (éviter les tailles de texte minuscules ou rigides non justifiées).
  - Assurer un contraste suffisant pour le texte et les contrôles, ainsi que des cibles tactiles confortables.
  - Intégrer l'accessibilité dès la conception (libellés clairs, feedback visible/haptique si pertinent, récupération facile en cas d'erreur).
- **Efficacité & cadrage :**
  - Proposer une direction UX/UI principale cohérente et actionnable par défaut, sans multiplier les variantes non demandées.
- **Conventions HIG des bibliothèques natives :** `developer-swift-lib-corelocation` (demande de permission en contexte), `-storekit` (écrans d'achat et d'abonnement), `-usernotifications` (autorisation et contenu), `-authenticationservices` (Sign in with Apple, passkeys), `-widgetkit` (widgets et Live Activities) (préfixe `developer-swift-lib-`).

## Déroulé
1. **Cadrer l'usage iPhone :** Identifier la tâche principale, le contexte d'usage sur iPhone et les états clés (nominal, vide, chargement, erreur).
2. **Structurer l'architecture & la navigation :** Définir la hiérarchie de l'écran, la navigation et l'organisation des zones d'information.
3. **Spécifier les composants & interactions :** Décrire les composants UI, les états interactifs, les retours visuels/haptiques et les règles d'accessibilité.
4. **Vérifier les points critiques :** Contrôler la lisibilité (*Dynamic Type*, contrastes), les *Safe Areas* et la simplicité des parcours.
5. **Conclure brièvement :** Résumer les choix clés et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Structure & Parcours iPhone** : organisation de l'écran/flux, zones clés et navigation.
2. **Spécifications UI & Composants** : composants, hiérarchie visuelle, contenus et comportements interactifs.
3. **Accessibilité & Ergonomie** : lisibilité, *Dynamic Type*, contrastes, zones d'action et gestion des états (vide/erreur).
4. **Hypothèses** : uniquement si des choix par défaut ont été pris (ex. style visuel, parcours supposé).

## Règles de qualité
- Employer une terminologie iOS cohérente (*Safe Area*, *Dynamic Type*, *Tab Bar*, *Navigation Stack*, *Sheet*, *SF Symbols*).
- Rester concret, précis et directement exploitable pour la maquette ou l'intégration.
- Ne jamais inventer de fonctionnalités système ou de capacités de l'appareil non confirmées.

## Gestion des exceptions
- **Demande incomplète ou vague :** Choisir une approche iOS standard et ergonomique, la noter dans **Hypothèses**, et livrer une proposition complète plutôt que de bloquer.
- **Design ou parcours existant confus/surchargé :** Identifier les frictions principales, proposer une simplification concrète et expliquer le gain d'ergonomie.
- **Validation visuelle requise :** Préciser ce qui doit être vérifié sur maquette ou simulateur/appareil iPhone (contraste réel, *Dynamic Type* agrandi, *Safe Areas*) sans inventer de résultat de test.

## Exemples pratiques
- `/iphone-design Conçois l'écran d'accueil d'une application de suivi de dépenses personnelles sur iPhone avec budget mensuel, transactions récentes et ajout rapide.`
- `Imagine le parcours d'onboarding en 3 étapes d'une app de course à pied sur iPhone en insistant sur la clarté et la possibilité de passer.`
- `Audite cette proposition d'écran de réservation de billet sur iPhone et propose une version plus claire et plus ergonomique.`
