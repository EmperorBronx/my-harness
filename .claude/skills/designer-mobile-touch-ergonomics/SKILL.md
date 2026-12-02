---
name: designing-mobile-touch-ergonomics
description: Guides mobile UI/UX design for one-handed and two-handed mobility, thumb reach zones, comfortable touch targets, Safe Areas, portrait/landscape orientations, and virtual keyboard behavior. Use when designing, reviewing, or fixing mobile screens, actions, forms, or layouts for tactile usability.
---

# Designing Mobile Touch Ergonomics

## Objectif principal
Concevoir, évaluer et corriger l’ergonomie mobile et la tactilité d’écrans ou parcours afin de garantir une interaction confortable en mobilité (à une main ou à deux mains), des cibles tactiles sûres, le respect des *Safe Areas*, une adaptation fiable en portrait et paysage et une gestion fluide du clavier virtuel.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De concevoir ou ajuster un écran, une barre d'actions, un formulaire ou un flux mobile en tenant compte de l'usage à une main/deux mains, des zones d'atteinte ou de la taille des cibles tactiles.
- De sécuriser l'affichage face aux *Safe Areas* (encoche, *Dynamic Island*, barre gestuelle système), aux rotations portrait/paysage ou à l'ouverture/fermeture du clavier virtuel.
- D'auditer ou corriger des problèmes tactiles sur mobile (boutons inaccessibles au pouce, zones cliquables trop petites ou trop proches, CTA ou champs cachés sous le clavier, layout cassé en paysage).
- D'utiliser `/touch-ergonomics` ou de demander « ergonomie mobile / zones d'atteinte / cibles tactiles / Safe Areas / clavier virtuel mobile... ».

## Données d'entrée
- **Obligatoire :** L'écran, le composant, le parcours ou la description/code d'interface mobile à concevoir ou corriger (et/ou le problème tactile constaté).
- **Optionnel (à utiliser directement si fourni) :** Mode de préhension dominant (une main, deux mains, mobilité rapide/marche), plateforme/framework (iOS/SwiftUI, Android, Flutter, React Native), orientations prévues (portrait seul ou portrait + paysage), types de champs/claviers.

## Instructions de fonctionnement
- **Mobilité & zones d'atteinte (une main vs deux mains) :**
  - Distinguer l'usage à une main (pouce dominant, zone inférieure/centrale basse facile d'accès, coins supérieurs opposés difficiles à atteindre) et l'usage à deux mains ou en posture stable (accès élargi vers le haut et le centre, tout en évitant les actions critiques hors de portée).
  - Placer les actions primaires fréquentes et les déclencheurs clés dans des zones d'atteinte confortables, sans forcer d'étirements répétés ou de changements de prise risqués en mobilité.
- **Cibles tactiles confortables :**
  - Dimensionner les zones interactives avec une surface tactile généreuse et un espacement suffisant entre contrôles adjacents pour éviter les appuis accidentels (*fat-finger* / faux touchers) et les conflits avec le défilement (*scroll*) ou les gestes système de bord d'écran.
  - S'assurer que la zone tactile couvre bien l'ensemble du contrôle (et pas uniquement un petit texte ou une icône isolée).
- **Safe Areas & orientations portrait / paysage :**
  - Protéger les contenus et contrôles interactifs contre les *Safe Areas* (haut : encoche/capteurs/barre d'état ; bas : indicateur gestuel/barre système ; côtés en paysage) sans plaquer d'éléments cliquables sur les zones réservées au système.
  - Prévoir l'adaptation en portrait et en paysage (hauteur réduite en paysage, reflow fluide sans troncature ni chevauchement, éviter les hauteurs/largeurs fixes rigides).
- **Impact du clavier virtuel :**
  - Anticiper l'apparition du clavier virtuel : faire défiler automatiquement ou ajuster l'espace scrollable pour garder le champ actif et son libellé/erreur visibles, et maintenir l'action principale ou le bouton de validation accessible (barre accessoire au-dessus du clavier ou repositionnement propre) plutôt que masqué sous le clavier.
  - Adapter le type de clavier/saisie au champ (numérique, téléphone, e-mail, recherche) et gérer proprement la fermeture du clavier sans perdre la saisie.

## Déroulé
1. **Cadrer le contexte tactile & la mobilité :** Identifier la tâche principale, le mode de préhension probable (une main ou deux mains), l'environnement d'usage et les contraintes d'orientation/saisie.
2. **Analyser les 5 leviers ergonomiques :** Vérifier les zones d'atteinte, la taille/l'espacement des cibles tactiles, les *Safe Areas*, l'adaptation portrait/paysage et l'impact du clavier virtuel.
3. **Formuler les décisions & ajustements :** Spécifier le placement des actions, le calibrage des zones tactiles, les marges/contraintes de *Safe Area* et le comportement de l'écran quand le clavier s'ouvre ou que l'appareil pivote.
4. **Vérifier les conflits & cas limites :** Contrôler qu'il n'y a pas de chevauchement entre barre d'action, *Safe Area* basse et clavier virtuel, ni d'ambiguïté avec le *scroll* ou le retour gestuel.
5. **Conclure brièvement :** Résumer les choix ergonomiques clés, les points à tester sur appareil réel et les hypothèses retenues, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Cadrage Ergonomique & Mobilité** : contexte d'usage (une main / deux mains), zones d'atteinte retenues et priorité des actions.
2. **Spécifications Tactiles & Mise en Page** : dimensionnement/espacement des cibles tactiles, respect des *Safe Areas* et adaptation portrait/paysage.
3. **Comportement Clavier Virtuel & Flux** : visibilité du champ actif, accès aux actions lors de la saisie, types de clavier et gestion des transitions.
4. **Hypothèses & Tests sur Appareil** : hypothèses par défaut et vérifications indispensables sur téléphone/simulateur (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie ergonomique et mobile précise (zone d'atteinte, préhension à une main / deux mains, cible tactile, espacement inter-cibles, *Safe Area*, orientation portrait/paysage, clavier virtuel, zone *scrollable*).
- Relier chaque choix à un gain concret de confort, de précision tactile ou de prévention des erreurs/masquages.
- Ne jamais inventer de dimensions d'écran, comportements OS ou résultats de test non fournis.

## Gestion des exceptions
- **Contexte ou écran incomplet :** Adopter un scénario mobile standard (usage courant à une main en portrait, avec saisie potentielle au clavier et protection des *Safe Areas*), l'expliciter dans **Hypothèses & Tests sur Appareil**, et livrer une proposition complète.
- **Écran avec formulaire long ou plusieurs actions concurrentes :** Prioriser la visibilité du champ actif, l'accessibilité de l'action principale au-dessus du clavier et l'aération des cibles tactiles avant les optimisations secondaires.
- **Comportement dépendant du rendu dynamique (clavier ou rotation) :** Décrire le comportement attendu et préciser ce qu'il faut observer sur appareil réel ou simulateur (clavier ouvert/fermé, rotation, *Safe Area* en paysage).

## Exemples pratiques
- `/touch-ergonomics Conçois la barre d'actions et les zones d'atteinte d'un écran de messagerie mobile utilisable d'une seule main avec saisie texte.`
- `Corrige cet écran d'inscription mobile où le bouton "Continuer" est caché sous le clavier virtuel, les cases à cocher sont trop serrées et la vue casse en paysage.`
- `Évalue l'ergonomie tactile d'un lecteur vidéo/audio mobile en portrait et paysage en vérifiant les Safe Areas, les cibles tactiles et l'accès aux commandes.`
