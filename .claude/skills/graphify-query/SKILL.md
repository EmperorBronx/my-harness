---
name: querying-graphify-knowledge-graph
description: Queries the repository's graphify knowledge graph with query (BFS, --dfs, --budget), path, explain and section, formulates good questions, reads a subgraph with its EXTRACTED/INFERRED/AMBIGUOUS confidence tags, and falls back to targeted file reads when the graph is insufficient. Use when answering a question about the structure, relations or location of content in the repository before using grep or Read.
---

# Querying the graphify knowledge graph

## Objectif principal
Répondre à une question sur la structure ou les relations du dépôt à partir du graphe (`graphify-out/graph.json`), renvoyer les fichiers et lignes utiles, puis ne lire les fichiers bruts qu'aux lignes localisées.

## Déclencheurs
Activer cette skill lorsque :
- Une question porte sur « où est défini X », « qu'est-ce qui appelle Y », « comment X est relié à Z », l'architecture ou le contenu d'une section Markdown.
- Un agent s'apprête à faire un grep ou à lire des fichiers pour explorer le dépôt alors que `graphify-out/graph.json` existe.
- Un hook graphify rappelle d'interroger le graphe.
- D'utiliser `/graphify-query`, commande proposée, à confirmer (la skill tierce `/graphify query "<question>"` existe déjà et reste distincte).

## Données d'entrée
- **Obligatoire :** la question, ou deux concepts à relier.
- **Optionnel :** un nœud de départ, le budget de tokens, le mode (large ou chemin précis).

## Instructions de fonctionnement
Le binaire est `.venv/bin/graphify` (hors PATH). Toutes les commandes ci-dessous figurent dans `.venv/bin/graphify --help` ou dans `.claude/skills/graphify/SKILL.md` ; le détail (expansion de la question, repli NetworkX, `save-result`) est dans `.claude/skills/graphify/references/query.md` : ne le duplique pas, lis-le au besoin.

- **Vérifier d'abord** que `graphify-out/graph.json` existe. Sinon, ne pas bâtir de graphe : grep et Read ciblés, et signaler au manager que le graphe est absent (décision dans `graphify-manager`).
- **`query`** (traversée BFS par défaut) :
  - `.venv/bin/graphify query "<question>"` : contexte large, voisins les plus proches d'abord.
  - `--dfs` : suivre une chaîne ou un chemin de dépendances précis.
  - `--budget N` : plafonner la sortie à N tokens (2000 par défaut). `--depth N` (1 à 6, 2 par défaut) et `--seed X` (partir du nœud X, par id, libellé ou chemin) existent dans l'aide du CLI.
  - Codes de sortie (aide du CLI) : 0 réponse, 3 nom ambigu (candidats listés), 4 aucun nœud ne correspond.
- **`path`** : `.venv/bin/graphify path "<A>" "<B>"` donne le plus court chemin entre deux concepts ; `--undirected` ignore le sens des arêtes.
- **`explain`** : `.venv/bin/graphify explain "<concept>"` décrit un nœud et ses voisins (les 20 plus connectés ; `--all` pour tout lister).
- **`section`** : `.venv/bin/graphify section "<titre>"` imprime le texte d'une section Markdown (titre et sous-sections) ; `"docs/api.md#Titre"` choisit le titre dans un fichier précis ; `--max-chars N` (8000 par défaut). Il évite d'ouvrir le fichier `.md`.
- **Bien formuler la question**
  - Le matching est littéral (sous-chaîne, insensible à la casse, pondéré) : pas de synonymes ni de traduction (`references/query.md`). Reprendre les mots des libellés du graphe : noms de fichiers, titres de sections, noms de skills et d'agents.
  - Une question courte avec 2 à 4 mots-clés distinctifs vaut mieux qu'une phrase longue. Si 0 résultat : reformuler avec un autre mot du domaine, ou partir d'un nom de fichier.
  - Relations : `path` (A vers B) ; chaîne précise : `query --dfs` ; vue d'un concept : `explain`.
- **Lire un sous-graphe**
  - Chaque relation porte une confiance : **EXTRACTED** (trouvée directement dans la source), **INFERRED** (déduite, à confirmer), **AMBIGUOUS** (incertaine, ne jamais l'affirmer sans vérifier). Source : `.claude/skills/graphify/SKILL.md` (« Honesty Rules »).
  - Citer `source_location` (fichier et ligne) quand il est fourni ; ne répondre qu'avec ce que la sortie contient.
- **Quand le graphe est insuffisant** : aucun nœud, nœud ambigu non résolu, résultat tronqué par le budget, ou graphe visiblement périmé (fichier plus récent que `graph.json`). Alors : dire que le graphe ne suffit pas, puis Read ciblé sur les lignes localisées (ou grep pour une chaîne exacte), et signaler au manager si une mise à jour du graphe est utile.
- **Vue d'ensemble** : `graphify-out/GRAPH_REPORT.md` (God Nodes, Surprising Connections, Suggested Questions, communautés) uniquement pour une revue d'architecture large ; `graphify-out/wiki/index.md` pour naviguer s'il existe (il n'existe que si l'export wiki a été lancé, `.venv/bin/graphify export wiki` ; absent à ce jour, à vérifier avec Glob).

## Déroulé
1. Vérifier l'existence de `graph.json`.
2. Choisir la commande (`query`, `path`, `explain`, `section`) et formuler la question avec les mots du graphe.
3. Exécuter, lire le sous-graphe, noter les niveaux de confiance.
4. Si insuffisant, reformuler une fois, puis Read ciblé sur les lignes localisées.
5. Répondre avec fichiers, lignes et niveau de confiance ; signaler un graphe périmé.

## Format de sortie
1. **Réponse** : 2 à 5 phrases.
2. **Fichiers et lignes utiles** : liste `chemin:ligne` issue du graphe.
3. **Confiance** : relations EXTRACTED / INFERRED / AMBIGUOUS utilisées.
4. **Limites** : graphe insuffisant ou périmé, lectures complémentaires faites.

## Règles de qualité
- Interroger le graphe avant tout grep, recherche ou lecture de source quand `graph.json` existe.
- N'inventer aucune arête ni aucun nœud ; une relation AMBIGUOUS est présentée comme telle.
- Ne rien écrire hors `graphify-out/` ; ne pas lancer `save-result` sans demande (il écrit dans `graphify-out/memory/`).
- Ne pas lancer de mise à jour du graphe : c'est le rôle de `graphify-update`, sur décision du manager.

## Gestion des exceptions
- **Exit 4 (aucun nœud)** : reformuler avec un autre mot du libellé ; sinon Read ciblé.
- **Exit 3 (ambigu)** : relancer avec un nom plus précis (chemin du fichier) ou `--seed`.
- **`graph.json` absent** : voir `graphify-manager` (arbre de décision) ; grep et Read en attendant.
- **Chemin avec espace** : les commandes `.venv/bin/graphify` directes n'utilisent pas `$(cat graphify-out/.graphify_python)` ; elles ne sont pas concernées par le piège décrit dans `graphify-update` (le repli NetworkX de `references/query.md`, lui, l'est : ne pas l'utiliser ici sans guillemets).

## Exemples pratiques
- `.venv/bin/graphify query "developer-android-libs-security manager"`
- `.venv/bin/graphify path "manager.md" "developer-android-libs-security.md"`
- `.venv/bin/graphify explain "security-manager"`
- `.venv/bin/graphify section "Skills à charger avant d'agir"`
- `/graphify-query Quels fichiers citent la skill graphify-manager ?`

## Sources
- `.claude/skills/graphify/SKILL.md` et `references/query.md` (skill tierce), consultés le 2026-11-28.
- `.venv/bin/graphify --help` (sections `query`, `path`, `explain`, `section`), exécuté le 2026-11-28.
