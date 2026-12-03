# Luina Harness : architecture (lot 1, cœur + addendum OpenAI et modèles manuels)

Statut : lot 1 complet (cœur + interface US-01 à US-04) + addendum « modèles et OpenAI » (voir §9). Nom du produit : « Luina Harness » (décision de l'utilisateur ; les noms de code internes `Hub`, `HubCore`, `HubApp`… sont conservés) ; identifiant de bundle `com.bricecourault.luinaharness` définitif (choisi par l'utilisateur).

## 1. Modules

```
app/
  project.yml            Source de vérité du projet Xcode (XcodeGen). Hub.xcodeproj en est généré.
  Hub/                   Cible app macOS (SwiftUI). Affichage et saisie uniquement.
    HubApp.swift         Racine de composition : scène Window unique + scène Settings + commandes
    Models/              AppState (section, inspecteur, barre latérale persistés), ChatModel, AccountsModel, ModelsModel,
                         ProjectsModel, GitHubModel (états de présentation @Observable @MainActor ; aucune règle métier)
                         (mis à jour 2026-12-01 : lot 4a-4, lu dans `Hub/Models`)
    Views/               RootView, SidebarView, ChatSectionView, ConversationListView, ConversationDetailView
                         (+ sélecteur de modèle, inspecteur), ThreadView, StatusBannerView, ComposerView,
                         AccountsView (cartes fournisseur), ConfirmSheet, EmptyStateView ; section Projets (lot 4a-4) :
                         ProjectsSectionView, ProjectDetailView, ProjectSheets ; GitHubSettingsView (Réglages > GitHub)
    Support/             AppSection (Chat, Mails, Notes, Projets), HubCommands + HubShortcuts + MenuState (menus/raccourcis), Theme (jetons),
                         Announce, SafeMarkdown (filtrage des liens), ComposerEditing, ProjectPresentation (textes des cartes d'erreur
                         de clonage, fonctions pures), StartupIssue (erreur typée d'ouverture de la base), DemoLaunch et
                         DemoProjectHelper (DEBUG seulement)
    Hub.entitlements     App Sandbox + network.client + files.user-selected.read-only (voir §6)
    Localizable.xcstrings  fr (source) + en, pluriels inclus
  scripts/               check-release-binary.sh : controle d'un build Release (voir §6) ; remote-mac.sh : builds et tests sur le Mac distant ; signing-keychain.sh et setup-signing-keychain.sh : trousseau de signature dédié du Mac de build (voir §10)
  HubTests/              108 tests de l'app (Swift Testing, hôte sandboxé ; occurrences `@Test` comptées le 2026-12-01, non exécutées pour cette mise à jour) : navigation, ChatModel, AccountsModel, ModelsModel, parcours OpenAI, liens Markdown, saisie, brouillon, section Projets (`Lot4aProjectsTests`)
  HubShared/             Package Swift local (ajouté 2026-12-01 : lot 4a-2) : contrat app <-> service d'assistance (types du fil, protocole `ProjectHelper` à 11 méthodes, `RepositoryReference`, `CloneStateMachine`, consentement, `MockProjectHelper` sous `#if DEBUG`). Sans dépendance ; lié à l'app et à HubCore par `project.yml`. Détail : `HubShared/CONTRAT.md`, `ARCHITECTURE-PROJETS.md` §12
  HubCore/               Package Swift local : cœur, sans SwiftUI ni AppKit, sans dépendance tierce
    Sources/HubCore/
      Core/              Modèles de domaine, AIError, HTTPTransport, SecretScrubber, APIKey, HubLogger
      Providers/         AIProvider, ProviderRegistry, AnthropicProvider, GeminiProvider, OpenAIProvider
      Credentials/       CredentialStore (Keychain / mémoire), CredentialsService
      Persistence/       Entités SwiftData (schéma courant V3 ; V1/V2 figés dans `Schemas/`), `StoreOpener` (sauvegarde/restauration), ConversationStore et ModelConfigStore (acteurs de modèle), instantanés Sendable (mis à jour 2026-12-01 : lot 4a-1)
      Projects/          ProjectStore (acteur de modèle), ProjectService, règles de nom et de consentement (ConsentRules), erreurs typées (ajouté 2026-12-01 : lot 4a-1) ; `ProjectFolderService` (ajout d'un dossier existant, relocalisation, vérification de l'état du dossier, état du service ; lot 4a-4) ; `RepositoryReference` : défini dans `HubShared`
      Clone/             CloneService (réservation `cloning`, annulation, reprise des clonages interrompus), CloneModels, UnavailableProjectHelper (état de la version Release : aucun service) (lot 4a-2/4a-4)
      GitHub/            GitHubAccount, GitHubCredentialStore (jeton GitHub au Trousseau, test du jeton) (lot 4a-2)
      Chat/              ChatService (orchestration, annulation, relance), ModelCatalogService, ChatFailureKind, DraftStore
      Testing/           MockProvider ; DemoScenario + HubCoreServices.demo() + fausses clés : `#if DEBUG` uniquement (absents de Release, voir §6/§8)
      HubCoreServices.swift   Racine de composition
    Tests/HubCoreTests/  228 tests Swift Testing (occurrences `@Test` comptées le 2026-12-01 ; l'ancien bloc « 128 tests » (80 du lot 1 + 47 de l'addendum + 1) est obsolète). HubShared : 44 tests (même méthode de comptage). Aucun de ces chiffres n'a été rejoué pour cette mise à jour ; un `@Test` paramétré compte pour une occurrence mais plusieurs cas
```

Règle : toute règle métier et toute logique vivent dans HubCore. SwiftUI = affichage et saisie. Dépendances : `Hub -> HubCore -> (Foundation, Security, SwiftData, os, Synchronization)` ; `Hub` et `HubCore` dépendent aussi de `HubShared` (contrat avec le futur service d'assistance, sans dépendance) (mis à jour 2026-12-01 : lot 4a-4, lu dans `project.yml` et `HubCore/Package.swift`).

Architecture retenue (skill `developer-swift-architect`) : MV côté SwiftUI, couche de services en acteurs dans un package SPM, Repository (`ConversationStore`), injection par initialiseur, un seul registre de fournisseurs. Pas de MVVM/TCA/VIPER : sur-dimensionné pour l'étape.

## 2. Protocoles et types clés

| Élément | Rôle |
|---|---|
| `AIProvider` (public) | `descriptor`, `listModels() async throws(AIError)`, `streamChat(_:) -> AsyncThrowingStream<ChatStreamEvent, any Error>`, `testConnection(apiKey:)` |
| `ProviderRegistry` (actor) | Seul point d'extension. `register(_:)`, `provider(for:)`, `descriptors()` |
| `AIError` | `network`, `rateLimited(retryAfter:)`, `quotaExceeded`, `invalidAPIKey`, `missingAPIKey`, `malformedResponse`, `serverError`, `invalidRequest`, `cancelled`. Valeurs associées déjà nettoyées ; `LocalizedError` sans détail technique |
| `HTTPTransport` | Abstraction réseau injectable : `URLSessionTransport` (prod), transport scripté (tests) |
| `APIKey` | Valeur opaque : `description`, `debugDescription`, `dump` et `Mirror` masqués. `last4` est la seule donnée pour l'UI |
| `CredentialStore` (`package`) | `save/load/delete` ; `KeychainCredentialStore`, `InMemoryCredentialStore`. Non visible de l'app |
| `CredentialsService` (public) | Façade UI : `save(rawKey:)`, `summary(for:)` (4 derniers caractères), `delete`, `testConnection(provider:candidateKey:)` |
| `ConversationStore` (actor, `ModelActor`) | CRUD, recherche, suppression, reprise après arrêt brutal ; sorties = instantanés `Sendable` |
| `ChatService` (actor) | `createConversation`, `send` (flux `ChatEvent`), `cancel`, `setModel`, `search`, `deleteConversation/All` |
| `MockProvider` | Script de deltas, attentes, erreurs ; compte les flux interrompus |
| `HubCoreServices` | `live()` assemble tout ; expose `chat`, `credentials`, `providers`, `models`, `modelSettings`, `projects`, `githubAccount`, `cloneService`, `drafts`, `modelContainer` (mis à jour 2026-12-01 : lot 4a-1 ; `makeContainer` passe par `StoreOpener` pour tout magasin sur disque, `live()` lève `HubCoreError`) |

Ajouts du lot 1 UI (tous dans HubCore) :

| Élément | Rôle |
|---|---|
| `CredentialsService.verify` / `verifyAndSave` | Test de connexion présentable (`ConnectionTestOutcome` : valide, valide mais limité, refusé, hors ligne, délai de 10 s, indisponible, annulé). `verifyAndSave` n'enregistre qu'après test réussi : un test raté à l'ajout = refus ; un remplacement refusé laisse l'ancienne clé |
| `ModelCatalogService` | Modèles par fournisseur **ayant une clé** (les autres sont masqués), liste API avec repli sur `AIProvider.fallbackModels` (non mis en cache), modèle par défaut = dernier utilisé |
| `ChatService.retry(in:)` | Remplace la dernière réponse (échec/arrêt) sans dupliquer le message utilisateur |
| `ChatService.startConversation` / `HubCoreServices.startNewConversation()` | Réutilise la conversation vide existante (atomique dans le `ConversationStore`) ; ⌘N répété = une seule conversation |
| `ChatService.recoverInterruptedMessages()` | Appelé par `ChatModel.start()` au lancement |
| `ChatFailureKind` | Réseau / débit / quota / clé manquante / clé refusée / clé à nouveau enregistrée (`keyUpdated`, posé par l'app après remplacement) / fournisseur / autre -> bandeau et actions (`canRetry`, `suggestsAccounts`, `suggestsModelChange`) |
| `DraftStore` | Brouillon par conversation (UserDefaults, en clair ; écriture différée de 600 ms par `ChatModel`, vidée au changement de conversation et à la fermeture). **Risque** : un secret (clé d'API...) collé dans le brouillon est écrit en clair dans les préférences de l'app tant que le message n'est pas envoyé ; le brouillon vide est supprimé aussitôt. Pas de filtrage (`SecretScrubber` pourrait être appliqué plus tard) |
| `ConversationSummary.preview` | Aperçu du dernier message pour la liste |
| Titre automatique | 8 premiers mots de la première ligne du premier message, 60 caractères max, « … » si tronqué |
| `HubCoreServices.demo()` | Fournisseurs factices, base et trousseau en mémoire (voir §8) |

Contrat du flux `streamChat` : `.delta*` puis un seul `.finished`, ou fin par `AIError`. Terminer l'itération ou annuler la tâche consommatrice annule la requête réseau (`onTermination -> task.cancel()`, propagé jusqu'à `URLSession.bytes`).

Ajouter un fournisseur : écrire un type conforme à `AIProvider`, l'enregistrer (`ProviderRegistry.register` ou la liste de `HubCoreServices`). Ni `ChatService`, ni le store, ni les vues ne changent (test `ProviderSwitchingTests`).

## 3. Flux de données

```
Vue SwiftUI --saisie--> ChatService.send(text, in: id)
   1. ConversationStore : lit l'instantané, ajoute le message user (persisté)
   2. ConversationStore : ajoute un message assistant « streaming » vide
   3. ProviderRegistry -> AIProvider (selon providerID de la conversation) -> HTTPTransport -> API
   4. chaque .delta -> ChatEvent.delta vers la vue ; texte accumulé en mémoire
   5. fin : message mis à jour (complete) | annulation : texte partiel conservé (cancelled),
      supprimé s'il est vide | erreur : texte partiel conservé (failed), erreur typée relancée
Lecture : les vues lisent d'abord le cache local (@Query sur ConversationEntity/MessageEntity,
          ou ChatService.conversations()/snapshot(of:)) ; le réseau ne sert qu'à générer.
```

Les messages `failed`/vides sont exclus de l'historique renvoyé au fournisseur. Les clés d'API ne transitent que `Keychain -> provider -> en-tête HTTP`.

## 4. Décisions

- **Anthropic** : `POST /v1/messages` en SSE, `GET /v1/models`. En-têtes `x-api-key`, `anthropic-version: 2026-10-21` (version recommandée par la doc du 2026-11-30 ; `2023-06-01` reste listée). Avec `2026-10-21`, `temperature`/`top_p`/`top_k` renvoient une 400 : jamais envoyés. Un 429 portant `enforced_spend_limit_reached` devient `quotaExceeded`.
- **Gemini** : `POST /v1beta/models/{model}:streamGenerateContent?alt=sse`, `GET /v1beta/models` (pagination, filtre `generateContent`). Clé dans `x-goog-api-key`, jamais dans l'URL. `temperature` etc. non envoyés (ignorés par les modèles récents). 429 `RESOURCE_EXHAUSTED` couvre débit et quota sans critère fiable : traité comme `rateLimited`. Identifiant de modèle validé (anti-injection de chemin).
- **SSE** : seules les lignes `data:` sont lues, chacune étant un JSON complet chez les deux fournisseurs ; `URLSession.AsyncBytes.lines` omet les lignes vides, sans conséquence ici. Un flux qui s'arrête sans `message_stop` (Anthropic) ou sans `finishReason` (Gemini) est une `malformedResponse`.
- **Secrets** : défense en profondeur. (1) `APIKey` opaque ; (2) tout message de fournisseur, d'une erreur HTTP comme du flux, est nettoyé (clé exacte, même coupée par des blancs ou des caractères de contrôle, + motifs `sk-ant-…`, `AIza…`, `sk-…`) et tronqué ; sans `error.message` décodé, aucun extrait du corps n'est repris ; (3) `HubLogger` nettoie tout message avant le puits ; (4) `OSLogSink` marque les messages `private`, à la seule exception de la ligne du test de clé (`writeModelsFailure` : statut HTTP entier et `ProviderErrorType` filtré) ; (5) corps de requête/réponse jamais journalisés. Limite : un secret de forme inconnue absent du motif ET renvoyé par un serveur ne serait nettoyé que s'il est la clé courante. (ajouté 2026-12-01 : lot 4a-1) **Motifs actuels de `SecretScrubber`** (`Core/Redaction.swift`) : `sk-ant-`, `AIza`, `sk-`, `Bearer`, GitHub (`ghp_`/`gho_`/`ghu_`/`ghs_`/`ghr_`, `github_pat_`), AWS (`AKIA`/`ASIA`), Slack (`xox[baprs]-`), Stripe (`sk_live_`/`rk_live_`), JWT, blocs PEM de clé privée, URL avec identifiants (`schéma://…@`), en-tête `Authorization: Basic`, affectations de type `.env` (`…KEY|TOKEN|SECRET|PASSWORD|PASSWD…=valeur`, nom conservé et valeur masquée ; **faux positifs assumés** : toute variable de ce type est masquée), et les valeurs exactes fournies. **Variante flux `SecretStreamScrubber`** : tampon de recouvrement (512 unités UTF-16 par défaut, plancher 128) pour un secret coupé entre deux morceaux ; au-delà de 64 Kio retenus (`maxPending`), le secret est masqué et la suite ignorée jusqu'à sa fin plutôt que divulguée. **Performance** : quantificateurs bornés ; mesures du lot 4a-1 en Debug de 0,06 à 1,0 s par ligne hostile de 1 Mio (non rejouées pour ce document) ; seuil de test 15 s par ligne. **Ce n'est pas une frontière de sécurité** : défense en profondeur contre les fuites accidentelles, jamais une garantie (détail : `ARCHITECTURE-PROJETS.md` §8, T5).
- **Trousseau** : item générique par fournisseur, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, upsert. `dataProtection` paramétrable (voir §6).
- **SwiftData** : `ModelConfiguration(..., cloudKitDatabase: .none)` explicite (`HubCoreServices.makeConfiguration`, test) : le défaut du SDK est `.automatic` (vérifié dans le `.swiftinterface` local), qui synchroniserait avec iCloud si un entitlement CloudKit était un jour ajouté. Les conversations restent sur ce Mac. `ModelActor` écrit à la main pour garder les membres publics maîtrisés. Les `@Model` ne sont **pas** `Sendable` (le compilateur le refuse) : on franchit les frontières avec des instantanés. Schéma versionné `HubSchemaV1` + plan de migration vide dès la première version (mis à jour 2026-12-01 : lot 4a-1 : le schéma courant est `HubSchemaV3` ; V1 et V2 sont des copies figées imbriquées ; le plan enchaîne V1 -> V2 -> V3 en étapes légères ; avant toute ouverture d'un magasin non prouvé au schéma courant, `StoreOpener` copie `.store`, `-wal`, `-shm` et le dossier de support dans `<store>.backups/` (3 copies gardées), restaure automatiquement en cas d'échec et ne recrée jamais une base vide en silence ; erreurs `.backupFailed`, `.migrationFailed(restored:)`, `.storeUnavailable`). Détail : `ARCHITECTURE-PROJETS.md` §7.1 et §7.6. (mis à jour 2026-12-01 : lot 4a-4 : l'écart « `makeAppState` avale l'erreur » est résolu dans le code lu : l'erreur typée `HubCoreError` est conservée et présentée par `StartupIssue` ; l'utilisateur choisit entre quitter et continuer avec une base temporaire en mémoire. Affichage non vérifié à l'écran.) Recherche : `localizedStandardContains` (insensible à casse et accents) sur titres et messages.
- **Erreurs typées** : `throws(AIError)` sur les méthodes ponctuelles ; les flux restent `any Error` (limite d'API) mais ne lèvent que des `AIError` (normalisation dans `ProviderSupport.makeStream`).
- **Textes** : `Localizable.xcstrings` dans HubCore et dans l'app (fr source, en traduit). Noms de marque des fournisseurs non localisés. Les textes de `AIError.technicalDetail` sont réservés aux journaux.
- **Projet** : XcodeGen (`project.yml`) pour un projet reproductible et relisible ; `Hub.xcodeproj` est régénérable (`xcodegen generate`).

### Exceptions à la règle « logique dans HubCore »

1. `AppSection` (4 sections de navigation) vit dans l'app : pure structure d'affichage.
2. `HubApp.makeAppState()` (ex-`makeServices`) : repli en base mémoire si la base disque est inaccessible, puis `fatalError` si même la mémoire échoue. Choix de composition ; (mis à jour 2026-12-01 : lot 4a-4) le repli est désormais signalé à l'utilisateur par `StartupIssue` (plus de repli silencieux).
3. Les entités SwiftData sont publiques pour permettre `@Query` (lecture du cache par les vues). Écritures uniquement via `ChatService`/`ConversationStore`.

### Interface (lot 1)

- **Fenêtre** : `Window("Luina Harness")` unique, `.defaultSize(1280x800)`, `.frame(minWidth: 900, minHeight: 600)`. Le cadre est restauré par SwiftUI (clé `NSWindow Frame main`, vérifié). Section, inspecteur et barre latérale sont persistés dans `UserDefaults` ; la conversation ouverte aussi (retour à la plus récente si elle a disparu).
- **Structure** : `NavigationSplitView` à 2 colonnes (barre latérale / détail). Le Chat y place un `HSplitView` (liste 260/300/360 | conversation min 440) ; les 3 autres sections occupent le détail seul. Écart avec la SPEC (3 colonnes natives) : une 3e colonne laisserait une colonne vide pour les sections « bientôt ».
- **Inspecteur** : `.inspector` à partir de 1200 pt de large, superposition en dessous, posée sur le fil seul (elle s'arrête au-dessus de la saisie : Envoyer reste accessible) ; Échap la ferme depuis n'importe quel élément de la section Chat (`onExitCommand` sur `ChatSectionView`) (la SPEC disait 1100 pt, incompatible avec ses propres largeurs minimales : 200+260+440+280 = 1180).
- **Titre / en-tête** : titre et sous-titre natifs de la fenêtre (`navigationTitle`/`navigationSubtitle`), sélecteur de modèle et bascule d'inspecteur dans la barre d'outils (verre natif).
- **Sélecteur de modèle** : popover groupé par fournisseur (et non `Menu`) pour pouvoir l'ouvrir par ⇧⌘M et depuis le bandeau « Changer de modèle » (relance ensuite la requête). Un `Menu` SwiftUI ne s'ouvre pas par programme.
- **Saisie** : `TextField(axis: .vertical)` 1 à 6 lignes, ↩ envoie, ⇧↩ / ⌥↩ nouvelle ligne à la position du curseur (`TextField(selection:)` + `ComposerEditing`) ; seule surface `glassEffect` ; fond opaque sous Reduce Transparency. Envoyer/Arrêter = remplissage plein.
- **Fil** : `ScrollView` + `LazyVStack`, `defaultScrollAnchor(.bottom, for: .sizeChanges)`, bord de défilement doux. Texte brut + curseur fixe pendant le streaming, Markdown en ligne une fois terminé. **Liens** (`SafeMarkdown`) : le texte vient du modèle, donc seul `https` avec hôte non vide reste cliquable ; `file`, `http`, `javascript`, schémas privés, etc. perdent le lien et leur destination est écrite en clair après le libellé ; pour un lien `https` dont le libellé diffère de l'URL, l'hôte est affiché (« libellé (hôte) »). Libellé VoiceOver du message en cours de flux : stable (« modèle, réponse en cours »), texte complet à la fin.
- **Confirmations** : feuille modale `ConfirmSheet` plutôt que `.alert` : sur macOS `.alert` rend « Supprimer » bouton par défaut (observé : ↩ supprimait). Avec la feuille : ↩ et Échap = Annuler.
- **Accessibilité** : lignes de liste sans trait « bouton » (sinon l'activation VoiceOver n'atteint pas la ligne sélectionnable : observé, `AXPress` sans effet) ; annonces ponctuelles via `AccessibilityNotification.Announcement` ; identifiants `accessibilityIdentifier` stables.
- **Menus** : Fichier (Nouvelle conversation ⌘N), Édition (Rechercher ⌘F), Présentation (⌘1 à ⌘4 cochés, inspecteur ⌥⌘I, barre latérale ⌃⌘S système), Conversation (Arrêter ⌘., Réessayer ⌘R, Changer de modèle ⇧⌘M, précédente/suivante ⌥⌘↑/↓, Supprimer ⌘⌫). Éléments hors contexte grisés. (mis à jour 2026-12-01 : lot 4a-4, lu dans `HubCommands.swift` et `HubShortcuts.swift`) Fichier gagne « Cloner un dépôt… » ⇧⌘O, « Ajouter un dossier existant… » ⌘O et « Annuler le clonage » (sans raccourci) ; Présentation gagne ⌥⌘L (réduire/développer la liste, libellé contextuel) ; Conversation gagne « Rattacher à un projet… » / « Détacher du projet » (sans raccourci) ; nouveau menu **Projet** : « Nouvelle conversation dans le projet » ⇧⌘N, « Renommer le projet… », « Afficher dans le Finder », « Relocaliser… », « Retirer le projet… » (sans raccourci : ⌘⌫ est déjà « Supprimer la conversation »).

### Interface : section Projets et Réglages > GitHub (ajouté 2026-12-01 : lot 4a-4)

Sources : `Hub/Views/ProjectsSectionView.swift`, `ProjectDetailView.swift`, `ProjectSheets.swift`, `GitHubSettingsView.swift`, `Hub/Models/ProjectsModel.swift`, `Hub/Support/ProjectPresentation.swift`, `design/ADDENDUM-projets.md`. Comportements décrits d'après le code lu ; **aucun n'a été vérifié à l'écran** pour ce document.

- **Section Projets** : 4e section de la barre latérale (⌘4, `AppSection.projects`, disponible ; Mails et Notes restent « bientôt »). Liste de projets, détail, feuilles (clonage, ajout d'un dossier, retrait, relocalisation, rattachement d'une conversation), cartes d'erreur de clonage (`CloneProblemMessages`, textes en fonctions pures, 7 causes du contrat + précondition « Outils en ligne de commande » + états du service d'assistance), progression en 4 étapes, quitter pendant un clonage (confirmation).
- **Aucun accès au contenu des dépôts par l'app** : l'app ne reçoit du panneau système (`NSOpenPanel`) qu'un chemin et le transmet au service d'assistance ; état du dossier, dépôt d'origine et identité sont calculés par le service (D9, `ARCHITECTURE-PROJETS.md`).
- **Service d'assistance dans cette version** : la version Release n'embarque pas de service (`UnavailableProjectHelper`, état `notInstalled`) ; la carte « Le service d'assistance n'est pas disponible dans cette version » remplace cloner et ajouter un dossier. Le parcours complet n'existe qu'en Debug, sur `DemoProjectHelper` (§8). Le clonage réel (lot 4a-3) n'est pas livré.
- **Réglages > GitHub** : onglet à côté de « Comptes IA » ; jeton enregistré au Trousseau par `GitHubAccount`, seuls les 4 derniers caractères sont connus de l'interface ; avertissement si un jeton classique porte une portée d'écriture (un jeton à granularité fine ne renvoie pas ses portées : détection impossible par cette requête).
- **Base locale inaccessible** : présentation de `StartupIssue` (forme exacte non vérifiée ; voir §4, SwiftData).

## 5. Concurrence (Swift 6, `SWIFT_STRICT_CONCURRENCY=complete`)

- Acteurs : `ProviderRegistry`, `CredentialsService`, `ConversationStore`, `ChatService`, `InMemoryCredentialStore`.
- Types valeur `Sendable` partout ailleurs ; fournisseurs = `struct` `Sendable` ; `MockProvider` = classe finale `Sendable` avec `Mutex` (`Synchronization`).
- Aucun `@unchecked Sendable`, aucun `nonisolated(unsafe)`.
- Le build du package et de l'app n'émet aucun avertissement de concurrence (§ rapport de livraison).

## 6. Sandbox, entitlements, Mac App Store

Entitlements déclarés (`Hub/Hub.entitlements`, lu le 2026-12-01) : **exactement trois** : `app-sandbox`, `network.client`, `files.user-selected.read-only` (mis à jour 2026-12-01 : lot 4a-4 ; la troisième clé est justifiée par le spike S2 : nécessaire et suffisant pour que `NSOpenPanel` s'affiche). Mesure historique, antérieure au lot 4a-4 : le 2026-11-30, sur le binaire **Release** signé **ad hoc** (`CODE_SIGN_IDENTITY: "-"`, pas d'identité d'équipe), `codesign -d --entitlements -` ne listait que `app-sandbox` et `network.client` (ni `get-task-allow`, ni `temporary-exception`) ; `codesign -dvv` : `flags=0x10002(adhoc,runtime)` (Hardened Runtime actif), `TeamIdentifier=not set`. **Non revérifié sur un binaire Release depuis l'ajout de la troisième clé** (le script `scripts/check-release-binary.sh` l'exige désormais, voir ci-dessous, mais n'a pas été exécuté pour cette mise à jour). Le build Debug, lui, porte `get-task-allow` (attendu). Non vérifié : une signature Developer ID / Mac App Store, la notarisation. Contrôle reproductible : `scripts/check-release-binary.sh [Hub.app]`.

| Clé | Justification |
|---|---|
| `com.apple.security.app-sandbox` | Requis pour le Mac App Store ; actif dès maintenant |
| `com.apple.security.network.client` | Appels sortants HTTPS vers les API des fournisseurs d'IA (Anthropic, Gemini, OpenAI) et vers GitHub (test du jeton) |
| `com.apple.security.files.user-selected.read-only` | (ajouté 2026-12-01 : lot 4a-4) Sélecteur de dossier système pour « Cloner un dépôt… », « Ajouter un dossier existant… » et « Relocaliser… ». Lecture seule : l'app ne lit pas le dossier choisi, elle n'en transmet que le chemin (pas de signets) |

Ces trois entitlements sont les seuls. Rien d'autre : pas de `files.user-selected.read-write`, pas de `keychain-access-groups`, pas d'exception Hardened Runtime. (La mention antérieure « pas de `files.user-selected.*` » est remplacée.) `ENABLE_HARDENED_RUNTIME=YES`. `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO` en Release pour qu'Xcode n'ajoute pas `get-task-allow` (incompatible avec la notarisation).

Compatibilité Mac App Store : la base SwiftData et le Trousseau fonctionnent sous sandbox (observé : `default.store` créé dans le conteneur ; test Trousseau réussi dans l'hôte sandboxé). Le trousseau « data protection » (`kSecUseDataProtectionKeychain`), recommandé pour le MAS, exige une app signée avec une identité d'équipe : sur un binaire non signé il échoue en `-34018` (observé). `HubCoreServices.live(keychainDataProtection:)` vaut `false` par défaut ; à passer à `true` une fois signé avec une équipe, après test.

Lot 4 : (mis à jour 2026-12-01) la décision D9 de `ARCHITECTURE-PROJETS.md` remplace l'hypothèse initiale (`files.user-selected.read-write` et signets) : le contenu des projets est lu par un service d'assistance non sandboxé, jamais par l'app ; pas de signets. Ce service (`HubHelper.xpc`, cible XPC séparée distribuée hors MAS) **n'existe pas encore** dans le dépôt (lot 4a-3 bloqué). Voir `ARCHITECTURE-PROJETS.md` §3 et §10.

Mode démo et Release : `DemoScenario`, `HubCoreServices.demo()` (HubCore) et `DemoLaunch` (app) sont sous `#if DEBUG` ; Xcode compile le package en Release sans `DEBUG`. Observé : `strings` sur le binaire Release ne contient ni `HubDemo`, ni `sk-demo`, ni `sk-ant-demo`, ni `AIzaDemo`, ni les identifiants `demo-*`. `scripts/check-release-binary.sh` échoue sinon (contre-épreuve : sur le build Debug il échoue bien). (mis à jour 2026-12-01 : lot 4a-4, script relu : il cherche aussi `DemoProjectHelper`, `DemoGitHubTransport`, `DemoLaunch`, `seedProjects`, `simulateServiceDown` dans les chaînes, et `MockProjectHelper` / `DemoProjectHelper` / `DemoGitHubTransport` dans la table des symboles (`nm`) ; il exige les trois entitlements exacts. Détail : `ARCHITECTURE-PROJETS.md` §10.3 ; non exécuté pour cette mise à jour.) Conséquence : les tests (Debug) utilisent `demo()` ; `swift test -c release` et un test Xcode en Release ne compilent plus.

## 7. Points ouverts

- Aucun appel réel aux API Anthropic/Gemini n'a été fait (pas de clé) : formats vérifiés contre la documentation et testés avec transport scripté. `alt=sse` de Gemini et les messages d'erreur réels (surtout clé invalide Gemini) sont à valider avec une vraie clé.
- Gemini documente désormais aussi une API « interactions » ; le lot utilise `generateContent`/`streamGenerateContent` comme demandé.
- Pas de nouvelle tentative automatique (backoff) : `rateLimited(retryAfter:)` expose le délai, la politique de retry reste à décider.
- Le texte partiel d'une réponse n'est persisté qu'à la fin, à l'annulation ou à l'erreur ; un arrêt brutal le perd (le message devient `failed` au lancement via `recoverInterruptedMessages()`, branché dans `ChatModel.start()` ; l'app affiche alors « Connexion interrompue » + Réessayer).
- Liste des modèles Anthropic : paginée (`has_more` / `after_id`, borne de 20 pages), testée avec transport scripté ; non validée contre l'API réelle.
- Listes de secours de modèles (identifiants Anthropic et Gemini) saisies de mémoire : à valider ; elles ne servent que si l'API ne répond pas.
- « Continuer » après un arrêt (SPEC 5, « à confirmer ») : non implémenté ; Réessayer régénère la réponse.
- Pas d'annulation (Undo) de la suppression de conversation (décision SPEC 1.7). Pas de renommage.
- Clés : « Non testée » ajouté aux états de carte (clé enregistrée mais pas encore testée dans la session) ; la saisie est vidée après envoi, donc à retaper après un échec de test.
- Mises à jour du fil : une mise à jour d'état par jeton (pas de regroupement) ; à mesurer sur de longues réponses.
- Non vérifié à l'écran (testé seulement par tests unitaires ou lecture du code) : ⇧↩/⌥↩ au curseur dans le vrai champ, Échap fermant l'inspecteur superposé et absence de recouvrement du bouton Envoyer à 900×600 (pilotage AX de la fenêtre impossible en sécurité dans cette session).
- Non vérifié : ordre de Tab complet, VoiceOver réel, Reduce Motion / Reduce Transparency / Increase Contrast, recentrage hors écran, contrastes mesurés, 500 conversations.
- `anthropic-version` en dur par défaut ; `max_tokens` par défaut 16 000 ; aucun réglage utilisateur encore.
- Identifiant de bundle (`com.bricecourault.luinaharness`) : définitif (choisi par l'utilisateur) ; service Trousseau (`com.bricecourault.luinaharness.api-keys`) ; futur helper : `com.bricecourault.luinaharness.helper`. Le nom « Hub » reste provisoire. Le passage de l'ancien identifiant provisoire a orpheliné les clés d'API enregistrées sous l'ancien service Trousseau (à ressaisir) et changé le conteneur sandbox ; aucune migration.
- Pas de signature d'équipe, de notarisation ni de DMG (hors périmètre ; skill `developer-macos-delivery` pour la suite).
- (ajouté 2026-12-01 : lot 4a-4) **Projets et agents, état réel** : le service d'assistance (`HubHelper.xpc`, lot 4a-3) n'existe pas ; en Release la section Projets affiche « service non disponible ». Le clonage réel, l'ajout réel d'un dossier et tout lancement d'agent (lot 4b) ne sont pas livrés ; seul le mode démo Debug (§8) les simule. Modèle de processus retenu : B (app sandboxée + service XPC non sandboxé) ; **sa notarisation Developer ID n'est pas validée** (aucun certificat Developer ID sur la machine de spike) ; repli : A (app non sandboxée). Voir `ARCHITECTURE-PROJETS.md` §3.3, §3.4, §17.
- (ajouté 2026-12-01) **Trousseau (F-11)** : `HubCoreServices.live(keychainDataProtection:)` vaut toujours `false` par défaut (lu dans le code) : les clés d'API et le jeton GitHub sont dans le trousseau « fichier ». Le spike S3 a montré qu'un item de ce trousseau est lisible sans invite par un processus tiers du même utilisateur (item de spike, pas le trousseau réel de l'app : non vérifié sur celui-ci). Décision : protection par le trousseau « data protection » (profil de provisionnement, donc certificat/profil à créer par l'utilisateur) **avant le lot 4b-2**. Voir `SECURITE-REVUE-PROJETS.md` §3 et §6.
- (ajouté 2026-12-01) **Écarts connus du lot 4a-4, à corriger** : (1) le jeton GitHub enregistré est envoyé à chaque clonage (`access: hasGitHubAccount ? .storedToken : .anonymous` dans `ProjectsModel.begin`) au lieu d'être essayé seulement après un échec « introuvable ou privé » ; (2) ⇧⌘N (« Nouvelle conversation dans le projet ») réutilise la conversation vide existante puis la rattache : une conversation vide déjà rattachée à un autre projet serait déplacée sans avertissement (`ProjectStore.attach` réaffecte). Détail et décisions : `SECURITE-REVUE-PROJETS.md` §6.
- Outils : Context7 et les outils xc-mcp n'étaient pas exposés à l'agent ; docs lues par `curl` sur les sites officiels, builds et tests par `xcodebuild`/`swift test`.

## 8. Mode démonstration et vérification (Debug uniquement)

Builds Debug seulement (`#if DEBUG`, `Support/DemoLaunch.swift`) : `"Luina Harness.app/Contents/MacOS/Luina Harness" -HubDemo` (ou `open -n "Luina Harness.app" --args -HubDemo`) remplace les fournisseurs par `MockProvider`, la base et le trousseau par des versions mémoire (aucun appel réseau, aucun secret réel). Options : `-HubDemoKeys` (clés factices), `-HubDemoSeed` (clés + 3 conversations), `-HubDemoSlowLoad` (liste chargée après 1,5 s : squelettes), `-HubDemoFast` (réponses sans pause), `-HubDemoKeepState`.

- Message contenant `/reseau` (coupure en plein flux), `/quota`, `/limite`, `/cle` (clé refusée), `/serveur`, `/lent` (premier jeton après 6 s), `/long` (réponse longue) : déclenche l'état correspondant.
- Clé de test contenant `invalide` (refusée), `reseau` (hors ligne), `lent` (dépasse 10 s), `limite` (valide mais limite atteinte) ; toute autre clé est valide.

**Projets (lot 4a-4, Debug seulement, aucun réseau)** : le helper de projets est `DemoProjectHelper` (`Hub/Support/DemoProjectHelper.swift`), une enveloppe de `MockProjectHelper` qui FAIT AVANCER le mock toute seule (le mock ne bouge que par `step()`/`runToEnd()`) : une étape toutes les 900 ms (environ 10 s pour un clonage complet), 40 ms avec `-HubDemoFast`. Arguments : `-HubDemoSeed` ajoute des projets d'exemple (`atelier-web` avec branche et conversations rattachées, `api-facturation`, `carnet-recettes` au dossier introuvable, `scripts-maison`, un projet au nom très long) ; `-HubDemoNoTools` (Outils en ligne de commande manquants), `-HubDemoServiceDown` (service injoignable), `-HubDemoIncompatible` (version de protocole incompatible), `-HubDemoUnavailable` (`UnavailableProjectHelper`, c'est-à-dire l'état de la version Release : « le service d'assistance n'est pas disponible dans cette version »).
- **Mots-clés de clonage** : contenus dans le NOM DU DÉPÔT de l'adresse saisie (ex. `https://github.com/demo/introuvable`) : `introuvable` ou `prive` (cause 1 ou 1 bis selon qu'un jeton GitHub est enregistré), `jeton` (cause 2), `reseau` (3, après quelques étapes), `destination` (4), `disque` (5), `annule` (lent : annuler donne « Clonage annulé » nettoyé), `nettoyage` (lent : l'annulation n'est PAS nettoyée, « dossier incomplet conservé »), `tardif` (lent : l'annulation arrive trop tard, le clonage aboutit), `autre` (7), `crash` (le service meurt en cours de clonage à la première tentative : « interrompu », puis « Recommencer » aboutit), `lent` (clonage lent sans issue forcée), `outils` (Git absent découvert au démarrage), `service` (service injoignable au démarrage). Sans mot-clé : le clonage réussit.
- **Dossiers** (Ajouter un dossier existant, Relocaliser) : le dossier choisi dans le panneau est enregistré à la volée avec le dépôt `mon-compte/<nom du dossier>` ; un nom contenant `pasgit` n'est pas un dépôt Git, `autre` contient un autre dépôt (`demo/autre-depot`), `refuse` est refusé comme dossier sensible.
- **Jeton GitHub factice** (Réglages > GitHub, `DemoGitHubTransport` dans HubCore, `-HubDemo` seulement ; `HubCoreServices.demo()` n'ouvre plus aucune connexion réseau) : `invalide` (refusé), `reseau` (hors ligne), `lent` (dépasse 10 s), `indisponible` (503), `ecriture` (valide avec droits d'écriture : avertissement), `revoque` (valide au premier test, refusé ensuite : état « Invalide »), `coupure` (valide au premier test, hors ligne ensuite : état « Non vérifié ») ; tout autre jeton est valide.
- Aucun de ces symboles n'existe en Release : `scripts/check-release-binary.sh` échoue si `DemoProjectHelper`, `DemoGitHubTransport`, `DemoLaunch`, `HubDemo`… figurent dans le binaire.

## 9. Addendum : OpenAI, modèles manuels, clé Anthropic

Sources : `design/ADDENDUM-modeles-openai.md` (prime sur la SPEC pour le sélecteur et les Réglages). Documentation OpenAI lue le 2026-11-30 sur developers.openai.com (pages `.md`).

**OpenAIProvider** (`Providers/OpenAIProvider.swift`) : API **Responses** (`POST /v1/responses`, SSE) plutôt que Chat Completions, car la page « Migrate to the Responses API » dit que Chat Completions reste supporté mais que Responses est recommandée pour tout nouveau projet et que les modèles récents y sont décrits. `Authorization: Bearer`, `store: false`, aucun réglage de sampling, `max_output_tokens` seulement si demandé (min. 16). Événements lus : `response.output_text.delta`, `response.refusal.delta`, `response.completed`, `response.incomplete` (fin avec la raison), `response.failed`, `error`. Test de clé et liste : `GET /v1/models` (sans coût) ; tri par `created` décroissant ; modèles non conversationnels exclus par liste d'exclusion heuristique (la référence ne documente aucune capacité). Codes : 401 clé, 403 pays non supporté = `invalidRequest`, 429 débit ou `credit_balance_exhausted` / `*_spend_limit_exceeded` / `organization_usage_limit_exceeded` / type `insufficient_quota` = quota, 500/503 serveur, 404 sur l'envoi ou code `model_not_found` = `modelNotFound`.
Non confirmé par la documentation lue : forme exacte du corps d'erreur HTTP (lue de façon tolérante), code exact d'un modèle inconnu, préfixe `sk-`, comportement réel de `/v1/models`. Aucun appel réel (pas de clé).

**Erreur typée** `AIError.modelNotFound(detail)` (Anthropic : 404 / `not_found_error` ; Gemini : 404 ; OpenAI : voir ci-dessus) -> `ChatFailureKind.modelNotFound`.

**Modèles** : `ModelConfigRules` (validation pure : bordures ignorées, espace interne refusé, 200 / 60 caractères), `ModelConfigStore` (SwiftData `ModelEntryEntity` : un réglage par fournisseur + identifiant en minuscules, unique ; `ProviderListCacheEntity` : dernière liste avec sa date ; schéma V2, migration légère V1 -> V2 testée), `ModelCatalogService` (fusion fournisseur + manuels à la lecture, ordre fournisseur puis date d'ajout ; `catalog` / `cachedCatalog` (sans réseau) / `settingsCatalog` / `refresh` ; échec = dernière liste locale + date, sinon liste de secours ; CRUD `addManualModel` / `updateManualModel` / `deleteManualModel` / `setHidden`). Aucun modèle dans le Trousseau. `ChatService` marque `isRejected` sur `modelNotFound` et l'efface après un envoi réussi du même modèle ; une conversation garde toujours son `modelID`.
Fusion : si le fournisseur publie le même identifiant (insensible à la casse), une seule ligne, `isManual == false`, nom choisi et masquage conservés. Doublon vérifié contre la liste fournisseur **connue localement** (pas de réseau à l'ajout).

**Base** : `HubCoreServices.live` utilise désormais `Application Support/Luina Harness/Luina Harness.store` au lieu du `default.store` générique de SwiftData (partagé par toute app non sandboxée). L'ancien `default.store` du conteneur (vide) est abandonné sans migration.

**App** : `ModelsModel` (état des sections, feuille, suppression ; aucune règle), `ModelsSectionView`/`ModelRowView`/`TagFlow`, `ModelFormSheet`, sélecteur du Chat étendu (modèle de la conversation épinglé, étiquette « Ajouté manuellement », pied « Gérer les modèles… » / « Ajouter une clé d'API… »), bandeau « Modèle introuvable » (+ « Non traité par … », détail replié), menu Fichier > « Ajouter un modèle… » (sans raccourci). Lien « Créer une clé… » et note de facturation par descripteur (`keyHelpTitle`, `billingNote`) ; Anthropic : `https://platform.claude.com/settings/keys` (page citée par la doc « Get your Claude API key » ; `console.anthropic.com` y redirige en 301). Aucun OAuth d'abonnement, aucune lecture de jetons Claude Code.

**Exceptions à « logique dans HubCore »** : l'état transitoire de présentation (`ModelsModel.form`, `refreshing`, `focusedRow`, sections ouvertes dans UserDefaults) ; le texte composé du résumé (« 4 modèles dont… ») et le choix d'afficher l'identifiant sous un nom en double sont dans les vues.

**Listes de secours vérifiées** (docs du 2026-11-30) : Anthropic `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5` (les anciens `claude-opus-4-1` (retiré), `claude-sonnet-4-5`, `claude-haiku-4-5` sont remplacés) ; Gemini `gemini-4-carbon`, `gemini-4-neon`, `gemini-3.8-flash` (`gemini-2.5-pro` et `-flash` sont obsolètes) ; OpenAI `gpt-6.2-astra`, `gpt-6.2-sol`, `gpt-6-luna`.

**Démo** : fournisseur OpenAI factice (liste réussie une fois puis échec réseau), clé démo `sk-demo-…` dans `-HubDemoKeys/-HubDemoSeed`, tout identifiant contenant `introuvable` (ou message `/modele`) est refusé comme modèle inconnu.

## 10. Addendum : helper XPC réel, package HubHelperKit (lot 4a-3, 2026-12-02)

`HubHelper.xpc` (cible `HubHelper`, non sandboxé, aucun entitlement) est embarqué dans `Contents/XPCServices` ; toute sa logique est dans le paquet `HubHelperKit` (dépend de `HubShared` seul : ni HubCore, ni SwiftData, ni Trousseau). L'app y accède par `XPCProjectHelperClient` (HubCore, `HubCoreServices.live()`). Détails, écarts et preuves : `ARCHITECTURE-PROJETS.md` §18, `HubShared/CONTRAT.md` « Lot 4a-3 », `SECURITE-REVUE-PROJETS.md` §7. Signature : `Config/Base.xcconfig` (ad hoc par défaut) + `Config/Local.xcconfig` non versionné (équipe locale, `HUB_TEAM_ID`) ; sans équipe, le service refuse toute connexion (échec fermé). Vérifications : `scripts/check-release-binary.sh` (contre-épreuves : `scripts/test-check-release-binary.sh`), `scripts/xpc-integration-test.sh` (helper réel signé), `scripts/security-counterproofs.py` (règles de sécurité cassées une à une).

**Où se lancent les tests** (mis à jour 2026-12-02 : trousseau de signature dédié) : sur le Mac de build distant, par `scripts/remote-mac.sh`. `all` enchaîne `generate`, `swift test` des quatre paquets (`core-test`, `package-test`), tests de l'app, test d'intégration et contrôle Release ; `integration` lance le seul test d'intégration (les 8 tests de `HelperXPCIntegrationTests` sont ignorés ailleurs). `HUB_REMOTE_DIR` n'admet que `[~/]hub-<lettres, chiffres, _ ou ->` (défaut `~/hub-build`), vérifié avant toute connexion. La synchronisation exclut `.env*`, `*.p12`, `*.p8`, `*.pem`, clés, trousseaux et toute variante de `Local.xcconfig` (seul `Local.xcconfig.example` passe).

**Signature sur le Mac distant** (décision utilisateur du 2026-12-02) :

- Un trousseau dédié, `~/Library/Keychains/hub-dev-signing.keychain-db`, ne contient que l'identité « Apple Development ». Son mot de passe est enregistré sur ce Mac, dans `~/.hub-dev-signing/keychain-password` (dossier 0700, fichier 0600), hors du projet, des dossiers `~/hub-…`, des dossiers synchronisés et de git. Le trousseau login n'est plus jamais déverrouillé par les scripts (`remote-mac.sh unlock` supprimée).
- Mise en place par l'utilisateur, dans un terminal du Mac distant : `scripts/setup-signing-keychain.sh install <identite.p12>` (relançable) ; `check` (non interactif, aussi `remote-mac.sh signing-check`) ; `uninstall` pour tout défaire. L'ajout à la liste de recherche conserve les entrées existantes.
- `scripts/signing-keychain.sh` est le seul point de manipulation : prérequis (trousseau, fichier, droits et ACL, identité unique, liste de recherche), déverrouillage, signature d'essai (équipe = `HUB_TEAM_ID`), build avec `CODE_SIGN_IDENTITY=<empreinte>` et `OTHER_CODE_SIGN_FLAGS=--keychain <trousseau dédié>`, reverrouillage, le tout dans la même session (le déverrouillage ne vaut que pour la session qui le fait, observé sur macOS 27.2). Un prérequis manquant est un échec avec l'action à faire.
- Reverrouillage en cas d'échec et d'interruption : les commandes signantes de `remote-mac.sh` passent par `ssh -tt`, de sorte qu'une coupure envoie `HUP` au script distant. Un `SIGKILL` ou une coupure de courant ne se rattrapent pas (verrouillage automatique : mise en veille et 30 minutes).
- Sans `Config/Local.xcconfig` (ou sans équipe) : build ad hoc, aucun trousseau. Hors SSH et sans trousseau dédié (poste de développement) : trousseaux de la session, comme auparavant.
- `remote-mac.sh run "…"` ne déverrouille rien ; pour un build signé : `run "/bin/bash scripts/signing-keychain.sh xcodebuild …"`. `run` n'utilisant pas `-tt`, une interruption locale n'arrête pas la commande distante : le trousseau est reverrouillé quand elle se termine.
- Ce que cela ne protège pas : quiconque lit le fichier du mot de passe (ce compte, y compris le code testé) peut signer avec l'identité et en extraire la clé privée. Voir `SECURITE-REVUE-PROJETS.md` §9.

**Test d'intégration** (`scripts/xpc-integration-test.sh`) :

- Prérequis, vérifiés avant tout build : **aucun Luina Harness ni HubHelper en cours** sur la machine (rien n'est tué : quitter l'app d'abord), `Config/Local.xcconfig` avec `HUB_TEAM_ID`, le trousseau dédié (en SSH). `generate` et `all` exigent aussi `xcodegen`.
- **Il écrit dans le vrai dossier du helper** de ce compte, `~/Library/Application Support/HubHelper` : `journal.jsonl` (orphelin planté, `cloneReaped`), `registry.json` (le dépôt de test y reste, entrée périmée une fois les fixtures supprimées), `run/`, `home/`. Le Reaper de démarrage du vrai service y traite aussi tout clonage laissé ouvert par une instance morte. Fixtures dans `~/hub-xpc-fixtures` (supprimées à la fin).
- Réussite exigée positivement : autant de tests XPC réussis que de `@Test` dans le fichier (lu dans le paquet de résultats), aucun ignoré ; `cloneReaped` pour le clonage planté par cette exécution ; orphelin mort avant d'avoir pu expirer seul (`sleep 600`).

**Limites connues** : deux tests « Keychain réel » de HubCore écrivent dans le trousseau par défaut (login) et échouent à distance tant qu'il est verrouillé : `core-test`, donc `all`, s'y arrêtent ; le trousseau dédié n'y change rien (`SECURITE-REVUE-PROJETS.md` §9, options non appliquées). Au 2026-12-02, ni un build signé ni le test d'intégration n'ont été exécutés à distance avec la vraie identité : la mécanique a été vérifiée avec un trousseau et une identité auto-signée jetables.
