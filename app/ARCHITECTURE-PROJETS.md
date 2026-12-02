# Luina Harness : architecture des projets et des agents (lots 4a et 4b)

Statut : proposition d'architecture, rédigée le 2026-12-01, **mise à jour le 2026-12-01 après la revue de sécurité de conception et les spikes 4a-0** (source de vérité de cette mise à jour : `app/SECURITE-REVUE-PROJETS.md`, constats F-01 à F-28, décisions tranchées, résultats S1 à S7). Le contrat du helper est livré (`app/HubShared`, 11 méthodes ; 44 tests (occurrences `@Test` comptées le 2026-12-01), voir `HubShared/CONTRAT.md`). (mis à jour 2026-12-01 : lot 4a-4) Sont aussi livrés côté app et HubCore : modèle et règles (4a-1), `CloneService`/`GitHubAccount` (4a-2 partie 2), `ProjectFolderService` et l'interface de la section Projets sur `MockProjectHelper` (4a-4). N'existent PAS : le service d'assistance réel (`HubHelper.xpc`, lot 4a-3) et tout code d'agent (lot 4b) ; les autres extraits de ce document sont des signatures et des schémas. Complète `ARCHITECTURE.md` (qui reste la référence du lot 1) et `design/ADDENDUM-projets.md` ; là où ce document les contredit, c'est signalé en §13.

Entrées : `ARCHITECTURE.md` (en entier), `project.yml`, `Hub.entitlements`, `scripts/check-release-binary.sh`, `design/ADDENDUM-projets.md`. `design/ADDENDUM-agents.md` n'existait pas à la rédaction : le tableau de bord d'agents et ses textes n'ont pas été relus ; les états d'exécution du §7 reprennent ceux de la demande (en attente, en cours, terminé, échec, arrêté, interrompu) et seront à réconcilier avec ce fichier quand il existera.

Les modifications importantes de la mise à jour sont marquées « (mis à jour 2026-12-01 : …) » ; le texte antérieur encore valable est conservé, le texte devenu faux est corrigé en place avec ce marqueur.

**Renvois utiles** : décisions tranchées → §1.1 ; processus et survie des enfants → §3 ; contrat réellement livré → §12 ; lots, verdicts et critères d'acceptation → §11 ; écarts avec les autres documents (dont HubShared et les addendums) → §13 ; registre de vérification → §14 ; ce qui reste à décider par l'utilisateur → §15 et §17.

Légende de preuve : **[VÉRIFIÉ : source]** = observé ou lu pendant cette rédaction (commande, page de documentation, page de manuel locale). **[NON VÉRIFIÉ]** = connaissance générale ou déduction, à confirmer ; les points bloquants sont regroupés en spikes (§11, lot 4a-0). Le registre complet est au §14. (mis à jour 2026-12-01 : **[VÉRIFIÉ : spike Sn]** = observé pendant les spikes 4a-0 sur macOS 27.3, Xcode 27.1, Swift 6.4, arm64 ; résultats détaillés dans `SECURITE-REVUE-PROJETS.md` §3.)

---

## 1. Décisions en un coup d'œil

| # | Sujet | Décision recommandée | Alternative de repli |
|---|---|---|---|
| D1 | Modèle de processus | **B** : app sandboxée + **service XPC embarqué non sandboxé** (`HubHelper.xpc`), cycle de vie lié à l'app. (mis à jour 2026-12-01 : **tranché par l'utilisateur** ; S1 : viable en local, **notarisation Developer ID NON conclusive** ; repli A seulement si la notarisation de B échoue) | A (tout non sandboxé) si la notarisation de B échoue ; C (SMAppService) plus tard seulement si l'on veut des agents qui survivent à l'app |
| D2 | Rôle du helper | **Mécanisme, pas politique** : lance `git` et `claude` avec des arguments/env qu'il construit lui-même, borne les flux, tient un journal. HubCore (côté app) interprète, nettoie (SecretScrubber), persiste, décide | — |
| D3 | Moteur Git | `/usr/bin/git` (chemin absolu) piloté par le helper, derrière un protocole `GitEngine` | libgit2 si le pourcentage fiable ou l'absence d'Outils en ligne de commande devient bloquant |
| D4 | Jeton GitHub | Lu du Trousseau par l'app, envoyé au helper par XPC pour **un clonage**, remis à git par un **askpass éphémère lisant un tube** (ni URL, ni argv, ni env, ni disque) | socket Unix privée si l'héritage de descripteur échoue (spike S5) |
| D5 | Lancement du CLI | `claude -p` en flux `stream-json`, `--permission-mode bypassPermissions` (autonomie complète voulue), connexion propre du CLI, environnement en liste blanche, groupe de processus dédié. (mis à jour 2026-12-01 : consentement **par projet** (§1.1), `permissions.deny` sur les chemins sensibles, web désactivé par défaut, git dédié sans credential helper ; tenue de `deny` sous `bypassPermissions` **[NON VÉRIFIÉ → S4]**) | — |
| D6 | Configuration du dépôt | Par défaut `--setting-sources user` (les hooks et `.mcp.json` du dépôt ne s'exécutent pas) ; niveau « Isolé » (`--safe-mode`) **par défaut pour un dépôt tiers**. (mis à jour 2026-12-01 : le niveau « Confiance au dépôt » **n'est PAS livré en v1** (F-04 : hooks et `.mcp.json` exécutés sans dialogue hors bac à sable) ; il reste décrit au §5.3 pour mémoire) | — |
| D7 | Bac à sable natif du CLI | **Activé par défaut** pour les commandes shell (`sandbox.enabled`, sans reprise hors bac à sable) (mis à jour 2026-12-01 : décision tranchée) ; désactivable seulement par un réglage validé par le helper (affaiblissement, F-07) | désactivé si trop de frictions (§5.6) |
| D8 | Persistance | Schéma **V3** (projets + `projectID` sur la conversation, **avec figement des schémas V1/V2**), puis **V4** (exécutions + segments de sortie bornés) ; `cloudKitDatabase: .none` conservé | V3 unique si l'utilisateur préfère un seul saut |
| D9 | Accès aux dossiers | La sandbox de l'app ne touche **jamais** au contenu des projets ; le helper (non sandboxé) fait tout. L'app n'a besoin que de choisir un dossier (panneau système). **Pas de signets à portée de sécurité** (mis à jour 2026-12-01 : **S2** : `files.user-selected.read-only` nécessaire et suffisant pour que le panneau s'affiche ; le service non sandboxé lit tout chemin reçu en `String` : D9 confirmé) | Signets + `read-write` si l'app doit un jour lire le dépôt (contredit H7 de l'addendum) |
| D10 | Livraison | Developer ID + Hardened Runtime + notarisation + DMG + Sparkle 2 ; signature du plus profond au plus haut ; `check-release-binary.sh` étendu à plusieurs binaires (F-20). **Bloqué** tant que la notarisation de B n'est pas validée (§17) | — |

### 1.1 Décisions tranchées (mis à jour 2026-12-01)

Source : `SECURITE-REVUE-PROJETS.md` §1. Ces décisions remplacent les « recommandations » et « hypothèses » contraires du reste du document.

| Sujet | Décision | Où dans ce document |
|---|---|---|
| Identité du produit | Nom « Luina Harness » (noms de code Hub*) ; bundle id **définitif** `com.bricecourault.luinaharness` (helper : `.helper`, service Trousseau : `.api-keys`) | §10.5 |
| Agent | CLI Claude Code, connexion propre du CLI : Luina Harness ne lit, ne stocke ni ne transmet aucun jeton Claude Code ; autonomie complète voulue par l'utilisateur | §2, §5 |
| Consentement | **Par projet**, mémorisé, versionné, révocable ; entité `ProjectConsent` en schéma V3 ; preuve portée par chaque demande de lancement (`ConsentProof`) et vérifiée par le helper | §6.7, §7.2, §12 |
| Arrêt | **Immédiat, sans confirmation** (⌥⌘.), avec bandeau post-arrêt ; ⌘Q avec agent actif garde une confirmation ; **délai de grâce 5 s** puis arrêt forcé (corrige les 10 s de l'ancien §5.5) | §5.5 |
| Consigne | Seul un **aperçu de 200 caractères** est conservé ; « Relancer » redemande la consigne | §7.3, §7.4 |
| Plafonds | **3 agents simultanés**, **2 h** par exécution ; historique **90 jours ou 50 exécutions** (conservation, pas quota de lancement), supprimé avec le projet ; **pas de plafond de coût dans l'interface** (côté helper seulement) | §5.5, §7.4 |
| Configuration du dépôt | `--setting-sources user` par défaut ; **pas de « Confiance au dépôt » en v1** ; **mode isolé pour un dépôt tiers** | §5.3 |
| Bac à sable natif et permissions | Activé par défaut pour le shell ; `permissions.deny` sur les chemins sensibles ; **WebFetch/WebSearch désactivés par défaut** (activables par projet) | §5.6, §6.7 |
| Git de l'agent | Fichier de configuration git **dédié** à l'agent, **sans credential helper** | §6.7 |
| Binaire `claude` | Vérifié par signature (identifiant d'équipe Anthropic épinglé) ; Outils en ligne de commande d'Apple requis (git) | §5.1, §4.2 |
| Sortie de l'agent | Affichée en **texte inerte** (F-15) ; `SecretScrubber` appliqué à la sortie **affichée, copiée et stockée** | §6.7, §7.3 |
| Modèle de processus | B ; repli A seulement si la notarisation Developer ID de B échoue ; spike S4 reporté avant 4b-2, sous supervision de l'utilisateur | §3, §11, §17 |
| Phrase de consentement (PA-22) (ajouté 2026-12-01 : lot 4a-1) | « L'agent agit avec vos droits et pourrait accéder à d'autres données de votre Mac, y compris à vos mots de passe enregistrés » : validée | §6.7 |
| Notifications (PA-7) (ajouté 2026-12-01 : lot 4a-1) | Autorisation demandée au premier lancement d'un agent | §11 |
| Trousseau (PA-25) (ajouté 2026-12-01 : lot 4a-1) | Mitigation = trousseau « data protection » avec profil de provisionnement, à mettre en place avant 4b-2 ; dépend d'un certificat/profil à créer par l'utilisateur | §10.5, §17 |
| Icônes, logo, provenance, helper (PA-20, PA-21, PJ-14, PA-8) (ajouté 2026-12-01 : lot 4a-1) | Icônes distinctes avertissement/erreur ; « L » provisoire (logo à fournir) ; provenance et aperçu au lancement d'un agent ; écran « helper injoignable » ajouté par le designer | §11 |
| Persistance (lot 4a-1) (ajouté 2026-12-01 : lot 4a-1) | Schémas V1/V2 figés ; `StoreOpener` (sauvegarde, restauration, jamais de base vide silencieuse) ; consentement par projet (`ProjectConsentEntity`) | §7.1, §7.2 |

---

## 2. Contraintes retenues (non négociables, reprises de la demande)

- Projet = dépôt GitHub cloné en local, dossier choisi par l'utilisateur. Dépôts publics sans compte ; privés avec jeton d'accès personnel GitHub au Trousseau, jamais affiché en entier.
- Agent = CLI `claude` lancé dans le dossier du projet, **connexion propre du CLI** : Luina Harness ne lit, ne stocke, ne transmet aucun jeton Claude Code ni clé Anthropic pour lui (`ARCHITECTURE.md` §9).
- **Autonomie complète** : aucune confirmation par action. Risque assumé par l'utilisateur ; documenté (§8), borné (§6) et audité (§7).
- Hors Mac App Store : Developer ID, notarisation, DMG, Sparkle (planifiés, non exécutés).
- Règles métier et données dans HubCore ; SwiftUI = affichage et saisie ; cache local d'abord ; un clonage à la fois ; un agent actif par projet [HYPOTHÈSE du designer à valider] ; dossier sans dépôt Git refusé ; relocalisation vers un autre dépôt refusée.

---

## 3. Question 1 : modèle de processus

### 3.1 Pourquoi l'app sandboxée ne peut pas faire le travail seule

- Un processus enfant d'une app sandboxée hérite de la sandbox ; pour ne pas être tué au lancement, l'exécutable enfant doit être signé avec exactement `app-sandbox` + `inherit` **[VÉRIFIÉ : Apple, « Embedding a command-line tool in a sandboxed app » (developer.apple.com/documentation/xcode) et archive « Enabling App Sandbox Inheritance », lues le 2026-12-01]**. Un `claude` ou un `git` lancé par `Process` depuis l'app sandboxée serait donc confiné au conteneur : il ne verrait ni `~/.claude`, ni le trousseau du CLI, ni le dossier du projet hors des droits accordés. L'agent attendu (autonome, hors dossier) est **incompatible** avec « enfant de l'app sandboxée ».
- Conclusion : tout ce qui lance `git` et `claude` doit s'exécuter dans un processus **non sandboxé** lancé par `launchd` (service XPC ou agent), pas par `posix_spawn` depuis l'app.

### 3.2 Comparaison

| Critère | A. App entière non sandboxée | B. App sandboxée + service XPC embarqué non sandboxé | C. Helper `SMAppService` (agent de lancement) |
|---|---|---|---|
| Moindre privilège | Faible : tout le code (réseau, rendu Markdown du modèle, clés d'API) a les droits de l'agent | Bon : seul un petit binaire a les droits ; l'app garde la sandbox | Idem B |
| Surface d'attaque XPC | Aucune | Le service est **privé au bundle** : launchd cherche dans `Contents/XPCServices` un service dont le `CFBundleIdentifier` correspond **[VÉRIFIÉ : Apple, archive « Creating XPC Services », lue le 2026-12-01]** ; il n'est pas enregistré globalement. Validation du client en plus | Service Mach **global** : joignable par d'autres processus ; la validation de signature du client est la seule barrière. Un nom de service préfixé par un groupe d'app est requis pour parler à une app sandboxée **[VÉRIFIÉ : Apple, doc `com.apple.security.application-groups` : « use app groups to enable IPC between a sandboxed app and a nonsandboxed app » avec l'identifiant de groupe dans le nom de service]** |
| Validation du client | Sans objet | (mis à jour 2026-12-01 : **corrigé par le spike S6**) `NSXPCConnection.setCodeSigningRequirement(_:)` des deux côtés : côté service, **dans `shouldAcceptNewConnection`, avant `resume()`** ; côté app, avant `resume()`. `NSXPCListener.setConnectionCodeSigningRequirement` **plante (SIGSEGV)** sur un listener de service **[VÉRIFIÉ : S6]** : ne pas l'utiliser. Une exigence mal formée = abort (garde CI `csreq`, §6.1) | Idem, mais indispensable |
| Hardened Runtime / notarisation | Simple | Chaque binaire signé Hardened Runtime ; aucun entitlement d'exception requis | Idem |
| Survie d'un agent au ⌘Q / relancement | Non (sauf détaché) | (mis à jour 2026-12-01 : **corrigé par le spike de survie, §3.7**) ni le service ni l'app ne tuent les enfants : ils **survivent** à la mort du service ET de l'app ; la non-survie n'est obtenue que par le **Reaper** et par l'arrêt explicite à la fermeture | **Oui** : l'agent tourne sans l'app |
| Autonomie « sans surveillance » | Selon code | Bornée : aucun agent sans l'app ouverte (⌘Q demande confirmation) | Agents autonomes en arrière-plan sans fenêtre : risque accru, notification système « élément d'arrière-plan », approbation dans Réglages Système (`requiresApproval`) |
| Complexité | Minimale | Moyenne : 1 cible `xpc-service`, protocole XPC, 2 signatures ; (mis à jour 2026-12-01) **une instance du service par processus app** (`ServiceType=Application`), donc plusieurs instances possibles (§3.7) | Élevée : plist `Contents/Library/LaunchAgents`, `SMAppService.agent(plistName:)`, approbation utilisateur, gestion de versions app/agent après mise à jour **[VÉRIFIÉ : Apple, `SMAppService.agent(plistName:)` : le plist doit être dans `Contents/Library/LaunchAgents`]** |
| Sparkle | Sans exception | Sparkle en app sandboxée exige `SUEnableInstallerLauncherService` + deux exceptions `temporary-exception.mach-lookup.global-name` (`<bundle id>-spks`, `-spki`) **[VÉRIFIÉ : sparkle-project.org/documentation/sandboxing, lu le 2026-12-01]** | Idem B + remplacer l'app pendant qu'un agent tourne |
| Données existantes | **Rupture** : la base SwiftData et `UserDefaults` vivent aujourd'hui dans le conteneur sandbox ; passer en non sandboxé change leur emplacement (migration à écrire) **[NON VÉRIFIÉ, déduit de `ARCHITECTURE.md` §4/§6]** | Inchangées | Inchangées |

### 3.3 Décision : B (mis à jour 2026-12-01 : tranchée par l'utilisateur ; repli A seulement si la notarisation Developer ID de B échoue)

Raisons : (1) privilège séparé et réduit au strict nécessaire ; (2) service privé à l'app, plus difficile à joindre que C ; (3) durée de vie liée à l'app **par conception** (mais voir §3.7 : les enfants ne meurent pas d'eux-mêmes, c'est le Reaper et l'arrêt explicite qui bornent l'autonomie dans le temps), ce qui correspond à l'état « interrompu au relancement » demandé ; (4) aucune migration de données ; (5) le contrat (§7) reste indépendant du transport : passer à C plus tard ne changera que l'adaptateur.

**Ce que B ne fait pas (honnêteté)** : la sandbox de l'app ne confine plus une app *compromise* qui peut appeler le helper : un attaquant qui exécute du code dans l'app peut demander « lance un agent avec cette consigne » et obtenir l'exécution de code avec les droits de l'utilisateur. B réduit ce que l'app peut demander (pas d'argument libre, pas de variable d'environnement, pas de chemin hors liste blanche, pas d'exécutable arbitraire, §6), et sépare le code qui analyse du contenu non fiable (Markdown, JSON du modèle) de celui qui détient le pouvoir ; elle ne supprime pas ce pont. Le seul champ libre est la consigne de l'agent, et celle-ci peut tout demander (§8, T2).

### 3.4 Faisabilité réelle (ce qui est établi, ce qui reste à tester)

- **Établi** : « Each XPC service has its own sandbox » et les services se trouvent dans `Contents/XPCServices` **[VÉRIFIÉ : archive Apple « Creating XPC Services »]** ; les enfants lancés par `Process`/`posix_spawn` n'ont pas de sandbox propre, d'où l'inadéquation du §3.1 ; `ENABLE_HARDENED_RUNTIME` reste exigé pour la notarisation **[VÉRIFIÉ : Apple, « Hardened Runtime » : « To upload a macOS app to be notarized, you must enable the Hardened Runtime »]**.
- **Résultat du spike S1 (mis à jour 2026-12-01)** : **B est viable en local [VÉRIFIÉ : S1]**. Un service XPC non sandboxé embarqué (`Contents/XPCServices`) dans une app sandboxée s'exécute **hors sandbox** (lecture et écriture hors conteneur, `posix_spawn`) et **ses enfants n'héritent pas de la sandbox** ; observé en signature ad hoc et Apple Development, par exécutable direct, par `open` et depuis un DMG en lecture seule. Pièces du spike : projet jetable `scratchpad/spikes/` (`build.sh <identité|-> <fichier .ent>`, sources `src/`, témoins d'écriture `witness/`).
- **NON conclusif** : Gatekeeper **avec quarantaine** et **notarisation Developer ID** (aucun certificat Developer ID sur ce Mac, seule identité : Apple Development ; aucune source Apple en ligne lue). La règle « tout exécutable doit être sandboxé » est celle du Mac App Store, pas de Developer ID, mais cela n'est **pas établi**. **[NON VÉRIFIÉ → à valider une fois, avant le chantier lourd 4a-3 ; voir §17 et §11 « BLOQUÉ »]**. Critère de validation : app et service signés Developer ID Application, Hardened Runtime, soumis à `notarytool` (sur confirmation explicite de l'utilisateur), `stapler validate`, `spctl --assess`, lancement depuis un DMG mis en quarantaine ; le service lit le vrai `~/.gitconfig` et exécute `/usr/bin/git --version`. Repli : A.
- **Entitlements** : voir §10 (aucun entitlement sur le service ; l'app en gagne au plus un).

### 3.5 Schéma de processus

```
┌───────────────────── Luina Harness.app (App Sandbox, Hardened Runtime) ─────────────────────┐
│ SwiftUI (ProjectsModel, AgentsModel : présentation seule)                          │
│    │                                                                               │
│ HubCore : ProjectService · CloneService · AgentService · SecretScrubber            │
│           SwiftData V3/V4 (ProjectStore, AgentRunStore : ModelActor)               │
│           CredentialsService (Trousseau : jeton GitHub)                            │
│    │ protocole Swift 6 `ProjectHelper` (async, Sendable, throws(HelperError))      │
│ XPCProjectHelperClient : NSXPCConnection, charges JSON versionnées et bornées      │
└────┼───────────────────────────────────────────────────────────────────────────────┘
     │ XPC (service privé du bundle) + exigence de signature dans les deux sens
┌────▼──── Luina Harness.app/Contents/XPCServices/HubHelper.xpc  (NON sandboxé, Hardened Runtime) ────┐
│ HubHelperKit : PathPolicy · GitEngine · AskpassBroker · CLILocator · EnvBuilder           │
│                AgentLauncher (posix_spawn, groupe de processus) · Journal · Reaper        │
│ Aucune dépendance à SwiftData, aux fournisseurs d'IA, au Trousseau, à SwiftUI            │
└────┬────────────────────────────────┬─────────────────────────────────────────────────────┘
     │ /usr/bin/git (absolu)          │ claude (hors bundle, signé Anthropic, Team ID épinglé)
     │  └─ askpass = ce même binaire  │  └─ processus enfants de l'agent (même groupe)
     │     en mode `--askpass`        │
```

### 3.6 Transmission du « cadre de fichiers »

Le helper n'étant pas sandboxé, un signet à portée de sécurité ne lui apporte rien (il ne le restreint pas) ; il n'en a pas besoin. Décision (D9) :

1. L'app obtient un dossier par le panneau système (`NSOpenPanel`/`.fileImporter`, **spike S2**, mis à jour 2026-12-01 : `com.apple.security.files.user-selected.read-only` est **nécessaire et suffisant** pour que `NSOpenPanel` s'affiche (sans lui, retour immédiat sans fenêtre) **[VÉRIFIÉ : S2]** ; `read-write` non nécessaire car l'app ne lit ni n'écrit dans le dossier. Le **choix réel d'un dossier par l'utilisateur n'a pas été testé** [NON VÉRIFIÉ]).
2. L'app envoie au helper un **`ProjectLocation`** : chemin absolu en `String` + (pour un projet déjà connu) l'identité mémorisée (volume, numéro d'inode, date) renvoyée par le helper à l'enregistrement. L'app n'a **jamais** à résoudre un signet, donc les cas « accès sandbox périmé » de l'addendum (§9) disparaissent ; « introuvable » = le helper ne retrouve pas le dossier. (mis à jour 2026-12-01 : **[VÉRIFIÉ : S2]** le service non sandboxé lit n'importe quel chemin reçu en `String`, sans signet ; D9 confirmé.)
3. Le helper **valide** (`PathPolicy`) avant toute action : chemin absolu, normalisé par `realpath`, existe, répertoire, propriétaire = utilisateur courant, pas un lien symbolique en dernier composant, pas la racine du volume ni le dossier personnel lui-même ni sous `~/Library`, `~/.ssh`, `/System`, `/Library`, `/usr`, `/private/etc` (liste à finaliser), contient un `.git` **répertoire** (ou fichier `gitdir:` suivi une seule fois, jamais hors du dossier) ; pour une exécution, `st_dev`/`st_ino` identiques à ceux enregistrés. Le dernier contrôle est refait juste avant `posix_spawn` (fenêtre TOCTOU résiduelle, T7).
4. Le helper **calcule lui-même** `FolderReport` (état, branche, URL d'origine) en **lisant `.git/HEAD` et `.git/config` comme fichiers** (analyseur minimal) plutôt qu'en exécutant `git` dans un dépôt non fiable (la configuration d'un dépôt peut déclencher des commandes pour certaines sous-commandes, ex. `core.fsmonitor`) [NON VÉRIFIÉ : comportement exact par sous-commande ; la parade est de ne pas exécuter git].
5. Le Trousseau, la base SwiftData et le cache vivent dans l'app ; l'état « introuvable » est recalculé en tâche de fond comme demandé par l'addendum.

### 3.7 Cycle de vie et survie des enfants (réécrit 2026-12-01 d'après les spikes S1 et « survie »)

**Instances du service [VÉRIFIÉ : S1].** Une instance du service est créée **par processus app** (`ServiceType=Application`) ; deux connexions d'un même processus partagent la même instance. Conséquence : le journal et le Reaper doivent gérer **plusieurs instances** (deux processus app, ou une app relancée alors que l'ancienne instance vit encore), sans que l'une nettoie les enfants vivants d'une autre instance (voir 6.5).

**Transactions.** Le service est lancé à la demande par launchd. Il est « inactif » quand son compteur de transactions est nul ; un service avec une transaction ouverte est considéré actif et reçoit `XPC_ERROR_TERMINATION_IMMINENT` avant un arrêt système **[VÉRIFIÉ : `man xpc_main` local, sections sur l'inactivité et `xpc_transaction_begin`]**. Tant qu'un clonage ou un agent tourne, le helper garde **une transaction ouverte** (`xpc_transaction_begin` / `ProcessInfo.beginActivity`) et la ferme à la fin ; sur `TERMINATION_IMMINENT` ou invalidation de la connexion, il arrête tous ses enfants (§5.5).

**Fermeture de l'app.** `applicationShouldTerminate` : si un clonage ou un agent est actif, feuille de confirmation (⌘Q garde une confirmation) puis `.terminateLater`, arrêt propre (§5.5), `reply(toApplicationShouldTerminate:)`.

**Survie des enfants : l'hypothèse précédente est infirmée [VÉRIFIÉ : spike « survie »].** L'ancien texte affirmait que launchd tue le groupe du *job* à la mort du service (sauf `AbandonProcessGroup`). **Observé : launchd ne tue PAS le groupe d'un service XPC.** Les enfants **survivent à la mort du service ET à celle de l'app**, que le groupe soit hérité, créé par `POSIX_SPAWN_SETPGROUP` ou par `POSIX_SPAWN_SETSID`. (`AbandonProcessGroup` figure dans `man launchd.plist` local ; cette lecture ne dit rien du cas d'un service XPC, et l'observation prime.) Conséquences :

1. **Le Reaper est le mécanisme principal, pas un filet** : journal + PID + date de démarrage du processus + `killpg` (6.5). Sans lui, un agent lancé par un helper tué (crash, `kill -9`, mise à jour) continue sans supervision.
2. Il fonctionne **au démarrage de chaque instance du helper**, pas seulement à la reconnexion de l'app (F-13), et ne tue que les enfants dont l'instance propriétaire est morte (pas les agents vivants d'une autre instance).
3. Fenêtre de risque résiduelle : entre le crash du helper et son prochain démarrage, l'agent tourne (T14, PA-3 de l'addendum des agents) ; elle ne peut pas être réduite par launchd. Descendants détachés (démon, `setsid` puis double fork) : voir F-18 et la limite de détection de S7 (6.5).
4. L'état « interrompu au relancement » est donc **recalculé par le journal**, jamais déduit de la mort supposée des enfants.

---

## 4. Question 2 : moteur Git

### 4.1 Comparaison

| Critère | `/usr/bin/git` | Git embarqué (compilé et livré) | libgit2 / SwiftGit2 |
|---|---|---|---|
| Disponibilité | Exige Xcode ou Outils en ligne de commande ; sur un Mac neuf `/usr/bin/git` est un shim qui propose l'installation. Observé ici : Apple Git-157, git 2.54.0, Xcode 27.1 (local) / 27.2 (distant) **[VÉRIFIÉ : `git --version`, `xcode-select -p`, `remote-mac.sh run`]** | Aucune dépendance système | Aucune |
| Progression | Texte sur stderr avec `--progress` : lignes `Receiving objects:  40% (4/10)` **[VÉRIFIÉ : clonage local `file://` dans un dossier temporaire]** ; format humain, non contractuel [NON VÉRIFIÉ : stabilité entre versions] | Idem | Rappels structurés (objets reçus/total) : le plus propre |
| Sécurité (hooks, protocoles) | Tous les leviers existent : `--template=` vide (aucun dossier `hooks` créé **[VÉRIFIÉ : observé]**), `core.hooksPath`, `protocol.allow`, `protocol.<nom>.allow`, `http.followRedirects`, `submodule.recurse`, `transfer.fsckObjects`, `GIT_ALLOW_PROTOCOL`, `GIT_TERMINAL_PROMPT`, `GIT_ASKPASS`, `GIT_CONFIG_GLOBAL` **[VÉRIFIÉ : pages `man git`, `man git-config`, `man git-clone` locales]** | Idem, et on maîtrise la version | Pas d'exécution de hooks ni de filtres ; surface = bibliothèque C analysant des paquets non fiables **dans le helper non sandboxé** |
| Annulation / nettoyage | Signal sur le groupe de processus ; nettoyage du dossier partiel par le helper | Idem | Annulation par retour de rappel ; nettoyage idem |
| Jeton hors URL/argv/journaux/disque | Askpass éphémère (voir 4.3) ; **attention** : l'env d'un processus git est lisible par `ps -wwE` du même utilisateur **[VÉRIFIÉ : observé avec `/usr/bin/git` de Xcode, variable de test visible]** → pas de jeton en variable d'environnement | Idem | Rappel d'identifiants en mémoire : le plus propre |
| Dépôts privés / LFS | HTTPS + jeton ; LFS seulement si `git-lfs` est installé (sinon fichiers pointeurs) | Idem + livrer LFS | Pas de LFS |
| Coût de livraison | Nul | Lourd : des dizaines de binaires à signer/notariser, mises à jour de sécurité à suivre, source GPL à fournir [NON VÉRIFIÉ : obligations exactes] | Dépendance C tierce (supply chain), SwiftGit2 peu maintenu [NON VÉRIFIÉ] |
| Taille / espace disque | Contrôle préalable + classification d'erreur (ENOSPC) | Idem | Idem |

### 4.2 Recommandation : `/usr/bin/git`, derrière `GitEngine`

- Aucune dépendance, tous les durcissements nécessaires existent, l'agent aura de toute façon besoin de `git` pour travailler. Le pourcentage est disponible par analyse de stderr ; l'interface gère déjà le cas « indéterminé » (addendum §10).
- **Détection** (avant d'ouvrir la feuille de clonage et au démarrage du helper) : `xcode-select -p` (code de sortie non nul = aucun outil), puis `/usr/bin/git --version` seulement si les outils existent, **jamais** `git` via le PATH ni l'appel qui déclenche la fenêtre d'installation sans action de l'utilisateur [NON VÉRIFIÉ : le shim affiche une invite d'installation ; à constater sur un Mac sans outils]. Message dédié « Outils en ligne de commande requis » (voir écart §13, E3).
- **Vérification** : `/usr/bin/git` doit être un binaire signé Apple (`SecStaticCodeCheckValidity` avec `anchor apple`) [NON VÉRIFIÉ : à tester]. (mis à jour 2026-12-01 : les Outils en ligne de commande d'Apple sont **requis** (décision) ; F-12 ajoute : version minimale de git, signature de `/usr/bin/git` vérifiée, délai et plafond de taille du clonage.)

### 4.3 Commande et environnement de clonage (cible)

Le helper construit seul la ligne ; HubCore ne transmet que `RepositoryReference` (propriétaire/dépôt, déjà analysés et refusés s'ils contiennent des identifiants), le dossier parent et le nom.

```
/usr/bin/git
  -c protocol.allow=never -c protocol.https.allow=always
  -c core.hooksPath=/dev/null -c core.fsmonitor=false
  -c http.followRedirects=false    # (ajouté 2026-12-01, F-10 : pas de redirection qui enverrait le jeton ailleurs)
  -c credential.helper=            # réinitialise la liste : aucun osxkeychain, aucun gh
  -c submodule.recurse=false -c transfer.fsckObjects=true
  clone --progress --no-recurse-submodules --template= --origin origin
  -- https://github.com/<propriétaire>/<dépôt>.git  <parent>/.hub-partial-<cloneID>
env (liste blanche, rien d'hérité) :
  PATH=/usr/bin:/bin  HOME=<dossier privé 0700 du helper>  LC_ALL=C  LANG=C
  GIT_TERMINAL_PROMPT=0  GIT_ALLOW_PROTOCOL=https
  GIT_CONFIG_NOSYSTEM=1  GIT_CONFIG_GLOBAL=/dev/null
  GIT_ASKPASS=<helper en mode --askpass>   (seulement si un jeton est fourni)
  HTTPS_PROXY / NO_PROXY / ALL_PROXY (et minuscules) recopiés tels quels si présents
```

(mis à jour 2026-12-01, F-10 et F-12 : `http.followRedirects=false` ajouté ; askpass **non prouvé** (S5 non fait) ; analyseur d'invite **strict** ; jeton en **octets effaçables** (`GitHubCredential.zeroize()` dans HubShared) ; **scope d'écriture** du jeton à éviter (lecture seule recommandée) ; délai, plafond de taille, espace disque, version minimale de git et signature de `/usr/bin/git` à contrôler.)

Points de conception, avec leur justification :

1. **Configuration utilisateur neutralisée.** Observé sur ce Mac : la configuration système de Xcode déclare `credential.helper=osxkeychain` et la configuration utilisateur déclare un assistant `gh auth git-credential` pour github.com **[VÉRIFIÉ : `git config --show-origin --list`]**. Sans `credential.helper=` et `GIT_CONFIG_GLOBAL=/dev/null`, un clonage réussi avec le jeton de Hub **l'enregistrerait dans le Trousseau via osxkeychain** (git appelle `credential approve` après succès) [NON VÉRIFIÉ : séquence exacte, mais comportement standard de git]. Contre-partie : une configuration proxy/CA d'entreprise propre à git est ignorée ; les variables de proxy standard sont recopiées ; un réglage « Configuration Git personnalisée » reste hors périmètre.
2. **Dossier partiel + renommage atomique.** Le clone se fait dans `.hub-partial-<cloneID>` du dossier parent, puis `renamex_np(..., RENAME_EXCL)` vers le nom final (`RENAME_EXCL` existe, « sur les systèmes de fichiers qui le supportent » **[VÉRIFIÉ : `man renamex_np` local]** ; repli : contrôle d'absence + `rename`). Effets : « destination existante » n'écrase jamais rien ; un dossier incomplet ne ressemble jamais à un projet ; nettoyage = supprimer le seul dossier partiel enregistré au journal (le cœur « ne supprime jamais un dossier qu'il n'a pas créé »).
3. **Askpass éphémère.** Le helper se lance lui-même avec `--askpass` ; git l'appelle avec une invite. Le mode askpass : (a) refuse de répondre si l'invite ne désigne pas exactement `github.com` (anti-redirection) ; (b) répond `x-access-token` à « Username » puis lit le jeton sur un **descripteur de tube hérité** (aucune variable, aucun argument, aucun fichier) ; (c) se termine. Le descripteur n'est transmis qu'au processus git (`POSIX_SPAWN_CLOEXEC_DEFAULT` + action de fichier explicite **[VÉRIFIÉ : drapeau présent dans `man posix_spawnattr_setflags` local]**) ; que git le laisse hériter jusqu'à l'askpass est **[NON VÉRIFIÉ → spike S5]** ; repli : socket Unix dans un dossier 0700, un seul accept, contrôle du PID pair. Nom d'utilisateur `x-access-token` : [NON VÉRIFIÉ, à confirmer avec jeton fin et classique].
4. **Pas de `--depth`/`--filter` par défaut** : un clone complet est ce que l'utilisateur attend d'un « dépôt cloné » (historique, `git log` pour l'agent). Point ouvert P-G2.
5. **Espace disque.** Avant : `volumeAvailableCapacityForImportantUsage` du volume cible ≥ seuil (proposé 500 Mio) ; pendant : détection de « No space left on device » → `espaceInsuffisant`. Une taille précise exigerait un appel à l'API GitHub (champ `size`) [NON VÉRIFIÉ] : hors lot.
6. **Classification des échecs** (dans HubCore, sur code de sortie + queue de stderr bornée et nettoyée, avec fixtures de tests) : « terminal prompts disabled » sans jeton ou « Repository not found » → `introuvableOuPrivé` ; « Authentication failed » avec jeton → `jetonRefusé` ; « Could not resolve host » / connexion impossible → `réseau` ; « No space left » → `espaceInsuffisant`. Les libellés réels de git/GitHub sont **[NON VÉRIFIÉS]** (aucun appel réseau n'a été fait) : les tests de classification utilisent des fixtures à enregistrer lors du premier clonage manuel réel.
7. **Sous-modules** : non clonés (`--no-recurse-submodules`, `submodule.recurse=false`) ; l'agent peut les initialiser lui-même, sous sa propre responsabilité (T2). Les URL `ext::`/`file:` sont de toute façon bloquées par `protocol.allow=never` + `GIT_ALLOW_PROTOCOL=https`.
8. **Filtres `.gitattributes`** : aucun filtre n'est défini dans la configuration neutralisée ; un filtre `lfs` ne s'exécute que si `git-lfs` est installé ET configuré, ce qui n'est pas le cas avec `GIT_CONFIG_*` neutralisés [NON VÉRIFIÉ].

---

## 5. Question 3 : lancement du CLI Claude Code

Source des options : `claude --help` exécuté en local (**[VÉRIFIÉ : version 2.1.333 (Claude Code)]**) et pages `code.claude.com/docs` (`headless`, `permissions`, `permission-modes`, `sandboxing`), lues le 2026-12-01. Aucune commande n'a été lancée avec une consigne ; `claude auth status` n'a **pas** été exécutée (voir 5.3).

### 5.1 Localisation du binaire

Observé : `~/.local/bin/claude` est un lien symbolique vers `~/.local/share/claude/versions/2.1.333`, un exécutable Mach-O arm64, identifiant de signature `com.anthropic.claude-code`, Hardened Runtime, `Authority=Developer ID Application: Anthropic PBC`, `TeamIdentifier=Q6L2SF6YDW` **[VÉRIFIÉ : `ls -l`, `file`, `codesign -dvv`]**. Aucun `claude` dans `/opt/homebrew/bin` ni `/usr/local/bin` ici, ni sur le Mac distant (qui n'a aucun `claude`) **[VÉRIFIÉ]**. Le `PATH` d'un processus lancé par launchd n'est pas celui du shell (ici `launchctl getenv PATH` est vide ; le défaut est minimal [NON VÉRIFIÉ : valeur exacte]).

Ordre de résolution, fait **par le helper** (HubCore ne fournit qu'un chemin facultatif choisi par l'utilisateur) :

1. Chemin choisi par l'utilisateur dans Réglages (sélecteur de fichier), s'il existe.
2. Emplacements usuels dans cet ordre : `~/.local/bin/claude` (observé), `/opt/homebrew/bin/claude`, `/usr/local/bin/claude`, `~/.claude/local/claude` [NON VÉRIFIÉ : emplacement d'autres installateurs].
3. ~~Sur demande seulement (bouton « Rechercher »), `/bin/zsh -l -c 'command -v claude'`~~ (mis à jour 2026-12-01 : **retiré**, F-19 : détection du CLI **sans `zsh -l`** ; un shell de connexion exécute les fichiers de démarrage de l'utilisateur et un chemin libre est refusé par le contrat HubShared. Le chemin choisi dans Réglages, s'il subsiste, doit passer par `PathPolicy` et par la validation de signature ; son articulation avec « aucun chemin libre » reste à trancher, voir §13 E8).
4. Jamais : un `claude` résolu depuis le `PATH` hérité, un chemin relatif, ou un chemin sous le dossier du projet.

Validation du binaire retenu : fichier régulier exécutable, propriétaire utilisateur ou root, non modifiable par le groupe/les autres, chemin canonique (liens résolus) enregistré ; **signature** : `SecStaticCodeCheckValidity` avec l'exigence `anchor apple generic and identifier "com.anthropic.claude-code" and certificate leaf[subject.OU] = "Q6L2SF6YDW"` (Team ID **observé** ; syntaxe exacte de l'exigence à valider avec `csreq`/`codesign -R`). Un binaire non conforme (script npm, build maison) est **refusé** avec un message clair. (mis à jour 2026-12-01 : « Utiliser quand même cet exécutable » est **supprimé** : F-07 interdit tout chemin d'exécutable libre dans le contrat, et l'addendum des agents ne l'expose pas ; la syntaxe de l'exigence est de plus à tester avec `csreq -t`, comme pour S6.) Revalidation de la signature **juste avant `posix_spawn`** (F-19). Les installations par npm sont **[NON VÉRIFIÉES]** (je n'ai pas observé leur forme).

### 5.2 Détection : installé, version, compatibilité

- **Installé** : étape 5.1.
- **Version** : `claude --version` → `2.1.333 (Claude Code)` **[VÉRIFIÉ]**, délai 5 s, environnement en liste blanche.
- **Compatibilité** : double contrôle. (a) Version ≥ `minimumVersion` (constante dans le helper, à fixer au spike S4 ; ≥ 2.1.333 est la seule version observée) ; (b) **présence des options nécessaires dans `claude --help`** (mêmes options que 5.4) : plus robuste qu'un numéro de version. Absent ou trop ancienne → `versionIncompatible(found:, minimum:)`.
- **Connecté** : le sous-commande `claude auth status` existe et accepte `--json` (défaut) et `--text` **[VÉRIFIÉ : `claude auth --help`, `claude auth status --help`]**. Son contenu n'a **pas** été observé (non exécutée : elle lit les identifiants du CLI et pourrait afficher un compte). Règle : Hub exécute la commande **comme le CLI le ferait**, ne lit que le code de sortie et un champ booléen documenté, **jette** le reste de la sortie, ne la journalise pas, ne la persiste pas. Format du champ : **[NON VÉRIFIÉ → spike S4]**. Si la commande n'est pas fiable, repli : l'état « non connecté » est déduit de l'échec du premier lancement (classé dans `AgentFailureKind.notSignedIn`). Hub n'offre pas de connexion ; il affiche « Ouvrez un terminal, lancez `claude`, puis connectez-vous » (texte à localiser).
- `claude doctor` : non utilisé (lit des fichiers de réglages du dossier courant).

### 5.3 Mode non interactif, flux structuré, autonomie

Options trouvées dans `claude --help` **[VÉRIFIÉ]** :

| Besoin | Option exacte | Remarque |
|---|---|---|
| Non interactif | `-p, --print` | Le dialogue de confiance du dossier est **ignoré** en `-p` |
| Flux de sortie | `--output-format stream-json` (choix : `text`, `json`, `stream-json`) | Doit être combiné à `-p` ; `--verbose` est-il requis avec `stream-json` ? **[NON VÉRIFIÉ → S4]** |
| Messages partiels | `--include-partial-messages` | Seulement `-p` + `stream-json` |
| Entrée | `--input-format stream-json` (choix : `text`, `stream-json`) ; stdin lue en mode `-p` **[VÉRIFIÉ : doc `headless`, exemple `cat fichier \| claude -p '...'`]** | Schéma des messages d'entrée **[NON VÉRIFIÉ → S4]** ; consigne passée par stdin pour éviter `ps` et `ARG_MAX` |
| Autonomie complète | `--permission-mode bypassPermissions` (choix : `acceptEdits`, `auto`, `bypassPermissions`, `manual`, `dontAsk`, `plan`) ; équivalent historique `--dangerously-skip-permissions` | L'aide du CLI le dit : « Recommended only for sandboxes with no internet access ». C'est l'inverse du cas d'usage de Hub ; décision assumée par l'utilisateur, documentée au §8 |
| Invites sans interlocuteur | `--permission-prompts none` (« anything that would prompt is denied automatically ») | À utiliser : en `-p` il n'y a personne pour répondre. La doc indique que certains garde-fous (suppression de chemins critiques) demandent encore confirmation même en `bypassPermissions` ; avec `none` ils sont **refusés** [NON VÉRIFIÉ : interaction exacte] |
| Identifiant de session | `--session-id <uuid>` ; reprise `--resume <id>` | `AgentRun.id` = identifiant de session CLI → reprise possible après « interrompu » |
| Pas de persistance | `--no-session-persistence` | **Non utilisé** (la reprise a plus de valeur) ; les transcriptions du CLI restent dans son propre dossier, hors périmètre de Luina Harness |
| Plafond de coût | `--max-budget-usd <montant>` | Seulement `-p` ; pertinence avec un abonnement [NON VÉRIFIÉ] ; réglage facultatif |
| Sources de réglages | `--setting-sources <user,project,local>` | **Vérifié par la doc** : `--setting-sources user` ne lit ni les réglages ni le `.mcp.json` du projet |
| Mode isolé | `--safe-mode` | Désactive CLAUDE.md, skills, plugins, hooks, serveurs MCP, etc. ; l'authentification et les outils intégrés fonctionnent normalement |
| Mode minimal | `--bare` | **Inutilisable ici** : n'accepte que `ANTHROPIC_API_KEY`/`apiKeyHelper`, « OAuth and keychain are never read » : incompatible avec la connexion propre du CLI |
| Réglages ponctuels | `--settings <fichier-ou-json>` | Sert à activer le bac à sable natif (6.6) |
| Répertoire supplémentaire | `--add-dir` | Non utilisé |
| Mode restreint | `--restricted` | Retire Bash et les outils d'exécution ; refuse `bypassPermissions` ; **non utilisé** (incompatible avec l'autonomie), mais base d'un futur mode « lecture seule » |

Ligne de commande cible, construite par le helper (jamais par l'app) :

```
<claude> -p --output-format stream-json --include-partial-messages [--verbose si requis]
         --session-id <uuid> --permission-mode bypassPermissions --permission-prompts none
         --setting-sources user            # niveau « Réglages utilisateur » (défaut)
         [--safe-mode]                     # niveau « Isolé »
         [--settings '<json du bac à sable natif>']
         [--model <id>]                    # facultatif, pas de liste dans Luina Harness
   (consigne sur stdin)  ;  répertoire de travail = dossier du projet
```

(mis à jour 2026-12-01 : **le niveau « Confiance au dépôt » n'est PAS livré en v1** (F-04). Le texte suivant est conservé pour mémoire et pour justifier ce refus.) Le niveau « Confiance au dépôt » omettrait `--setting-sources user` : hooks et `.mcp.json` du dépôt s'exécuteraient alors **sans dialogue**, hors bac à sable (doc `headless` : « Without --bare, a -p session runs the hooks in a project's .claude/settings.json and connects the servers in its .mcp.json, even in a folder you've never trusted » **[VÉRIFIÉ]**). Niveaux effectifs en v1 : **`userSettings`** (défaut) et **`isolated`** (`--safe-mode`), ce dernier **par défaut pour un dépôt tiers** (provenance du dépôt : F-03). Avant tout lancement, le helper **inspecte** le dépôt (`.claude/`, `.mcp.json`, `CLAUDE.md`, hooks exécutables, liens sortants) et, pour un dossier existant, applique un `ConfigAuditor` à `.git/config` et aux hooks (fsmonitor, sshCommand, alias, filter… : F-05) avec refus ou passage en mode isolé. `--setting-sources user` n'empêche **pas** la lecture de `CLAUDE.md` [NON VÉRIFIÉ → S4].

### 5.4 Environnement du processus (liste blanche)

Le service XPC est lancé par launchd, il n'hérite donc pas de l'environnement de l'app [NON VÉRIFIÉ, comportement connu] ; le helper construit **quand même** l'environnement de zéro.

| Passé | Valeur |
|---|---|
| `HOME` | vrai dossier personnel (via `getpwuid`, pas `NSHomeDirectory()` de l'app sandboxée) : nécessaire à la connexion et aux réglages du CLI |
| `PATH` | dossier du binaire `claude` + `/usr/bin:/bin:/usr/sbin:/sbin` + `/opt/homebrew/bin` et `/usr/local/bin` s'ils existent ; jamais `.` ni le dossier du projet |
| `USER`, `LOGNAME`, `SHELL`, `LANG`, `LC_ALL`, `TMPDIR` (dossier privé par exécution), `TERM=dumb`, `NO_COLOR=1` | fixés |
| Proxys et CA (`HTTPS_PROXY`, `HTTP_PROXY`, `NO_PROXY`, `ALL_PROXY` et minuscules, `SSL_CERT_FILE`, `NODE_EXTRA_CA_CERTS`) | recopiés si présents dans l'environnement du helper |

**Jamais** passés : `ANTHROPIC_*`, `OPENAI_*`, `GOOGLE_*`/`GEMINI_*`, `GITHUB_TOKEN`/`GH_TOKEN`, `AWS_*`, `SSH_AUTH_SOCK`, `DEVELOPER_DIR`, `DYLD_*`, `XPC_*`, et tout `HUB_*`. Conséquence assumée : un utilisateur qui s'authentifie au CLI uniquement par `ANTHROPIC_API_KEY` dans son shell apparaîtra « non connecté » dans Hub (connexion propre du CLI uniquement).

### 5.5 Processus, flux, limites, arrêt

- **Lancement** : `posix_spawn` avec `POSIX_SPAWN_SETPGROUP` (nouveau groupe), `POSIX_SPAWN_CLOEXEC_DEFAULT`, tubes explicites pour 0/1/2, répertoire de travail du projet. `Foundation.Process` n'est pas retenu : pas de contrôle du groupe ni des descripteurs [NON VÉRIFIÉ pour la version actuelle de Foundation].
- **Lecture** : une tâche par flux ; **lignes bornées** (≥ 1 Mio : tronquée et marquée), tampon de reprise borné, aucun accumulateur non borné. Le helper n'interprète pas le JSON ; il émet des **trames** `(runID, séquence, flux, octets)` de ≤ 64 Kio et un événement de fin (code de sortie ou signal, cause). HubCore décode, nettoie, segmente, persiste (§6).
- **Contre-pression** : lots d'au plus ~10 messages XPC/s ; au-delà, le helper garde un tampon borné (par exécution, 4 Mio) puis **abandonne le texte** (l'événement « sortie perdue » est compté) mais jamais l'exécution ; l'agent n'est pas bloqué par l'interface.
- **Arrêt** (mis à jour 2026-12-01 : **immédiat, sans confirmation** : bouton ou ⌥⌘. agit tout de suite, bandeau post-arrêt « Agent arrêté. Les fichiers déjà modifiés n'ont pas été annulés » ; seul ⌘Q avec agent actif demande une confirmation ; F-25) : `AgentService.stop` → helper : instantané des descendants (`proc_listchildpids`, récursif) puis `SIGTERM` au groupe, délai de grâce (**5 s** ; mis à jour 2026-12-01 : alignement sur la décision utilisateur et sur l'addendum des agents, qui disait déjà 5 s ; l'ancien texte disait 10 s), puis `SIGKILL` au groupe **et** aux descendants repérés qui auraient changé de groupe. Un petit-enfant qui se détache complètement (démon, `setsid` puis double fork) peut survivre : **risque résiduel** documenté. État final `stopped` (demande utilisateur) ou `failed(.timeout)` (durée maximale atteinte, par défaut 2 h, réglable).
- **Au relancement** : voir 6.5 (journal) et §7 (`recoverRuns`). Toute exécution `pending`/`running` en base sans enregistrement vivant côté helper passe à `interrupted` ; reprise manuelle possible par `--resume <id>`.
- **Plusieurs agents** : un par projet (hypothèse), plafond global de **3** (décision tranchée 2026-12-01) ; appliqué par HubCore et **imposé** par le helper (défense en profondeur, F-23). Durée maximale **2 h** par exécution (tranché). Historique : 90 jours ou 50 exécutions, **conservation et non quota de lancement**. **Aucun plafond de coût dans l'interface** (`--max-budget-usd` éventuel côté helper seulement). (mis à jour 2026-12-01 : lot 4a-4) `HelperConfiguration.default.maxConcurrentRuns` vaut désormais **3** dans HubShared (bornes 1 à 3, lu dans `HelperConfiguration.swift`) : l'ancien écart E9 est résolu côté code. La file « en attente » vit dans HubCore.
- **Notifications de fin** (le contenu exact du texte et l'icône sont à trancher, §17) : émises par l'app (`UNUserNotificationCenter`, skill `developer-swift-lib-usernotifications`) quand l'app n'est pas au premier plan : titre = projet, corps = état (« terminé », « échec », « arrêté »), **jamais** un extrait de sortie ni un chemin ; autorisation demandée au premier lancement d'agent, pas au démarrage ; texte localisé ; clic = ouverture de l'exécution dans le tableau de bord.

### 5.6 Bac à sable natif du CLI (borne supplémentaire, D7)

La doc `sandboxing` **[VÉRIFIÉ, lue le 2026-12-01]** : sur macOS le CLI embarque un bac à sable basé sur Seatbelt, **désactivé par défaut**, activable par `sandbox.enabled` dans un fichier de réglages (donc aussi par `--settings`). Lorsqu'il est actif, les **commandes shell et leurs enfants** n'écrivent que dans le répertoire de travail, un dossier temporaire et les dossiers ajoutés ; le réseau passe par un proxy qui vérifie une liste de domaines (vide au départ) ; les clés `sandbox.filesystem.denyRead/denyWrite`, `sandbox.credentials` (fichiers et variables à protéger, ex. `~/.ssh`, `~/.aws/credentials`, `GITHUB_TOKEN`), `sandbox.network.allowedDomains` existent ; `"allowUnsandboxedCommands": false` supprime la reprise hors bac à sable (que `bypassPermissions` accorderait sans demander), `failIfUnavailable` empêche de démarrer sans bac à sable.

**Limites établies par la même page** : les outils de fichiers et web intégrés (Read, Edit, Write, WebFetch, WebSearch) **ne sont pas** dans le bac à sable (ils obéissent aux règles de permission, donc, en `bypassPermissions`, à rien) ; les hooks, serveurs MCP locaux, LSP et assistants tournent « avec tous vos droits ». Le bac à sable natif réduit donc le rayon d'action des **commandes shell**, pas de l'agent. Friction attendue : builds écrivant hors du dossier (DerivedData, caches), `npm install` et tout accès réseau non listé, `git` par SSH, `docker`. Valeurs par défaut proposées : activé ; `allowUnsandboxedCommands:false` ; `failIfUnavailable:true` ; `credentials` refusant `~/.ssh`, `~/.aws`, `~/.gnupg`, `~/.config/gh`, `~/.netrc` et les variables `GITHUB_TOKEN`/`GH_TOKEN`/`NPM_TOKEN` ; domaines autorisés = liste réglable (par défaut `api.anthropic.com`, `github.com`, registres usuels : à valider). Interaction du réseau avec `bypassPermissions` (« Your permission mode decides what happens to other hosts ») **[NON VÉRIFIÉ → S4]**. (mis à jour 2026-12-01 : **décision tranchée** : bac à sable natif **activé par défaut** pour le shell ; configuration du dépôt non chargée par défaut. Il reste insuffisant seul (F-02) : voir 6.7 pour les `deny`, le web et le git dédié.)

---

## 6. Sécurité du helper : contrats d'implémentation

### 6.1 Surface XPC

- Protocole `@objc` **minimal** : quelques méthodes qui échangent uniquement `Data` (JSON `Codable` versionné) et types primitifs ; pas de `NSSecureCoding` de classes arbitraires. Taille maximale de message en entrée (256 Kio) et en sortie (256 Kio), décodage strict (champs inconnus ignorés, valeurs hors bornes = refus), `protocolVersion` dans la poignée de main ; version incompatible = `HelperError.incompatibleProtocol`.
- Exigence de signature (réécrit 2026-12-01 d'après le spike **S6**, F-09) :
  - **API** : `NSXPCConnection.setCodeSigningRequirement(_:)` des deux côtés ; côté service, **dans `listener(_:shouldAcceptNewConnection:)`, avant `resume()`**. `NSXPCListener.setConnectionCodeSigningRequirement` est **à proscrire** : il **plante (SIGSEGV)** sur un listener de service **[VÉRIFIÉ : S6]**.
  - **Exigence qui fonctionne [VÉRIFIÉ : S6, signature Apple Development]** : `identifier "<id>" and anchor apple generic and certificate leaf[subject.OU] = "<TEAM>"`. L'identifiant **seul ne suffit pas** ; un client ad hoc, **même avec le bon identifiant**, est refusé (erreur générique 4097) **[VÉRIFIÉ : S6]**. Un client non signé ne peut pas s'exécuter sur ce Mac (tué par le noyau) : le test négatif utilise donc un client **ad hoc**, pas un client non signé.
  - **Developer ID** : la syntaxe (chaîne de certificats Developer ID) a été **compilée mais NON testée** (il faut un certificat Developer ID) **[NON VÉRIFIÉ]** ; à tester une fois le certificat disponible (§17). Identifiant `com.bricecourault.luinaharness` (définitif), équipe `<TEAMID>` ; en Debug, exigence plus souple (certificat de développement de l'équipe), **jamais ad hoc en Release**.
  - **Garde CI** : une exigence mal formée provoque un abort au runtime ; chaque exigence embarquée est validée en CI par `csreq -r=<exigence> -t` (contrôle à ajouter à `check-release-binary.sh`, §10.3).
  - **Test de non-régression** : un client ad hoc doit être refusé (`unauthorizedClient` côté contrat HubShared, erreur 4097 côté NSXPC) ; test à ajouter en 4a-3.
- Aucune méthode n'accepte un exécutable, un argument, une variable d'environnement ou une commande shell. Les entrées : `RepositoryReference`, `ProjectLocation`, nom de dossier validé, consigne (texte), niveau de confiance (énumération), modèle (identifiant validé), identifiants de session, jeton GitHub (opaque).

### 6.2 Validation des entrées par le helper (liste)

URL : reconstruite côté helper depuis (propriétaire, dépôt) validés par `^[A-Za-z0-9._-]{1,100}$` (et refus de `.`/`..`), schéma et hôte fixes `https://github.com` ; un identifiant commençant par `-` est refusé ; `--` précède toujours l'URL. Nom de dossier : 1 à 255 octets, sans `/`, `:` ni caractère de contrôle, différent de `.`/`..`. Parent : `PathPolicy` (3.6). Consigne : UTF-8, ≤ 64 Kio, passée par stdin ; jamais en argument.

### 6.3 Journal (audit côté helper)

Fichier du helper, **non modifiable par l'app** : `~/Library/Application Support/HubHelper/journal.jsonl`, dossier 0700, fichier 0600, **sans jeton, sans consigne, sans sortie**. Contenu : horodatage, `cloneID`/`runID`, action (clone démarré/terminé/annulé/nettoyé ; agent démarré avec chemin canonique, version du CLI, chemin du CLI, niveau de confiance, mode de permission, présence du bac à sable natif, **noms** des variables d'environnement passées ; agent terminé avec code/signal), `pid`, groupe de processus et **date de démarrage du processus** (anti-réutilisation de PID). Rotation par taille (1 Mio × 5). Chemins journalisés par `os.Logger` en `privacy: .private`. (mis à jour 2026-12-01 : le journal est **partagé entre instances** du service (§3.7) et chaque entrée devrait porter l'instance propriétaire [HYPOTHÈSE de conception] ; F-13 : le journal est un fichier modifiable par le même utilisateur, il **ne doit donc jamais piloter seul** une suppression ou un signal, voir 6.5.)

### 6.4 Interdits explicites dans le helper

Pas de `NSTask`/shell (`/bin/sh -c`), pas d'interpolation, pas d'exécution d'un chemin fourni par l'app autre que le `claude` validé (5.1), pas d'accès au Trousseau, pas de réseau autre que celui des processus enfants, pas de lecture de `~/.claude*`, pas d'écriture hors dossier partiel, journal et dossier du projet.

### 6.5 Reaper (nettoyage après crash) : mécanisme principal (réécrit 2026-12-01)

Au vu du spike de survie (§3.7), les enfants **ne meurent pas** avec le service ni avec l'app : le Reaper n'est pas un filet de sécurité mais le **mécanisme principal** de non-survie.

- **Quand** : au **démarrage de chaque instance du helper** (F-13), pas à la reconnexion de l'app : une reconnexion ne doit jamais tuer d'agents vivants.
- **Quoi (agents)** : pour chaque entrée « en cours » du journal dont l'**instance propriétaire est morte**, si le PID existe **et** que l'**exécutable et la date de démarrage correspondent** à ceux journalisés, envoyer `SIGTERM` puis `SIGKILL` au groupe (`killpg`) ; sinon ne **rien** signaler (anti-réutilisation de PID). Marquer l'entrée `interrupted` ; exposer le résultat par `recoverRuns()` (4b).
- **Quoi (clonages)** : supprimer le dossier partiel enregistré, **uniquement** de la forme `.hub-partial-<UUID>`, **sous un parent enregistré**, par `openat`/`unlinkat` (pas de suivi de lien), jamais un autre dossier. Le journal étant modifiable, ces règles sont revérifiées au moment de l'action et non lues dans le journal.
- **Plusieurs instances** : le Reaper ne touche pas aux enfants d'une instance **vivante** ; il lui faut un moyen de savoir si l'instance propriétaire vit (PID + date de démarrage de l'instance elle-même) [HYPOTHÈSE de conception, non testée].
- **Limite S7 [VÉRIFIÉ]** : retrouver un descendant détaché par marqueur d'environnement (`HUB_RUN_ID`) via `KERN_PROCARGS2` ou `ps -wwE` ne marche **que pour les processus non-plateforme du même utilisateur** : l'environnement des binaires plateforme (`/bin/sh`, `/bin/sleep`, git Apple) est **vide** (descendants plateforme invisibles) et le marqueur est **perdu si l'environnement est purgé**. Le marqueur retrouvé après double fork + `setsid` est donc un complément, **pas une garantie** ; descendant détaché = risque résiduel documenté (F-18).
- **Test** (critères §11 « sécurité ») : jamais de suppression hors `.hub-partial-<UUID>` sous un parent enregistré ; jamais de signal à un processus dont l'exécutable ou la date de démarrage ne correspondent pas ; pas de mort d'agents vivants à la reconnexion.

### 6.6 Politique de pondération « mécanisme / politique »

Le helper impose : chemins, arguments, environnement, bornes, signaux, journal. HubCore décide : états, classification des échecs, segmentation et rétention de la sortie, textes, notifications. Ainsi un app compromise ne choisit pas les options dangereuses ; un helper compromis (entrée non fiable : flux de l'agent) n'a pas à analyser du JSON.

### 6.7 Décisions de sécurité tranchées pour l'agent (ajouté 2026-12-01, revue F-01 à F-07, F-14 à F-16, F-24)

Toutes sont **imposées par le helper**, jamais passées en paramètre de lancement (F-07, vérifié dans `HubShared`, voir §12).

1. **Consentement par projet (F-01)** : chaque `startAgent` porte une `ConsentProof` (version du texte, SHA-256 du texte, `FolderIdentity`, `RepositoryKey`) que le helper compare à sa politique (`ConsentPolicy`) et au projet enregistré ; refus typé `consentInvalid(malformed | outdatedTextVersion | textHashMismatch | folderMismatch | repositoryMismatch)` **[VÉRIFIÉ : code HubShared, tests]**. Le consentement est stocké côté app (`ProjectConsent`, §7.2). Il est **invalidé** par : changement d'origine du dépôt, d'identité du dossier, de version du texte, ou **affaiblissement** de la configuration ; une action affaiblissante déclenche une **alerte émise par le helper** (confirmation native hors de l'app, `ConfirmationToken` à usage unique lié au changement exact). Limite connue : le contrat ne peut pas prouver qu'un appel vient d'un geste humain (CONTRAT.md « Non tranché »).
2. **`permissions.deny` sur les chemins sensibles (F-02, F-06)** : règles `deny` de lecture et d'écriture sur les chemins sensibles (`~/.ssh`, `~/.config/gh`, `~/.aws`, `~/.gnupg`, `~/.netrc`, `~/.claude`, `~/.zshrc`, `~/.gitconfig`, LaunchAgents, magasins de l'app ; **liste exacte à finaliser**, P-A3). Elles couvrent les outils de fichiers que le bac à sable natif ne couvre pas. **Tenue de `deny` sous `bypassPermissions` : [NON VÉRIFIÉ → S4]** ; en attendant, ce n'est pas une garantie. **Sentinelle d'intégrité** avant/après exécution sur ces chemins : **détection, pas prévention**.
3. **Web désactivé par défaut (F-02, T12)** : `WebFetch` et `WebSearch` interdits par défaut, activables **par projet** ; l'activation est un affaiblissement (`WebAccess.enabled`, jeton de confirmation, alerte). Texte de consentement : exfiltration par le web (F-26).
4. **Git dédié sans credential helper (F-02, F-10)** : l'agent reçoit un **fichier de configuration git dédié** (pas celui de l'utilisateur) sans `credential.helper` : pas de `git push` avec les droits de l'utilisateur via `osxkeychain` ou `gh auth git-credential` (observés sur ce Mac, §4.3). Le jeton GitHub de Hub n'est **jamais** transmis à l'agent.
5. **Dépôt tiers (F-03)** : mode isolé (`--safe-mode`) par défaut ; provenance du dépôt mémorisée ; avertissement à l'ajout d'un dépôt non maîtrisé.
6. **Sortie en texte inerte (F-15)** : la sortie de l'agent est affichée comme **texte brut** : aucun Markdown rendu, aucun lien actif, aucune image distante (**aucune requête réseau** lors de l'affichage, test exigé §11).
7. **`SecretScrubber` (F-16)** appliqué à la sortie **affichée, copiée et stockée**, étendu : GitHub (`github_pat_`, `ghp_`, `gho_`, `ghs_`, `ghu_`, `ghr_`), AWS, Slack, Stripe, JWT, PEM, URL avec identifiants, `.env`, et secrets **coupés entre trames** (tampon de recouvrement). Un secret de forme inconnue n'est **pas** détecté ; l'avertissement avant « Copier la sortie » le dit (addendum agents).
8. **Environnement de l'agent (F-24)** : liste blanche exacte (§5.4) ; à traiter en plus : proxys avec identifiants, `umask`, `ulimit`, variables `CLAUDE_*`/`XDG_*`. Aucune variable `ANTHROPIC_*`, `OPENAI_*`, `GEMINI_*`, `GH_*`, `GITHUB_TOKEN`, `AWS_*`, `SSH_AUTH_SOCK`, `DYLD_*` (test exigé §11).
9. **Confidentialité locale (F-17)** : seule la consigne **aperçu de 200 caractères** est stockée ; les transcriptions du CLI restent dans `~/.claude` (hors de portée de Luina Harness, à dire dans le texte de consentement, F-26) ; piste d'audit **auto-déclarée donc indicative** (F-27).
10. **Hardened Runtime sans entitlement superflu (F-28)** : voir §10.1.
11. **Clonage (F-12)** : délai, plafond de taille, espace disque (500 Mio proposé), version minimale de git, signature de `/usr/bin/git`.

---

## 7. Question 4 : persistance SwiftData

### 7.1 Constat préalable (FAIT au lot 4a-1) (ajouté 2026-12-01 : lot 4a-1)

Constat d'origine : `HubSchemaV1` et `HubSchemaV2` référençaient **les classes vivantes** `ConversationEntity`, `MessageEntity`, etc. Cela marchait pour V1→V2 (ajout d'entités seulement) mais ajouter `projectID` à `ConversationEntity` aurait modifié V2 aussi.

**Figement livré (ajouté 2026-12-01 : lot 4a-1)** : `Persistence/Schemas/HubSchemaV1.swift` et `HubSchemaV2.swift` contiennent des **copies imbriquées** des classes `@Model` (`HubSchemaV1.ConversationEntity`, `HubSchemaV2.ModelEntryEntity`, etc. ; classes internes, instanciées seulement par les tests `@testable`) ; les classes de premier niveau restent le modèle vivant, décrit par `HubSchemaV3` (version 3.0.0 ; modèles : `ConversationEntity`, `MessageEntity`, `ModelEntryEntity`, `ProviderListCacheEntity`, `ProjectEntity`, `ProjectConsentEntity`). `HubMigrationPlan` enchaîne V1 → V2 → V3 en étapes `.lightweight`. Le commentaire de `HubSchemaV1.swift` interdit de modifier ce fichier ou de le rediriger vers les classes vivantes. **Sans figement, un schéma V1 contenant la classe vivante plante SwiftData** (`Failed to cast model …ConversationEntity`, observé pendant le lot ; message tel que rapporté par le lot, non rejoué ici). Le repli par entité de lien n'a pas été nécessaire.

**`StoreOpener` (ajouté 2026-12-01 : lot 4a-1)** (`Persistence/StoreOpener.swift`, F-22), utilisé par `HubCoreServices.makeContainer` pour tout magasin sur disque :
- **Détection** : une sauvegarde est faite dès que le magasin n'est pas *prouvé* au schéma courant. Preuve = repère `<store>.hubschema` (texte « 3.0.0 » écrit après une ouverture réussie) **et** présence des entités `ProjectEntity` et `ProjectConsentEntity` dans les métadonnées du magasin (`NSStoreModelVersionHashesKey`). Repère absent, différent ou métadonnées illisibles = sauvegarde (précaution).
- **Sauvegarde** : copie de `<store>`, `<store>-wal`, `<store>-shm` et du dossier caché `.<nom sans extension>_SUPPORT` dans `<store>.backups/<horodatage ISO 8601>-<8 caractères d'un UUID>/`. **3 dernières copies gardées** (`retainedBackups = 3`, purge après une ouverture réussie, tri par nom de dossier). Si la copie échoue : **aucune migration tentée**, erreur `.backupFailed`.
- **Restauration automatique** : si l'ouverture/la migration échoue après une sauvegarde, les fichiers courants sont supprimés (seulement après vérification que la copie contient le magasin) puis remplacés par la copie ; erreur `.migrationFailed(restored: true)`, ou `restored: false` si la restauration échoue aussi (la sauvegarde reste dans `.backups`).
- **Jamais de base vide recréée en silence** : un magasin qui existe mais ne s'ouvre pas, sans sauvegarde faite (déjà au schéma prouvé), reste en place et lève `.storeUnavailable`. Le repli éventuel en mémoire est une décision de l'application (voir §7.6).
- Erreurs typées `HubCoreError` : `.backupFailed`, `.migrationFailed(restored:)`, `.storeUnavailable` (textes localisés dans le module).
- Testabilité : `open(storeURL:fileManager:openContainer:)` accepte une fonction d'ouverture injectable pour simuler l'échec d'une migration.

### 7.2 V3 (lot 4a) : projets (champs réels livrés au lot 4a-1, lus dans `Persistence/ProjectEntities.swift` ; corrigé en place (ajouté 2026-12-01 : lot 4a-1))

```swift
@Model public final class ProjectEntity {
    @Attribute(.unique) public var id: UUID
    public var name: String                 // 1...60, rogné (ProjectRules)
    public var repoOwner: String            // casse d'origine
    public var repoName: String
    @Attribute(.unique) public var repoKey: String   // "propriétaire/dépôt" en minuscules : un dépôt = un projet
    public var originDisplay: String        // URL d'origine canonique, sans identifiants (jamais de secret)
    @Attribute(.unique) public var folderPath: String // chemin canonique : un dossier = un projet
    public var folderLabel: String          // libellé affichable abrégé (ex. ~/Developer/depot), calculé par l'appelant
    public var folderIdentity: Data?        // FolderIdentity encodée en JSON (device Int64 + inode UInt64, type de HubShared, fourni par le helper)
    public var createdByHub: Bool
    public var addedAt: Date
    public var updatedAt: Date
    public var cloneStateRaw: String        // cloning | ready | failed | interrupted (défaut ready)
    public var partialPath: String?         // dossier partiel en cours (trace ; HubCore ne supprime jamais ce dossier)
    public var folderStateRaw: String       // available | missing (défaut available)
    public var folderCheckedAt: Date?
    public var currentBranch: String?
    public var configTrustRaw: String       // isolated | notLoaded (défaut) | repository (lisible seulement, jamais activable en v1)
    public var nativeSandbox: Bool          // D7, défaut true
}

@Model public final class ProjectConsentEntity {    // un consentement PAR PROJET : clé unique = projectID
    @Attribute(.unique) public var projectID: UUID
    public var repoKey: String              // dépôt au moment de l'accord
    public var originHash: String           // SHA-256 hexadécimal de l'URL d'origine canonique en minuscules
    public var folderIdentity: Data?        // FolderIdentity (JSON) au moment de l'accord
    public var textVersion: Int             // version du texte accepté (ConsentRules.currentTextVersion = 1)
    public var configTrustRaw: String
    public var nativeSandbox: Bool
    public var grantedAt: Date
}
// ConversationEntity gagne : public var projectID: UUID?   (nil = sans projet) + #Index<ConversationEntity>([\.projectID])
```

- **Corrections par rapport à la proposition initiale (ajouté 2026-12-01 : lot 4a-1)** : l'entité s'appelle `ProjectConsentEntity` (et non `ProjectConsent`) ; `ProjectEntity` n'a **pas** de champ `isThirdParty` ; `ProjectConsentEntity` n'a ni `textHash` ni `revokedAt` : la **révocation = suppression** de l'enregistrement (`ProjectStore.revokeConsent`), qui retourne `true` s'il en existait un ; le hachage du texte reste du ressort de la preuve vérifiée par le helper. **Le niveau de confiance par défaut s'appelle `notLoaded`** (configuration du dépôt « non chargée », seule celle de l'utilisateur l'est) et non `userSettings`. `folderLabel` et `updatedAt` sont nouveaux ; `folderPath` reste en clair car l'unicité en dépend et le helper est sans état (l'interface n'affiche que `folderLabel`).
- **Consentement** (F-01) : un enregistrement par projet (`@Attribute(.unique) projectID`), jamais d'accord global ; un projet cloné ou ajouté n'est **jamais** autorisé d'office. `ProjectService.grantConsent` refuse : projet inconnu (`projectNotFound`), texte périmé (`consentTextOutdated`), dépôt observé différent (`consentContextMismatch`), identité de dossier absente (`folderIdentityRequired`), niveau `repository` (`configTrustNotAvailable`). Supprimé avec le projet, dans la même transaction. La validité réelle reste **vérifiée par le helper** à chaque lancement à partir de la preuve (6.7) ; l'enregistrement local ne suffit pas.
- **Règles d'invalidation (ajouté 2026-12-01 : lot 4a-1)** (`ConsentRules.evaluate`, fonction pure, évaluées dans cet ordre ; chaque cas renvoie `.invalid(raison)`) : `noConsent` (aucun enregistrement) ; `wrongProject` (consentement d'un autre projet) ; `textVersionChanged` ; `originChanged` (`repoKey` ou `originHash` différents) ; `folderChanged` (identité de dossier absente côté observé, ou différente de l'enregistrée) ; `trustWeakened` (niveau observé non activable, ou plus exposé que le niveau consenti : exposition `isolated` 0 < `notLoaded` 1 < `repository` 2) ; `sandboxWeakened` (bac à sable consenti actif mais absent à l'observation). **Un renforcement est toléré** : niveau observé moins exposé, ou bac à sable activé alors que l'accord a été donné sans, ne l'invalide pas.
- **Réservation `cloning` (ajouté 2026-12-01 : lot 4a-4, lu dans `CloneService.swift` et `ProjectStore.swift`)** : au démarrage d'un clonage, `CloneService.start` appelle `ProjectStore.beginClone`, qui **insère le projet dès le début** avec `cloneState = cloning` et `partialPath` = `<parent>/.hub-partial-<cloneID>` (simple trace : HubCore ne supprime jamais ce dossier). Les mêmes contrôles de doublon que `create` s'appliquent **avant** tout clonage (`duplicateRepository`, `duplicateFolder`), donc un dépôt ou un dossier déjà pris est refusé tôt et la réservation tient lieu de verrou. Issues (`CloneService.settle`) : réussite -> `finishClone` (`ready`, identité du dossier fournie par le helper, `partialPath` effacé) ; échec ou annulation **nettoyée** -> la réservation est **retirée** (`remove`, aucun dossier effacé par HubCore) ; annulation **non confirmée nettoyée** -> `failed` avec `partialPath` conservé ; flux terminé sans issue (helper mort) -> `interrupted` avec `partialPath` conservé. Si le dépôt réellement cloné diffère du dépôt demandé, le projet passe `failed` (`other`). Un clonage réussi mais non enregistrable donne `completedUnregistered` (rien n'est supprimé ; l'utilisateur utilise « Ajouter un dossier existant… »).
- **Reprise au lancement et signal de nettoyage (ajouté 2026-12-01 : lot 4a-4)** : `CloneService.recoverInterruptedClones()` (appelé par `ProjectsModel` au démarrage) passe `interrupted` tout projet resté `cloning`, puis, si `partialPath` porte un `.hub-partial-<UUID>` valide, **informe le helper par `cancelClone(cloneID)`**, seule voie du contrat : c'est le helper qui nettoie SON dossier partiel selon son journal et ses contrôles (§6.5) ; HubCore n'envoie ni ne désigne aucun chemin. Résultats : `signaled`, `helperHasNoRecord` (`unknownClone`), `helperUnavailable` (la trace est conservée pour le prochain démarrage), `nothingToSignal`. **HubCore ne sait pas si le nettoyage a eu lieu** : l'interface dit donc « nettoyé par le service d'assistance » et jamais « supprimé » pour un clonage interrompu (voir `ADDENDUM-projets.md` §6.2, écran 43). « Recommencer » après `interrupted` retire d'abord la ligne `interrupted` (sinon `duplicateRepository`) puis relance le clonage : **si le nouveau démarrage échoue, la ligne a déjà disparu** (comportement lu dans `ProjectsModel.restart`, non vérifié à l'écran).
- **Clé étrangère scalaire** (`projectID`) plutôt que relation : lectures/décomptes par prédicat, aucun chargement paresseux d'objets entre acteurs, détachement atomique en une transaction du `ProjectStore` (`delete` : `projectID = nil` sur ses conversations, suppression du consentement et du projet, un seul `save()` ; en cas d'échec `rollback` et `storageFailed`). Les exécutions et segments (V4) rejoindront cette transaction au lot 4b. Instantanés `Sendable` : `ProjectSnapshot`, `ProjectSummary` avec `conversationCount`.
- **Index** : `#Index<ConversationEntity>([\.projectID])` est présent dans `Persistence/Entities.swift`. Que la migration V2 → V3 soit couverte par l'étape légère est démontré par `MigrationTests` (fixtures disque V1 et V2) ; le résultat de ces tests n'a pas été rejoué pour ce document.
- **Unicité (ajouté 2026-12-01 : lot 4a-1)** : `@Attribute(.unique)` de SwiftData **fusionne les doublons EN SILENCE** (upsert) au lieu de lever une erreur (test `swiftDataConstraintMergesSilently` : deux insertions de même `repoKey` donnent un seul projet). Le **contrôle explicite** dans `ProjectStore.create` / `beginClone` (par prédicat sur `repoKey` puis `folderPath`) lève `ProjectError.duplicateRepository(existingID:existingName:)` ou `duplicateFolder(...)` avant toute insertion ; la contrainte n'est que le filet.
- `cloudKitDatabase: .none` conservé : `HubCoreServices.makeConfiguration` ne change pas.

### 7.3 V4 (lot 4b) : exécutions et sorties

```swift
@Model public final class AgentRunEntity {
    @Attribute(.unique) public var id: UUID        // = --session-id du CLI
    public var projectID: UUID
    public var conversationID: UUID?               // lien facultatif
    public var stateRaw: String                    // pending | running | completed | failed | stopped | interrupted
    public var failureRaw: String?                 // AgentFailureKind
    public var createdAt: Date; public var startedAt: Date?; public var endedAt: Date?
    public var exitCode: Int32?; public var terminationSignal: Int32?
    public var promptPreview: String               // ≤ 200 caractères, nettoyé (décision tranchée 2026-12-01 : « Relancer » redemande la consigne)
    public var cliVersion: String; public var permissionModeRaw: String
    public var configTrustRaw: String; public var nativeSandbox: Bool   // audit : ce qui a été réellement appliqué
    public var consentTextVersion: Int?            // [HYPOTHÈSE] version du consentement en vigueur au lancement
    public var model: String?
    public var outputBytes: Int; public var segmentCount: Int
    public var truncated: Bool; public var droppedFrames: Int
    public var resultSummary: String?              // ≤ 4 Kio, nettoyé
}
@Model public final class AgentOutputSegmentEntity {
    public var runID: UUID; public var seq: Int
    public var kindRaw: String        // assistantText | toolUse | toolResult | system | stderr | notice
    public var text: String           // ≤ 16 Kio, nettoyé AVANT écriture
    public var createdAt: Date
    #Unique<AgentOutputSegmentEntity>([\.runID, \.seq])
    #Index<AgentOutputSegmentEntity>([\.runID, \.seq])
}
// + #Index<AgentRunEntity>([\.projectID, \.createdAt])
```

- Pas de relation entre exécution et segments : suppression en masse par prédicat (`runID`), pas de cascade coûteuse.
- Les segments `toolUse` forment la **piste d'audit** visible par l'utilisateur (outil, cible, commande, nettoyés) ; ils sont conservés **en priorité** lors de la troncature.

### 7.4 Bornes de taille (valeurs de départ, à régler par mesure)

| Borne | Valeur | Comportement au dépassement |
|---|---|---|
| Segment | 16 Kio | coupé, nouveau segment |
| Sortie conservée par exécution | 1 Mio de texte, 4096 segments | segments `assistantText`/`toolResult` les plus anciens supprimés d'abord, marqueur « … N segments omis », `truncated = true` ; `toolUse` conservés |
| Ligne JSON entrante | 1 Mio | ligne tronquée, `notice` « ligne trop longue » |
| Mémoire par exécution (HubCore) | 1 Mio | idem |
| Historique par projet | 50 exécutions ou 90 jours (le premier atteint ; tranché 2026-12-01) | purge au lancement ; jamais une exécution non terminale ; **conservation, pas quota de lancement** ; supprimé avec le projet |
| Consigne stockée | aperçu 200 caractères (tranché 2026-12-01) | la consigne complète n'est pas conservée (elle peut contenir des secrets) ; `SecretScrubber` appliqué avant stockage |

### 7.5 Migration légère testable

1. Test `SchemaMigrationV2ToV3Tests` : crée sur disque (dossier temporaire) un conteneur **V2 figé**, y insère conversations, messages, `ModelEntryEntity`, `ProviderListCacheEntity`, le ferme ; rouvre avec `HubMigrationPlan` (étapes V1→V2→V3) ; vérifie : mêmes volumes et champs, `projectID == nil`, nouvelles entités vides et écrivables, index présent, unicité de `repoKey`/`folderPath` appliquée.
2. Même test V1→V3 (chaîne complète) et V3→V4 (4b).
3. Test de suppression de projet : détachement + suppression des exécutions et segments en une transaction (interruption simulée avant `save()` = rien de modifié).
4. À exécuter aussi sur le **Mac distant** (vraie base disque, vrai conteneur sandbox).
5. (mis à jour 2026-12-01, F-22) **Sauvegarde du fichier de base avant migration**, restauration automatique en cas d'échec, schémas V1/V2 **figés**, **aucune recréation silencieuse** de la base. Critère : migrations V1→V3 et V2→V3 sur **fichier disque** avec **échec simulé laissant la base intacte**. V3 inclut `ProjectConsent`.
6. (ajouté 2026-12-01 : lot 4a-1) État : fixtures disque `Fixtures/V1.store` et `V2.store` (`HubCoreTests/Fixtures`) ouvertes par `MigrationTests` via `StoreOpener` ; échec simulé par `openContainer` injecté. Les fixtures sont des bases binaires générées avec les classes d'époque : à régénérer si le format change (voir `SECURITE-REVUE-PROJETS.md`, risques restants du lot 4a-1).

### 7.6 Composition et repli d'application (ajouté 2026-12-01 : lot 4a-1)

- `HubCoreServices` expose désormais `projects` (`ProjectService`, adossé à un `ProjectStore` sur le même `ModelContainer`) à côté de `chat`, `credentials`, `providers`, `models`, `githubAccount`, `cloneService`, `drafts` et `modelContainer`.
- `HubCoreServices.makeContainer(storeURL:inMemory:)` passe par `StoreOpener.open` pour tout magasin sur disque (nom par défaut `Application Support/Luina Harness/Luina Harness.store`) ; seule la base mémoire (`inMemory: true`, démo et tests) contourne `StoreOpener`. `live()` et `makeContainer` lèvent `HubCoreError`.
- **Écart résolu au lot 4a-4 (mis à jour 2026-12-01, lu dans `Hub/HubApp.swift` et `Hub/Support/StartupIssue.swift`)** : `makeAppState` conserve désormais l'erreur typée `HubCoreError` dans un `StartupIssue` ; l'utilisateur choisit entre quitter et continuer avec une base temporaire (mémoire), sans repli silencieux ; le dernier repli en mémoire échoue par `fatalError` (échec de programmation). Les textes `.backupFailed`, `.migrationFailed(restored:)` et `.storeUnavailable` sont dans `StartupIssue`. **Présentation à l'écran non vérifiée.** Ancien texte de l'écart, conservé pour mémoire : `HubApp.makeAppState` appelait `try? HubCoreServices.live()` puis se repliait sur `live(inMemory: true)` : l'erreur typée était **avalée** (aucun message). Il fallait afficher le message de `HubCoreError` : « restauré, relancez » (`.migrationFailed(restored: true)`) ou « sauvegarde dans `.backups` » (`.migrationFailed(restored: false)`) ; `.backupFailed` et `.storeUnavailable` ont aussi un texte localisé.

---

## 8. Question 6 : modèle de menaces

Légende : probabilité/impact qualitatifs (F/M/E). « Contrôle sécurité » renvoie à la liste du §9.

| # | Menace | Scénario | Impact | Mitigations | Risque résiduel (honnête) |
|---|---|---|---|---|---|
| T1 | Dépôt malveillant (exécution) | Hooks git, sous-modules, filtres, symlinks, `.git/config` piégé (dossier existant ajouté), **`.claude/settings.json` avec hooks et `.mcp.json`** | E | Clonage : `--template=` vide, `core.hooksPath=/dev/null`, protocoles https seuls, pas de sous-modules, `fsck`. Dossier existant : pas d'exécution de git par le helper pour l'inspection (lecture de fichiers). **Hooks/MCP du dépôt : exécutés sans dialogue en `-p`** [VÉRIFIÉ : doc `headless`/`permissions`] → `--setting-sources user` par défaut ; `--safe-mode` en option | (mis à jour 2026-12-01 : niveau « Confiance au dépôt » **non livré en v1**, F-04 ; inspection du dépôt et `ConfigAuditor`, F-03/F-05) Le bac à sable natif ne couvre pas les hooks (« run with your full access » [VÉRIFIÉ : doc `sandboxing`]) |
| T1b | Dépôt hostile (consignes) | `CLAUDE.md`, README, issues, fichiers de code contenant des instructions pour l'agent (injection de consignes) | E | Aucune en autonomie complète. `--safe-mode` désactive CLAUDE.md et le reste. `--setting-sources user` **ne l'empêche pas** [NON VÉRIFIÉ pour CLAUDE.md] | Élevé : un agent autonome qui lit un dépôt non fiable peut être détourné ; avertir l'utilisateur à l'ajout d'un dépôt qu'il ne maîtrise pas |
| T2 | Agent autonome hors dossier | `bypassPermissions` : l'agent lit/écrit/exécute ce que l'utilisateur peut faire ; HOME hérité (`~/.ssh`, `~/.aws`, trousseau du CLI, **observé ici : `gh auth git-credential` dans la configuration git de l'utilisateur** → `git push` possible avec ses droits) ; réseau libre ; peut lancer d'autres agents/démons | E | **Ce n'est PAS limité au dossier du projet.** Bornes partielles : env en liste blanche (pas de `GH_TOKEN`, `SSH_AUTH_SOCK`), bac à sable natif pour le shell (écritures = dossier, `credentials` refusés, domaines listés, pas de reprise hors bac à sable), `--permission-prompts none`, durée maximale, arrêt par groupe, audit | Les outils Read/Edit/Write ne sont **pas** confinés ; le CLI recommande lui-même `bypassPermissions` « only for sandboxes with no internet access » [VÉRIFIÉ : `claude --help`]. Risque accepté par l'utilisateur ; l'UI doit l'écrire en clair. (mis à jour 2026-12-01 : atténuations ajoutées : `permissions.deny` sur les chemins sensibles, web désactivé par défaut, git dédié sans credential helper (6.7) ; **F-11 aggravé** : un item du trousseau fichier est lisible sans invite par un tiers du même utilisateur (S3, §10.5), donc un agent autonome pourrait lire les clés d'API et le jeton GitHub de Hub) |
| T3 | Appelant XPC usurpé / app compromise | Un processus ou un code injecté dans l'app appelle le helper | E | Service privé au bundle ; exigence de signature des deux côtés ; API sans commande libre ; liste blanche de chemins ; plafonds de concurrence ; journal indépendant ; Hardened Runtime sans `disable-library-validation` ni `allow-dyld-environment-variables` | Une app compromise peut lancer un agent avec une consigne arbitraire (3.3). Pas de « présence utilisateur » vérifiable par le helper |
| T4 | Fuite du jeton GitHub | URL, argv, env (`ps -wwE` du même utilisateur [VÉRIFIÉ]), journaux, disque, Trousseau git (osxkeychain), mémoire, sortie de l'agent | E | Jamais dans l'URL ni argv ni env ; askpass lisant un tube ; `credential.helper=` vide ; `GIT_CONFIG_GLOBAL=/dev/null` ; jeton non transmis à l'agent ; stocké au Trousseau (`keychainDataProtection:true` une fois signé) (mis à jour 2026-12-01 : **S3** : le trousseau « data protection » exige un profil de provisionnement (-34018 sans entitlement d'application) ; en attendant, le trousseau fichier est lisible sans invite par un processus tiers du même utilisateur, **F-11 aggravé : Élevé, non résolu**, §17) ; `SecretScrubber` étendu (`github_pat_`, `ghp_`, `gho_`, `ghs_`, `ghu_`, `ghr_`) ; permission de **lecture seule** recommandée ; test QA 10 de l'addendum | Le jeton existe en mémoire dans l'app et le helper pendant le clonage (Swift ne garantit pas l'effacement) ; un processus de même utilisateur avec droit de débogage le lirait |
| T5 | Secrets dans la sortie de l'agent | L'agent affiche `.env`, clés, jetons ; ou les lit puis les envoie | M | Nettoyage **avant** persistance et affichage, par lignes assemblées avec tampon de recouvrement (secret coupé entre deux trames) ; motifs étendus ; `SecretScrubber` exact sur les valeurs connues de Hub | Un secret de forme inconnue passe ; la transcription **du CLI** (`~/.claude`) échappe à Hub. (ajouté 2026-12-01 : lot 4a-1) **Ce n'est pas une frontière de sécurité** (défense en profondeur contre les fuites accidentelles ; secret encodé, fragmenté ou reformulé non détecté ; aucune interface ne doit laisser croire le contraire). **Motifs livrés** (`SecretScrubber.rules`, `Core/Redaction.swift`) : `sk-ant-`, `AIza`, `sk-`, `Bearer <jeton>`, GitHub classiques (`ghp_`, `gho_`, `ghu_`, `ghs_`, `ghr_`) et `github_pat_`, AWS `AKIA`/`ASIA` + 16 caractères, Slack `xox[baprs]-`, Stripe `sk_live_`/`rk_live_`, JWT (`eyJ….….…`), blocs PEM de clé privée (multilignes ; un bloc sans fin est masqué jusqu'à la fin du texte), URL avec identifiants (`schéma://…@`, le reste de l'URL est conservé), en-tête `Authorization: Basic`, affectations de type `.env` (`NOM_…KEY|TOKEN|SECRET|PASSWORD|PASSWD…=valeur` : nom conservé, valeur masquée), plus les valeurs exactes fournies (`secrets:`, 4 caractères minimum). **Faux positifs `.env` assumés** (toute variable dont le nom contient ces mots est masquée). **Variante flux `SecretStreamScrubber`** : tampon de recouvrement (`holdback` 512 unités UTF-16 par défaut, plancher 128, au moins la longueur du plus long secret exact) ; un secret à cheval sur une coupure est retenu jusqu'à complétion ; `finish()` vide le tampon (un secret incomplet y est masqué tel quel) ; la concaténation des sorties équivaut à `scrub` du texte complet (testé sur un corpus). **Au-delà de `maxPending` (64 Kio par défaut)** : le secret est masqué, puis **la suite est ignorée** jusqu'à sa fin (espace pour un jeton, `-----END … PRIVATE KEY-----` pour un PEM) : on perd du texte plutôt que de le divulguer. **Bornes de performance** : quantificateurs bornés dans les motifs ; mesures rapportées par le lot 4a-1 en Debug : 0,06 à 1,0 s par ligne de 1 Mio selon la ligne hostile (non rejouées ici) ; seuil du test : 15 s par ligne (détecte une explosion quadratique, pas une variation de machine) |
| T6 | Chemins et contenus dans les journaux | Fuites de noms de projets, chemins, consignes, sorties | M | Aucun contenu d'agent ni consigne en journal ; chemins `private` ; `HubLogger` nettoie ; le journal du helper ne contient ni consigne ni sortie | Les chemins restent dans le journal du helper (0600) et dans la base |
| T7 | Traversée / liens symboliques / TOCTOU | Dossier choisi remplacé par un lien ; dépôt contenant un lien vers `~` ; `.git` fichier `gitdir:` pointant ailleurs | E | `realpath`, refus du lien en dernier composant, identité `dev/ino` mémorisée et revérifiée juste avant `posix_spawn`, suivi unique de `gitdir:` interdit hors dossier, ouverture `O_NOFOLLOW`/`O_DIRECTORY` | Fenêtre TOCTOU entre contrôle et lancement ; un lien interne au dépôt que suit l'agent est hors de portée de Hub |
| T8 | Mise à jour Sparkle | Appcast ou archive détournés, rétrogradation | E | HTTPS, **signature EdDSA** de l'archive (`SUPublicEDKey`), app/DMG notarisés, clé privée hors machine d'hébergement et hors dépôt, `SUFeedURL` en https [signature EdDSA et garde de la clé privée : VÉRIFIÉ, sparkle-project.org/documentation ; exigence https : NON VÉRIFIÉ, issue de la skill de livraison] | Perte/vol de la clé privée EdDSA = compromission des utilisateurs ; prévoir une procédure de rotation |
| T9 | Élévation par entitlements | Ajout d'exceptions Sandbox/Hardened Runtime | E | Liste blanche stricte par binaire (§10), vérifiée par le script de contrôle ; aucune exception de bibliothèque ni de JIT ; la seule exception de sandbox = Sparkle (`-spks`, `-spki`) | Les exceptions Sparkle ouvrent la recherche de deux noms Mach précis |
| T10 | Binaire `claude` substitué | `PATH` piégé, `claude` dans le dépôt, remplacement dans `~/.local/bin` | E | Résolution par emplacements fixes, jamais relative ni dans le projet, épinglage Team ID `Q6L2SF6YDW` [VÉRIFIÉ : observé sur le binaire local], chemin canonique et droits contrôlés | Si l'utilisateur force un autre binaire, aucune garantie ; l'épinglage du Team ID suppose qu'Anthropic ne change pas d'équipe de signature |
| T11 | Déni de service | Sortie infinie, clonage énorme, disque plein, processus orphelins | M | Bornes §5.5/§7.4, durée maximale, plafond de concurrence, seuil d'espace, Reaper | Un agent peut remplir le disque (hors bac à sable ou par les outils de fichiers) |
| T12 | Injection par contenu récupéré | L'agent lit une page/issue/paquet qui lui ordonne d'agir | E | Domaines autorisés du bac à sable natif pour le shell | WebFetch/WebSearch ne sont pas dans le bac à sable ; non borné |
| T13 | Vie privée | Chemins/noms de dépôts affichés, consignes envoyées au service d'Anthropic par le CLI (hors Luina Harness) | M | Chemins abrégés par défaut (addendum) ; texte de confidentialité révisé à 4b : le contenu du dépôt **est** lu par l'agent et envoyé à Anthropic par le CLI (H7 tombe pour les agents) | À formuler clairement dans l'UI |
| T14 | Agent orphelin après crash du helper | Le service meurt, l'agent continue | M (mis à jour 2026-12-01 : **observé** : les enfants survivent à la mort du service ET de l'app, §3.7) | Reaper (mécanisme principal), journal avec PID + date de démarrage + exécutable, groupe dédié | Entre crash et prochain démarrage, l'agent tourne ; descendants détachés invisibles si binaires plateforme (S7) |

---

## 9. Contrôles à faire vérifier par l'agent `security`

1. Revue du protocole XPC : aucune méthode ne transporte exécutable/argument/env/commande ; limites de taille ; décodage strict ; versionnage.
2. Exigences de signature : chaîne exacte testée avec `csreq -t`/`codesign -R` (mis à jour 2026-12-01 : syntaxe Apple Development testée en S6, **syntaxe Developer ID non testée**) ; test négatif : client **ad hoc refusé** (fait en S6, à pérenniser en test), client d'une autre équipe refusé.
3. `PathPolicy` : tests contre liens symboliques, `..`, volumes, chemins Unicode (normalisation), `.git` fichier/lien, dossiers sensibles, TOCTOU (remplacement entre validation et lancement).
4. Fuite du jeton GitHub : `ps -wwE` et `lsof` pendant un clonage privé ; recherche du jeton dans journaux, Trousseau git, arguments, variables, fichiers temporaires, base SwiftData, brouillons, sortie de l'agent ; `credential approve` non déclenché.
5. Environnement de l'agent : dump de l'environnement du processus `claude` (via un `claude` factice de test) = liste blanche exacte.
6. Mode `--askpass` : refus d'un hôte autre que github.com, absence de réponse sans descripteur, aucun effet de bord.
7. Nettoyage : annulation à 0 %, mi-course, tardive ; crash du helper pendant un clonage puis relancement ; le Reaper ne supprime jamais un dossier non journalisé ; `RENAME_EXCL`.
8. Arrêt d'agent : groupe + descendants ; processus détaché (limite connue) ; relancement de l'app avec agent vivant.
9. `SecretScrubber` : motifs GitHub, secret coupé entre trames, fuzzing sur lignes très longues.
10. Entitlements et signatures de chaque binaire (§10) ; absence de `get-task-allow`, `disable-library-validation`, `allow-unsigned-executable-memory`, `allow-dyld-environment-variables`, `files.all`, `network.server`.
11. Sparkle : `SUPublicEDKey`, HTTPS, rotation de clé, test N→N+1 et refus d'une archive mal signée.
12. Niveaux de confiance du dépôt : un dépôt de test avec `.claude/settings.json` (hook inoffensif écrivant un fichier témoin) et `.mcp.json` : prouver que le niveau par défaut **et le mode isolé** ne l'exécutent pas (mis à jour 2026-12-01 : « Confiance au dépôt » non livré ; aucun niveau livré ne doit l'exécuter).
13. Bac à sable natif : tests d'évasion simples (`touch ~/probe`, `curl` vers hôte non listé) ; reprise hors bac à sable refusée.
14. Journaux unifiés : aucune fuite de consigne, sortie, jeton, chemin non `private`.
15. Chaîne d'approvisionnement : pas de dépendance tierce dans le helper ; version de Sparkle ; épinglage.
16. (ajouté 2026-12-01) `deny` sur les chemins sensibles sous `bypassPermissions` (S4), sentinelle d'intégrité, lecture du trousseau par un tiers du même utilisateur (F-11), sortie sans requête réseau (F-15), consentement (F-01) : critères détaillés au §11.

---

## 10. Question 7 : entitlements et signature

### 10.1 Entitlements par binaire

| Binaire | Entitlements | Justification | Hardened Runtime |
|---|---|---|---|
| `Luina Harness.app` | `com.apple.security.app-sandbox` ; `com.apple.security.network.client` ; `com.apple.security.files.user-selected.read-only` (mis à jour 2026-12-01 : **requis, S2 : nécessaire et suffisant** pour que `NSOpenPanel` s'affiche) ; **Sparkle** : `com.apple.security.temporary-exception.mach-lookup.global-name` = [`<bundle id>-spks`, `<bundle id>-spki`] avec `SUEnableInstallerLauncherService=YES` dans `Info.plist` | Existants + choix de dossier. **Plus** `read-write` ni signets : l'app ne touche pas au contenu (D9). Exceptions Sparkle : documentées par le projet Sparkle **[VÉRIFIÉ]** | oui (déjà) |
| `HubHelper.xpc` | **aucun** (en particulier pas `app-sandbox`) ; **Info.plist : `JoinExistingSession` RETIRÉ** (F-35, 2026-12-02 ; ce n'était pas un entitlement) | Doit lancer `git`/`claude`, lire `~/.claude` et le dossier du projet. Aucune exception Hardened Runtime nécessaire : il n'y a ni JIT, ni bibliothèque non signée, ni variable DYLD. `JoinExistingSession` : voir 10.1.1 | oui |
| Sparkle (framework + XPC + `Autoupdate` + `Updater.app`) | tels que livrés par Sparkle, signés avec **la même identité** | Voir doc Sparkle « Code Signing » | oui |
| `claude` (CLI) | non livré, non re-signé | Installé par l'utilisateur ; signature Anthropic vérifiée à l'exécution | — |

Chaque ligne doit être **justifiée par écrit** dans le fichier `.entitlements` (commentaire), comme c'est déjà le cas.

#### 10.1.1 `JoinExistingSession=true` dans l'Info.plist du service (ajouté 2026-12-01, spike S3)

> **RÉVISÉ 2026-12-02 (F-35) : la clé est RETIRÉE** de `HubHelper/Info.plist` et de `project.yml`. git n'a pas besoin du trousseau (`credential.helper=` vide, jeton transmis par un descripteur hérité) ; la clé retirait seulement l'obstacle accidentel -25308 entre l'agent futur et le trousseau (F-11). Elle ne sera réintroduite que si le spike S4 prouve que `claude` en a besoin. `check-release-binary.sh` **échoue si elle réapparaît** (contre-épreuve : `test-check-release-binary.sh`). Le texte ci-dessous est conservé pour l'historique de la décision.

- **Constat [VÉRIFIÉ : S3]** : sans cette clé, les enfants du service sont dans une **session d'audit distincte** et n'accèdent pas au trousseau fichier (erreur **-25308**). Avec `JoinExistingSession=true` dans l'Info.plist du service, ils y accèdent.
- **Pourquoi on l'ajoute [HYPOTHÈSE à confirmer en S4]** : `claude` conserve vraisemblablement sa propre connexion dans le trousseau de l'utilisateur ; sans la clé, un `claude` lancé par le helper ne pourrait peut-être pas la lire. **Le stockage d'identifiants de `claude` et l'effet de `JoinExistingSession` sur lui n'ont pas été vérifiés (le CLI n'a pas été lancé).**
- **Justification de sécurité et coût** : la clé fait entrer les enfants du service (donc l'agent autonome et ses commandes) dans la session de trousseau de l'utilisateur. Or S3 a montré qu'un item du trousseau **fichier** créé par l'app est **déjà lisible sans invite** par un processus tiers du même utilisateur (`security find-generic-password … -w`) : la clé n'élargit donc pas ce qu'un tiers du même utilisateur peut déjà faire, mais elle **supprime l'obstacle accidentel** (-25308) qui séparait l'agent du trousseau. Ce coût est accepté **uniquement** parce que le besoin de connexion du CLI l'exige [HYPOTHÈSE] ; il est **couvert par F-11**, non résolu (10.5, §17). À supprimer si S4 montre que le CLI n'en a pas besoin.

### 10.2 Ordre de signature (du plus profond au plus haut) et livraison

1. `Sparkle.framework` : ses XPC (`Installer`, `Downloader` éventuel), `Autoupdate`, `Updater.app`, puis le framework.
2. `HubHelper.xpc` (identité Developer ID Application, Hardened Runtime, horodatage sécurisé, ses entitlements).
3. `Luina Harness.app` (idem). **Pas de `--deep` pour signer** (la skill `developer-macos-delivery` le demande).
4. DMG : créé après signature de l'app, **signé** puis soumis à la notarisation (`notarytool submit --wait`), puis `stapler staple` du DMG ; vérifications `codesign --verify --deep --strict`, `spctl --assess`, `stapler validate`.
5. Sparkle : archive du DMG signée en EdDSA (`generate_keys` / `sign_update`), `appcast.xml` en https ; la clé privée n'est pas dans le dépôt. Test de mise à jour N → N+1, y compris avec un agent actif (⌘Q demandé).

Tout cela est **à planifier, pas à exécuter** : aucune soumission sans confirmation explicite de l'utilisateur (skill `developer-macos-delivery`).

### 10.3 Modifications à prévoir dans `scripts/check-release-binary.sh` (partiellement faites au lot 4a-4)

**État réel du script (relu le 2026-12-01 ; non exécuté pour cette mise à jour)** : (a) il exige **exactement trois** entitlements, `app-sandbox`, `network.client` et `files.user-selected.read-only` (comparaison de l'ensemble des clés de `codesign -d --entitlements :-` converti en JSON : toute clé en trop ou manquante échoue, en plus des contrôles `get-task-allow` et `temporary-exception`) ; (b) il échoue si l'un de ces motifs figure dans les chaînes du binaire ou des frameworks : `HubDemo`, `sk-demo`, `sk-ant-demo`, `AIzaDemo`, `demo-claude`, `demo-gemini`, `demo-gpt`, `DemoScenario`, `seedDemo`, `dev.hub.demo`, `DemoProjectHelper`, `DemoGitHubTransport`, `DemoLaunch`, `seedProjects`, `simulateServiceDown`, ainsi que `MockProjectHelper` ; (c) il échoue si `MockProjectHelper`, `DemoProjectHelper` ou `DemoGitHubTransport` figurent dans la table des symboles (`nm -a`) ; (d) Hardened Runtime requis. **Non fait** : les points 1, 2 (liste blanche par binaire, helper sans entitlement), 3 (partie helper), 4 (mode `--distribution`), 5 et 6 ci-dessous, qui supposent un service et une signature d'équipe qui n'existent pas encore. La liste ci-dessous reste la cible.

1. Itérer sur **tous** les objets signés : `Luina Harness.app`, `Contents/XPCServices/*.xpc`, `Contents/Frameworks/*.framework` et leurs XPC.
2. Remplacer le contrôle actuel « `app-sandbox` présent » par un contrôle **par binaire** : app = liste blanche exacte (voir 10.1), échec sur toute autre clé (`temporary-exception` autre que Sparkle, `get-task-allow`, `cs.disable-library-validation`, `cs.allow-unsigned-executable-memory`, `cs.allow-dyld-environment-variables`, `files.all`, `network.server`, `automation.apple-events`) ; helper = **aucun** entitlement et **pas** `app-sandbox` (assertion inversée, commentée : « non sandboxé par conception, voir ARCHITECTURE-PROJETS §3 ») ; drapeau `runtime` partout.
3. Étendre la liste de motifs interdits : `MockProjectHelper`, `ScriptedHelper`, `fake-claude`, `HUB_TEST_`, et toute variable de test du helper ; vérifier que `bypassPermissions` et `--askpass` sont dans le helper et **pas** dans l'app ; vérifier que le helper ne contient pas `SwiftData`, `api.anthropic.com`, `generativelanguage`, ni `SecItem`.
4. Mode « livraison » supplémentaire (`--distribution`) : `TeamIdentifier` identique et non vide sur tous les binaires, `Authority=Developer ID Application`, présence de `Timestamp=`, `spctl --assess`, `stapler validate`, `SUPublicEDKey` non vide, `SUFeedURL` en https. Le mode actuel (ad hoc) reste valable pour le développement.
5. Vérifier que l'exigence de signature XPC embarquée ne contient pas `cdhash` ni « ad hoc » en Release.
6. (ajouté 2026-12-01, F-09/F-20/S3/S6) **Garde `csreq -r=<exigence> -t`** sur chaque exigence embarquée (une exigence mal formée provoque un abort) ; vérifier que `NSXPCListener.setConnectionCodeSigningRequirement` n'est **pas** appelé ; vérifier l'**absence** de `JoinExistingSession` dans l'Info.plist du helper (décision 10.1.1 révisée, F-35) ; vérifier `TeamIdentifier` identique sur tous les binaires, absence de mock. Chaque contrôle doit échouer sur un cas simulé (contre-épreuve, critère §11).

### 10.4 `project.yml` (à décrire aux développeurs, non modifié ici)

Nouvelle cible `HubHelper` de type service XPC (`xpc-service` dans XcodeGen ; (mis à jour 2026-12-02 : **confirmé** : génération et build réussis, embarquement par `copy: {destination: wrapper, subpath: Contents/XPCServices}`), `ENABLE_APP_SANDBOX: NO`, `ENABLE_HARDENED_RUNTIME: YES`, `CODE_SIGN_INJECT_BASE_ENTITLEMENTS: NO` en Release, dépendance du package `HubHelperKit`, copie dans `Contents/XPCServices` avec signature à la copie. Nouvelles cibles de bibliothèque dans le package : `HubShared` (types du fil et protocole XPC, sans SwiftData), `HubHelperKit` (implémentation privilégiée, **sans** dépendance à HubCore). HubCore dépend de `HubShared`.

### 10.5 Identité d'équipe, Trousseau, identifiant de bundle

- Passer à une identité d'équipe pour le développement dès le lot 4a-0 (Apple Development), car XPC avec exigence de signature et Trousseau « data protection » en dépendent.
- `keychainDataProtection: true` : Apple recommande `kSecUseDataProtectionKeychain = true` pour toutes les opérations sauf besoin d'anciens éléments **[VÉRIFIÉ : doc `kSecUseDataProtectionKeychain`]** ; l'identifiant d'application (`com.apple.application-identifier` sur macOS) est ajouté par Xcode à la signature **[VÉRIFIÉ : doc « Sharing access to keychain items »]**. (mis à jour 2026-12-01 : **résultat S3 [VÉRIFIÉ]** : le trousseau « data protection » répond **-34018** sans entitlement d'application, **même avec une signature Apple Development** : un **profil de provisionnement est requis**. Avec Developer ID : non testé, mais le même besoin est probable [NON VÉRIFIÉ].)
- **Impact sur les clés existantes** : les éléments du trousseau « fichier » créés par une signature ad hoc ne sont pas dans le trousseau « data protection » ; une migration (lecture ancien, écriture nouveau, suppression ancien) ou une ressaisie sera nécessaire ; le contrôle d'accès des anciens éléments, lié à l'ancienne signature, peut provoquer des invites [NON VÉRIFIÉ]. Avantage de sécurité attendu : les éléments « data protection » de Hub ne sont pas lisibles par un autre programme (dont `claude` et ses commandes `security`) [NON VÉRIFIÉ].

**F-11 aggravé (Élevé, mis à jour 2026-12-01, S3)** : **[VÉRIFIÉ]** un item du **trousseau fichier** créé par l'app est **lisible sans invite par un processus tiers du même utilisateur** (`security find-generic-password … -w` a affiché le secret de test). Un agent en autonomie complète pourrait donc lire les **clés d'API** et le **jeton GitHub** de Luina Harness. **À traiter avant 4b-2** : trousseau « data protection » avec profil de provisionnement, ou autre mitigation à décider (§17). Non résolu à ce jour. Les clés d'API actuelles (lot 1) sont **probablement** concernées par le même constat [HYPOTHÈSE : S3 a testé un item du spike, pas le Trousseau réel de l'app].
- **Identifiant de bundle** (`com.bricecourault.luinaharness`, définitif, choisi par l'utilisateur ; helper futur : `com.bricecourault.luinaharness.helper`) : changer l'identifiant crée un **nouveau conteneur sandbox** (`~/Library/Containers/<id>`) : conversations et préférences actuelles seraient orphelines ; il pilote aussi le service Trousseau et les noms Sparkle. **À figer avant toute distribution à d'autres que le développeur** (décision utilisateur D-ID). Identifiant désormais figé : le changement depuis l'ancien identifiant provisoire a orpheliné les clés d'API enregistrées sous l'ancien service Trousseau (à ressaisir, sans migration).

---

## 11. Question 8 : lots exécutables

Convention : « DS » = agent `developer-swift` (HubCore, tests, SwiftData) ; « DM » = `developer-macos` (cibles, XPC, signature, AppKit/SwiftUI Mac) ; « SEC » = agent `security` ; « UI » = DM avec les skills `developer-macos-ui`. Pas d'agent `developer-database` : SwiftData uniquement. **Les builds et tests réels de processus se font sur le Mac distant** (`scripts/remote-mac.sh`) ; **aucun CLI `claude` n'y est installé** (observé) : les tests d'agent utilisent un `claude` factice injecté dans les tests de `HubHelperKit` (jamais dans le binaire livré).

Écart avec l'ordre suggéré dans la demande : le clonage exige déjà le helper non sandboxé (§3.1) ; le helper arrive donc **en 4a** et les « signets » disparaissent (D9).

| Lot | Contenu | Agent | Dépend de | Critères d'acceptation testables | Où |
|---|---|---|---|---|---|
| **4a-0** Spikes et identité d'équipe : **FAIT (2026-12-01)** | S1 service XPC non sandboxé dans app sandboxée ; S2 panneau de dossier ; S3 Trousseau ; S6 exigence de signature ; S7 API système. **Résultats : §3.4, §3.7, §6.1, §6.5, §10.1.1, §10.5 et `SECURITE-REVUE-PROJETS.md` §3.** **Non faits** : S4 (lancement réel de `claude`, sous supervision), S5 (descripteur git → askpass), notarisation Developer ID de B | DM + SEC | décision D1/D4 | Chaque spike a une commande, une sortie observée et un verdict daté (fait, sauf les non faits ci-contre) | local (Mac distant non utilisé pour les spikes) |
| **4a-1** Modèle et règles : **FAIT (2026-12-01)** (voir « État d'avancement » en 11.1) | Figement V1/V2, V3 (`ProjectEntity`, `projectID`), `ProjectStore` (ModelActor), `ProjectService` (analyse d'URL, nom, doublons, détachement atomique), `RepositoryReference.parse` (refus des identifiants intégrés), `SecretScrubber` étendu (motifs GitHub, recouvrement) | DS | — | Tests de migration V1→V3 et V2→V3 sur base disque ; unicité ; suppression atomique ; scrubber (secret coupé entre deux morceaux) ; `swift test` HubCore vert, aucun avertissement de concurrence | local + distant |
| **4a-2** Contrat et machine à états | **Partie 1 : FAITE** (`app/HubShared`, paquet isolé : types, protocole `ProjectHelper` à **11 méthodes**, `MockProjectHelper` (`#if DEBUG`, absent de l'objet Release), `CloneStateMachine`, `ConsentProof`/`ConsentPolicy`, `HelperConfiguration` ; **35 tests** ; voir `HubShared/CONTRAT.md`). **Partie 2 : FAITE (vérifiée par lecture du code le 2026-12-01 ; tests non rejoués)** : `CloneService` (états, un clonage à la fois, annulation, relancement « interrompu »), mappage des erreurs vers les 7 causes, `GitHubAccount` (Trousseau, test de jeton), branchement de `HubShared` à `project.yml` (déclaré dans `packages` et dans les dépendances des cibles `Hub` et `HubTests`) | DS | 4a-1 | Partie 1 : tests sur le mock (fait : causes, annulation tardive, double appel, secrets, F-07, F-01). Partie 2 : mêmes propriétés au niveau de `CloneService`, reprise après crash simulé ; aucun texte brut git | local |
| **4a-3** Helper, XPC, clonage réel : **FAIT EN LOCAL (2026-12-02)**, voir §18 ; **notarisation de B toujours non validée** | Cible `HubHelper.xpc`, `HubHelperKit` (`PathPolicy`, `GitEngine`, askpass, journal, Reaper), `XPCProjectHelperClient`, exigences de signature, détection des Outils en ligne de commande | DM (+ SEC en revue) | 4a-0, 4a-2 | Clonage d'un dépôt **local** (`file://`... avec protocoles autorisés en test uniquement) et d'un petit dépôt public (manuel, réseau) ; progression en pourcentage ; annulation → dossier partiel supprimé ; kill du helper pendant clonage → nettoyé au prochain démarrage ; client non signé refusé ; jeton introuvable dans `ps -wwE`/`lsof`/journaux | **Mac distant** |
| **4a-4** Interface Projets : **FAIT sur mock (2026-12-01)** : voir « État d'avancement » en 11.1 et les écarts E16 à E19 (§13) | Section Projets (liste, détail, feuilles, erreurs, dossier introuvable, rattachement des conversations, menus, Réglages > GitHub), `ProjectsModel`, textes localisés, scénarios QA 1 à 15 de l'addendum | DM (UI) | 4a-2 (mock) puis 4a-3 | Parcours complet contre le mock (mode démo) ; `HubTests` de présentation ; accessibilité (libellés §8.1 de l'addendum) ; `check-release-binary.sh` : pas de mock en Release | local + distant |
| **4b-1** Détection du CLI | `CLILocator` + validation de signature + version + options (`--help`) + `auth status` (sortie jetée) ; états `absent`/`nonConnecté`/`versionIncompatible`/`binaireNonFiable` ; Réglages | DM + DS | 4a-3, S4 | Tests avec `claude` factice (absent, ancien, non connecté, signature invalide) ; le test prouve qu'aucune sortie de `auth status` n'est journalisée ni persistée ; sur le Mac du développeur, détection de `~/.local/bin/claude` 2.1.333 | local (réel) + distant (factice) |
| **4b-2** Exécution, arrêt, persistance | V4, `AgentRunStore`, `AgentService` (états, file, plafond), `AgentLauncher` (posix_spawn, groupe, env liste blanche, niveaux de confiance, bac à sable natif), flux→segments bornés, nettoyage, `recoverRuns`, arrêt SIGTERM→SIGKILL | DM + DS | 4b-1 | Avec `claude` factice : environnement = liste blanche exacte ; sortie énorme bornée sans bloquer l'agent ; arrêt tue groupe et descendants ; kill brutal de l'app → exécution `interrupted` au relancement et agent tué par le Reaper ; troncature conserve `toolUse` | **Mac distant** |
| **4b-3** Tableau de bord | Liste d'exécutions, détail, piste d'audit, arrêt, notifications de fin, confirmation ⌘Q, textes de risque (autonomie complète) | DM (UI) | 4b-2 et `ADDENDUM-agents.md` | Scénarios du designer ; VoiceOver ; Reduce Motion/Transparency ; aucune sortie en notification | local + distant |
| **4b-4** Revue et durcissement | Contrôles §9, correctifs, tests négatifs, mise à jour de `check-release-binary.sh` (§10.3) | SEC + DM | 4b-2, 4b-3 | Tous les contrôles §9 ont un verdict ; script de contrôle échoue sur chaque cas d'échec simulé (contre-épreuve) | distant |
| **4b-5** Signature, notarisation, DMG, Sparkle | Identité Developer ID, signature ordonnée, DMG, Sparkle (clés EdDSA, appcast), pipeline | DM (skill `developer-macos-delivery`) | 4b-4, identifiant de bundle figé | Sorties observées de `codesign`, `spctl`, `stapler`, `notarytool log` ; lancement sur un Mac propre ; test N→N+1 ; **aucune soumission sans confirmation explicite** | Mac de l'utilisateur |

(mis à jour 2026-12-01 : ligne 4a-3 : **BLOQUÉ**, voir 11.1 ; critères de sécurité supplémentaires : 11.2.)

Points exigeant `security` : 4a-0 (S1/S3/S5), 4a-3 (jeton, XPC, nettoyage), 4b-2 (environnement, arrêt, niveaux de confiance), 4b-4 (revue complète), 4b-5 (clés Sparkle, chaîne de signature).

### 11.1 Verdict de la revue de sécurité par lot et blocages (ajouté 2026-12-01)

Règle de la revue : un constat Critique ou Élevé **bloque** la livraison jusqu'à correction vérifiée ou décision explicite de l'utilisateur ; **aucune acceptation n'est présumée**.

| Lot | Verdict | Détail |
|---|---|---|
| 4a-0 spikes | **Fait** | Résultats ci-dessus. Restent ouverts : notarisation (§17), S4, S5 |
| 4a-1 modèle et règles | **GO** ; livré (mis à jour 2026-12-01 : lot 4a-1) | Consentement en V3 (`ProjectConsentEntity`), sauvegarde avant migration (`StoreOpener`), scrubber étendu (§7, §8 T5) |
| 4a-2 contrat | **GO conditionnel** | Contrat redessiné ; **partie 1 faite**, partie 2 (`CloneService`, `GitHubAccount`, branchement à `project.yml`) à venir |
| 4a-3 helper/XPC/clonage | **LIVRÉ EN LOCAL (2026-12-02)** ; la livraison reste **BLOQUÉE** par la notarisation Developer ID de B | F-07, F-09, F-10 (partiel), F-12 (partiel), F-13, F-14 traités : état au §18 et dans `SECURITE-REVUE-PROJETS.md` §7. Chantier de livraison (4b-5) et décision d'architecture (repli A) inchangés |
| 4a-4 interface (sur mock) | **GO** ; livré (mis à jour 2026-12-01 : lot 4a-4) | Le mock et le helper de démonstration restent hors Release : le script `check-release-binary.sh` contrôle désormais les symboles `MockProjectHelper`, `DemoProjectHelper`, `DemoGitHubTransport` (§10.3 ; non exécuté pour cette mise à jour). Deux écarts de sécurité/comportement à corriger : E16 (jeton GitHub) et E17 (⇧⌘N) |
| 4b-1 détection du CLI | **GO conditionnel** | Pas de chemin libre, pas de `zsh -l` |
| 4b-2 exécution | **BLOQUÉ** | F-01 à F-07, **F-11 aggravé**, **S4 sous supervision**, contradictions F-17 |
| 4b-3 tableau de bord | **BLOQUÉ** | F-01, F-15, F-25, F-26 |
| 4b-4 revue et durcissement | non évalué par la revue | Dépend des corrections ci-dessus |
| 4b-5 signature/notarisation/DMG/Sparkle | **BLOQUÉ** | F-20, F-21, F-11, **notarisation** |

**État d'avancement (ajouté 2026-12-01 : lot 4a-1)** : 4a-0 fait ; **4a-1 fait** (177 tests locaux annoncés par le lot ; chiffre non rejoué pour ce document ; l'ouverture d'une vraie base utilisateur n'est pas validée) ; 4a-2 partie 1 faite ; 4a-2 partie 2 faite ; 4a-3 **bloqué** par la notarisation Developer ID de B ; **4a-4 fait sur mock (mis à jour 2026-12-01 : lot 4a-4, lu dans le code : section Projets, Réglages > GitHub, `ProjectFolderService`, `DemoProjectHelper`, affichage de l'erreur typée de démarrage de la base par `StartupIssue`, §7.6)**. Chiffres de tests actuels (occurrences `@Test` comptées le 2026-12-01, non exécutées) : HubShared 44, HubCore 228, app 108. L'ancien chiffre « 177 tests locaux » (lot 4a-1) est dépassé. Avant 4b-2 : mitigation Trousseau (PA-25, profil de provisionnement) et spike S4 sous supervision de l'utilisateur.

**Ce qui reste BLOQUÉ, et pourquoi, en bref** :
1. **Notarisation Developer ID de B** : non conclusive (aucun certificat Developer ID présent). Bloque 4a-3 et 4b-5 ; si elle échoue, repli A (réécriture de l'architecture).
2. **F-11 (Trousseau)** : Élevé, aggravé par S3. Bloque 4b-2 ; mitigation à décider (profil de provisionnement et trousseau « data protection », §17).
3. **S4 sous supervision** : lancement réel de `claude` (consomme des jetons) : bloque 4b-2 ; conditionne la tenue de `deny` sous `bypassPermissions`, `--verbose`, schéma `stream-json`, sortie de `auth status`, réseau du bac à sable, `CLAUDE.md` sous `--setting-sources user`, `JoinExistingSession` côté `claude`.
4. **Contradictions F-17** (consigne complète vs aperçu de 200 caractères, tailles) : à lever par décision déjà prise (aperçu) en alignant l'addendum des agents (§13 E10).

### 11.2 Critères d'acceptation issus de la revue de sécurité (tests automatisables, ajouté 2026-12-01)

Source : `SECURITE-REVUE-PROJETS.md` §5. Ils s'ajoutent aux critères des lignes du tableau ci-dessus.

| Critère | Lot visé | État |
|---|---|---|
| **Environnement de l'agent** = liste blanche exacte ; aucune variable `ANTHROPIC_*`, `OPENAI_*`, `GEMINI_*`, `GH_*`, `GITHUB_TOKEN`, `AWS_*`, `SSH_AUTH_SOCK`, `DYLD_*` | 4b-2 | à faire |
| **Jeton factice** absent de argv, de l'environnement, des journaux, de `.git/config` et de la base | 4a-3 | à faire (côté contrat : tests de masquage faits dans HubShared) |
| **askpass** refuse tout hôte autre que `github.com` | 4a-3 | à faire |
| **Aucune méthode du protocole** ne porte de chemin d'exécutable, d'argument ni d'environnement | 4a-2 | **fait** (HubShared, test par réflexion et lecture du source, nombre de méthodes figé à 11) |
| **`startAgent` refuse** sans consentement valide / identité de dossier modifiée / projet inconnu | 4a-2 (contrat), 4b-2 | contrat **fait** sur le mock (`consentInvalid(...)`, `unknownProject`) ; helper réel à faire |
| **Reaper** : jamais de suppression hors `.hub-partial-<UUID>` sous un parent enregistré ; jamais de signal à un processus dont l'exécutable ou la date de démarrage ne correspondent pas ; pas de mort d'agents vivants à la reconnexion | 4a-3, 4b-2 | à faire |
| **Commande de clonage** contenant `http.followRedirects=false`, `credential.helper=` vide, `core.hooksPath=/dev/null`, `protocol.allow=never` et `--` avant l'URL | 4a-3 | à faire (écart : `http.followRedirects=false` n'est pas dans la commande du §4.3 d'origine, ajouté en §4.3) |
| **`check-release-binary.sh`** échoue sur **chaque** cas simulé (XPCServices, helper non sandboxé, TeamIdentifier, absence de mock, `csreq -t`) | 4b-4/4b-5 | à faire |
| **Sortie de l'agent avec image distante** : aucune requête réseau | 4b-3 | à faire |
| **Migrations V1→V3 et V2→V3** sur fichier disque avec **échec simulé laissant la base intacte** | 4a-1 | à faire (agent HubCore en cours) |
| **Fuzzing du décodeur `stream-json`** | 4b-2 | à faire (dépend de S4 pour le schéma réel) |
| **Client XPC ad hoc refusé** (S6, test de non-régression) ; garde `csreq -t` en CI | 4a-3 | vérifié manuellement en S6 ; test à écrire |
| **Contre-épreuve** `deny` : une lecture de `~/.ssh` par l'agent est refusée sous `bypassPermissions` | 4b-2 | impossible sans S4 |

### 11.3 Spike S4 (4b-1, à faire sous la supervision de l'utilisateur ; reporté avant le lot 4b-2)

Seul moyen d'établir le schéma réel du flux : un lancement réel de `claude` avec une consigne minimale, qui consomme des jetons et utilise la session de l'utilisateur. **Non fait** (ni par la rédaction initiale ni par les spikes 4a-0 : `claude` n'a jamais été lancé). À décider par l'utilisateur (D-S4, §17) ; il lèverait : exigence de `--verbose`, schéma `stream-json` en entrée et en sortie, valeur du champ de `auth status`, comportement du réseau du bac à sable en `bypassPermissions`, `CLAUDE.md` sous `--setting-sources user`, **tenue de `permissions.deny` sous `bypassPermissions` (F-02)**, stockage des identifiants de `claude` et effet de `JoinExistingSession` (S3), héritage TCC par les enfants.

---

## 12. Contrat helper ↔ HubCore (Swift 6)

Types de domaine dans `HubShared` (`Sendable`, `Codable`, sans dépendance) ; protocole et adaptateurs dans HubCore (comme `AIProvider`/`MockProvider`).

**(mis à jour 2026-12-01 : le contrat est LIVRÉ et diffère de l'esquisse ci-dessous. Le code de `app/HubShared/Sources/HubShared` fait foi ; l'esquisse est conservée pour mémoire et pour les méthodes de 4b.)** `ProjectHelper` y compte **11 méthodes** (35 tests, `swift test` non relancé par cette mise à jour) :

| Méthode livrée | Remarque par rapport à l'esquisse |
|---|---|
| `handshake(app: HelperProtocolVersion)` | prend la version de l'app ; `incompatibleProtocol(helper:app:)` |
| `gitAvailability()` | état seulement (`available` / `commandLineToolsMissing`), aucun chemin |
| `registerProject(_:)` | **absente de l'esquisse** : le helper tient un **registre** et renvoie `ProjectID`, `FolderIdentity` (dev/ino), dépôt ; remplace `inspectFolder` pour l'enregistrement |
| `startClone` / `cancelClone` / `observeClone` | **remplacent `clone(_:)` en `AsyncThrowingStream`** : l'observation ne contrôle pas le clonage (terminer l'itération n'annule pas) ; flux terminé sans `.finished` = helper mort = `interrupted` ; seconde demande = `busy` |
| `configuration()`, `tightenConfiguration(_:)`, `requestWeakeningConfirmation(for:)`, `weakenConfiguration(_:confirmation:)` | **absentes de l'esquisse** : réglages validés côté helper (F-07) ; `ConfirmationToken` à usage unique |
| `startAgent(_:)` | `AgentLaunchRequest` = `ProjectID` + `AgentPrompt` (≤ 64 Kio) + `ConsentProof` ; **rien d'autre** |

**`ProjectFolderService` (ajouté 2026-12-01 : lot 4a-4, lu dans `HubCore/Projects/ProjectFolderService.swift`)** : acteur HubCore pour l'ajout d'un dossier existant, la relocalisation et la vérification de l'état du dossier (`status()` du service : disponible, outils manquants, non installé, injoignable, incompatible ; `inspect`, `add`, `relocate`, `recheck`). **Écart de contrat assumé et à trancher au lot 4a-3** : `ProjectHelper` n'a pas de méthode « inspecter / vérifier un dossier » (`inspectFolder` est réservé à 4b) ; le service **réutilise `registerProject`** sur un chemin déjà choisi par l'utilisateur (panneau système, ou chemin enregistré à l'ajout du projet), en supposant l'appel idempotent côté helper pour une même identité de dossier. **Cette idempotence n'est ni dans le contrat écrit ni testée contre un helper réel** [NON VÉRIFIÉ] ; elle suppose que le registre du helper ne grossit pas à chaque `recheck` et qu'un enregistrement n'a pas d'effet de bord autre que l'inscription. Options à trancher en 4a-3 : (a) ajouter une méthode d'inspection sans enregistrement au contrat (le nombre de méthodes figé à 11 par un test de réflexion changerait) ; (b) garder `registerProject` en le documentant idempotent et en le testant sur le helper réel. Règles : un chemin que l'utilisateur n'a pas choisi n'est jamais transmis ; un service injoignable ne change rien (jamais « introuvable » faute de réponse) ; une identité de dossier différente au même chemin = `missing` ; une relocalisation vers un autre dépôt est refusée (`differentRepository`).

Non livrés (4b) : `detectCLI`, `observeAgent`, `stopAgent`, `recoverRuns`, `inspectFolder` ; leurs signatures ne sont pas figées. `CloneEvent` livré = `progress(CloneProgress)` / `finished(CloneOutcome)` (l'esquisse disait `stage`/`finished`) ; `CloneFailureKind` livré = 7 causes (`notFoundOrPrivate`, `tokenRejected`, `network`, `destinationExists`, `insufficientSpace`, `cancelled(cleaned:)`, `other`) ; `HelperError` livré ajoute `busy`, `unknownProject`, `unknownClone`, `folderUnavailable`, `consentInvalid(ConsentRejection)`, `confirmationRequired`, `confirmationInvalid` à ceux de l'esquisse. `HelperConfiguration` : `nativeSandbox`, `repositoryConfigTrust` (mis à jour 2026-12-01 : lot 4a-4 : `isolated`/`notLoaded`, le cas `.trusted` n'existe plus), `webAccess`, `maxConcurrentRuns` (1 à 3, défaut 3), `maxRunDurationSeconds` (60 à 28 800, défaut 7 200). `GitHubCredential` est masqué, effaçable, ni `Codable` ni `Equatable` ; `CloneRequest` n'est pas `Codable`.

```swift
public protocol ProjectHelper: Sendable {
    func handshake() async throws(HelperError) -> HelperInfo          // version de protocole, version du helper
    func gitAvailability() async throws(HelperError) -> GitAvailability
    func detectCLI(_ r: CLIDetectionRequest) async throws(HelperError) -> CLIStatus
    func inspectFolder(_ l: ProjectLocation) async throws(HelperError) -> FolderReport

    /// Terminer l'itération ou annuler la tâche consommatrice ANNULE le clonage (comme `streamChat`).
    func clone(_ r: CloneRequest) -> AsyncThrowingStream<CloneEvent, any Error>   // n'émet que CloneFailure/HelperError
    func startAgent(_ r: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt
    /// Observer ne contrôle PAS l'exécution : terminer l'itération détache seulement.
    func observeAgent(_ id: AgentRunID, afterSequence: Int) -> AsyncThrowingStream<AgentFrame, any Error>
    func stopAgent(_ id: AgentRunID, grace: Duration) async throws(HelperError) -> AgentStopOutcome
    func recoverRuns() async throws(HelperError) -> [RecoveredRun]
}

public struct CloneRequest: Sendable { let id: CloneID; let repository: RepositoryReference
                                       let parent: ProjectLocation; let folderName: String
                                       let credential: GitHubCredential? }   // opaque : description masquée, comme APIKey
public enum CloneStage: Sendable, Equatable { case connecting, downloading(percent: Int?), preparing }
public enum CloneEvent: Sendable { case stage(CloneStage); case finished(ClonedRepository) }  // « ajout » = étape de HubCore
public enum CloneFailureKind: Sendable, Equatable {
    case notFoundOrPrivate, tokenRejected, network, destinationExists, insufficientSpace
    case cancelled(cleaned: Bool), other                     // les 7 causes du designer
}
public struct CloneFailure: Error, Sendable { let kind: CloneFailureKind }

public enum AgentRunState: Sendable, Equatable { case pending, running, completed, failed(AgentFailureKind), stopped, interrupted }
public enum AgentFailureKind: Sendable, Equatable {
    case cliMissing, notSignedIn, versionIncompatible, untrustedBinary
    case launchFailed, nonZeroExit(Int32), reportedError, timeout, folderUnavailable, helperLost
}
public enum CLIStatus: Sendable, Equatable {
    case absent
    case notSignedIn(version: String)
    case versionIncompatible(found: String, minimum: String)
    case untrustedBinary(path: String)               // signature non conforme
    case ready(version: String, path: String)
}
public enum HelperError: Error, Sendable, Equatable {
    case unavailable, connectionLost, unauthorizedClient
    case incompatibleProtocol(helper: Int, app: Int), gitUnavailable, invalidRequest, limitReached
}
```

- **Trames d'agent** (`AgentFrame`) : `seq`, `stream` (stdout/stderr/notice), `bytes` (≤ 64 Kio), `droppedBefore: Int`, et un événement terminal (`exit(code|signal)`). HubCore reconstitue les lignes, décode le JSON de façon tolérante (type inconnu = ignoré mais compté), nettoie, segmente, persiste, publie.
- **Reprise d'observation** : `afterSequence` permet à l'app de se rattacher après une coupure de connexion tant que le helper vit.
- **Écart avec les 7 causes du designer** : « Outils en ligne de commande absents » n'est pas un échec de clonage mais une **précondition** (`GitAvailability`), vérifiée avant la feuille ; le designer doit fournir un état/texte (écart E3).
- **Mock** : `MockProjectHelper` (scripts de progression, de causes d'échec, de CLI et de trames, annulations comptées), comme `MockProvider`, sous `#if DEBUG` ; `HubCoreServices.demo()` l'utilise. `check-release-binary.sh` interdit ses symboles en Release.
- **Concurrence** : acteurs `CloneService`, `AgentService`, `ProjectService` ; l'adaptateur XPC est une classe finale `Sendable` sans état partagé (`Mutex` pour la connexion) ; aucun `@unchecked Sendable` ni `nonisolated(unsafe)` ; callbacks XPC transformés en `AsyncStream` à l'entrée.

---

## 13. Écarts avec les documents existants

| # | Document | Écart |
|---|---|---|
| E1 | `ARCHITECTURE.md` §6 (« Lot 4 : l'exécuteur d'agent en sandbox aura besoin de `files.user-selected.read-write` et de signets ») et addendum §1.3/§10 (« Sandbox (bloquant) : signets ») | Remplacé par D9 : pas de signets, `read-only` au plus, calcul des états de dossier par le helper. Un contenu de dépôt n'est jamais lu par l'app |
| E2 | `ARCHITECTURE.md` §6 : « Les entitlements ci-dessous sont les seuls » | Étendu par §10.1 (au plus `files.user-selected.read-only`, exceptions Sparkle) |
| E3 | Addendum §6.1 : 7 causes d'échec | Cause supplémentaire **hors clonage** : Outils en ligne de commande absents (précondition) ; texte à fournir |
| E4 | Addendum H7 / P12 : « contenu du dépôt non envoyé aux modèles » | Faux dès 4b : le CLI lit le dépôt et l'envoie à Anthropic ; le texte de confidentialité doit changer |
| E5 | Addendum §9 « Accès sandbox périmé (bookmark) » | Cas supprimé par D9 |
| E6 | `ARCHITECTURE.md` §4 : schéma V1/V2 référencent les classes vivantes | À figer avant V3 (7.1) |
| E7 | Addendum §10 : branche lue par le cœur | Lue par le helper (3.6), transmise au cœur |
| E8 | (ajouté 2026-12-01) `HubShared/CONTRAT.md` et `SECURITE-REVUE-PROJETS.md` F-07 : « aucun chemin d'exécutable libre » ; ce document §5.1 mentionnait un chemin de CLI choisi dans Réglages | « Utiliser quand même cet exécutable » **supprimé** (§5.1). Le chemin facultatif choisi par l'utilisateur dans Réglages est incompatible avec le contrat tel que livré (aucune méthode ne porte de chemin) : **à trancher**, soit retiré, soit validé par le helper seul après un choix par panneau |
| E9 | (ajouté 2026-12-01) HubShared : `HelperConfiguration.default.maxConcurrentRuns = 1` (bornes 1 à 3) ; décision utilisateur : plafond de **3** agents simultanés ; addendum : « un agent actif par projet » | **RÉSOLU (2026-12-01, lot 4a-4)** : le défaut vaut 3 dans `HelperConfiguration.swift` (bornes 1 à 3). Reste : « un agent actif par projet » (hypothèse du designer) à faire respecter au lot 4b-2 |
| E10 | (ajouté 2026-12-01) `design/ADDENDUM-agents.md` (A13, PA-4) : consigne conservée en clair, « Relancer » la préremplit | **Décision tranchée : aperçu de 200 caractères, « Relancer » redemande la consigne**. L'addendum est à aligner (non modifié ici) |
| E11 | (ajouté 2026-12-01) `ADDENDUM-agents.md` : 2 niveaux de confiance **globaux**, niveau « Isolé » non exposé, réglage avancé « Faire confiance à la configuration du dépôt » (écran 40, texte de la feuille « Confiance au dépôt ») | **Décisions tranchées** : « Confiance au dépôt » **non livré en v1** ; mode isolé **par défaut pour un dépôt tiers** ; l'addendum et les maquettes 34/40 sont à aligner (non modifiés ici) |
| E12 | (ajouté 2026-12-01) HubShared : `RepositoryConfigTrust` expose `.trusted` ; aucun niveau « isolé » distinct dans `HelperConfiguration` | **RÉSOLU pour les niveaux (2026-12-01, lot 4a-4)** : `RepositoryConfigTrust` vaut `isolated` ou `notLoaded` ; `.trusted` est retiré (aucun appel ne peut l'activer). **Reste ouvert (P-A8)** : `HelperConfiguration` est un réglage global du helper ; le passage automatique en mode isolé pour un dépôt **tiers** exige une provenance par projet (`isThirdParty`, absente de `ProjectEntity` et du contrat), à ajouter avec la réponse de `registerProject` (4a-3/4b-2). Côté HubCore, `ConfigTrustLevel.repository` n'est conservé que pour la compatibilité du schéma |
| E13 | (ajouté 2026-12-01) Addendum agents §0.3 PA-6 (délai de grâce 5 s vs 10 s) | **Résolu dans ce document** : 5 s (§5.5) |
| E14 | (ajouté 2026-12-01) §12 d'origine (signatures de `clone`, `inspectFolder`…) vs HubShared livré | Le code fait foi (§12 mis à jour) |
| E15 | (ajouté 2026-12-01) Notifications : l'icône des notifications est la lettre « H » dans la maquette 42 | Non tranché, §17 |
| E16 | (ajouté 2026-12-01 : lot 4a-4) Décision de l'utilisateur : le jeton GitHub n'est essayé qu'**après un échec « introuvable ou privé »** d'un clonage anonyme ; code : `ProjectsModel.begin` passe `access: hasGitHubAccount ? .storedToken : .anonymous` : **le jeton est lu au Trousseau et envoyé au helper pour tout clonage dès qu'un compte est enregistré**, y compris un dépôt public | **À CORRIGER** : tenter d'abord `.anonymous`, puis relancer en `.storedToken` seulement sur `notFoundOrPrivate`. Intérêt : moindre exposition du jeton et du Trousseau (F-10, F-11), un dépôt public ne dépend pas d'un jeton expiré. Conséquence sur les textes : la cause 1 bis (« avec compte ») devient « introuvable même avec le jeton » après le second essai ; la cause 2 (`tokenRejected`) ne peut venir que du second essai |
| E17 | (ajouté 2026-12-01 : lot 4a-4) Addendum projets §7 : ⇧⌘N « Nouvelle conversation dans le projet » ; code : `newConversationInSelectedProject` appelle `startNewConversation()` (qui **réutilise la conversation vide la plus récente**, `ConversationStore.startConversation`) puis `ProjectStore.attach`, qui **réaffecte** sans contrôle | **À CORRIGER** : décision de l'utilisateur : ⇧⌘N ne déplace **jamais** une conversation déjà rattachée à un projet. Une conversation vide déjà rattachée (à ce projet ou à un autre) ne doit pas être réutilisée par cette commande : en créer une nouvelle, ou ne réutiliser qu'une conversation vide **sans** projet |
| E18 | (ajouté 2026-12-01 : lot 4a-4) Addendum projets §6.1/§6.2 : la mention « Le dossier incomplet a été supprimé » « n'apparaît que si le cœur confirme le nettoyage » ; code (`ProjectPresentation.swift`) : les messages des causes `network`, `insufficientSpace` et `other` écrivent **toujours** « Le dossier incomplet a été supprimé », alors que `CloneFailureKind` n'a pas d'indicateur de nettoyage pour ces causes (seul `cancelled(cleaned:)` en a un) | **RÉSOLU (2026-12-02, lot 4a-3)** : extension minimale rétro-compatible du contrat (§18, `CloneEvent.cleanup`, protocole 1.1) ; l'interface n'écrit « supprimé » que si le helper l'a confirmé. Texte d'origine : soit ajouter `cleaned` à ces causes dans le contrat, soit reformuler (« sera nettoyé par le service d'assistance »). Même formulation dans la confirmation « Interrompre le clonage… » (`RootView`) : « le dossier incomplet est supprimé » est annoncé avant que le service ait nettoyé. Le cas « interrompu » a déjà été aligné (message prudent) |
| E19 | (ajouté 2026-12-01 : lot 4a-4) Addendum agents §8.7 (a) : boutons « Réessayer la connexion », **« Relancer le service »**, « Recommencer », « Retirer de la liste », « Copier le diagnostic » ; code : la carte « service injoignable pendant un clonage » propose « Réessayer la connexion » (principal), « Recommencer », « Retirer de la liste », « Copier le diagnostic » ; **pas de « Relancer le service »** (la méthode n'existe que dans `DemoProjectHelper`, Debug) | Addendum aligné sur le code (voir `ADDENDUM-agents.md` §8.7) ; **(2026-12-02, lot 4a-3)** : pas de bouton distinct ; « Réessayer la connexion » rouvre la connexion et launchd relance l'instance morte (vérifié par `kill -9`, §18) ; une instance vivante mais bloquée exigerait une méthode `shutdown` hors des 11 (à décider) |

---

## 14. Registre de vérification

### 14.1 Vérifié (source ou observation)

| Fait | Source |
|---|---|
| Enfant d'app sandboxée : `app-sandbox` + `inherit` exclusivement, sinon crash au lancement | Apple, « Embedding a command-line tool in a sandboxed app » (DocC) ; archive « Enabling App Sandbox Inheritance » |
| Chaque service XPC a sa propre sandbox ; services dans `Contents/XPCServices` ; launchd les trouve par `CFBundleIdentifier` | Apple, archive « Creating XPC Services » |
| Groupes d'apps pour l'IPC entre app sandboxée et non sandboxée, identifiant de groupe dans le nom de service | Apple, doc `com.apple.security.application-groups` |
| `SMAppService.agent(plistName:)`, plist dans `Contents/Library/LaunchAgents` | Apple, DocC `SMAppService` |
| `NSXPCConnection.setCodeSigningRequirement`, `NSXPCListener.setConnectionCodeSigningRequirement` existent dans la documentation (mis à jour 2026-12-01 : **le second plante à l'exécution sur un listener de service, voir S6** ; seul le premier est retenu) | Apple, DocC ; spike S6 |
| Hardened Runtime requis pour la notarisation ; entitlements d'exception à limiter | Apple, DocC « Hardened Runtime » |
| Exceptions Sandbox et clé Info.plist requises par Sparkle ; EdDSA | sparkle-project.org (sandboxing, documentation) |
| Transactions XPC, inactivité, `TERMINATION_IMMINENT` | `man xpc_main` local |
| `AbandonProcessGroup` | `man launchd.plist` local |
| `POSIX_SPAWN_CLOEXEC_DEFAULT`, `SETPGROUP` ; `RENAME_EXCL` ; `sandbox-exec` déprécié | pages de manuel locales |
| Options git et variables (`GIT_ALLOW_PROTOCOL`, `GIT_CONFIG_GLOBAL`, `GIT_ASKPASS`, `GIT_TERMINAL_PROMPT`, `protocol.allow`, `core.hooksPath`, `http.followRedirects`, `transfer.fsckObjects`, `--template`) | `man git`, `man git-config`, `man git-clone` locales |
| `--template=` ne crée pas de dossier `hooks` ; format de progression `Receiving objects: N%` ; env d'un processus git lisible par `ps -wwE` du même utilisateur | expériences locales (dépôt jouet, `file://`) |
| Config git de la machine : `credential.helper=osxkeychain` (Xcode) et assistant `gh` (utilisateur) | `git config --show-origin --list` |
| `#Index`, `#Unique` dans le SDK ; `cloudKitDatabase` | `SwiftData.swiftinterface` (Xcode 27.1) |
| Entités et schémas V1/V2 référencent les classes vivantes | lecture de `Persistence/Entities.swift` |
| CLI : version 2.1.333, options (`-p`, `--output-format`, `--include-partial-messages`, `--input-format`, `--permission-mode` et ses 6 valeurs, `--permission-prompts`, `--session-id`, `--setting-sources`, `--safe-mode`, `--bare`, `--settings`, `--restricted`, `--max-budget-usd`, `--no-session-persistence`, `auth status [--json\|--text]`) ; texte « Recommended only for sandboxes with no internet access » | `claude --version`, `claude --help`, `claude auth --help`, `claude auth status --help` (locaux) |
| Binaire `claude` : lien vers `~/.local/share/claude/versions/2.1.333`, Mach-O arm64, Developer ID Anthropic, Team `Q6L2SF6YDW`, Hardened Runtime | `ls -l`, `file`, `codesign -dvv` |
| En `-p`, les hooks et `.mcp.json` du projet s'exécutent sans dialogue ; `--setting-sources user`, `--bare`, `disableAllHooks` ; `--bare` n'utilise que `ANTHROPIC_API_KEY`/`apiKeyHelper` | `code.claude.com/docs/en/headless` et `/permissions` (lues le 2026-12-01) |
| Bac à sable natif (Seatbelt, désactivé par défaut, réglages, limites : outils de fichiers et hooks hors bac à sable, reprise hors bac à sable, `allowUnsandboxedCommands`, `failIfUnavailable`, `credentials`) | `code.claude.com/docs/en/sandboxing` |
| `kSecUseDataProtectionKeychain` recommandé ; `com.apple.application-identifier` ajouté par Xcode | Apple, DocC |
| Mac distant : macOS 27.2.1, Xcode 27.2, git 2.54.0 (Apple Git-157), aucun `claude` | `remote-mac.sh run` |
| Local : macOS 27.3, Xcode 27.1, Outils en ligne de commande présents | `sw_vers`, `xcodebuild -version`, `xcode-select -p` |
| (ajouté 2026-12-01) **S1** : service XPC non sandboxé dans app sandboxée s'exécute hors sandbox, enfants sans sandbox ; ad hoc et Apple Development ; direct, `open`, DMG en lecture seule ; une instance du service par processus app | spike S1 (`scratchpad/spikes`, `build.sh`, `witness/`), `SECURITE-REVUE-PROJETS.md` §3 |
| (ajouté 2026-12-01) **Survie** : les enfants survivent à la mort du service et de l'app (groupe hérité, `SETPGROUP`, `SETSID`) ; launchd ne tue pas le groupe d'un service XPC | spike de survie, idem |
| (ajouté 2026-12-01) **S6** : `NSXPCListener.setConnectionCodeSigningRequirement` plante (SIGSEGV) ; `NSXPCConnection.setCodeSigningRequirement` dans `shouldAcceptNewConnection` fonctionne ; exigence `identifier … and anchor apple generic and certificate leaf[subject.OU] = "<TEAM>"` ; client ad hoc refusé (4097) ; identifiant seul insuffisant ; exigence mal formée = abort ; client non signé tué par le noyau | spike S6 |
| (ajouté 2026-12-01) **S2** : `files.user-selected.read-only` nécessaire et suffisant pour que `NSOpenPanel` s'affiche ; le service lit tout chemin `String` | spike S2 |
| (ajouté 2026-12-01) **S3** : `JoinExistingSession=true` nécessaire pour l'accès des enfants au trousseau fichier (sinon -25308) ; trousseau « data protection » -34018 sans entitlement d'application même signé Apple Development ; item du trousseau fichier lisible sans invite par un tiers du même utilisateur | spike S3 |
| (ajouté 2026-12-01) **S7** : `posix_spawn_file_actions_addfchdir_np` disponible ; `open(O_DIRECTORY\|O_NOFOLLOW)` sur lien symbolique → `ENOTDIR` (pas `ELOOP`) ; `renamex_np(RENAME_EXCL)` OK ; `KERN_PROCARGS2` : environnement des seuls processus non-plateforme (vide pour `/bin/sh`, `/bin/sleep`, git Apple) ; `HUB_RUN_ID` retrouvé après double fork + `setsid`, perdu si l'environnement est purgé ; `ps -wwE` : même limite, même utilisateur ; `CFUserNotificationCreate` depuis un service sans interface s'affiche (apparence non vue) | spike S7 (`scratchpad/spikes/s7/`) |
| (ajouté 2026-12-01) HubShared : 11 méthodes, aucune ne porte de chemin d'exécutable/argument/environnement, 5 refus de consentement, jeton masqué et effaçable, mock absent de l'objet Release | `HubShared/CONTRAT.md` et tests (35, déclarés par le livrable ; non relancés ici) |

### 14.2 Non vérifié (réécrit 2026-12-01 ; ordre de priorité)

**Tranchés par les spikes (retirés ou réduits)** : S1 en local (B viable) ; entitlement du panneau (S2, hors choix réel d'un dossier) ; API de validation de signature XPC et syntaxe d'exigence Apple Development (S6) ; session du trousseau et profil de provisionnement du trousseau « data protection » (S3) ; disponibilité des API `fchdir_np`, `O_NOFOLLOW`, `RENAME_EXCL`, `KERN_PROCARGS2`, `ps -wwE` (S7) ; survie des enfants (hypothèse du §3.7 infirmée).

**Restent non vérifiés** :
1. **Notarisation Developer ID** du bundle avec service non sandboxé, et **Gatekeeper avec quarantaine** (S1 non conclusif). Bloquant pour 4a-3 et 4b-5. Syntaxe d'exigence **Developer ID** non testée (S6).
2. **`claude` + trousseau + `JoinExistingSession`** : stockage des identifiants du CLI, effet de la clé sur lui (S3 ; exige S4).
3. **TCC des enfants** : héritage des autorisations (Bureau, Documents, etc.) par les enfants du service (S7 ; exige l'utilisateur).
4. **Choix réel du dossier par le panneau** : S2 n'a testé que l'affichage du panneau.
5. **Spike S4** : schéma `stream-json` en entrée/sortie, `--verbose`, stdin comme consigne, sortie de `auth status`, réseau du bac à sable sous `bypassPermissions`, **tenue de `permissions.deny` sous `bypassPermissions`**, prise en compte de `CLAUDE.md` sous `--setting-sources user` (exige un vrai lancement).
6. **Trousseau « data protection » avec Developer ID** (le profil est requis avec Apple Development ; non testé avec Developer ID) ; migration des éléments ; **F-11 non résolu**.
7. Héritage d'un descripteur de tube jusqu'à l'askpass ; nom d'utilisateur `x-access-token` ; libellés d'erreur de git/GitHub (S5, non fait).
8. Détection sans fenêtre d'installation sur un Mac sans Outils en ligne de commande.
9. Comportement de SwiftData sur schémas non figés ; index couverts par la migration légère.
10. Type de cible `xpc-service` d'XcodeGen ; `Foundation.Process` et groupes de processus.
11. Installations de `claude` par npm/autres gestionnaires.
12. Obligations de licence d'un git embarqué ; maintenance de SwiftGit2.
13. Apparence de la fenêtre `CFUserNotificationCreate` depuis le service ; option C (`SMAppService`) ; Sparkle (non testés).
14. Détection des descendants détachés : limitée par S7 (descendants plateforme invisibles) ; toute garantie d'arrêt complet reste **non établie**.
15. Aucun appel réseau n'a été fait (GitHub, Anthropic) ; aucune commande `claude` avec consigne ni `auth status` n'a été exécutée.

---

## 15. Décisions qui reviennent à l'utilisateur (état au 2026-12-01 : la plupart sont tranchées, voir §1.1 ; les restantes sont au §17)

1. **D1** *(tranché : B ; repli A si la notarisation échoue)* : accepter B (et le repli A/C selon le spike S1), sachant que la sandbox de l'app ne confine plus une app compromise qui pilote le helper.
2. **D7** *(tranché : activé par défaut)* : bac à sable natif du CLI activé par défaut (sécurité) ou désactivé (autonomie sans friction).
3. **D6** *(tranché : réglages utilisateur par défaut, isolé pour un tiers, pas de « Confiance au dépôt » en v1)* : niveau par défaut de la configuration du dépôt (recommandé : réglages utilisateur seulement) ; acceptation de « Confiance au dépôt » par projet.
4. **D5/D-CLI** *(tranché : épinglage du Team ID, refus des autres binaires)* : épingler le Team ID d'Anthropic (recommandé) et refuser les autres binaires sauf choix explicite.
5. **D3** *(tranché : Outils en ligne de commande requis)* : dépendre de `/usr/bin/git` (Outils en ligne de commande requis) plutôt que d'embarquer git.
6. **D-ID** *(tranché : `com.bricecourault.luinaharness`, anciennes clés à ressaisir)* : figer l'identifiant de bundle avant tout autre utilisateur ; accepter la ressaisie ou la migration des clés au Trousseau.
7. **D8** : V3 puis V4, ou un seul saut.
8. **D9** *(tranché, confirmé par S2)* : pas de signets, `read-only` au plus (écart avec l'addendum).
9. Plafonds *(tranchés : 3 agents, 2 h, 50 exécutions / 90 jours ; seuil d'espace 500 Mio proposé ; `--max-budget-usd` non exposé, §17)*.
10. **D-S4** *(ouvert, §17)* : autoriser un lancement réel de `claude` (consomme des jetons) pour établir le flux ; et installer `claude` sur le Mac distant ou s'en tenir au CLI factice.
11. Agents qui survivent à l'app (C) : hors v1, à rouvrir plus tard.
12. Texte de risque « autonomie complète » à faire rédiger par le designer, et réconciliation avec `ADDENDUM-agents.md` (écarts E10, E11, E13 au §13 ; l'addendum contient déjà un texte d'autonomie et de consentement par projet).

---

## 16. Points ouverts techniques

- P-G1 : paramètres proxy/CA d'entreprise pour git (la configuration utilisateur est ignorée).
- P-G2 : clone complet par défaut ; option « superficiel » ?
- P-G3 : GitHub Enterprise / autres hôtes : hors périmètre (hôte fixe `github.com`).
- P-A1 : reprise d'une exécution `interrupted` (`--resume`) : proposée, à décider avec le designer.
- P-A2 : conversation du Chat liée à une exécution (`conversationID`) : champ prévu, comportement non défini.
- P-A3 : liste exacte des dossiers sensibles refusés par `PathPolicy` et des chemins en `permissions.deny` (6.7).
- P-A4 : version minimale du CLI (fixée après S4).
- P-A5 : mesure des mises à jour d'interface pendant un flux dense (déjà un point ouvert du lot 1).
- P-A6 (ajouté 2026-12-01) : chemin de `claude` choisi par l'utilisateur vs contrat sans chemin libre (§13 E8).
- P-A7 (ajouté 2026-12-01) : gestion de plusieurs instances du helper par le Reaper (3.7, 6.5) ; schéma exact du journal partagé.
- P-A8 (ajouté 2026-12-01) : support du « mode isolé » par projet tiers (`.trusted` est retiré de `HelperConfiguration`, §13 E12 ; reste la provenance par projet).
- P-A9 (ajouté 2026-12-01 : lot 4a-4) : `registerProject` réutilisé pour inspecter un dossier (idempotence à garantir ou méthode d'inspection à ajouter, §12).

---

## 17. Décisions encore ouvertes pour l'utilisateur (ajouté 2026-12-01)

Rien ci-dessous n'est présumé accepté.

1. **Certificat Developer ID Application et notarisation de B.** Créer (ou fournir) un certificat Developer ID Application, puis valider **une fois** la notarisation du bundle avec **service non sandboxé** : signature Developer ID Hardened Runtime, soumission à `notarytool`, `stapler validate`, `spctl --assess`, lancement depuis un DMG en quarantaine, et test de la syntaxe d'exigence Developer ID du client XPC. **Aucune soumission sans confirmation explicite.** Si la notarisation échoue : repli A (§3), réécriture du §3 et des lots 4a-3/4b-5. Bloque 4a-3 et 4b-5.
2. **Profil de provisionnement et trousseau « data protection » (F-11, Élevé).** Décider d'obtenir un profil de provisionnement pour que les clés d'API et le jeton GitHub vivent dans le trousseau « data protection » (S3 : -34018 sans profil), ou une autre mitigation (le trousseau fichier est lisible sans invite par un tiers du même utilisateur, donc par l'agent). Inclut : migration ou ressaisie des clés existantes. Bloque 4b-2 et 4b-5.
3. **Spike S4 : lancement réel de `claude`** (consomme des jetons, utilise la session de l'utilisateur), sous supervision. Lèverait les points de la section 11.3 et la question de `JoinExistingSession` (10.1.1). À faire avant 4b-2. Décider aussi s'il faut installer `claude` sur le Mac distant ou s'en tenir au CLI factice.
4. **Icône des notifications.** La maquette 42 montre une lettre « H » : à confirmer ou remplacer (icône de l'app, symbole) ; choix de design.
5. **Plafond de coût non exposé.** Aucun plafond de coût dans l'interface (PA-1 de l'addendum) ; un `--max-budget-usd` côté helper est possible mais sa pertinence avec un abonnement n'est pas vérifiée. Confirmer qu'il reste non exposé.

6. (ajouté 2026-12-01 : lot 4a-4) **Corrections demandées avant livraison de 4a-4** : E16 (jeton GitHub essayé seulement après échec « introuvable ou privé ») et E17 (⇧⌘N ne déplace jamais une conversation déjà rattachée) ; textes E18 à trancher.

Points secondaires déjà consignés ailleurs : chemin de `claude` choisi par l'utilisateur (§13 E8), alignement de l'addendum des agents sur les décisions (E10, E11), autorisation de notification au premier lancement ou à l'activation (PA-7), écran du cas `helperLost` (PA-8), confirmation de ⌘Q (PA-2).

---

## 18. Lot 4a-3 : helper, XPC, clonage réel (livré en local le 2026-12-02)

Ce paragraphe fait foi pour l'implémentation ; il corrige les passages de cette architecture qui décrivaient une cible. Preuves : rapport de lot et `SECURITE-REVUE-PROJETS.md` §7.

**Livré** : cible `HubHelper` (service XPC non sandboxé, `Contents/XPCServices`, Hardened Runtime, **aucun entitlement**, sans `JoinExistingSession` (retiré par F-35), `HubTeamIdentifier` = `$(HUB_TEAM_ID)`) ; paquet `HubHelperKit` (PathPolicy, GitEngine, askpass éphémère, journal, Reaper, registre, détection des Outils en ligne de commande, serveur XPC, `HelperService` qui implémente les 11 méthodes) ; `XPCProjectHelperClient` (HubCore) branché dans `HubCoreServices.live()` ; `scripts/check-release-binary.sh` étendu ; `scripts/xpc-integration-test.sh` ; `scripts/security-counterproofs.py`. `SecretScrubber`/`SecretStreamScrubber` ont été **déplacés dans HubShared** (partagés avec le helper, alias conservés dans HubCore).

**Écarts à l'architecture (assumés)** :
- **E20 Askpass** (révisé 2026-12-02, F-36) : §4.3 point 3 prévoyait un descripteur de tube hérité ; c'est désormais réalisé. Un **script `0700` éphémère** (contenu fixe, par clonage, **sans aucun chemin ni jeton**) est lancé par git ; le jeton voyage dans un **tube anonyme** dont l'extrémité de lecture est le **descripteur 3 hérité** par `git` puis par l'askpass (`posix_spawn` + `adddup2`, `POSIX_SPAWN_CLOEXEC_DEFAULT` ferme tout le reste) ; le helper écrit le jeton, ferme l'écriture, puis ferme sa propre copie dès que git est lancé. Lu une seule fois (`read <&3`) : une seconde invite lit la fin de fichier. Plus aucun FIFO nommé ni chemin dans le script : un dossier personnel contenant une apostrophe ou une espace ne casse plus l'askpass. Le script ne répond qu'aux deux invites exactes `Username for 'https://github.com': ` et `Password for 'https://x-access-token@github.com': `.
- **E21 Variantes de test** : `GitPolicy.testing(...)` (transport `file`/`http`, URL imposée, hôte d'askpass) et le schéma `http` de l'askpass n'existent que dans les builds DEBUG (`#if DEBUG`) : absents du helper Release (contrôlé par `check-release-binary.sh` : `file://`, `GitPolicy.testing`, `HUB_TEST_`). Conséquence : le clonage local de bout en bout est testé dans HubHelperKit (vrai git, vrais dépôts) mais **pas à travers le helper Release réel** (le helper livré n'accepte que `https://github.com`).
- **E23 Durcissement d'audit (2026-12-02, F-30 à F-45)** : voir `SECURITE-REVUE-PROJETS.md` §8. Comportements documentés ici : (1) `config.json`/`registry.json` ne sont jamais crus : la configuration repart du défaut si le fichier est plus faible, aucun affaiblissement n'est persisté, le registre est revérifié (chemin rouvert par `PathPolicy`, `st_dev`/`st_ino` comparés, origine relue dans `.git/config`) ; (2) `.git/config` est lu sans bloquer (`O_NONBLOCK`, `S_ISREG`, propriétaire) hors de l'acteur, un dossier à `.git/config` non régulier est refusé (`folderUnavailable`) ; (3) `PathPolicy` est restrictive : tout composant caché sous la racine, tout `.app`, `Applications`/`bin`/`Library` du dossier personnel, marques combinantes/formatage/bidi sont refusés, comparaisons par octets UTF-8 ; `FolderName` applique les mêmes règles (un dépôt nommé `.github` ou `x.app` se clone sous un autre nom) ; (4) confirmation d'affaiblissement : dialogue décrivant l'écart exact, un dialogue à la fois, 5 s minimum entre deux, verrou de 15 min après 3 refus consécutifs (`limitReached`), jeton de 60 s, table de 4 jetons, bouton par défaut « Refuser » ; (5) git : `transfer.bundleURI=false`, `core.protectHFS=true`, `core.protectNTFS=true`, `http.sslVerify=true` ; la signature vérifiée est celle du **shim** `/usr/bin/git`, le plancher de version 2.39 est **conservé** (version corrigée des CVE non vérifiable hors ligne) ; (6) le Reaper ne tolère après le shim que le git des Outils (`/Library/Developer/CommandLineTools/usr/bin/git` ou `/Applications/<nom>.app/Contents/Developer/usr/bin/git`) ; (7) `journalForTesting` n'existe qu'en DEBUG.
- **E22 Contrat** : `CloneEvent.cleanup` (protocole 1.1) et `CloneStartRequest.restarting` (HubCore) : voir `HubShared/CONTRAT.md` « Lot 4a-3 ».
- **E23 Équipe de signature** : `HUB_TEAM_ID` vient de `Config/Base.xcconfig` / `Config/Local.xcconfig` (non versionné) ; Info.plist `HubTeamIdentifier` ; vérifiée contre la signature réelle du processus ; sans équipe (build ad hoc), **échec fermé** des deux côtés. La valeur Developer ID viendra de la même clé.
- **E24 Plafond de taille / délai** (F-12) : délai (30 min) et plafond de taille du dossier partiel (20 Gio) implémentés par surveillance périodique ; espace libre minimal (500 Mio) vérifié avant ; version minimale de git (2.39) et signature Apple de `/usr/bin/git` vérifiées. Le plafond de taille n'est qu'une surveillance (échantillonnage toutes les 250 ms), pas un quota noyau.

**Non fait / reste ouvert** : `ConfigAuditor` (F-05 : lecture seule de `.git/config` faite, pas d'audit des clés dangereuses : exige un champ de réponse), provenance `isThirdParty` (E12/P-A8), `shutdown` pour une instance bloquée, notarisation de B, S4, F-11. Le Reaper ne couvre pas les descendants détachés (F-18, limite S7).
