# Luina Harness - Addendum lot 4a : section Projets

Statut : proposition de conception. Complète `SPEC.md` et `ADDENDUM-modeles-openai.md` sans les modifier ; là où cet addendum les contredit, c'est signalé en 1.3 et il prévaut pour la section Projets. Maquettes `23` à `32` (ouvrir `index-projets.html`), styles `hub-projets.css` (à charger après `hub-prune-ambre.css` et `hub-modeles.css`, dont il réutilise `.sheet`, `.form-row`, `.field-error`, `.menu.pop`, `.disclosure`). Noms de dépôts, comptes et chemins des maquettes : exemples fictifs. **Mis à jour le 2026-12-01** : palette « Prune & Ambre » et décisions de l'utilisateur (section 0, qui prévaut sur le reste du document en cas de contradiction).

**(mis à jour 2026-12-01 : revue de sécurité)** Source de vérité : `app/SECURITE-REVUE-PROJETS.md` (décisions §1, constats F-01 à F-28, spikes §3), qui prime sur tout passage contraire. Effets sur la section Projets : pas de signets et un seul entitlement de lecture du panneau (spikes S2 et D9 confirmés, §0.2 et §10) ; retrait d'un projet = suppression de son historique d'agents (90 jours ou 50 exécutions) et de son accord, cohérent avec les écrans 29 et 40 ; **la provenance du dépôt** (« Votre dépôt », « Dépôt tiers », « Dossier existant, auteur inconnu ») est calculée et affichée au lancement d'un agent (`ADDENDUM-agents.md`, écran 34), pas à l'ajout (PJ-14, tranché par défaut) ; identifiant de bundle tranché (PJ-11) ; points ouverts mis à jour en 12 (**TRANCHÉ**, tranchés par défaut, encore ouverts).

Périmètre : cloner, lister, ouvrir le détail, retirer, relocaliser un projet (dépôt GitHub cloné en local), y rattacher des conversations du Chat. Hors périmètre, non conçu et sans emplacement réservé : exécution de code, commits/push, diff, éditeur de fichiers, contexte de dépôt envoyé au modèle. Les agents et leur tableau de bord sont dans `ADDENDUM-agents.md` (lot 4b).

## 0. Mise à jour du 2026-12-01 : palette, décisions, architecture

### 0.1 Palette et jetons

**Solution retenue (la plus simple sans toucher à `redesign/`)** : les maquettes 23 à 42 ne chargent plus `hub.css`. Chacune charge `hub-prune-ambre.css`, puis `hub-modeles.css`, `hub-projets.css` (et `hub-agents.css` pour 33 à 42), puis `hub.js` (`?theme=dark|light`, `?scale=1.5`, inchangé) et `hub-pa.js`. `<html data-palette="prune-ambre">` est posé en dur dans chaque page ; `hub-pa.js` pose `data-theme` d'après la préférence système si `?theme` est absent (même logique que `hub-v2.js`).
- `hub-prune-ambre.css` fait `@import url("redesign/hub-v2.css") layer(v2)` : les **jetons** viennent donc de la source de vérité, sans copie ni modification. Dans une couche, le CSS de `hub-v2.css` est toujours battu par le CSS hors couche : ses composants (conçus pour une autre maquette) ne déforment pas ceux des lots 4a/4b, et aucune valeur de palette n'est redéclarée.
- Le même fichier contient la mise en page du lot 1 portée depuis `hub.css` (couleurs en dur remplacées par des jetons), des **alias** de noms de jetons absents de `hub-v2.css` (`--bg-stage`, `--bg-glass`, `--bg-bubble-user`, `--shadow-float`, `--r-control`, `--r-card`, `--t-large`, tous = jetons v2 existants) et un seul jeton dérivé : `--scrim` (voile des feuilles, `rgba(26,15,30,.30)`, valeur déjà codée en dur dans `.insp-scrim` de `hub-v2.css`).
- `hub-v2.js` n'est **pas** chargé : c'est le script de la maquette interactive du Chat (il exige des identifiants précis, et il attacherait des comportements parasites à `.chip`, `.switch`, `.disclosure`). `hub-pa.js` en reprend uniquement l'activation de la palette et du thème.
- Limite : un composant ajouté plus tard à `hub-v2.css` sous un nom identique à un composant du lot 1 ne sera pas pris en compte (couche) ; c'est voulu.

**Rôles** (CRITIQUE-LOG, « Palette prune & ambre ») : PRUNE = identité (boutons principaux, interrupteurs, focus, sélection, bulle utilisateur, barre de progression du clonage) ; AMBRE = décor (barre d'élément actif, indicateur de génération, curseur, spinner, tags/badges), jamais fond d'un bouton principal, jamais seul porteur de sens ; STATUTS = `--warn` / `--err` / `--ok`, toujours avec icône et libellé.

| Composant (maquette) | Jetons (clair / sombre) |
|---|---|
| Bouton principal « Cloner », « Nouvelle conversation dans ce projet » | fond `--accent` `#7d3f69` / `#9e5a87` ; texte `--fg-on-accent` `#fff` ; survol `--accent-hover` ; focus `--focus-ring` `#7d3f69` / `#e8b0d2` |
| `ProjectRow` (24, 32) | repos : texte `--fg`, `--fg-2` ; survol `--bg-hover` ; sélection `--bg-sel` (prune 13 % / 26 %) **+** barre gauche `--amber` `#b36a00` / `#e8a02c` **+** `aria-current` ; « Dossier introuvable » : `--warn` + icône ⚠ + libellé ; « Clonage en cours » : `--accent-text` `#6f3260` / `#e8b0d2` + libellé |
| Bande réduite (22, 32) | pastille `.chip` : fond `--bg-field`, bord `--border-field`, sélection `--bg-sel` + bord `--accent` ; indicateur de génération `.chip-gen` : `--amber` (décor ; sens porté par l'infobulle et le nom accessible) ; avertissement `.chip-warn` : `--warn` + « ! » |
| Progression du clonage (26) | piste `--bg-hover` + bord `--border-field` ; remplissage `--accent` ; étapes faites `--ok` + ✓ ; spinner `--amber` (libellé « Clonage en cours » présent) |
| `CloneFailureCard` (27) | erreur : fond `--err-bg`, texte/icône `--err`, cadre complet 1,5 px ; avertissement : fond `--warn-bg`, barre gauche 4 px `--warn` ; information : fond `--bg-list`, bord `--border-field` ; titre et icône toujours présents |
| Feuilles (25, 29, 34) | fond `--bg-content`, ombre `--shadow-popover`, voile `--scrim` ; champ en erreur : bord `--err` + icône + message |
| Tag « Manuel » / pastille d'état (`.tag-manual`, `.ptag`) | `--amber-soft` + `--amber-ink` (`#7a4a00` / `#f4c97e`) pour « Manuel » ; `.ptag-proj` : `--bg-sel` + `--accent-text` ; `.ptag-warn` : `--warn-bg` + `--warn` |
| Réglages > GitHub (30) | badges : `--ok-bg`/`--ok`, `--err-bg`/`--err` ; interrupteurs `--accent` |
| Bandeau « prêt » (toast) | fond `--glass-bg`, bouton principal `--accent` ; icône ✓ `--ok` |

Ratios : voir `redesign/CRITIQUE-LOG.md` (calcul manuel de l'auteur de la palette, non confirmé par un outil) pour `--fg-on-accent`/`--accent` (7,53 clair, 4,92 sombre), `--accent-text` sur `--bg-sel` (6,01 / 6,47), `--amber` vs fenêtre (4,02 / 8,3 ; 3,40 clair sur la barre latérale), `--warn` sur `--warn-bg` (6,00 / 8,9), `--err` sur `--err-bg` (5,48 / 6,2), `--ok` sur `--ok-bg` (5,53 / 7,2). **Je n'ai calculé ni mesuré aucun ratio dans cette tâche pour ce lot ; les paires spécifiques aux Projets non couvertes par le journal ne sont pas vérifiées** : `--accent-text` sur `--bg-list` (indicateur « Clonage en cours »), `--amber` sur `--bg-list` (3,71 clair selon le journal, hors cas du chip), `--err` sur `--bg-list` (`.res.is-err`), texte sur `.toast` en verre (dépend du fond), étiquette « Dossier introuvable » (`--warn`) sur `--bg-sel`. À mesurer dans l'app.

### 0.2 Décisions de l'utilisateur intégrées (« comme les recommandations »)

1. **Pas de signets côté app** (écart d'architecture D9) : l'app n'a pas besoin de `files.user-selected.read-write` ni de signets ; le helper non sandboxé lit les dossiers. L'UI ne change pas. **(mis à jour 2026-12-01, spikes S1/S2)** Confirmé : le service non sandboxé lit **tout chemin reçu en texte** ; l'app n'a besoin que de l'entitlement `com.apple.security.files.user-selected.read-only`, **nécessaire et suffisant pour que le panneau de choix de dossier s'affiche** (sans lui, le panneau ne s'ouvre pas). Réserve : le choix réel d'un dossier n'a pas été testé. Un chemin que le helper juge sensible (`PathPolicy`, F-14) est refusé : texte à concevoir (PJ-12). Corrections : §1.3 (ligne ARCHITECTURE), §9 (cas « accès sandbox périmé » supprimé), §10 (sandbox), liste des hypothèses.
2. **Git dépend des Outils en ligne de commande d'Apple** : nouvel état « Outils en ligne de commande manquants » (25 H, rappelé en 27) avant la feuille de clonage ; l'ajout d'un dossier existant reste possible.
3. **Confidentialité** : H7 devient H7 bis (voir `ADDENDUM-agents.md` §8.1) : l'intro de 25 et la note de 30 sont réécrites (« Luina Harness n'envoie pas le contenu du dépôt aux modèles d'IA. Si vous lancez ensuite un agent, le CLI Claude Code enverra à Anthropic ce qu'il lit. »).
4. **Retrait d'un projet (29)** : supprime aussi l'historique de ses exécutions d'agents et son accord d'autonomie complète (par projet) ; grisé si un agent y tourne.
5. **Consentement à l'autonomie complète par projet** : un projet cloné ou ajouté n'est jamais autorisé d'office ; voir 33, 34, 40.
6. **Tableau de bord = sous-vue de Projets** (inchangé) ; contrôle segmenté sous l'en-tête de la liste (23, 24, 26 à 29, 32 : à intégrer, non maquetté ici).
7. **(mis à jour 2026-12-01, revue de sécurité)** Provenance, aperçu avant lancement, mode isolé et protections de l'agent : dans `ADDENDUM-agents.md` (écrans 34 et 40) ; **« Confiance au dépôt » non livré en v1** ; niveaux de confiance par projet, jamais globaux ; historique conservé 90 jours ou 50 exécutions et supprimé avec le projet (cohérence vérifiée avec 29 et 40 : même durée, même règle) ; consigne d'agent réduite à un aperçu de 200 caractères ; pas de plafond de coût dans l'interface ; arrêt à 5 s ; bundle `com.bricecourault.luinaharness` (PJ-11).

### 0.3 Réconciliation avec `app/ARCHITECTURE-PROJETS.md` (écarts E1 à E7 de ce document)

| Sujet | Addendum (avant) | Architecture retenue | Traitement |
|---|---|---|---|
| Accès aux dossiers | signets, `read-write` | helper non sandboxé, `ProjectLocation` (chemin + identité), pas de signets | Architecture suit (0.2.1) |
| Causes d'échec de clonage | 7 causes | 7 causes (`CloneFailureKind`) + précondition `GitAvailability` | « Outils en ligne de commande manquants » ajouté hors des 7 (25 H) |
| Branche, dépôt d'origine, état du dossier | lus par le cœur | lus par le helper en lisant `.git/HEAD` et `.git/config` comme fichiers, transmis au cœur | Pas de changement d'UI ; la règle « le cœur décide » reste vraie côté app |
| Pourcentage de clonage | « à trancher » | `/usr/bin/git --progress`, analyse de stderr ; barre indéterminée si absent | UI inchangée (déterminée ou indéterminée) |
| Nom du dossier pendant le clonage | non précisé | dossier partiel `.hub-partial-<id>` puis renommage atomique | Un dossier incomplet ne ressemble jamais à un projet ; texte de 26 inchangé |
| Relocalisation | même dépôt d'origine seulement | identité du dossier (volume, inode) vérifiée par le helper | Inchangé côté UI |
| Schéma | V3 | V3 (projets) puis V4 (exécutions) | Compatible |
| Un clonage à la fois | oui | oui | Inchangé |

**Différences restantes** : voir points ouverts PJ-9 à PJ-12.

## 1. Hypothèses, décisions de cadrage et écarts

### 1.1 Hypothèses reçues (appliquées, marquées [HYPOTHÈSE])

| # | Hypothèse | Traitement dans la conception |
|---|---|---|
| H1 | [HYPOTHÈSE] Clonage par URL GitHub ; public sans compte ; privé avec jeton d'accès personnel au Trousseau (4 derniers caractères seulement) | Feuille 25, onglet Réglages > GitHub (30), erreurs 27 |
| H2 | [HYPOTHÈSE] Dossier parent choisi par le sélecteur système ; sous-dossier nommé comme le dépôt ; un dépôt/dossier = un seul projet | 25 (destination, doublons) |
| H3 | [HYPOTHÈSE] Ajout d'un dossier déjà cloné | Tranché : second bouton/entrée de menu (voir 1.2) |
| H4 | [HYPOTHÈSE] Retirer ne supprime jamais de fichier ; option corbeille = point ouvert | 29, point ouvert P2 |
| H5 | [HYPOTHÈSE] Une conversation a 0 ou 1 projet ; supprimer un projet détache sans supprimer | 29, 31 |
| H6 | [HYPOTHÈSE] Nom 1 à 60 caractères, défaut = nom du dépôt | 24 (renommage), 25 |
| H7 | ~~Aucun contenu de dépôt envoyé au modèle dans ce lot~~ **devenue H7 bis** : Luina Harness n'envoie rien lui-même ; le CLI d'un agent envoie à Anthropic ce qu'il lit | Textes de 25 et 30 réécrits (`ADDENDUM-agents.md` §8.1) |

### 1.2 Décisions de conception (à valider)

1. **Onglet « GitHub » distinct de « Comptes IA »** dans Réglages. Un jeton GitHub n'est pas un fournisseur d'IA : pas de modèles, pas de sélecteur, pas de descripteur `AIProvider`. Le mélanger imposerait des cas particuliers dans `ProviderCard`. La barre d'onglets apparaît donc (2 onglets, SPEC §2). Même carte, mêmes six états. Nom de l'onglet à reconsidérer (« Comptes ») si d'autres services s'ajoutent (P8).
2. **« Ajouter un dossier existant » = second bouton et seconde entrée de menu**, pas un second chemin dans la feuille de clonage. Raison : les deux intentions n'ont pas les mêmes champs (URL + destination vs dossier). Le sélecteur de dossier système s'ouvre d'abord (⌘O), puis une feuille courte confirme le nom (écran 25 E).
3. **Un seul gabarit d'erreur de clonage** (`CloneFailureCard`), paramétré, à la place de la carte de progression (27). Un composant, une table de messages côté cœur.
4. **Le détail s'ouvre dans la section Projets ; les conversations s'ouvrent dans le Chat.** Cliquer une conversation du projet, ou « Nouvelle conversation dans ce projet », bascule sur la section Chat avec cette conversation sélectionnée. Pas de fil de conversation dans Projets.
5. **Un clonage à la fois** [HYPOTHÈSE]. « + », ⇧⌘O et ⌘O sont désactivés pendant un clonage (raison dans le nom accessible).
6. **Le projet en cours de clonage apparaît tout de suite dans la liste** (état « Clonage en cours ») ; la feuille se ferme au clic sur « Cloner ». L'app reste utilisable.
7. **Ajout d'un dossier : uniquement un dépôt Git** [HYPOTHÈSE] (dépôt d'origine quelconque affiché tel quel). Un dossier sans dépôt Git est refusé (25 F). Point ouvert P5.
8. **Relocaliser : uniquement vers un dossier du même dépôt d'origine** [HYPOTHÈSE] (28). Sinon refusé avec explication.
9. **Branche courante : affichée, en lecture seule** [HYPOTHÈSE], omise si illisible (« Indisponible » seulement quand le dossier est introuvable).
10. **Tri de la liste : par nom (ordre alphabétique localisé)** [HYPOTHÈSE]. Pas d'autre tri au lot 4a.
11. **Recherche dans les projets** (nom, dépôt d'origine, chemin abrégé) calculée par le cœur ; ⌘F contextuel à la section.
12. **Liste réductible** comme le Chat (⌥⌘L, bande de 56 pt), état mémorisé séparément pour Chat et Projets [HYPOTHÈSE].

### 1.3 Écarts avec la SPEC et l'ARCHITECTURE

| Document | Écart |
|---|---|
| SPEC §2, §6 (hyp. 6), écran 09 | Projets n'est plus « Bientôt » : pastille retirée, nom accessible « Projets ». Le texte « Projets arrive bientôt… (tableau de bord de vos agents) » disparaît ; il ne faut pas le reprendre dans l'état vide (23). |
| SPEC §2 | « Comptes IA (seul onglet) » -> deux onglets : Comptes IA, GitHub. |
| SPEC §7 | Nouveaux éléments de menu (section 7). Aucun conflit avec les raccourcis existants ; ⌥⌘L et ⌘F deviennent contextuels à la section. |
| SPEC §3.2 | Restauration : s'ajoutent projet sélectionné et liste des projets réduite. |
| ARCHITECTURE §6 | ~~Le lot exige `files.user-selected.read-write` et des bookmarks~~ **Remplacé (2026-12-01)** : `ARCHITECTURE-PROJETS.md` D9 retient un helper non sandboxé, **sans signets**, `files.user-selected.read-only` (nécessaire et suffisant pour le panneau, spike S2). Le moteur de clonage est `/usr/bin/git` piloté par le helper. |

## 2. Arborescence de navigation (mise à jour)

```
Luina Harness (une fenêtre)
├─ Barre latérale (⌘1 à ⌘4, inchangée ; Projets sans pastille « Bientôt »)
│  ├─ Chat      ⌘1  -> Liste | Conversation | [Inspecteur : ligne « Projet »]
│  ├─ Mails     ⌘2  -> « bientôt disponible »
│  ├─ Notes     ⌘3  -> « bientôt disponible »
│  ├─ Projets   ⌘4  -> Liste des projets | Détail d'un projet
│  │     ├─ État vide : Cloner un dépôt… | Ajouter un dossier existant…
│  │     ├─ Détail : informations, conversations du projet, actions (menu ⋯)
│  │     │     ├─ Clonage en cours / Échec de clonage (remplace le détail)
│  │     │     └─ Dossier introuvable (bandeau + Relocaliser…)
│  │     └─ Feuilles : Cloner un dépôt · Ajouter un dossier existant · Retirer le projet (ConfirmSheet)
│  └─ Pied : Réglages…  ⌘,
└─ Réglages (scène Settings)
   ├─ Comptes IA  (inchangé)
   └─ GitHub      -> carte GitHub (6 états) · aide « Comment créer un jeton » · confidentialité
Chat > liste/inspecteur : « Rattacher à un projet », « Détacher du projet »
```

Chemins vers « Réglages > GitHub » : bouton de l'état vide (si aucun compte), cartes d'erreur 1 et 2 (27), mention d'accès de la feuille 25, ⌘,.

## 3. Parcours

- **P-A. Cloner** : ⇧⌘O ou « + » > feuille (25) > URL, destination (sélecteur système), nom > « Cloner » > la feuille se ferme, projet « Clonage en cours » sélectionné (26) > fin : projet ouvert (annonce « Projet {nom} cloné ») ; si l'utilisateur est dans une autre section : bandeau flottant « {nom} est prêt. » + « Ouvrir le projet », sans vol de focus, non temporisé.
- **P-B. Ajouter un dossier** : ⌘O > sélecteur système > feuille courte (nom) > « Ajouter le projet ».
- **P-C. Échec** : carte d'erreur (27) à la place du détail ; action principale = correction ; « Fermer » retire l'essai de la liste.
- **P-D. Annuler** : « Annuler le clonage » (sans confirmation) > dossier incomplet supprimé > carte « Clonage annulé » (27).
- **P-E. Dossier introuvable** : bandeau (28) > « Relocaliser… » (sélecteur) ou « Retirer le projet… » (29).
- **P-F. Retirer** : menu ⋯ ou menu Projet > confirmation (29), défaut Annuler > projet retiré, conversations détachées et conservées.
- **P-G. Rattacher** : Chat > menu contextuel d'une conversation ou ligne « Projet » de l'inspecteur (31). Depuis un projet : « Nouvelle conversation dans ce projet » (⇧⌘N).
- **P-H. GitHub** : Réglages > GitHub > « Ajouter un jeton… » > « Enregistrer et tester » (mêmes règles que les clés d'API : un jeton refusé au premier ajout n'est pas enregistré ; un remplacement refusé conserve l'ancien).

## 4. Qui calcule quoi (règle : cœur = règles et données, interface = affichage et saisie)

Toutes les lignes ci-dessous sont **calculées par le cœur (HubCore)** ; l'interface n'affiche que le résultat et ne duplique aucune règle.

| Règle | Résultat renvoyé à l'interface | Affichage |
|---|---|---|
| Analyse d'URL (https://github.com/propriétaire/dépôt, avec ou sans .git, barre finale, casse) | `valide(propriétaire, dépôt)` / `nonReconnue` | Message sous le champ (25 B), non bloquant à la frappe ; au clic sur « Cloner », une URL non reconnue empêche le démarrage et ramène le focus au champ |
| Nom proposé | nom du dépôt | Pré-remplissage tant que non modifié |
| Nom valide | rogné ; 1 à 60 caractères | 25 G |
| Doublon de dépôt | projet existant (même propriétaire/dépôt, sans casse) | 25 C + « Ouvrir le projet » |
| Doublon de dossier | projet existant au même chemin | 25 C / 28 |
| Dossier de destination | `libre` / `existeEtNonVide` / `nonInscriptible` | 25 D, 27 cas 4. Le cœur ne supprime jamais un dossier qu'il n'a pas créé |
| Chemin abrégé (« ~/… ») | texte, calculé sur le **vrai dossier personnel** (et non le conteneur sandbox) | Liste, détail ; chemin complet en infobulle uniquement |
| État du dossier d'un projet | `disponible` / `introuvable` (déplacé, supprimé, accès perdu, volume absent) | 28 ; recalculé au lancement, à la sélection du projet, au retour au premier plan et sur « Vérifier à nouveau » (pas de surveillance continue) |
| Branche courante | texte ou absente | 24 |
| Relocalisation valide | même dépôt d'origine et dossier non déjà utilisé | 28 (deux refus) |
| Dossier existant valide | contient un dépôt Git ; dépôt d'origine lu | 25 E, F |
| Étapes et progression du clonage | table fixe : `connexion`, `téléchargement(pourcentage?)`, `préparation`, `ajout` | 26 |
| Cause d'échec | `introuvableOuPrivé`, `jetonRefusé`, `réseau`, `destinationExistante`, `espaceInsuffisant`, `annulé(nettoyé: Bool)`, `autre` | 27 (messages en 6) |
| Nombre de conversations d'un projet | entier | Liste, détail, confirmation 29 |
| Tri, recherche | liste ordonnée/filtrée | 24 |
| Statut du jeton GitHub | état de carte + 4 derniers caractères + identifiant du compte | 30 |

## 5. Composants nouveaux et états

| Composant | États et variantes | Maquette |
|---|---|---|
| `ProjectRow` | repos, survol, sélectionné, focus ; dossier introuvable (⚠ + « Dossier introuvable ») ; clonage en cours (spinner + « Clonage… 42 % » + barre) ; échec (⊗ + « Échec », PA-20) ; nom/chemin longs (tronqués 1 ligne, infobulle) | 24, 26, 27, 28 |
| `ProjectRail` (pastille) | initiale ; sélectionnée (fond + contour) ; avertissement (triangle) ; clonage (point, fixe sous Reduce Motion) | 28, 32 |
| `ProjectDetail` | chargé ; sans conversation ; renommage (champ) ; dossier introuvable (bandeau) ; clonage en cours ; échec | 24, 26-28 |
| `ProjectInfoCard` | dépôt, dossier, branche (si connue), ajouté le, conversations | 24 |
| `CloneSheet` | prête ; URL non reconnue ; dépôt déjà ajouté ; destination existante ; nom invalide ; sans compte GitHub / avec compte | 25 |
| `AddFolderSheet` | prête ; dossier refusé (non Git, déjà utilisé) | 25 E, F |
| `CloneProgressCard` | pourcentage connu ; indéterminé ; étapes (terminé, en cours, à venir) | 26 |
| `CloneFailureCard` | 7 causes, 9 messages (6) ; erreur / information / avertissement | 27 |
| `FolderMissingBanner` | introuvable ; relocalisation refusée (autre dépôt / dossier déjà utilisé) ; relocalisée | 28 |
| `ConfirmSheet` (étendu) | retrait avec conversations ; sans conversation ; dossier introuvable ; nom long ; arrêt du clonage à ⌘Q | 26, 29 |
| `GitHubCard` (variante de `ProviderCard`) | non configuré, saisie, test en cours, valide, invalide, non vérifié ; premier ajout refusé ; aide repliable | 30 |
| `ProjectTag` (liste du Chat) | projet ; projet au dossier introuvable ; absent si aucun | 31 |
| `ProjectPickerRow` (inspecteur) | aucun ; projet ; dossier introuvable (note) ; projet retiré (message ponctuel) | 31 |
| `ProjectPickerSheet` | recherche, liste paresseuse | 31 E |
| `CloneToast` | prêt (verre) | 26 |

## 6. Textes exacts (fr) et règles d'affichage

### 6.1 Messages d'erreur de clonage (`CloneFailureCard`)

| Cause | Titre | Message | Action principale / autres |
|---|---|---|---|
| 1 Dépôt introuvable ou inaccessible, sans compte | Dépôt introuvable ou inaccessible | « GitHub ne trouve pas « {propriétaire}/{dépôt} », ou ce dépôt est privé et vous n'y avez pas accès. Aucun compte GitHub n'est configuré. Vérifiez l'adresse ; pour un dépôt privé, ajoutez un compte GitHub qui y a accès. » | Modifier l'adresse… / Ouvrir Réglages > GitHub, Fermer |
| 1 bis Idem, avec compte | idem | « GitHub ne trouve pas « {propriétaire}/{dépôt} », ou votre compte GitHub n'y a pas accès. Vérifiez l'adresse et les droits du jeton sur ce dépôt. » | idem |
| 2 Jeton refusé | GitHub a refusé votre jeton d'accès | « Il a peut-être expiré, été révoqué, ou ne donne pas accès à ce dépôt. Modifiez-le dans Réglages > GitHub, puis réessayez. » | Ouvrir Réglages > GitHub / Réessayer, Fermer |
| 3 Pas de réseau | Impossible de joindre GitHub | « Vérifiez votre connexion Internet, puis réessayez. Le dossier incomplet a été supprimé. » | Réessayer / Fermer |
| 4 Destination existante | Le dossier de destination existe déjà | « Le dossier « {nom} » existe déjà dans « {dossier parent abrégé} » et n'est pas vide. Luina Harness ne l'écrase jamais et ne l'a pas modifié. Choisissez un autre nom ou un autre dossier. » | Modifier la destination… / Fermer |
| 5 Espace insuffisant | Espace disque insuffisant | « Il n'y a pas assez d'espace libre sur ce Mac pour copier ce dépôt. Libérez de l'espace ou choisissez un autre disque, puis réessayez. Le dossier incomplet a été supprimé. » | Choisir un autre dossier… / Réessayer, Fermer |
| 6 Annulé, nettoyé (information) | Clonage annulé | « Vous avez annulé le clonage. Le dossier incomplet « {nom} » a été supprimé de ce Mac. » | Recommencer / Fermer |
| 6 bis Annulé, nettoyage impossible | Clonage annulé, dossier incomplet conservé | « Luina Harness n'a pas pu supprimer le dossier incomplet « {nom} ». Vous pouvez le placer à la corbeille depuis le Finder. » | Afficher dans le Finder / Fermer |
| 7 Autre | Le clonage a échoué | « Une erreur inattendue est survenue. Vérifiez l'adresse et votre connexion, puis réessayez. Le dossier incomplet a été supprimé. Si cela se reproduit, les détails sont enregistrés dans les journaux de Luina Harness, sans aucun jeton. » | Réessayer / Fermer |

Règles : jamais de texte brut git ni de code HTTP à l'écran ; la mention « Le dossier incomplet a été supprimé » n'apparaît que si le cœur confirme le nettoyage ; le cas 4 n'annonce aucune suppression (rien n'a été créé par Luina Harness). **(mis à jour 2026-12-01, alignement sur l'implémentation 4a-4, lu dans `ProjectPresentation.swift`)** Les textes du tableau sont ceux du code, mot pour mot, pour les causes 1 à 7 ; titres et actions identiques. **Écart à trancher** : le code écrit « Le dossier incomplet a été supprimé » dans les causes 3, 5 et 7 **sans** confirmation de nettoyage (le contrat n'a d'indicateur `cleaned` que pour l'annulation) : soit ajouter l'indicateur au contrat, soit reformuler en « sera nettoyé par le service d'assistance » (`ARCHITECTURE-PROJETS.md` §13 E18). **Jeton (décision 2026-12-01)** : un clonage démarre **sans** jeton ; le jeton enregistré n'est essayé qu'après un échec « introuvable ou privé ». Les causes 1 et 1 bis se lisent donc ainsi : 1 = aucun compte configuré (aucun second essai possible) ; 1 bis = échec **même après** l'essai avec le jeton. **Écart de code** : le code actuel envoie le jeton dès le premier essai quand un compte existe (E16, à corriger). [HYPOTHÈSE] « introuvable » et « privé sans accès » ne sont pas distinguables côté GitHub : un seul message à deux causes.

### 6.2 Autres textes

- Feuille Cloner : titre « Cloner un dépôt » ; intro « Luina Harness télécharge une copie du dépôt GitHub dans un dossier de ce Mac. Le contenu du dépôt n'est pas envoyé aux modèles d'IA dans cette version. » (valable tant que H7 l'est ; à revoir au lot 4b) ; champs « Adresse du dépôt », « Dossier de destination » + « Choisir… », « Nom du projet » ; aide d'accès : « Un dépôt public se clone sans compte. Un dépôt privé demande un compte GitHub configuré dans Réglages > GitHub. » + « Compte GitHub : configuré. » ou « Aucun compte GitHub configuré. » ; boutons « Annuler », « Cloner ».
- Validations : « Cette adresse ne ressemble pas à un dépôt GitHub. Exemple : https://github.com/propriétaire/dépôt » ; « Ce dépôt est déjà dans vos projets sous le nom « {nom} ». » ; « Le dossier « {nom} » existe déjà dans « {parent} » et n'est pas vide. Choisissez un autre dossier de destination. » ; « Saisissez un nom de 1 à 60 caractères. » ; « Le nom est trop long ({n} caractères, 60 au maximum). » ; « Ce dossier n'est pas un dépôt Git » (« Luina Harness n'ajoute que des dossiers qui contiennent un dépôt Git. Choisissez le dossier du dépôt lui-même, pas un dossier qui le contient. »).
- Progression : « Clonage de « {nom} » » ; étapes « Connexion à GitHub », « Téléchargement des fichiers », « Préparation du dossier », « Ajout du projet à Luina Harness » ; aide « Vous pouvez continuer à utiliser Luina Harness pendant le clonage. Le projet s'ouvrira dès qu'il sera prêt. Annuler supprime le dossier incomplet. » ; bouton « Annuler le clonage ».
- Fin : « « {nom} » est prêt. » + « Ouvrir le projet ». Quitter pendant un clonage : « Interrompre le clonage de « {nom} » ? » / « Si vous quittez maintenant, le clonage est annulé et le dossier incomplet est supprimé. Vous pourrez recommencer plus tard. » / « Quitter et annuler le clonage » / « Continuer le clonage » (défaut). Après arrêt brutal : « Clonage interrompu » / « Luina Harness s'est arrêté pendant le clonage de « {nom} ». Le dossier incomplet est nettoyé par le service d'assistance ; il commence par « .hub-partial- » dans « {dossier parent abrégé} ». » / « Recommencer », « Retirer de la liste » **(mis à jour 2026-12-01, alignement 4a-4 : l'ancien texte « a été supprimé » est remplacé : le projet persisté n'a aucune confirmation de nettoyage ; l'information est donnée sans promesse de suppression)**. **Séquence « interrompu → Recommencer » (4a-4)** : « Recommencer » retire d'abord la ligne `interrompu` de la liste (sinon le dépôt serait refusé comme doublon), puis relance un clonage avec le même dépôt, le même dossier parent et le même nom ; il est grisé (« Indisponible : service injoignable ») si le service ne répond pas ou si un clonage est en cours ; « Retirer de la liste » ne touche à aucun fichier. Au lancement suivant, l'app informe le service du clonage interrompu pour qu'il nettoie son dossier (aucune suppression par l'app). **(2026-12-01, PA-8)** Perte du service d'assistance pendant le clonage (l'app tourne, le service non) : « Clonage interrompu : service d'assistance injoignable » / « … Le dossier incomplet sera nettoyé au prochain démarrage du service… » (jamais « supprimé » sans confirmation du service) / « Réessayer la connexion » (principal), « Recommencer », « Retirer de la liste », « Copier le diagnostic » **(mis à jour 2026-12-01 : le bouton « Relancer le service » n'est pas dans l'interface 4a-4 ; il n'existe que dans le service de démonstration Debug ; à concevoir avec l'adaptateur XPC)** : voir `ADDENDUM-agents.md` §8.7 et l'écran 43 (cas A, C3).
- Dossier introuvable : « Luina Harness ne trouve plus le dossier de ce projet. Il a peut-être été déplacé, renommé ou supprimé, un disque externe est peut-être déconnecté, ou Luina Harness n'y a plus accès. Vos conversations rattachées sont conservées. » ; boutons « Relocaliser… », « Vérifier à nouveau », « Retirer le projet… » ; refus « Ce dossier ne correspond pas à ce projet » / « Le dossier choisi contient un autre dépôt ({dépôt}). Choisissez le dossier de « {propriétaire}/{dépôt} ». » ; « Ce dossier est déjà un projet » / « Le dossier choisi est déjà utilisé par le projet « {nom} ». Un même dossier ne peut être ajouté qu'une fois. » ; succès « Dossier retrouvé » / « Le projet pointe maintenant vers « {chemin abrégé} ». »
- Retrait : titre « Retirer « {nom} » de Luina Harness ? » (nom tronqué à 40 caractères + « … » dans le titre, complet dans le texte) ; texte « Le projet disparaît de la liste. Aucun fichier n'est supprimé : le dossier « {chemin abrégé} » reste intact sur votre Mac. Les {N} conversations rattachées sont conservées dans le Chat, sans projet. » (variantes : dossier introuvable, 0 conversation, 1 conversation au singulier) ; boutons « Retirer le projet » (destructif), « Annuler » (défaut).
- Réglages GitHub : « Un compte GitHub n'est nécessaire que pour cloner des dépôts privés. Les dépôts publics se clonent sans compte. Le jeton est enregistré dans le Trousseau de ce Mac ; Luina Harness ne l'affiche jamais en entier et ne l'envoie qu'à GitHub. **(mis à jour 2026-12-01 ; PA-22 TRANCHÉ : la phrase « agit avec vos droits et pourrait accéder à d'autres données de votre Mac, y compris à vos mots de passe enregistrés » est validée telle quelle)** Un agent en autonomie complète agit avec vos droits et pourrait accéder à d'autres données de votre Mac, y compris au Trousseau où ce jeton est enregistré (spike S3 : un élément du trousseau fichier est lisible sans invite par un autre processus du même utilisateur ; **PA-25 : mitigation tranchée = trousseau « data protection » avec profil de provisionnement, à implémenter avant le lot 4b-2** ; la mention du Trousseau est exacte jusqu'à cette mise en place et sa vérification). » ; valide « Connexion réussie. Testée aujourd'hui à HH:MM. » ; invalide « Jeton refusé par GitHub. Il est peut-être expiré ou révoqué. Créez un nouveau jeton, puis modifiez-le ici. » ; premier ajout refusé « Jeton refusé par GitHub. Il n'a pas été enregistré. Vérifiez qu'il est complet et qu'il n'a pas expiré, puis corrigez-le. » ; réseau « Impossible de tester : pas de connexion Internet. » ; délai « GitHub n'a pas répondu dans les 10 secondes. Réessayez. » ; aide du champ « Collez le jeton complet ; il commence en général par « github_pat_ » ou « ghp_ ». Ce préfixe est une aide, jamais une règle de blocage. » ; confidentialité (30).
- Aide « Comment créer un jeton » : jeton à portée limitée avec expiration, accès limité aux dépôts voulus, permission de **lecture seule** du contenu, aucune permission d'écriture, copie du jeton affiché une fois. Les intitulés exacts de GitHub (et l'adresse de la page de création) sont à vérifier avant livraison.
- Suppression du jeton (confirmation) : « Supprimer le jeton GitHub se terminant par {4 derniers} ? Les dépôts déjà clonés ne sont pas touchés. Vous ne pourrez plus cloner de dépôts privés. »

### 6.3 Règles d'affichage

- Liste : ligne 1 nom (gras, 1 ligne tronquée), ligne 2 chemin abrégé « ~/… », ligne 3 « {propriétaire}/{dépôt} · {N} conversation(s) ». Aucun chemin complet par défaut ; infobulle (survol et focus) et « Afficher dans le Finder » le donnent.
- Détail : titre (retour à la ligne, jamais tronqué), nom, dépôt et chemin en entier avec coupure en n'importe quel point.
- États portés par texte + icône (⚠ introuvable = avertissement ; ⊗ échec = erreur, PA-20 TRANCHÉ 2026-12-01 ; spinner clonage), jamais la couleur seule. Table des icônes : `ADDENDUM-agents.md` 0.4 (`exclamationmark.triangle`, `xmark.octagon`, `checkmark.circle.fill`).

### 6.4 Redirection vers Réglages > GitHub **(ajouté le 2026-12-02, demande de l'utilisateur)**

Quand l'accès GitHub empêche un clonage, la fenêtre Réglages s'ouvre sur l'onglet GitHub, **une fois par échec** :

| Cause | Réglages > GitHub |
|---|---|
| Introuvable ou privé, **sans** jeton | saisie du jeton ouverte, **champ jamais focalisé** (voir ci-dessous) |
| Introuvable ou privé **avec** jeton ; jeton refusé, requis ou illisible (depuis la feuille aussi) | carte telle quelle : aucune saisie forcée, rien de supprimé |
| Toute autre cause | pas de redirection |

Jamais au lancement, à la reprise d'un clonage interrompu ni à la resélection d'un échec ; rien si l'utilisateur a quitté la section Projets ; l'app n'est pas activée de force. La carte d'échec reste dans la fenêtre principale avec son bouton « Ouvrir Réglages > GitHub ».

**(précisé le 2026-12-02, après vérification)** Rien non plus si la fenêtre principale est fermée ou l'app masquée (⌘H) : la demande est abandonnée, jamais rejouée. Rien si un jeton a été enregistré depuis le lancement de ce clonage, ou existe sans lui avoir servi (la carte propose « Réessayer »). Carte portée par un projet : ni « Modifier l'adresse… », ni « Modifier la destination… », ni « Choisir un autre dossier… » (la feuille refuserait le doublon) ; l'action suivante devient principale. Son texte ne demande pas ces actions : il propose « Fermer » puis un nouveau clonage (introuvable, destination, espace disque), ou seulement de vérifier la connexion (erreur inattendue). La feuille de clonage et l'essai local gardent leurs textes.

**(précisé le 2026-12-02, audit de sécurité)** La redirection peut survenir pendant que l'utilisateur tape ou colle ailleurs : un texte destiné ailleurs ne doit jamais tomber dans le champ du jeton, ni être envoyé par Entrée.
- Elle n'a lieu que si l'app est active et si la fenêtre clé est la fenêtre principale ou une feuille attachée à elle (feuille de clonage comprise). Sinon (Réglages ou autre fenêtre au premier plan, app inactive) : abandonnée, jamais différée ; la carte d'échec reste.
- Après une redirection, **aucun champ de saisie n'est présenté** : à sa place, un emplacement à l'allure du champ, « Cliquez pour saisir le jeton » (VoiceOver : « Nouveau jeton d’accès », bouton, « Activez pour saisir le jeton. »). Cela vaut aussi au réaffichage, si une saisie était déjà ouverte (son contenu est conservé, montré par « •••••••• ») et jusqu'à un geste explicite : clic sur l'emplacement, « Ajouter un jeton… », « Modifier le jeton… » ou « Annuler ». Un champ secret en cours de saisie perd le clavier immédiatement. Tant que le champ n’est pas présenté, « Enregistrer et tester » est inactif.
- Le geste au pointeur ou par VoiceOver présente le champ et le focalise ; une activation par une touche le présente sans le focaliser.

Après l'enregistrement d'un jeton, une carte d'échec antérieure ne juge pas ce jeton : titre « Jeton GitHub enregistré, pas encore essayé », message « Le clonage de « {propriétaire}/{dépôt} » a échoué sans avoir essayé ce jeton. Réessayez : l'adresse, la destination et le nom du projet sont conservés. », information, « Réessayer » en action principale. Dans la feuille, le refus lié au jeton disparaît : « Cloner » suffit.

Annonces VoiceOver : « Ouverture de Réglages > GitHub pour ajouter un jeton. Activez le champ du jeton pour le saisir. » / « Ouverture de Réglages > GitHub pour vérifier le jeton. » (à la suite du titre de l'échec) ; après enregistrement, « Jeton GitHub enregistré. Vous pouvez relancer le clonage. »

## 7. Menus et raccourcis

Vérifié contre SPEC §7 et l'addendum modèles : aucun de ces raccourcis n'y figure. Les conflits avec des raccourcis système n'ont pas été testés (P7).

| Action | Raccourci | Menu | Disponibilité |
|---|---|---|---|
| Aller à Projets | ⌘4 | Présentation | toujours |
| Cloner un dépôt… | ⇧⌘O | Fichier | toute section ; bascule vers Projets ; grisé pendant un clonage |
| Ajouter un dossier existant… | ⌘O | Fichier | idem |
| Annuler le clonage | aucun (⌘. est pris par « Arrêter la génération ») | Fichier | pendant un clonage |
| Nouvelle conversation dans le projet | ⇧⌘N | Projet | projet sélectionné et prêt ; **ne déplace jamais une conversation déjà rattachée à un projet** (décision 2026-12-01 ; écart de code E17 à corriger) |
| Renommer le projet… | aucun | Projet | projet sélectionné |
| Afficher dans le Finder | aucun | Projet | dossier disponible |
| Relocaliser… | aucun | Projet | projet sélectionné |
| Retirer le projet… | aucun (⌘⌫ est déjà « Supprimer la conversation » ; éviter le doublon destructif) | Projet | projet sélectionné |
| Rattacher à un projet… / Détacher du projet | aucun | Conversation | conversation sélectionnée |
| Rechercher | ⌘F | Édition | libellé contextuel : « Rechercher dans les projets » |
| Réduire / développer la liste | ⌥⌘L | Présentation | libellé contextuel « la liste des projets » |
| Réglages > GitHub | ⌘, puis onglet | Luina Harness | toujours |

Éléments hors contexte grisés, pas retirés. Pas de raccourci sans modificateur dans un champ de texte. Le menu « Projet » s'insère après « Conversation » ; ses éléments sont grisés hors de la section Projets sauf « Nouvelle conversation dans le projet ». Pas de « Projet précédent/suivant » avec ⌥⌘↑/↓ (déjà utilisés par les conversations) : les flèches dans la liste suffisent.

## 8. Accessibilité

### 8.1 Libellés (s'ajoutent à SPEC §8.1)

| Élément | Libellé | Rôle / état | Notes |
|---|---|---|---|
| Projets (barre latérale) | « Projets » | Bouton, sélectionné | Plus de « bientôt disponible » |
| Liste des projets | « Liste des projets » / « Résultats de recherche, N projets » | Liste | |
| Ligne de projet | « {Nom}, {propriétaire}/{dépôt}, {N conversations}. {Dossier introuvable \| Clonage en cours, 42 % \| Échec du clonage} » | Sélectionné | Une seule cellule ; sans trait « bouton » (comme le Chat) ; rotor : Renommer, Relocaliser, Retirer |
| Pastille (liste réduite) | « {Nom}, {N conversations} » ; « {Nom}, dossier introuvable » ; « {Nom}, clonage en cours » | Bouton, sélectionné | Infobulle = nom complet |
| Bouton « + » | « Ajouter un projet » (désactivé : « Ajouter un projet. Indisponible pendant un clonage ») | Bouton menu | |
| Recherche | « Rechercher dans les projets » | Champ de recherche | |
| Bascule de liste | « Réduire la liste des projets » / « Développer la liste des projets » | Bascule | ⌥⌘L ; annonce « Liste réduite / développée » |
| Titre du détail | « {Nom complet} » | Titre niveau 1 | |
| Actions du projet | « Actions pour le projet {nom} » | Bouton menu | |
| Informations | paires « Dépôt d'origine, … », « Dossier, … », « Branche courante, … » | Liste de définitions | Chemin abrégé lu ; complet à la demande (action rotor « Lire le chemin complet ») |
| Bandeau introuvable | « Dossier introuvable. {texte} » | Alerte | |
| Barre de progression | « Progression du clonage », valeur « 42 %, téléchargement des fichiers » | Indicateur de progression | Sans pourcentage : « En cours, durée inconnue » |
| Étapes | « Étapes du clonage » ; « {étape} : terminé / en cours / à venir » | Liste ordonnée, étape courante marquée | |
| Carte d'échec | « {Titre}. {Message} » | Alerte (erreur) / Statut (annulation) | Annoncée à l'apparition |
| Feuille Cloner | « Cloner un dépôt » | Dialogue modal | Focus initial : adresse. Erreur : « invalide » + message lié |
| Dossier de destination | « Dossier de destination, {chemin abrégé} » + bouton « Choisir un dossier de destination » | Champ en lecture seule + bouton | |
| Confirmation de retrait | « Retirer {nom} de Luina Harness ? {texte} » | Alerte modale | Focus sur Annuler |
| Bandeau « prêt » | « {Nom} est prêt » + « Ouvrir le projet » | Statut | Non temporisé |
| Carte GitHub | « GitHub », « Statut : Valide … » | Région | Jeton : « Jeton d'accès enregistré, se terminant par 4, f, R, 2 » ; boutons « Tester la connexion, GitHub », « Modifier le jeton, GitHub », « Supprimer le jeton, GitHub » |
| Menu contextuel de conversation | « Rattacher à un projet », « Détacher du projet » | Éléments de menu | Rotor Actions |
| Ligne « Projet » de l'inspecteur | « Projet : {nom}. Changer de projet » / « Projet : aucun. Rattacher à un projet » | Bouton menu | |
| Étiquette de projet (liste du Chat) | lue dans la ligne : « …, projet {nom} » | Texte | Icône masquée |

Annonces ponctuelles : « Clonage de {nom} commencé », changement d'étape, « Projet {nom} cloné », « Clonage annulé », « Clonage échoué : {titre} », « Dossier retrouvé / toujours introuvable », « Projet {nom} retiré. {N} conversations conservées. », « Conversation rattachée au projet {nom} », « Conversation détachée du projet », « Liste réduite / développée ». Jamais d'annonce par pourcent.

### 8.2 Clavier et focus

- Tab : barre latérale > en-tête de liste (réduire, +) > recherche > liste > détail (titre, ⋯, actions, informations, conversations). Flèches haut/bas dans la liste, Entrée sur une conversation du projet l'ouvre dans le Chat. Au changement de section au clavier, focus sur le titre du détail (ou « Projets » si vide).
- Feuilles : piège de focus, ↩ valide (sauf feuilles de confirmation : ↩ et Échap = Annuler), Échap annule ; retour au déclencheur à la fermeture, ou au projet créé en cas de succès.
- Après retrait : focus sur le projet suivant, sinon le précédent, sinon « Cloner un dépôt… ».
- Fin de clonage : le focus n'est jamais déplacé de force si l'utilisateur est ailleurs ; annonce seule.
- Accès au clavier complet : toutes les actions par menu ou raccourci (7), y compris le choix de dossier système.

### 8.3 Contraste, couleur, texte, mouvement, transparence

- Jetons de `redesign/hub-v2.css` (palette prune-ambre) uniquement, ~~hub.css~~ ; ratios non mesurés. À mesurer en priorité : avertissement `status.warn` sur `bg.list` et sur fond teinté, pastille de projet (accent sur fond teinté), contour de la barre de progression (≥ 3:1 attendu, `border.field`), texte secondaire sur lignes sélectionnées.
- Sens jamais par la couleur seule : états = icône + texte (introuvable, échec, clonage) ; progression = barre + pourcentage/texte + étapes en texte.
- Texte agrandi : tout en rem, aucune hauteur fixe ; titres, valeurs, chemins, boutons, feuilles passent à la ligne ; liste tronquée sur 1 ligne mais détail complet (32).
- Reduce Motion : spinner et barre statiques, point de pastille fixe, pas de glissement de feuille (fondu). Reduce Transparency : feuilles, menus, infobulle et bandeau « prêt » opaques. Increase Contrast : contours des pastilles, de la barre et des champs renforcés ; pastilles avec contour.
- Verre : seulement barre latérale, barre d'outils, menus, feuilles/alertes système, infobulle de pastille, bandeau « prêt ». Liste, cartes, lignes, bandeaux d'erreur, inspecteur = contenu sans verre. Jamais verre sur verre : le bouton du bandeau « prêt » est un remplissage plein.

## 9. Cas limites

| Cas | Comportement |
|---|---|
| 0 projet | État vide 23 ; recherche désactivée ; liste réduite = « + » seul |
| 1 projet | Sélectionné d'office ; pied « 1 projet » |
| 500 projets | Liste paresseuse, pas de pagination visible ; recherche filtrée par le cœur (anti-rebond) ; sous-menu de rattachement limité à 8 projets + feuille de recherche (31 E) ; la bande réduite défile |
| Nom très long (60 caractères et dépôt de 100) | Liste : 1 ligne tronquée + infobulle ; détail : retour à la ligne complet (24, 32) ; titre de confirmation tronqué à 40 caractères |
| Nom contenant emoji, RTL, caractères de contrôle | Affichage tel quel ; contrôle et sauts de ligne refusés par le cœur ; le nom n'a aucun effet sur le dossier |
| Deux projets au même nom | Autorisé pour le nom (le dépôt et le dossier sont les clés d'unicité) ; la ligne montre alors le dépôt (déjà présent) |
| Dossier sur volume externe démonté | « Dossier introuvable » ; revient à disponible après « Vérifier à nouveau » |
| ~~Accès sandbox périmé (bookmark)~~ | **Supprimé (D9)** : plus de signets ; « introuvable » = le helper ne retrouve pas le dossier |
| Outils en ligne de commande d'Apple absents | Message 25 H avant la feuille de clonage ; « Ajouter un dossier existant » reste possible ; vérifié à nouveau à la demande |
| Retrait d'un projet avec historique d'agents / accord d'autonomie | Supprimés avec le projet (29) ; refusé si un agent tourne |
| Clonage + quitter / arrêt brutal | Confirmation à ⌘Q ; après arrêt brutal, projet « Clonage interrompu » ; le dossier incomplet est **nettoyé par le service d'assistance** (jamais « supprimé » par l'app sans confirmation ; mis à jour 2026-12-01). La confirmation de ⌘Q du code dit encore « le dossier incomplet est supprimé » (écart E18) |
| ⇧⌘N quand la conversation vide la plus récente est déjà rattachée à un projet | **Décision 2026-12-01** : ⇧⌘N ne déplace jamais une conversation déjà rattachée. **Écart de code** : le code réutilise cette conversation vide et la réaffecte (E17, à corriger) |
| Double clic sur « Cloner » / ⇧⌘O répété | Une seule tâche, une seule feuille |
| Annulation tardive (clonage presque fini) | Résultat annoncé par le cœur : terminé (projet ouvert) ou annulé (nettoyé) ; jamais un état mixte |
| Réseau coupé pendant le clonage | Carte 3, dossier incomplet supprimé |
| Jeton révoqué entre deux clonages | Carte 2 ; la carte GitHub passe à « Invalide » au prochain test |
| URL avec jeton collé (https://jeton@github.com/…) | Le cœur refuse de stocker et d'afficher la partie secrète ; message « Cette adresse ne doit pas contenir d'identifiants. Retirez-les ; utilisez Réglages > GitHub. » [HYPOTHÈSE] |
| Dépôt vide ou énorme | Pas de taille promise ; pas de pourcentage si inconnu (barre indéterminée) |
| Relancement | Section, projet sélectionné, liste réduite restaurés ; projet sélectionné disparu -> premier de la liste, sinon état vide ; recherche vidée |
| Projet retiré pendant que son détail est affiché dans une conversation du Chat | Étiquette retirée, message ponctuel (31 D) |

## 10. Passation développeur (SwiftUI)

- **Cœur (HubCore)** : `ProjectStore` (acteur `ModelActor`, entité `ProjectEntity` : id, nom, dépôt normalisé, ~~bookmark~~ **(2026-12-01 : pas de signets)** `ProjectLocation` (chemin transmis au helper + identité du dossier calculée par lui), date d'ajout, `createdByHub`, état de clonage ; consentement d'agent = entité `ProjectConsent` en schéma V3, F-01) ; `ConversationEntity.projectID` optionnel (schéma V3, migration légère) ; `ProjectService` (validation, doublons, état du dossier, relocalisation, retrait avec détachement atomique) ; `CloneService` (machine à états, annulation par tâche, nettoyage uniquement du dossier créé par Luina Harness) ; `GitHubAccount` (jeton au Trousseau via `CredentialsService`, test = requête minimale de lecture du compte, états de `ConnectionTestOutcome` réutilisés) ; `RepositoryReference.parse`. Sorties = instantanés `Sendable`.
- **Sandbox (remplacé, 2026-12-01)** : pas de signets ni de `read-write` (voir `app/ARCHITECTURE-PROJETS.md` D9, §3.6) ; le dossier est choisi par le panneau système et transmis au helper comme chemin + identité. Ne jamais utiliser `NSHomeDirectory()` pour abréger les chemins (c'est le conteneur) : lire le vrai dossier personnel (le helper le fournit).
- **Moteur de clonage (tranché par l'architecture)** : `/usr/bin/git` piloté par le helper, avec Outils en ligne de commande requis (25 H). Le pourcentage vient de la progression de git ; l'interface prévoit toujours barre déterminée ou indéterminée.
- **Secrets** : jeton jamais dans l'URL ni dans les journaux ; transmis par en-tête ou assistant d'identification éphémère ; `SecretScrubber` étendu aux motifs `github_pat_…` et `ghp_…` ; les messages d'erreur git sont traduits en causes typées, le texte brut ne sort jamais du journal.
- **SwiftUI** : section Projets = `HSplitView` (liste 260/300/360 | détail min 440) comme le Chat (ARCHITECTURE §4) ; liste en `List` paresseuse ; feuilles via `.sheet` + `ConfirmSheet` (pas `.alert`) ; sélecteur de dossier via `.fileImporter` ou `NSOpenPanel` (canChooseDirectories) ; `Commands` : groupes Fichier, Projet, contextuels à `AppSection` ; `@SceneStorage`/UserDefaults pour projet sélectionné et liste réduite ; `accessibilityElement(children: .combine)` pour les lignes ; `AccessibilityNotification.Announcement` ; `ProgressView(value:)` ou indéterminé avec `accessibilityValue` ; `@FocusState` pour les champs fautifs.
- **Modèles de présentation** : `ProjectsModel` (@Observable @MainActor) sans règle ; exceptions de présentation permises : état de feuille, focus, texte composé du résumé.
- Chaînes externalisées (fr source + en), pluriels dans le catalogue. Aucun nom de fournisseur ou de dépôt codé en dur.
- Cache local d'abord : liste, détail, conversations du projet et état du dossier (dernier calculé) s'affichent sans réseau ; l'état « introuvable » est recalculé en arrière-plan sans bloquer l'affichage.

## 11. Scénarios QA

1. **Navigation** : ⌘4 ; pastille « Bientôt » absente ; focus sur le titre ; section et projet sélectionné restaurés au relancement ; projet sélectionné supprimé hors app puis relancement.
2. **Cloner (public)** : URL valide, dossier, nom par défaut ; progression ; ouverture du projet à la fin ; nom personnalisé ; clonage depuis une autre section (bandeau « prêt », focus intact).
3. **Cloner (privé)** : sans compte (carte 1), avec jeton refusé (2), avec jeton valide en lecture seule (réussite), jeton sans accès au dépôt (1 bis).
4. **Validation** : URL non reconnue, avec .git, avec barre finale, casse différente, avec identifiants intégrés ; doublon de dépôt ; destination existante et non vide (aucune modification) ; destination non inscriptible ; nom vide, 60, 61 caractères.
5. **Erreurs** : réseau coupé avant et pendant ; disque presque plein (volume de test) ; annulation à 0 %, en cours, tardive ; nettoyage impossible (dossier verrouillé) ; arrêt brutal pendant clonage puis relancement ; ⌘Q pendant clonage (Annuler = continuer).
6. **Dossier existant** : dépôt valide ; dossier non Git ; dossier déjà ajouté ; sous-dossier d'un projet existant.
7. **Dossier introuvable** : renommer, déplacer, supprimer le dossier, démonter un volume ; état après lancement/sélection/retour au premier plan ; Relocaliser (bon dépôt, autre dépôt, dossier déjà projet) ; conversations accessibles ; Vérifier à nouveau.
8. **Retrait** : confirmation (défaut Annuler, ↩ et Échap annulent) ; fichiers intacts (comparer le dossier avant/après) ; conversations conservées sans projet ; 0 conversation ; dossier introuvable ; pendant clonage (devient « Annuler le clonage »).
9. **Rattacher** : menu contextuel, inspecteur, depuis un projet (⇧⌘N) ; changer de projet ; détacher ; projet retiré avec la conversation ouverte ; liste réduite (nom accessible).
10. **Réglages GitHub** : six états ; premier ajout refusé (rien au Trousseau) ; remplacement refusé (ancien jeton conservé) ; hors ligne ; délai 10 s ; suppression ; chercher le jeton complet dans l'interface, l'arbre d'accessibilité, le presse-papiers, les journaux, le brouillon, les sauvegardes, la ligne de commande d'un processus éventuel.
11. **Confidentialité** : aucun chemin complet par défaut (liste et détail) ; infobulle seulement ; aucun texte git brut ; aucun contenu de dépôt dans une requête au modèle (inspection réseau lors d'un envoi dans une conversation rattachée).
12. **Données** : 0, 1, 500 projets ; 500 + recherche ; nom de 60 caractères, dépôt de 100 ; emoji/RTL ; deux projets au même nom.
13. **Accessibilité** : VoiceOver (libellés 8.1, annonces non verbeuses pendant le clonage) ; clavier seul sur tout le parcours ; texte maximal ; fenêtre 900 x 600 avec liste réduite et barre latérale masquée ; Reduce Motion ; Reduce Transparency ; Increase Contrast ; clair et sombre ; mesure des contrastes.
14. **Raccourcis** : ⌘O, ⇧⌘O, ⇧⌘N depuis chaque section ; grisés pendant clonage ; aucun conflit avec ⌘1 à ⌘4, ⌘N, ⌘F, ⌘⌫, ⌘. ; contextualisation de ⌘F et ⌥⌘L.
15. **Double action** : double clic sur « Cloner », « Retirer le projet », « Relocaliser », « Enregistrer et tester » : une seule opération.
16. **Palette (2026-12-01)** : ouvrir 23 à 32 en clair (`?theme=light`) et en sombre (`?theme=dark`) : aucune couleur bleue ; bouton « Cloner » prune, texte blanc ; ambre uniquement en barre d'élément actif, spinner, indicateur de génération, tag « Manuel » ; chaque statut (introuvable, erreur, information) lisible sans la couleur (icône + libellé) ; focus visible plein ; Reduce Motion (spinner fixe) ; Increase Contrast (contours) ; mesurer les paires listées en §0.1.
17. **Outils en ligne de commande absents** (Mac de test sans Xcode ni outils) : 25 H s'affiche, aucune fenêtre d'installation système ne s'ouvre d'elle-même, « Vérifier à nouveau » fonctionne après installation, « Ajouter un dossier existant » reste possible.
18. **Retrait avec agents** : l'historique des exécutions et l'accord d'autonomie du projet sont supprimés ; refusé si un agent tourne ; le dossier reste intact.
19. **Pas de signets** : déplacer le projet hors de l'app puis le rouvrir ne demande aucun renouvellement d'accès ; « introuvable » est recalculé par le helper.

## 12. Points tranchés et points ouverts (mis à jour 2026-12-01 : revue de sécurité)

Lecture : **12.1 à 12.3 prévalent** sur la table 12.4 (état du matin du 2026-12-01, conservé pour traçabilité). Les points de l'agent (PA-x) sont dans `ADDENDUM-agents.md` §15.

### 12.1 TRANCHÉ par l'utilisateur

| # | Décision |
|---|---|
| PJ-11 | **TRANCHÉ** : identifiant de bundle `com.bricecourault.luinaharness` (helper `.helper`, service Trousseau `.api-keys`) ; aucune mention provisoire restante dans les fichiers de `design/` modifiables (recherche textuelle du 2026-12-01) ; le changer orpheline les clés d'API enregistrées sous l'ancien service Trousseau (à ressaisir, aucune migration) |
| Rétention | **TRANCHÉ** : historique des agents 90 jours ou 50 exécutions par projet, supprimé avec le projet (écrans 29 et 40 cohérents) |
| Niveaux de confiance | **TRANCHÉ** : par projet, jamais global ; « Confiance au dépôt » non livré en v1 ; dépôt tiers : mode isolé proposé par défaut (`ADDENDUM-agents.md` PA-5) |

### 12.2 Points tranchés PAR DÉFAUT (valeur proposée par le designer, retenue ; aucune ne contredit `SECURITE-REVUE-PROJETS.md` ; rouvrables)

| # | Valeur retenue | Contrôle vis-à-vis de la revue |
|---|---|---|
| PJ-1 | Pas d'option « placer le dossier à la corbeille » au retrait ; si souhaitée plus tard : action distincte avec sa propre confirmation | Neutre |
| PJ-2 | Branche courante affichée en lecture seule (lue par le helper, omise si illisible) ; tri par nom ; onglet « GitHub » | Cohérent (lecture de `.git/HEAD` par le helper) |
| PJ-9 | La configuration git de l'utilisateur est ignorée (proxy/CA d'entreprise, `url.insteadOf`) : pas de réglage dans ce lot ; un échec s'affiche comme « réseau » | Cohérent avec F-12 (clonage durci : `credential.helper=` vide, `core.hooksPath=/dev/null`, `protocol.allow=never`) |
| PJ-10 | Clone complet uniquement (pas de clone superficiel) ; hôte `github.com` fixe (pas de GitHub Enterprise) : hors périmètre, non conçu | Cohérent (askpass refuse tout hôte autre que github.com, §5 de la revue) |
| PJ-14 | **CONFIRMÉ (2026-12-01)** : traité autrement : pas d'avertissement à l'**ajout** d'un dépôt ; la provenance (« Votre dépôt » / « Dépôt tiers » / « Dossier existant, auteur inconnu ») et l'aperçu avant lancement (`.claude/`, `.mcp.json`, `CLAUDE.md`, hooks exécutables, liens sortants) sont montrés **au lancement d'un agent** (écran 34), là où le risque existe ; Luina Harness n'exécute jamais le dépôt (lecture de fichiers). Le risque de `.git/config` piégé (F-05) reste couvert par `ConfigAuditor` côté helper (refus ou mode isolé) | Cohérent avec F-03 et F-05 |

### 12.3 Points encore OUVERTS

| # | Point | État / proposition | Attend |
|---|---|---|---|
| PJ-3 | Raccourcis ⌘O, ⇧⌘O, ⇧⌘N : conflits non testés (ancien P7) | À valider à l'intégration | Développeur |
| PJ-4 | Exactitude de l'aide GitHub : portées, intitulés, adresse de la page de jeton (ancien P11) | À vérifier sur la page actuelle | Designer / dév. |
| PJ-5 | Rendu réel du verre, **contrastes mesurés** (palette et paires non couvertes par le journal, §0.1), plus grand texte système | À valider dans l'app avec un outil | Dév. / QA |
| PJ-6 | Audit de sécurité : la **revue de conception** est faite (`SECURITE-REVUE-PROJETS.md`) ; l'audit du **code** de clonage et du helper reste à faire quand il existera | À lancer | Utilisateur (lancer) |
| PJ-7 | « Outils en ligne de commande manquants » : commande exacte affichée, absence d'invite système sur un Mac sans outils non vérifiée (architecture §4.2) | Texte provisoire en 25 H | Dév. (à constater sur un Mac sans outils) |
| PJ-8 | Classification des erreurs git/GitHub : libellés réels non vérifiés ; les 9 messages de 27 restent à valider sur de vraies erreurs | Fixtures à enregistrer au premier clonage réel | Dév. |
| PJ-12 | Refus de `PathPolicy` (dossiers sensibles, F-14) : l'utilisateur verra un refus non maquetté (« Ce dossier ne peut pas être ajouté ») | Texte et cas à concevoir | Designer |
| PJ-13 | Spikes : **S1 viable en local** (service XPC non sandboxé dans une app sandboxée), **non conclusif** pour Gatekeeper avec quarantaine et notarisation Developer ID ; **S2 fait** (entitlement de lecture du panneau, choix réel de dossier non testé) ; **S3 fait** (voir PA-25, **tranché** : trousseau « data protection » avec profil, **à implémenter** avant 4b-2) ; **S4 : confirmé avant le lot 4b-2, sous supervision de l'utilisateur, sur demande explicite le moment venu** (non fait). Si S1 échoue en Developer ID, repli A et §10 à réécrire | À valider une fois avant le chantier lourd | Développeur + utilisateur |

### 12.4 Table d'origine du 2026-12-01 (matin, conservée pour traçabilité ; 12.1 à 12.3 prévalent)

| # | Point | État / proposition | Attend |
|---|---|---|---|
| PJ-1 | Option « placer le dossier à la corbeille » au retrait (ancien P2) | Non incluse ; si souhaitée : action distincte avec sa propre confirmation | Utilisateur |
| PJ-2 | Branche courante, tri par nom, nom d'onglet « GitHub » (anciens P8 à P10) | Gardés ; lecture de la branche par le helper | Utilisateur (confirmer) |
| PJ-3 | Raccourcis ⌘O, ⇧⌘O, ⇧⌘N : conflits non testés (ancien P7) | À valider à l'intégration | Développeur |
| PJ-4 | Exactitude de l'aide GitHub : portées, intitulés, adresse de la page de jeton (ancien P11) | À vérifier sur la page actuelle | Designer / dév. |
| PJ-5 | Rendu réel du verre, **contrastes mesurés** (palette et paires non couvertes par le journal, §0.1), plus grand texte système (ancien P16) | À valider dans l'app avec un outil | Dév. / QA |
| PJ-6 | Audit de sécurité du clonage et du helper (ancien P15) : exigé par l'architecture (§9, 15 contrôles) | À faire avec le skill `security` ; non fait ici | Utilisateur (lancer) |
| PJ-7 | « Outils en ligne de commande manquants » : commande exacte affichée, absence d'invite système sur un Mac sans outils non vérifiée (architecture §4.2) | Texte provisoire en 25 H | Dév. (à constater sur un Mac sans outils) |
| PJ-8 | Classification des erreurs git/GitHub : libellés réels non vérifiés (aucun appel réseau fait par l'architecte) ; les 9 messages de 27 restent à valider sur de vraies erreurs | Fixtures à enregistrer au premier clonage réel | Dév. |
| PJ-9 | Configuration git de l'utilisateur ignorée (proxy/CA d'entreprise, `url.insteadOf`) : un clonage qui marche dans le Terminal peut échouer dans Luina Harness | Pas de réglage dans ce lot ; message à prévoir (« réseau ») | Utilisateur |
| PJ-10 | Clone complet uniquement (pas de clone superficiel) ; hôte `github.com` fixe (pas de GitHub Enterprise) | Hors périmètre, non conçu | Utilisateur |
| PJ-11 | **Identifiant de bundle** : **TRANCHÉ** : identifiant définitif `com.bricecourault.luinaharness`, choisi par l'utilisateur (helper futur : `com.bricecourault.luinaharness.helper`) ; le changer orpheline les clés d'API enregistrées sous l'ancien service Trousseau (à ressaisir, aucune migration) ; service Trousseau : `com.bricecourault.luinaharness.api-keys` | Décision utilisateur D-ID | **Utilisateur (tranché)** |
| PJ-12 | Retrait : « option corbeille » exclue ; **liste des dossiers sensibles refusés** par `PathPolicy` (arch. P-A3) : l'utilisateur verra un refus que l'UI n'a pas maquetté (« Ce dossier ne peut pas être ajouté ») | Texte et cas à concevoir | Designer |
| PJ-13 | Spikes bloquants S1 (service XPC non sandboxé dans une app sandboxée), S2, S3, S5 (architecture §11 lot 4a-0) : si S1 échoue, l'architecture change (A ou C) et la section 10 de ce document aussi | Spikes à faire | Développeur + utilisateur |
| PJ-14 | Dépôt hostile : un dossier existant ajouté peut contenir un `.git/config` piégé ; Luina Harness ne l'exécute pas (lecture de fichiers), mais l'UI ne prévient pas à l'ajout d'un dépôt dont l'utilisateur n'est pas l'auteur | Texte d'avertissement à l'ajout à concevoir (arch. T1b) | Designer |

**Anciens points tranchés** : P1 moteur de clonage (`/usr/bin/git` via helper), P3 un seul clonage, P4 conversations dans le Chat, P5 dépôt Git requis, P6 relocalisation refusée vers un autre dépôt, P12 confidentialité (H7 bis), P13 liste réduite séparée, P14 rattachement manuel. 

### Ancienne table (conservée pour traçabilité, numérotation P1 à P16 abandonnée)

| # | Point | Proposition |
|---|---|---|
| P1 | Moteur de clonage sous sandbox (bibliothèque Git embarquée ou processus) et disponibilité d'un pourcentage | À trancher par le développeur ; l'interface supporte les deux |
| P2 | Option « placer le dossier à la corbeille » à la suppression du projet | Non incluse (H4). Si souhaitée : action distincte avec sa propre confirmation, jamais une case dans la feuille de retrait |
| P3 | Un seul clonage à la fois, ou en parallèle avec file | Un seul (décision 5) |
| P4 | Ouverture des conversations dans Chat (proposé) ou fil intégré dans Projets | Chat |
| P5 | Accepter un dossier sans dépôt Git, ou dont l'origine n'est pas GitHub | Refuser sans dépôt Git ; origine quelconque acceptée et affichée telle quelle |
| P6 | Relocaliser vers un autre dépôt, avec confirmation, plutôt que refuser | Refuser |
| P7 | Raccourcis ⌘O, ⇧⌘O, ⇧⌘N : conflits système et clavier non testés ; raccourci pour « Retirer » et « Annuler le clonage » volontairement absent | Valider à l'intégration |
| P8 | Nom de l'onglet (« GitHub » ou « Comptes ») | « GitHub » |
| P9 | Branche courante : utile ? Hypothèse lecture seule | Garder, omise si illisible |
| P10 | Tri : nom (proposé) ou dernier usage / date d'ajout, et filtre « introuvables » | Nom |
| P11 | Exactitude de l'aide GitHub (portées, intitulés, adresse de la page de jeton) | À vérifier sur la page actuelle |
| P12 | Mention de confidentialité « pas envoyé aux modèles » : valable tant que H7 tient (à revoir au lot 4b) | Garder |
| P13 | Liste réduite : état partagé avec le Chat ou séparé | Séparé (décision 12) |
| P14 | Rattachement automatique d'une nouvelle conversation créée depuis le Chat quand un projet est sélectionné ailleurs | Non ; seulement via « Nouvelle conversation dans ce projet » |
| P15 | Sécurité du clonage (hooks, sous-modules, filtres, URL de redirection) : à auditer avec le skill de sécurité avant livraison | À faire ; non évalué ici |
| P16 | Rendu réel du verre, contrastes mesurés (jetons non mesurés), comportement sous la plus grande taille de texte système | À valider dans l'app, comme SPEC points 11 et 12 |

## 13. Liste des [HYPOTHÈSE]

H1 à H7 (1.1) ; un clonage à la fois ; dossier existant = dépôt Git requis ; relocalisation vers le même dépôt seulement ; branche en lecture seule et omise si illisible ; tri par nom ; liste réduite mémorisée par section ; un seul message pour « introuvable ou privé sans accès » ; refus des URL contenant des identifiants ; ~~accès aux dossiers par bookmarks à portée application sous sandbox~~ (supprimé, D9) ; message de confidentialité lié à H7 bis ; états « introuvable » recalculés au lancement, à la sélection, au retour au premier plan et à la demande (pas de surveillance continue) ; intitulés de l'aide GitHub décrits de mémoire.

## 14. Fichiers

`ADDENDUM-projets.md` (ce document), `hub-prune-ambre.css` et `hub-pa.js` (palette, créés le 2026-12-01), `hub-projets.css`, `index-projets.html`, `23-projets-vide.html`, `24-projets-liste-detail.html`, `25-projets-feuille-cloner.html`, `26-projets-clonage-en-cours.html`, `27-projets-erreurs-clonage.html`, `28-projets-dossier-introuvable.html`, `29-projets-retirer-confirmation.html`, `30-reglages-github.html`, `31-chat-rattacher-projet.html`, `32-projets-fenetre-minimale-texte-agrandi.html`. Mis à jour le 2026-12-01 : seules les maquettes 23 à 32 et leurs fichiers listés ci-dessus ont été modifiés (palette) ; **revue de sécurité (même jour) : seule la maquette 30 de ce lot a été modifiée (phrase « droits de l'utilisateur / Trousseau »)** ; **seconde passe (2026-12-01, PA-20)** : dans 25, 27, 28 et 30, les ⚠ qui signalaient une **erreur** (champs invalides, refus de dossier, échec de clonage, jeton refusé) sont remplacés par ⊗ ; les ⚠ d'avertissement (dossier introuvable, « 6 bis », outils manquants) sont inchangés ; l'écran 43 (service d'assistance injoignable, PA-8) est dans `index-agents.html` ; `SPEC.md`, `hub.css`, `hub-modeles.css`, `hub.js`, les maquettes 01 à 22 et `redesign/` ne le sont pas. Les maquettes n'ont pas été ouvertes dans un navigateur par l'auteur (voir rapport de livraison).
