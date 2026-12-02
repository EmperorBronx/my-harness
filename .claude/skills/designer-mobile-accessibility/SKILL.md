---
name: designing-mobile-accessibility
description: Guides mobile UI/UX design and review for built-in accessibility—covering sufficient contrast, text scaling (Dynamic Type and magnification), explicit labels, screen reader support (VoiceOver/TalkBack), and Reduce Motion compliance. Use when designing, specifying, or auditing accessible mobile screens, components, and user flows.
---

# Designing Mobile Accessibility

## Objectif principal
Intégrer l'accessibilité dès la conception des écrans, composants et parcours mobiles—en garantissant des contrastes suffisants, la mise à l'échelle du texte (*Dynamic Type* / agrandissement), des libellés explicites, le support des lecteurs d'écran et le respect de la réduction de mouvement (*Reduce Motion*)—avec des spécifications concrètes dès le premier échange.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De concevoir ou adapter un écran, un composant ou un parcours mobile en intégrant l'accessibilité dès la conception.
- De vérifier ou corriger l'accessibilité mobile sur une maquette, une spécification, une description d'écran ou du code UI (contrastes, *Dynamic Type* / agrandissement de police, libellés, lecteurs d'écran, *Reduce Motion*).
- De structurer des exigences d'accessibilité pour un brief design, un design system ou une recette/QA mobile.
- D'utiliser `/mobile-a11y` ou de demander « accessibilité mobile / design accessible mobile / Dynamic Type / lecteurs d'écran / Reduce Motion... ».

## Données d'entrée
- **Obligatoire :** L'écran, le composant, le parcours ou la description/code d'interface mobile à concevoir ou auditer (et/ou les contraintes/défauts d'accessibilité observés).
- **Optionnel (à utiliser directement si fourni) :** Plateforme ou framework cible (iOS/SwiftUI/UIKit, Android/Jetpack Compose/XML, cross-platform), charte/tokens de couleurs et typographie, lecteurs d'écran visés (*VoiceOver*, *TalkBack*), exigences normatives internes.

## Instructions de fonctionnement
- **Contrastes suffisants :**
  - Exiger un contraste net et lisible entre le texte et son arrière-plan, ainsi que sur les icônes informatives, bordures de champs, focus et indicateurs d'état.
  - Ne jamais s'appuyer uniquement sur la couleur pour transmettre une information, un statut ou une erreur (combiner texte, icône ou forme/position).
- **Mise à l'échelle du texte (*Dynamic Type* / agrandissement) :**
  - Concevoir avec des styles typographiques adaptatifs (*Dynamic Type* sur iOS, unités `sp` / *Font Scaling* sur Android) supportant l'agrandissement du texte sans troncature bloquante, chevauchement ou perte d'action.
  - Prévoir le passage vertical (*reflow* / empilement plutôt que *HStack* rigide ou hauteur fixe) et le défilement (*scroll*) lorsque les polices sont agrandies.
- **Libellés explicites :**
  - Rédiger des libellés visibles et accessibles clairs, univoques et orientés action (éviter les intitulés vagues comme « OK », « Valider » sans contexte, « Cliquer ici » ou icônes sans texte/libellé).
  - Associer explicitement chaque champ de saisie à son libellé, sa consigne et son message d'erreur actionnable.
- **Support des lecteurs d'écran (*VoiceOver* / *TalkBack*) :**
  - Définir l'ordre de parcours logique, le regroupement pertinent des éléments composites (ex. carte d'item lisible comme un tout cohérent sans bruit inutile) et le masquage des éléments purement décoratifs.
  - Spécifier le nom accessible, le rôle/trait, l'état (sélectionné, développé, désactivé, coché) et les indices/annonces utiles (changement d'état, erreur, progression).
- **Respect de la réduction de mouvement (*Reduce Motion*) :**
  - Prévoir un repli sobre lorsque *Reduce Motion* est activé : remplacer les déplacements amples, zooms, parallaxes, rotations continues ou défilements automatiques par des fondus d'opacité discrets ou des transitions instantanées.
  - Éviter les animations automatiques non contrôlables qui gênent la lecture ou l'orientation.
- **Sobriété & clarté :**
  - Livrer des spécifications précises et actionnables directement exploitables par le design et l'intégration, sans multiplier les variantes superflues.
- **Bibliothèques natives et accessibilité :** `developer-swift-lib-localauthentication` (alternatives à la biométrie, messages), `developer-swift-lib-charts` (descripteurs d'accessibilité des graphiques).
- **Bibliothèques Android et accessibilité :** `developer-android-lib-maps-compose` (alternative accessible à la carte), `developer-android-lib-glance` (`contentDescription` des widgets), `developer-android-lib-photo-picker` (aperçus décrits), `developer-android-lib-notifications` (textes des notifications).
- **Widgets :** pour un widget d'écran d'accueil ou verrouillé, spécifier le comportement à grande taille de police et la lecture VoiceOver / TalkBack comme un tout cohérent, voir `designer-mobile-widgets`.

## Déroulé
1. **Cadrer l'écran ou le parcours :** Identifier l'objectif utilisateur, les éléments interactifs/informatifs clés et la plateforme/stack si précisée.
2. **Évaluer les 5 piliers d'accessibilité mobile :** Vérifier les contrastes, la mise à l'échelle du texte (*Dynamic Type* / agrandissement), les libellés explicites, le support des lecteurs d'écran et le comportement sous *Reduce Motion*.
3. **Formuler les spécifications et corrections :** Définir les règles d'UI, les libellés/états accessibles, l'adaptation typographique et les replis *Reduce Motion* pour chaque zone concernée.
4. **Contrôler les cas limites :** Vérifier le comportement en cas de texte très agrandi, message d'erreur, contenu dynamique ou animation active.
5. **Conclure brièvement :** Résumer les points clés d'accessibilité, les hypothèses retenues et les contrôles à effectuer sur appareil, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Synthèse Accessibilité Mobile** : diagnostic ou cadrage global et priorités d'accessibilité pour l'écran/parcours.
2. **Spécifications par Axe d'Accessibilité** : recommandations concrètes couvrant contrastes, mise à l'échelle du texte (*Dynamic Type* / agrandissement), libellés explicites, lecteurs d'écran et *Reduce Motion*.
3. **Points de Contrôle & Cas Limites** : comportements critiques à surveiller (agrandissement fort, erreurs, états dynamiques, animations).
4. **Hypothèses & Tests sur Appareil** : hypothèses par défaut et vérifications à mener avec lecteur d'écran, agrandissement texte et *Reduce Motion* (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie accessibilité et mobile claire et cohérente (contraste, *Dynamic Type*, agrandissement du texte, libellé explicite, lecteur d'écran, *VoiceOver*, *TalkBack*, ordre de focus, *Reduce Motion*).
- Relier chaque règle d'accessibilité à un bénéfice concret pour l'utilisateur mobile en situation de handicap ou de contrainte.
- Ne jamais inventer de mesures de contraste exactes, de codes hexadécimaux ou de résultats de test absents des données fournies.

## Gestion des exceptions
- **Description ou écran incomplet :** Formuler les spécifications d'accessibilité standard pour le type d'écran/parcours décrit, expliciter les manques dans **Hypothèses & Tests sur Appareil**, et livrer une réponse complète plutôt que de bloquer.
- **Écran ou composant fortement animé ou dense :** Prioriser la lisibilité typographique (*Dynamic Type* / agrandissement), la clarté des libellés/lecteurs d'écran et le repli *Reduce Motion* avant les ajustements secondaires.
- **Rendu réel non vérifiable sans appareil :** Préciser les contrôles à exécuter sur appareil ou simulateur (*VoiceOver*/*TalkBack* actifs, taille de texte maximale, *Reduce Motion* activé) sans inventer de résultat d'exécution.

## Exemples pratiques
- `/mobile-a11y Conçois les règles d'accessibilité d'un écran d'authentification mobile (e-mail, mot de passe, afficher/masquer, connexion) : contrastes, Dynamic Type, libellés, lecteur d'écran et Reduce Motion.`
- `Audite et corrige l'accessibilité de cet écran de liste de transactions mobiles : montants colorés en rouge/vert seuls, titres tronqués à l'agrandissement du texte, boutons icônes sans libellé et transition glissante.`
- `Spécifie l'accessibilité d'un carrousel / bandeau d'alertes mobile en couvrant les lecteurs d'écran, les libellés explicites et Reduce Motion.`
