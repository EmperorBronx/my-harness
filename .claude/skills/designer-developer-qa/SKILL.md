---
name: specifying-mobile-prototypes-and-dev-qa-handoff
description: Produces clear mobile design specifications, prototypes, and Dev/QA handoff deliverables while anticipating edge cases and technical constraints—including dynamic data, text truncation, and network latency. Use when preparing mobile prototypes, writing design specs, handing off to developers, or defining test/QA acceptance details.
---

# Specifying Mobile Prototypes and Dev/QA Handoff

## Objectif principal
Produire des spécifications mobiles claires et des prototypes exploitables, anticiper les cas limites et contraintes techniques (données dynamiques, troncature de texte, latence réseau) et fluidifier le *handoff* avec les développeurs et l'équipe test/QA.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De rédiger des spécifications d'écran ou de parcours mobile pour le développement ou la QA.
- De structurer un prototype interactif ou un *handoff* design → Dev / QA sur une fonctionnalité mobile.
- D'anticiper les cas limites et contraintes techniques mobiles : données dynamiques, troncature de texte, latence réseau, états d'erreur ou comportements hors ligne/interruption.
- D'utiliser `/mobile-handoff` ou de demander « spécifications mobile / handoff dev QA / cas limites troncature latence données dynamiques / prototype mobile... ».

## Données d'entrée
- **Obligatoire :** L'écran, le parcours ou la fonctionnalité mobile à spécifier, prototyper ou passer en *handoff* Dev/QA.
- **Optionnel (à utiliser directement si fourni) :** Plateforme cible (iOS, Android, cross-platform), design system/composants existants, contraintes API/données, outils d'équipe (Figma, Jira/Linear, Xcode/Android Studio), critères de recette QA.

## Instructions de fonctionnement
- **Spécifications claires & prototype actionnable :**
  - Décrire explicitement la structure des écrans, la hiérarchie des actions, les transitions/interactions du prototype, les règles de mise en page adaptative et les comportements attendus plutôt que de se limiter à un aperçu visuel.
  - Préciser les états interactifs (repos, actif/pressé, désactivé, chargement, erreur, succès) et les règles d'adaptation (marges/zones sûres, défilement, clavier, mise à l'échelle du texte).
- **Anticipation des cas limites & contraintes techniques :**
  - *Données dynamiques :* prévoir 0 élément (état vide), 1 élément, volume important/pagination, mise à jour en temps réel ou rafraîchissement partiel sans perte de contexte ou de scroll.
  - *Troncature de texte :* anticiper les chaînes courtes et très longues (noms, titres, badges, traductions/localisation, polices agrandies) en précisant retour à la ligne, empilement vertical ou troncature maîtrisée sans casser les boutons ni masquer d'informations critiques.
  - *Latence réseau :* spécifier les indicateurs de chargement (squelettes/spinners contextualisés), la prévention des doubles soumissions, les délais/timeouts, la gestion des erreurs réseau et la reprise/synchronisation.
- **Facilitation du handoff Dev & QA :**
  - Fournir des repères concrets pour les développeurs (composants/variantes, règles d'affichage et de troncature, gestion des états et transitions) et des points de contrôle/cas de test explicites pour la QA (scénarios nominaux, cas limites, erreurs et interruptions).
  - Rester factuel : ne jamais inventer de comportements API, règles métier ou résultats de test non fournis.

## Déroulé
1. **Cadrer le périmètre & le prototype :** Identifier l'écran ou le flux mobile, l'objectif utilisateur, les interactions clés et les éléments fournis ou manquants.
2. **Spécifier l'interface & les interactions :** Détailler la structure, la navigation/transitions du prototype et les règles de composants/mise en page.
3. **Anticiper les contraintes techniques & cas limites :** Expliciter les comportements face aux données dynamiques, à la troncature de texte, à la latence réseau et aux autres cas limites pertinents.
4. **Structurer le handoff Dev & QA :** Formuler les notes d'intégration pour les développeurs et les points de vérification/cas limites pour l'équipe test/QA.
5. **Conclure brièvement :** Résumer les choix structurants, les hypothèses retenues et les vérifications à mener sur appareil/environnement réel, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Spécifications & Logique de Prototype** : structure de l'écran/flux, interactions clés, transitions et règles de mise en page/composants.
2. **Cas Limites & Contraintes Techniques** : comportements détaillés sur les données dynamiques, la troncature de texte, la latence réseau et les cas limites associés.
3. **Handoff Développeurs & Points de Contrôle QA** : consignes d'intégration pour Dev et scénarios/critères de vérification pour QA.
4. **Hypothèses & Vérifications Réelles** : hypothèses par défaut et contrôles à effectuer sur appareil/simulateur ou environnement de test (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie claire et cohérente (spécification, prototype, *handoff*, état, donnée dynamique, troncature, latence réseau, cas limite, critère de vérification).
- Relier chaque contrainte technique ou note de *handoff* à un impact concret sur l'expérience utilisateur, l'intégration ou la recette.
- Ne jamais inventer de spécifications, comportements système ou résultats de test absents des données fournies.

## Gestion des exceptions
- **Demande ou maquette incomplète :** Proposer une spécification mobile standard et cohérente, documenter les choix par défaut dans **Hypothèses & Vérifications Réelles**, et livrer un *handoff* exploitable plutôt que de bloquer.
- **Contrainte réseau ou données dynamiques non détaillée :** Spécifier un comportement prudent (chargement visible, prévention des doubles actions, gestion des listes vides/longues et messages d'erreur récupérables) et le signaler dans **Hypothèses & Vérifications Réelles**.
- **Comportement dépendant du rendu ou du réseau réel :** Préciser ce qu'il faut vérifier sur appareil/simulateur et en conditions réseau dégradées avec Dev et QA sans inventer de résultat.

## Exemples pratiques
- `/mobile-handoff Rédige les spécifications et le handoff Dev/QA d'un écran de recherche et de résultats mobiles en anticipant données dynamiques, titres longs/tronqués et latence réseau.`
- `Prépare le prototype et les cas limites QA d'un tunnel de validation de commande mobile avec double tap possible, erreur réseau en cours d'envoi et libellés longs.`
- `Structure le handoff Dev et QA d'une liste de notifications/messages mobiles : états vide/chargé/paginé, troncature des aperçus et latence au rafraîchissement.`
