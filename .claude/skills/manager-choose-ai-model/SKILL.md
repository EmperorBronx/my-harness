---
name: routing-tasks-to-optimal-ai-models
description: Evaluates task complexity, context size, risk, latency, and modality to select the optimal AI model tier before delegating a task to a specialized agent or skill. Use when acting as an AI manager routing work, optimizing model cost versus reasoning depth, or preparing task delegation briefs.
---

# Routing Tasks to Optimal AI Models

## Objectif principal
Évaluer objectivement la nature, la complexité et les contraintes d'une tâche afin de sélectionner le profil de modèle d'IA le plus pertinent (coût, latence, capacité de raisonnement, fenêtre de contexte, multimodalité) avant de formuler le brief de délégation prêt à exécuter.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou recommander quel modèle d'IA utiliser avant de lancer ou déléguer une tâche.
- D'agir comme un manager / routeur d'agents IA pour répartir des tâches entre plusieurs modèles (rapide/économique, équilibré, raisonnement avancé, vision/multimodal).
- D'optimiser le compromis coût / vitesse / précision avant d'exécuter un workflow ou une skill spécialisée.
- D'utiliser `/route-model` ou de demander « quel modèle IA choisir pour... / délègue cette tâche au bon modèle... ».

## Données d'entrée
- **Obligatoire :** La description de la tâche à déléguer (et, si pertinent, la skill ou l'agent exécutant envisagé).
- **Optionnel (à utiliser directement si fourni) :** Modèles disponibles dans l'environnement (ex. familles Claude Haiku/Sonnet/Opus, GPT mini/standard/reasoning, Gemini Flash/Pro, modèles locaux), contrainte de budget ou de latence, volume des données/code en entrée, niveau de criticité.

## Instructions de fonctionnement
- **Grille d'évaluation de la tâche (5 critères) :**
  1. **Profondeur de raisonnement :** Exécution déterministe/formatage vs logique multi-étapes vs arbitrage architectural, débogage complexe ou synthèse ambiguë.
  2. **Volume et structure du contexte :** Court prompt isolé vs plusieurs fichiers/spécifications vs vaste base de code ou corpus documentaire.
  3. **Criticité et coût de l'erreur :** Brouillon/exploration (faible risque) vs production/sécurité/règles métier critiques (haut risque).
  4. **Modalité requise :** Texte pur, génération/audit de code, analyse d'images/maquettes UI, ou génération structurée.
  5. **Exigence de latence et coût :** Temps réel / traitement par lots volumineux vs tâche unitaire à forte valeur ajoutée.
- **Matrice de sélection des profils de modèles (indépendante des versions éphémères) :**
  - **Niveau 1 — Rapide & Économique** *(ex. Claude Haiku, GPT-mini/nano, Gemini Flash)* : classification, routage simple, extraction structurée, reformulation, génération de tests unitaires simples ou tâches répétitives à faible ambiguïté.
  - **Niveau 2 — Équilibré & Polyvalent** *(ex. Claude Sonnet, GPT standard, Gemini Pro standard)* : développement quotidien (SwiftUI, Jetpack Compose, Web, Node.js), rédaction de user stories, revues UI/UX standards, refactoring ciblé et exécution de skills bien cadrées.
  - **Niveau 3 — Raisonnement Avancé & Haute Fiabilité** *(ex. Claude Opus, modèles o-series/reasoning, Pro thinking)* : conception d'architecture système, débogage multi-couches ou concurrence complexe (ex. Swift 6 strict concurrency), arbitrages produit/techniques critiques, audit approfondi de cohérence ou décomposition de projets transverses.
  - **Niveau 4 — Multimodal / Vision & Long Contexte** *(ex. modèles natifs vision + large fenêtre de contexte)* : analyse de captures d'écran mobile/web, comparaison maquette vs rendu réel, ingestion de spécifications volumineuses ou logs complets.
- **Règles de décision :**
  - Appliquer le principe du **modèle juste suffisant** : ne pas sur-dimensionner pour une tâche simple, mais basculer immédiatement vers un niveau supérieur dès qu'il y a ambiguïté forte, dépendances croisées ou impact production.
  - Si une tâche comporte plusieurs phases (ex. cadrage complexe puis exécution répétitive), recommander une **stratégie hybride** (modèle de raisonnement pour le plan/arbitrage, modèle équilibré ou rapide pour l'exécution des sous-tâches).
  - Si l'utilisateur a fourni une liste précise de modèles autorisés, mapper strictement la recommandation sur cette liste sans inventer de capacités.

## Déroulé
1. **Qualifier la tâche :** Analyser l'objectif, les entrées, les ambiguïtés et le risque d'erreur selon les 5 critères.
2. **Sélectionner le niveau de modèle :** Déterminer le profil optimal (Niveau 1 à 4 ou stratégie hybride) et identifier un modèle de repli (fallback) si contrainte de coût ou de disponibilité.
3. **Associer la skill exécutante (si applicable) :** Vérifier si une skill spécialisée du catalogue doit accompagner le modèle choisi.
4. **Rédiger le brief de délégation :** Préparer un prompt de délégation clair, borné et directement exploitable par le modèle/agent cible.
5. **Conclure brièvement :** Livrer la décision de routage sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Décision de routage modèle** : profil retenu (et modèle concret correspondant), modèle de repli, et justification synthétique selon les 5 critères (3 à 5 puces maximum).
2. **Analyse de risque & compromis** : pourquoi un modèle plus léger serait insuffisant ou pourquoi un modèle plus lourd serait superflu.
3. **Configuration de délégation** :
   - **Skill / Rôle cible** : compétence à activer pour l'exécution.
   - **Stratégie (mono-modèle ou hybride)** : découpage éventuel si plusieurs phases ont des besoins différents.
4. **Brief de délégation prêt à l'emploi** : bloc de prompt optimisé pour le modèle sélectionné, incluant contexte, contraintes et format de sortie attendu.

## Règles de qualité
- Éviter de figer des numéros de versions obsolètes dans les règles générales ; raisonner par profil de capacité et exemples de gammes actives.
- Justifier chaque choix de modèle par des critères factuels liés à la tâche (raisonnement, contexte, risque, latence, modalité).
- Ne jamais inventer d'accès automatique à des API ou d'exécution autonome non supportée par l'environnement.

## Gestion des exceptions
- **Tâche sous-spécifiée ou ambiguë :** Recommander par défaut un modèle **Niveau 2 (Équilibré)** pour un premier cadrage rapide, en précisant quel seuil ferait basculer vers le **Niveau 3 (Raisonnement avancé)**.
- **Catalogue de modèles restreint fourni par l'utilisateur :** Arbitrer uniquement parmi les modèles listés par l'utilisateur et signaler toute limite éventuelle (ex. absence de vision ou fenêtre de contexte réduite).
- **Tâche composite (planification + production en masse) :** Proposer systématiquement un routage en deux temps (modèle de raisonnement pour structurer, modèle rapide/équilibré pour produire).

## Exemples pratiques
- `/route-model Je dois analyser un crash log iOS complexe impliquant des data races Swift 6 et proposer un correctif architectural.`
- `Quel modèle IA choisir avant de déléguer la génération de 40 descriptions de produits e-commerce à partir d'un tableau CSV ?`
- `Agis en manager IA : choisis le bon modèle et prépare la délégation pour auditer les défauts UI/UX d'une capture d'écran mobile face à nos user stories.`
