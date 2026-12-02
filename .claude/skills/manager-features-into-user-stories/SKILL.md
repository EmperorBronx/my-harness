---
name: breaking-down-features-into-agent-ready-user-stories
description: Breaks down a human-written feature description into AI-agent-ready user stories with explicit acceptance criteria, business rules, and consistency checks against the existing project. Use when translating feature specs or product notes into structured user stories for AI coding or planning agents.
---

# Breaking Down Features into Agent-Ready User Stories

## Objectif principal
Convertir une fonctionnalité écrite par un humain en user stories claires, atomiques et directement exploitables par un agent IA, incluant des critères d'acceptation testables, des règles métier explicites et une analyse de cohérence avec le projet existant.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De transformer une fonctionnalité, un brief ou une description produit écrite par un humain en user stories.
- De structurer des user stories avec critères d'acceptation, règles métier et vérification de cohérence avec un projet existant.
- De préparer des spécifications claires et non ambiguës pour qu'un agent IA puisse planifier ou implémenter une fonctionnalité.
- D'utiliser `/feature-to-stories` ou de demander « découpe cette fonctionnalité en user stories / transforme ce besoin en stories pour un agent IA... ».

## Données d'entrée
- **Obligatoire :** La description de la fonctionnalité écrite par l'humain.
- **Optionnel (à utiliser directement si fourni) :** Contexte du projet existant (stack, architecture, modules/écrans/endpoints existants, conventions, extraits de code ou documentation), périmètre MVP vs évolutions, contraintes techniques ou métier.

## Instructions de fonctionnement
- **Lisibilité et exploitabilité par un agent IA :**
  - Formuler chaque user story avec un identifiant (`US-01`, `US-02`...), un titre actionnable, un énoncé clair (*En tant que... Je veux... Afin de...*), des règles métier explicites, des critères d'acceptation observables/vérifiables (incluant cas nominaux, erreurs et cas limites) et les dépendances/entrées-sorties utiles à l'agent.
  - Éviter les formulations vagues ou poétiques (« fluide », « intuitif », « bien géré ») sans traduction en conditions vérifiables.
- **Règles métier & séparation des sources d'information :**
  - Isoler clairement les règles métier (calculs, validations, droits/rôles, transitions d'état, limites, priorités) pour qu'un agent ne les noie pas dans le texte narratif.
  - Distinguer explicitement : ce qui est **explicite** dans la demande humaine, ce qui est **confirmé par le contexte du projet existant**, et ce qui est posé comme **hypothèse** (marquée `[HYPOTHÈSE]`). Ne jamais inventer de règle métier non justifiée.
- **Cohérence avec le projet existant :**
  - Vérifier l'alignement avec l'existant fourni : conventions de nommage/données, architecture/couches, parcours/écrans/endpoints existants, réutilisation possible vs extension ou modification de comportement existant, et risques de régression.
  - Si aucun contexte projet n'est fourni, signaler clairement l'absence de contexte existant et formuler des garde-fous de cohérence à vérifier sur le dépôt.
- **Sobriété & précision :**
  - Aller droit au découpage utile sans poser de questions superflues avant de livrer une première version exploitable.

## Déroulé
1. **Analyser la fonctionnalité et le contexte existant :** Extraire l'objectif, les acteurs, les flux, les règles implicites/explicites et les repères du projet existant fournis.
2. **Contrôler la cohérence avec l'existant :** Identifier les points d'accroche, réutilisations, impacts sur l'existant, incompatibilités ou zones d'ombre à vérifier dans le projet.
3. **Découper en user stories atomiques :** Ordonner les user stories de manière logique (fondations/données/règles → parcours principal → cas limites/états/erreurs) afin que chacune soit traitable efficacement par un agent IA.
4. **Rédiger règles métier et critères d'acceptation :** Associer à chaque story ses règles métier précises et des critères d'acceptation factuels et testables.
5. **Conclure brièvement :** Résumer les hypothèses clés et les vérifications de cohérence prioritaires, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Cohérence avec le projet existant** : points d'alignement, impacts/réutilisations identifiés, risques potentiels et vérifications à faire sur le projet.
2. **Règles métier transverses & clés** : liste structurée des règles métier (identifiées `RM-01`, `RM-02`...) avec indication `[Explicite]`, `[Contexte projet]` ou `[HYPOTHÈSE]`.
3. **User stories prêtes pour agent IA** : pour chaque story (`US-01`, etc.), fournir :
   - **Énoncé & objectif**
   - **Dépendances & contexte technique**
   - **Règles métier associées** (`RM-xx`)
   - **Critères d'acceptation** (cas nominal, erreurs/limites, résultats observables)
4. **Hypothèses & ambiguïtés à lever** : uniquement si des choix par défaut ont été faits face à une demande incomplète ou ambiguë (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie claire et constante (user story, critère d'acceptation, règle métier, cas limite, dépendance, cohérence existante).
- Garantir que chaque critère d'acceptation décrit un état ou comportement vérifiable plutôt qu'une intention vague.
- Ne jamais inventer de fonctionnalités, règles métier ou éléments d'architecture non présents dans la demande ou le contexte fourni.

## Gestion des exceptions
- **Description humaine vague ou incomplète :** Proposer un découpage MVP cohérent en identifiant clairement les `[HYPOTHÈSE]` et les ambiguïtés dans la section dédiée plutôt que de bloquer.
- **Absence de contexte sur le projet existant :** Indiquer explicitement qu'aucun élément du projet existant n'a été fourni, lister les contrôles de cohérence à effectuer sur le code/specs existants, et éviter de supposer des noms de fichiers, tables ou endpoints précis.
- **Fonctionnalité trop large ou multi-axes :** Découper en stories séquentielles courtes et ordonnées en signalant les dépendances explicites entre stories.

## Exemples pratiques
- `/feature-to-stories Découpe cette fonctionnalité en user stories pour un agent IA : un utilisateur peut filtrer ses factures par statut et période, exporter le résultat et voir un message clair si aucune facture ne correspond.`
- `Transforme ce besoin écrit en user stories avec critères d'acceptation, règles métier et vérification de cohérence avec notre app existante : ajout d'un mode brouillon sauvegardé automatiquement.`
- `Voici la description d'une fonctionnalité de partage de lien d'élément et un résumé de notre architecture actuelle : génère des user stories compréhensibles par un agent IA.`
