---
name: updating-graphify-knowledge-graph
description: Updates or rebuilds the repository's graphify knowledge graph with update . (AST, no model), --update (semantic, incremental), --force, --cluster-only and --watch, with before/after checks and the known failure modes, including the unquoted-path pitfall caused by the space in the project path. Use when the manager asks the graphify agent to refresh the graph after changes.
---

# Updating the graphify knowledge graph

## Objectif principal
Mettre à jour le graphe à la demande du manager avec l'opération la moins coûteuse suffisante, vérifier l'état avant et après, et rendre compte avec la sortie réellement observée.

## Déclencheurs
Activer cette skill lorsque :
- Le manager demande à l'agent `graphify` de mettre à jour ou de reconstruire le graphe (décision prise selon `graphify-manager`).
- Il faut vérifier l'état du graphe (existence, date, fichiers modifiés depuis).
- Une mise à jour échoue et doit être diagnostiquée.
- D'utiliser `/graphify-update`, commande proposée, à confirmer (distincte de la skill tierce `/graphify <chemin> --update`).

## Données d'entrée
- **Obligatoire :** l'opération demandée (AST, sémantique, `--force`, `--cluster-only`) et, pour tout ce qui n'est pas l'AST, l'accord explicite de coût transmis par le manager.
- **Optionnel :** la liste des fichiers modifiés dans le lot.

## Instructions de fonctionnement
Le binaire est `.venv/bin/graphify` (hors PATH). Le détail des pipelines est dans `.claude/skills/graphify/SKILL.md` et `.claude/skills/graphify/references/update.md` (et `add-watch.md`, `hooks.md`) : ne le duplique pas.

- **Opérations**

| Opération | Commande | Modèle ? | Statut ici |
|---|---|---|---|
| Mise à jour AST (code) | `.venv/bin/graphify update .` ; `--force` (écrase même si moins de nœuds, ou `GRAPHIFY_FORCE=1`), `--no-cluster` (aide du CLI) | Non | **Connue pour fonctionner** (c'est celle utilisée par les agents jusqu'ici) |
| Mise à jour sémantique incrémentale | `/graphify . --update` (skill tierce, `references/update.md`) | Oui (sous-agents ou Gemini si une clé est déjà définie) | **Non vue fonctionner ici** (voir piège) |
| Reconstruction complète avec réduction autorisée | `/graphify . --force` (skill tierce) | Oui | Non vue fonctionner ici |
| Re-clustering seul | `.venv/bin/graphify cluster-only .` (équivalent de `--cluster-only`, nomme les communautés avec un LLM sauf `--no-label`) | Éventuellement (nommage) | À vérifier |
| Surveillance automatique | `--watch` (skill tierce, `references/add-watch.md`) : code seul reconstruit sans modèle ; docs : pose un drapeau et demande `--update` | Non pour le code | Processus de fond : ne pas lancer sans demande |

- **PIÈGE DOCUMENTÉ : espace dans le chemin du projet.** Le chemin du projet contient une espace (« IA Projet »). La skill tierce utilise `$(cat graphify-out/.graphify_python)` sans guillemets dans tous ses blocs bash : la commande se coupe à l'espace et le pipeline complet échoue (documenté dans `docs/installation.md`, section 5, « Chemin avec espaces »). Seule la mise à jour AST `.venv/bin/graphify update .` est connue pour fonctionner ici. **Ne prétends pas que le pipeline sémantique fonctionne sans l'avoir vu fonctionner** ; en cas de demande sémantique, annonce le risque d'échec au manager avant de commencer, et propose soit un chemin sans espace (décision de l'utilisateur), soit de s'en tenir à l'AST.
- **Vérifications avant**
  1. `graphify-out/graph.json` existe (Glob ou `ls`) ; sinon, une construction complète est nécessaire (accord de coût requis).
  2. Date de `graphify-out/graph.json` (`ls -l`) et fichiers modifiés depuis (`git status`, `git diff --stat`).
  3. Nombre de nœuds si disponible : seule la sortie d'une mise à jour l'affiche (« Graph: N nodes, M edges ») ; ne pas en déduire un nombre d'une autre commande. L'en-tête de `GRAPH_REPORT.md` peut le contenir (à vérifier).
  4. Accord de coût présent dans le brief pour toute opération autre que l'AST.
- **Vérifications après**
  1. Coller la sortie réelle de la commande ; relever le nombre de nœuds et d'arêtes affiché.
  2. Date de `graphify-out/graph.json` mise à jour.
  3. Un échantillon : `.venv/bin/graphify query "<nom d'un fichier modifié>"` retrouve le fichier (graphe cohérent).
  4. Signaler une réduction du nombre de nœuds : le garde-fou refuse d'écraser un graphe plus grand (« refused to shrink », `SKILL.md` Step 4) ; `--force` n'est permis qu'après suppression volontaire de fichiers et avec l'accord du manager.
- **Échecs connus**
  - Chemin avec espace : voir le piège ci-dessus.
  - « No files changed since last run. Nothing to update. » : pas une erreur ; rien à faire (`references/update.md`).
  - « Graph is empty » : extraction sans nœud ; ne rien écraser, remonter l'échec.
  - « refused to shrink graphify-out/graph.json » : suppression de fichiers ; voir `--force`.
  - `.graphify_python` manquant : le garde « Interpreter guard » de `SKILL.md` recrée le fichier ; dépend du piège de l'espace, à vérifier.
  - Mise à jour AST qui n'indexe pas les changements de Markdown : comportement à vérifier (le CLI décrit « re-extract code files »).
- **Clés d'API** : graphify ne lit que `GEMINI_API_KEY`/`GOOGLE_API_KEY` ; ne jamais demander, saisir ni écrire une clé dans le dépôt.

## Déroulé
1. Lire le brief : opération et accord de coût.
2. Vérifications avant.
3. Si l'opération n'est pas l'AST et qu'aucun accord explicite n'est présent : s'arrêter, annoncer le coût attendu et demander l'accord au manager.
4. Exécuter la commande et capturer la sortie.
5. Vérifications après.
6. Rendre compte.

## Format de sortie
1. **Opération** : commande exacte exécutée (ou « non exécutée » et pourquoi).
2. **Sortie observée** : collée telle quelle (extrait utile).
3. **État avant / après** : présence de `graph.json`, date, nombres de nœuds et d'arêtes si affichés.
4. **Coût** : « sans modèle » ou tokens affichés (`graphify-out/cost.json` à vérifier).
5. **Échecs et suite** : erreurs, risques, recommandation au manager.

## Règles de qualité
- Ne jamais annoncer une mise à jour réussie sans sortie observée.
- Ne jamais lancer une extraction sémantique ni `--force` sans l'accord explicite du manager transmis dans le brief.
- Écrire uniquement dans `graphify-out/` (via la commande graphify) ; ne pas modifier `.claude/skills/graphify/`, `.claude/settings.json`, `CLAUDE.md`.
- Une seule mise à jour par lot, à la demande du manager.

## Gestion des exceptions
- **Sortie vide ou ambiguë :** dire que la réussite n'est pas confirmée.
- **Opération sémantique demandée sans accord :** refuser poliment et renvoyer au manager.
- **Échec lié à l'espace du chemin :** ne pas contourner en modifiant la skill tierce ; proposer un chemin sans espace à l'utilisateur ou l'AST seul.
- **Graphe absent et accord obtenu :** suivre `SKILL.md` de la skill tierce, en signalant le risque de l'espace dès le début.

## Exemples pratiques
- `.venv/bin/graphify update .` après modification de fichiers Kotlin.
- `Vérifie l'état du graphe : existe-t-il, quels fichiers ont changé depuis ?`
- `/graphify-update Mise à jour AST en fin de lot.`

## Sources
- `.claude/skills/graphify/SKILL.md`, `references/update.md`, `references/add-watch.md`, `references/hooks.md` (skill tierce), consultés le 2026-11-28.
- `.venv/bin/graphify --help` (`update`, `cluster-only`, `watch`), exécuté le 2026-11-28.
- `docs/installation.md`, section 5 (chemin avec espaces, coût).
