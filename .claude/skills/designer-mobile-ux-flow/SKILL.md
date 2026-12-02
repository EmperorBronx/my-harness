---
name: designing-mobile-information-architecture-and-flows
description: Structures simple, predictable mobile information architecture and user journeys—including onboarding, search, forms, and action funnels—while minimizing cognitive load and specifying loading, empty, error, success, and offline states. Use when designing mobile flows, screen hierarchies, navigation paths, or end-to-end state handling.
---

# Designing Mobile Information Architecture and Flows

## Objectif principal
Structurer des architectures de l'information et des parcours mobiles simples, clairs et prévisibles (onboarding, recherche, formulaires, tunnel d'action) en limitant la charge cognitive et en définissant explicitement tous les états d'interface : chargement, vide, erreur, succès et hors ligne.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De concevoir ou restructurer l'architecture de l'information, la hiérarchie des écrans ou la navigation d'un parcours mobile.
- De structurer un flux mobile clé : onboarding, recherche/filtrage, formulaire ou tunnel d'action/conversion.
- De réduire la charge cognitive, simplifier un parcours trop complexe ou sécuriser l'enchaînement des étapes et la récupération d'erreur.
- De spécifier ou auditer la couverture des états d'interface sur mobile (chargement, vide, erreur, succès, hors ligne).
- D'utiliser `/ia-ux-flows` ou de demander « architecture de l'information mobile / parcours UX mobile / flux onboarding recherche formulaire tunnel / états chargement vide erreur succès hors ligne... ».

## Données d'entrée
- **Obligatoire :** Le parcours, le flux ou l'architecture mobile à concevoir ou structurer (et l'objectif principal de l'utilisateur).
- **Optionnel (à utiliser directement si fourni) :** Type de flux (onboarding, recherche, formulaire, tunnel d'action), plateforme/OS (iOS, Android, cross-platform), contraintes de connexion ou d'usage en mobilité, règles métier ou données disponibles.

## Instructions de fonctionnement
- **Architecture de l'information & prévisibilité des flux :**
  - Organiser les écrans et groupes d'informations selon la tâche principale de l'utilisateur, avec une profondeur de navigation maîtrisée et des repères clairs (progression, retour sans perte de contexte, action suivante évidente).
  - Adapter la structure au type de parcours : valeur immédiate et option de report/passage quand pertinent en onboarding ; requête visible, filtres progressifs et résultats lisibles en recherche ; découpage logique et saisie assistée en formulaire ; étapes claires, récapitulatif transparent et friction minimale en tunnel d'action.
- **Réduction de la charge cognitive :**
  - Limiter le nombre de décisions ou d'informations concurrentes par étape, masquer ou différer les options secondaires et employer un vocabulaire concret et cohérent.
  - Préserver les saisies et le contexte de l'utilisateur lors des allers-retours ou des erreurs.
- **Couverture systématique des 5 états d'interface :**
  - **Chargement :** indiquer clairement qu'une opération est en cours (skeleton, indicateur contextualisé, prévention des doubles soumissions) sans figer l'interface inutilement.
  - **Vide :** expliquer pourquoi l'écran/résultat est vide et proposer une action suivante concrète (ex. élargir la recherche, créer un élément, réinitialiser les filtres).
  - **Erreur :** formuler un message compréhensible (validation champ, échec réseau/serveur, conflit), indiquer comment corriger ou réessayer et conserver les données saisies.
  - **Succès :** confirmer l'accomplissement de l'action, résumer le résultat clé et proposer une suite logique claire.
  - **Hors ligne :** signaler l'absence ou la dégradation du réseau, préciser ce qui reste consultable ou modifiable localement, et indiquer le comportement de synchronisation ou de reprise.

## Déroulé
1. **Cadrer l'objectif et le flux :** Identifier la tâche principale, le type de parcours mobile, les étapes clés et les points de décision ou d'abandon potentiels.
2. **Structurer l'architecture et l'enchaînement :** Définir la hiérarchie d'information, les étapes du flux, les entrées/sorties et les règles de navigation/retour.
3. **Alléger la charge cognitive :** Réduire les choix simultanés, hiérarchiser l'information essentielle et sécuriser la continuité du parcours.
4. **Spécifier les 5 états d'interface :** Détailler pour le flux les comportements attendus en chargement, vide, erreur, succès et hors ligne.
5. **Conclure brièvement :** Résumer les choix structurants et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Architecture & Parcours** : organisation des écrans/étapes, hiérarchie de l'information, navigation et leviers de réduction de la charge cognitive.
2. **Détail du Flux & Règles d'Interaction** : séquencement des actions, gestion des saisies/retours et points de vigilance propres au type de parcours.
3. **États d'Interface (Chargement, Vide, Erreur, Succès, Hors ligne)** : spécification explicite de chacun des 5 états (déclencheur/affichage, action utilisateur, récupération/continuité).
4. **Hypothèses** : uniquement si des choix par défaut ont été retenus face à un contexte incomplet ou implicite (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie IA/UX et mobile cohérente (architecture de l'information, parcours utilisateur, charge cognitive, flux, état de chargement, état vide, récupération d'erreur, état de succès, mode hors ligne).
- Couvrir explicitement les cinq états demandés (chargement, vide, erreur, succès, hors ligne) de manière concrète et non générique.
- Ne jamais inventer de règles métier, données ou capacités système non confirmées.

## Gestion des exceptions
- **Demande incomplète ou sans type de flux précisé :** Choisir une structure mobile claire et ergonomique adaptée au besoin décrit, expliciter les choix dans **Hypothèses**, et livrer un parcours complet plutôt que de bloquer.
- **Parcours complexe ou multi-étapes chargé :** Proposer un découpage progressif et une hiérarchie priorisée qui allège chaque étape sans sacrifier les informations critiques.
- **Contrainte hors ligne ou réseau instable non détaillée :** Définir un comportement hors ligne prudent (information claire, action locale ou file d'attente/réessai explicite selon le cas) et le signaler dans **Hypothèses**.

## Exemples pratiques
- `/ia-ux-flows Structure un parcours d'onboarding mobile en 3 étapes avec création de compte optionnelle, charge cognitive faible et gestion des états d'erreur et hors ligne.`
- `Conçois l'architecture de l'information et le flux d'un écran de recherche et filtrage mobile incluant les états chargement, aucun résultat (vide), erreur réseau et hors ligne.`
- `Organise un formulaire multi-champs et un tunnel d'action mobile simples et prévisibles en détaillant la récupération d'erreur sans perte de saisie et l'écran de succès.`
