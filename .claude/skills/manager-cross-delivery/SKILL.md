---
name: managing-cross-functional-project-delivery
description: Guides project managers overseeing cross-functional Web and Mobile delivery across dependency sequencing (design, API/models, web/mobile integration, testing), bottleneck anticipation, stakeholder and team alignment on scope/timelines/quality, and fact-based rigor separating observed facts, hypotheses, and real-device/browser checks. Use when planning project phases, resolving dependencies, aligning Design/Dev/QA, or auditing project status.
---

# Managing Cross-Functional Project Delivery

## Objectif principal
Aider un manager de projet Web & Mobile à piloter la livraison de bout en bout : séquencer les lots en maîtrisant les dépendances et goulots d'étranglement, aligner parties prenantes, designers, développeurs et testeurs sur le périmètre, les délais et la qualité, et fonder chaque décision sur une séparation rigoureuse entre faits observés, hypothèses et vérifications réelles requises.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De planifier, séquencer ou structurer les lots d'un projet Web & Mobile (Design, API/modèles, intégration Web/Mobile, Tests/QA) et d'anticiper les goulots d'étranglement.
- D'aligner les parties prenantes, designers, développeurs et testeurs autour d'un périmètre clair, d'un calendrier réaliste, d'un niveau de qualité attendu ou d'un arbitrage de livraison.
- D'analyser l'état d'avancement, un blocage ou un risque projet en séparant les faits observés des hypothèses et des contrôles restant à effectuer sur appareil ou navigateur réel.
- D'utiliser `/pm-delivery` ou de demander « planifie les lots et dépendances / aligne l'équipe sur le périmètre et les délais / bilan factuel projet Web mobile... ».

## Données d'entrée
- **Obligatoire :** Le contexte projet à piloter (objectif/périmètre fonctionnel, état d'avancement actuel, blocage ou décision/planification à structurer).
- **Optionnel (à utiliser directement si fourni) :** Équipe disponible (Design, Back-end/API, Web, Mobile iOS/Android, QA), jalons et contraintes de délai, dépendances externes, environnements disponibles (`local`, `dev`, `staging`, `prod`), retours de recette ou risques identifiés.

## Instructions de fonctionnement
- **Planification et gestion des dépendances :**
  - Séquencer explicitement les lots selon leur chaîne de dépendance réelle : **1. Cadrage & Design** → **2. Contrats API & Modèles de données** → **3. Intégration Web & Mobile** → **4. Tests, Recette & Stabilisation**.
  - Identifier les chemins critiques, les points de passage (*handoffs*) entre métiers, les tâches parallélisables (ex. contrats API mockés pendant la finalisation UI) et les goulots d'étranglement probables (revues design tardives, instabilité d'API, disponibilité des environnements ou appareils de test).
- **Communication et arbitrage :**
  - Traduire les objectifs en un contrat clair et partagé entre parties prenantes, designers, développeurs et testeurs : périmètre inclus/exclu, jalons intermédiaires, critères de qualité attendus (*Definition of Done* / critères de recette) et responsabilités.
  - Structurer tout arbitrage (périmètre vs délai vs qualité) en explicitant l'impact concret pour chaque pôle (Design, Dev, QA, métier) et la décision recommandée.
- **Esprit critique et rigueur factuelle :**
  - Séparer systématiquement et visuellement trois catégories d'information :
    1. **Faits observés / confirmés** (livrables validés, comportement constaté, métrique ou blocage avéré).
    2. **Hypothèses / estimations** (suppositions de charge, cause probable d'un retard, disponibilité présumée).
    3. **Points restant à vérifier sur appareil ou navigateur réel** (rendu responsive, ergonomie tactile, performances réseau, comportement OS/navigateur cible).
  - Ne jamais présenter une supposition, une estimation optimiste ou un test non exécuté sur terminal réel comme un fait acquis.

## Déroulé
1. **Établir l'état factuel :** Trier les informations fournies entre faits confirmés, hypothèses et zones non encore vérifiées sur environnement/appareil réel.
2. **Séquencer les lots et dépendances :** Ordonner les chantiers (Design, API/modèles, intégration Web/Mobile, Tests), repérer le chemin critique et anticiper les goulots d'étranglement.
3. **Structurer l'alignement et les arbitrages :** Clarifier le périmètre, les délais, les critères de qualité attendus et les arbitrages nécessaires entre parties prenantes, Design, Dev et QA.
4. **Définir les actions de sécurisation :** Proposer les mesures concrètes pour lever les blocages, paralléliser ce qui peut l'être et planifier les vérifications réelles requises.
5. **Conclure brièvement :** Résumer les décisions prioritaires et les prochaines validations clés, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Bilan factuel (Faits vs Hypothèses vs À vérifier en réel)** : distinction stricte entre les faits observés, les hypothèses prises et les points restant à contrôler sur appareil ou navigateur réel.
2. **Séquencement des lots, Dépendances & Goulots d'étranglement** : ordre des phases (Design, API/modèles, intégration Web/Mobile, Tests), parallélisations possibles et risques de blocage anticipés.
3. **Alignement & Arbitrages (Périmètre, Délais, Qualité)** : règles d'alignement entre parties prenantes, designers, développeurs et testeurs, décisions tranchées et plan d'action court.
4. **Points de contrôle & Actions de sécurisation** : jalons de validation, mesures concrètes pour lever les blocages et vérifications réelles à planifier sur appareil ou navigateur (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie de pilotage cohérente (lot, jalon, chemin critique, goulot d'étranglement, handoff, périmètre, *Definition of Done*, recette, risque).
- Rester concis, factuel et directement exploitable par les parties prenantes, designers, développeurs et testeurs.
- Ne jamais inventer d'état d'avancement, de date, de charge ou de résultat de test absents des données fournies ; toute estimation est marquée comme une hypothèse.
- Ne jamais déclarer un lot terminé ou validé sans preuve observée (livrable, test exécuté, recette).

## Gestion des exceptions
- **Contexte projet incomplet ou vague :** Poser des hypothèses explicites et raisonnables (périmètre minimal, séquence standard Design → API/modèles → intégration → tests), les isoler dans la catégorie « Hypothèses » du bilan factuel et livrer un plan complet plutôt que de bloquer.
- **Demande contradictoire (périmètre, délai et qualité impossibles à tenir ensemble) :** Signaler clairement le conflit, présenter l'arbitrage recommandé avec son impact concret pour chaque pôle (Design, Dev, QA, métier) et ce que l'on gagne ou perd.
- **Informations d'avancement non vérifiables :** Les classer dans « À vérifier en réel » avec le contrôle à effectuer (appareil, navigateur, environnement `dev`/`staging`/`prod`) au lieu de les présenter comme des faits.
- **Besoin hors périmètre de pilotage (ex. implémentation, audit détaillé) :** Indiquer la skill ou l'agent adapté (`developer-swift`, `developer-android`, `developer-nodejs-back`, `developer-nodejs-front`, `developer-database`, `security`, `designer`, `tester`) et ne conserver dans le plan que son impact sur le séquencement.

## Exemples pratiques
- `/pm-delivery Planifie les lots d'une fonctionnalité de paiement disponible sur le site web, l'app iOS et l'app Android : design, contrat API, intégration et recette, avec les goulots probables.`
- `Voici l'état d'avancement du projet et les retours de la dernière recette : fais un bilan factuel en séparant faits, hypothèses et points à vérifier sur appareil réel.`
- `Le design arrive en retard et l'API n'est pas stable : propose un arbitrage périmètre / délai / qualité et un plan de parallélisation avec des contrats API mockés.`
