---
name: managing-graphify-knowledge-graph
description: Guides the manager on the repository's graphify knowledge graph: when to query it instead of grep/Read, when the graph must be updated (code vs Markdown vs deletions vs branch changes), how to batch updates at the end of a work batch, which cost to announce to the user, what rule to put in sub-agent briefs, and how the .claude/settings.json hooks behave. Use when deciding whether to refresh the graph, briefing agents that explore code, or delegating a graph operation to the graphify agent.
---

# Managing the graphify knowledge graph

## Objectif principal
Permettre au manager de décider, en fin de lot, s'il faut mettre à jour le graphe de connaissances, à quel coût, avec quel accord de l'utilisateur, et de déléguer l'opération à l'agent `graphify` (jamais aux autres agents).

## Déclencheurs
Activer cette skill lorsque :
- Un lot de travail se termine (livraison, correction, création de skills ou d'agents) et que le graphe pourrait être périmé.
- Le manager rédige un brief pour un agent qui explore du code ou de la documentation du dépôt.
- L'utilisateur parle de graphify, du graphe, de `graphify-out/`, de `GRAPH_REPORT.md` ou d'un message de hook graphify.
- Un agent signale « le graphe est à mettre à jour ».
- D'utiliser `/graphify-manager`, commande proposée, à confirmer.

## Données d'entrée
- **Obligatoire :** la liste des fichiers créés, modifiés ou supprimés pendant le lot (sortie de `git status` ou rapports des agents).
- **Optionnel :** branche courante et changement de branche récent, état de `graphify-out/` (rapport de l'agent `graphify`), budget de coût accepté par l'utilisateur.

## Instructions de fonctionnement
- **Arbre de décision**
  1. `graphify-out/graph.json` n'existe pas : ne pas bâtir de graphe de ta propre initiative. Pour une recherche ponctuelle, grep et Read suffisent (la skill tierce `graphify` le dit : un graphe vaut le coup pour de nombreuses questions, un corpus vaste ou des liens que le texte ne montre pas). Propose la construction à l'utilisateur en annonçant le coût (voir plus bas).
  2. `graph.json` existe : interroger d'abord le graphe (agent `graphify`, skill `graphify-query`), puis Read ciblé sur les lignes localisées. Utiliser grep seulement pour une recherche textuelle exacte que le graphe ne peut pas faire (chaîne littérale, motif).
  3. Le graphe est jugé périmé ou une réponse semble fausse : demander à l'agent `graphify` de vérifier l'état (existence, date, fichiers modifiés depuis) avant de décider.
- **Matrice : quand mettre à jour**

| Changement du lot | Opération | Coût | Accord de l'utilisateur |
|---|---|---|---|
| Code modifié ou ajouté (Kotlin, Swift, TypeScript, etc.) | `.venv/bin/graphify update .` (AST, sans modèle) | Aucun appel à un modèle | Non |
| Markdown, docs, skills ou agents modifiés | Mise à jour sémantique `--update` (incrémentale) | Élevé : le contenu des fichiers est envoyé à un modèle (voir « Coût ») | **Oui, avant lancement** |
| Fichiers supprimés | `--force` (reconstruction autorisant la réduction du graphe) | Dépend du contenu à ré-extraire ; la variante `update . --force` sert au code seul | Oui si la variante sémantique est nécessaire |
| Changement de branche ou gros merge | Vérifier l'état, puis AST `update .` ; sémantique seulement si des docs ont changé | Voir lignes précédentes | Selon la ligne applicable |
| Seuls des fichiers temporaires ou `graphify-out/` ont changé | Aucune | Aucun | Non |

  Source des commandes : `.claude/skills/graphify/SKILL.md` (Usage) et `.claude/skills/graphify/references/update.md`. Que `update .` sans modèle traite ou ignore les changements de Markdown : **à vérifier** (la doc du CLI parle de « code files » ; `references/hooks.md` dit que le hook post-commit ignore les changements de docs).
- **Regrouper les mises à jour** : une seule mise à jour en fin de lot, déclenchée par le manager, plutôt qu'une par agent. Les agents signalent « graphe à mettre à jour » dans leur rapport ; le manager agrège, décide, puis délègue une fois à l'agent `graphify`. Les agents `developer-*`, `designer`, `security`, `tester` et les bibliothécaires ne lancent plus `graphify update`.
- **Coût à annoncer à l'utilisateur**
  - Mise à jour AST : « sans appel à un modèle, quelques secondes » (durée exacte non mesurée ici, à vérifier).
  - Mise à jour sémantique : annoncer qu'elle envoie le contenu des fichiers Markdown modifiés à un modèle ; ordre de grandeur de référence dans `docs/installation.md` (section 5) : environ 390 000 tokens de sous-agents pour une extraction complète de 51 fichiers et 43 000 mots ; une mise à jour incrémentale ne ré-extrait que les fichiers modifiés (`references/update.md`). La skill tierce affiche aussi le coût dans `graphify-out/cost.json`.
  - Piège de l'espace dans le chemin : voir `graphify-update`. Ne promets pas que le pipeline sémantique fonctionne ici.
- **Règle à inclure dans les briefs des sous-agents qui explorent du code** (reprise du `CLAUDE.md` du dépôt, généré par `graphify claude install` et non modifiable) : « Quand `graphify-out/graph.json` existe, lance `.venv/bin/graphify query "<question>"` avant ton premier grep, ta première recherche ou la lecture d'un fichier source pour une question sur le code. Lis les fichiers bruts seulement aux lignes que le graphe ou une lecture précédente a localisées. Utilise `.venv/bin/graphify path "<A>" "<B>"` pour les relations et `.venv/bin/graphify explain "<concept>"` pour un concept. Ne lance pas `graphify update` : signale au manager que le graphe est à mettre à jour. »
- **Hooks de `.claude/settings.json` (à comprendre, ne pas modifier)**
  - `PreToolUse` sur `Bash|Grep` : exécute `graphify hook-guard search` ; sur `Read|Glob` : `graphify hook-guard read`. Constat observé dans ce dépôt : avant ces outils, le hook ajoute au contexte un rappel d'utiliser `graphify query/explain/path` et, quand il le peut, la liste des nœuds du graphe pour le fichier lu.
  - `SessionStart` avec le filtre `compact` : exécute `graphify hook-guard compact` après un compactage de contexte ; sa sortie exacte n'a pas été observée (**à vérifier**, probablement un rappel de l'existence du graphe).
  - `references/hooks.md` (source-read freshness) : un fichier plus récent que `graph.json` est considéré comme potentiellement périmé (rappel adouci) ; un marqueur `needs_update` adoucit toujours le garde ; un mode strict peut refuser la première lecture d'un fichier source (« strict-mode first-read deny »). Le mode actif ici est **à vérifier**.
  - Les hooks utilisent le chemin absolu du binaire `.venv/bin/graphify` ; ils ne mettent pas le graphe à jour.

## Déroulé
1. Rassembler la liste des changements du lot (rapports des agents, `git status`).
2. Classer chaque changement dans la matrice ; retenir l'opération la plus coûteuse nécessaire.
3. Si aucune mise à jour n'est nécessaire, consigner en une phrase pourquoi.
4. Si une opération sémantique ou `--force` est nécessaire, annoncer le coût à l'utilisateur et attendre son accord.
5. Déléguer à l'agent `graphify` avec un brief autonome : opération, accord de coût (oui/non, par l'utilisateur), vérification demandée avant et après.
6. Relire le rapport : n'accepter « graphe à jour » qu'avec la sortie réelle de la commande.

## Format de sortie
Décision en 4 lignes :
1. **Changements du lot** : code / Markdown / suppressions / branche / rien.
2. **Opération retenue** : commande ou « aucune » avec la raison en une phrase.
3. **Coût annoncé et accord** : sans modèle, ou coût sémantique et accord de l'utilisateur obtenu.
4. **Délégation** : brief envoyé à l'agent `graphify`, ou justification de l'absence de mise à jour.

## Règles de qualité
- Un seul demandeur de mise à jour : le manager, via l'agent `graphify`. Jamais par un agent de développement, de design, de sécurité ou de test.
- Jamais d'extraction sémantique ni de `--force` sans l'accord de l'utilisateur.
- Citer uniquement des commandes présentes dans la skill tierce `graphify` ou `.venv/bin/graphify --help` ; sinon marquer « à vérifier ».
- Ne modifier ni `.claude/skills/graphify/`, ni `.claude/settings.json`, ni `CLAUDE.md`.
- Ne pas affirmer que le graphe est à jour sans sortie de commande observée.

## Gestion des exceptions
- **Graphe absent :** proposer la construction avec le coût ; en attendant, grep et Read.
- **Échec de mise à jour (chemin avec espace, erreur d'interpréteur) :** voir `graphify-update` ; ne pas retenter en boucle, remonter l'échec à l'utilisateur.
- **Mise à jour refusée par l'utilisateur :** consigner que le graphe est périmé pour les Markdown modifiés et le préciser dans les briefs suivants (le graphe reste fiable pour le code mis à jour par AST).
- **Réponse du graphe contredite par le code :** traiter le code comme source de vérité et signaler le graphe comme périmé.

## Exemples pratiques
- `/graphify-manager Le lot a modifié 12 fichiers Kotlin et 3 skills Markdown : que mettre à jour ?`
- `Aucune mise à jour du graphe : seuls des fichiers sous graphify-out/ ont changé.`
- `Brief pour developer-android : inclure la règle « interroger le graphe avant grep ».`

## Sources
- `.claude/skills/graphify/SKILL.md` et `.claude/skills/graphify/references/update.md`, `hooks.md`, `query.md` (skill tierce), lus le 2026-11-28.
- `.venv/bin/graphify --help`, exécuté le 2026-11-28.
- `.claude/settings.json`, `CLAUDE.md` et `docs/installation.md` (section 5) du dépôt.
