# HubShared : contrat app <-> helper (lot 4a-2, partie 1 ; etendu au lot 4a-3, voir « Lot 4a-3 » en fin de fichier)

Paquet Swift isolé, sans dépendance (une seule ressource : le catalogue de messages de `RepositoryReferenceError`), tout `Sendable`, erreurs typées `throws(HelperError)`. Il fixe ce que l'app peut demander au helper XPC ; le helper (4a-3) l'implémente, `CloneService` (partie 2) le consomme. Le mock (`MockProjectHelper`, `#if DEBUG`) n'est jamais compilé en Release (vérifié : aucun symbole dans l'objet Release).

## Méthodes de `ProjectHelper`

| Méthode | Rôle |
|---|---|
| `handshake(app:)` | Versions de protocole (`HelperProtocolVersion`, majeure différente = `incompatibleProtocol`). |
| `gitAvailability()` | État des Outils en ligne de commande (`available` / `commandLineToolsMissing`). État seulement, aucun chemin. Précondition du clonage, pas une des 7 causes. |
| `registerProject(_:)` | Enregistre un dossier **choisi par l'utilisateur** ; le helper renvoie `ProjectID`, `FolderIdentity` (dev/ino) et le dépôt, calculés par lui. |
| `startClone` / `cancelClone` / `observeClone` | Un clonage à la fois (`busy`), annulation, flux `CloneEvent` (`progress`, `finished`). Flux terminé sans `finished` = helper mort = `interrupted`. |
| `configuration()`, `tightenConfiguration`, `requestWeakeningConfirmation(for:)`, `weakenConfiguration(_:confirmation:)` | Configuration validée côté helper (bac à sable natif, confiance de la configuration du dépôt, accès web, plafonds de concurrence et de durée). |
| `startAgent(_:)` | Point d'extension 4b : signature seulement ; exige un `ConsentProof`. Aucune logique d'agent ici. |

Types : `ProjectID`, `CloneID`, `AgentRunID`, `RepositoryReference` (version complète et UNIQUE depuis 4a-2 partie 2 : `parse`, refus des identifiants intégrés, https GitHub seul ; HubCore en dépend et n'en garde aucune copie), `RepositoryKey`, `ProjectLocation`, `FolderName`, `CloneRequest`, `CloneProgress`, `CloneFailureKind` (7 causes), `CloneOutcome`, `ClonedRepository`, `ConsentProof`, `ConsentPolicy`, `ConfirmationToken`, `GitHubCredential`, `HelperConfiguration`, `HelperError`, `AgentRunState`, `AgentFailureKind`. Machine : `CloneStateMachine` (idle, préparation, en cours, annulation, terminé, échoué(cause), annulé(nettoyé), interrompu).

## Invariants de sécurité

1. **F-07, pas d'exécution libre.** Aucune méthode ni aucun type de requête n'a de chemin d'exécutable, d'argument ni d'environnement. Le helper construit seul `git`/`claude`, leurs arguments et leur environnement. Aucun « utiliser quand même cet exécutable ».
2. **Registre côté helper** (jamais cru sans contrôle, F-30 : chemin rouvert, identité `st_dev`/`st_ino` comparée, origine relue ; `registerProject` répond `folderUnavailable` si `.git/config` n'est pas un fichier régulier sain, F-31 ; `FolderName` refuse noms cachés, `.app`, marques combinantes/formatage/bidi, F-33/F-34). Les lancements désignent un `ProjectID` ; jamais de chemin libre. `registerProject` n'est émis qu'après un choix de dossier (panneau système). Le dossier cloné est enregistré par le helper lui-même, parent choisi par l'utilisateur.
3. **F-07, réglages affaiblissants hors lancement.** `AgentLaunchRequest` = projet + consigne + preuve, rien d'autre. Affaiblir exige un `ConfirmationToken` émis par le helper, lié au changement exact, à usage unique, **valable 60 s** (table de 4 jetons au plus). La demande est **bornée** (F-32) : un dialogue à la fois, 5 s minimum entre deux dialogues, verrou de 15 min après 3 refus consécutifs ; au-delà, `requestWeakeningConfirmation` répond `limitReached` **sans afficher de dialogue**. Un affaiblissement confirmé ne vaut que pour la vie de l'instance du helper (non persisté, F-30) : la configuration redémarre au défaut ou au dernier resserrement. `tightenConfiguration` refuse tout affaiblissement (`confirmationRequired`). Défauts de l'architecture (bac à sable natif, configuration utilisateur seule, web désactivé, **3 exécutions simultanées**, 2 h) ; bornes (1 à 3 exécutions, 60 s à 8 h) revérifiées par le helper. `RepositoryConfigTrust` ne compte que les niveaux livrables en v1 : `isolated` (mode isolé, plus restrictif, défaut POUR UN DÉPÔT TIERS) et `notLoaded` (configuration utilisateur seule, défaut pour un dépôt de l'utilisateur). Le niveau « Confiance au dépôt » (F-04) N'EXISTE PAS dans ce type : aucun appel ne peut l'activer. Passer de `isolated` à `notLoaded` est un affaiblissement (jeton de confirmation exigé). Côté HubCore, `ConfigTrustLevel.repository` n'est conservé que pour la compatibilité du schéma SwiftData V3 : jamais activable, jamais transmis au helper, jamais valide à l'observation.
4. **F-01, consentement par projet.** `ConsentProof` (version, SHA-256 du texte, `FolderIdentity`, `RepositoryKey`) accompagne chaque lancement ; `ConsentPolicy.rejection` la compare à la version/au hachage en vigueur chez le helper et au projet enregistré. Refus typé : `consentInvalid(malformed | outdatedTextVersion | textHashMismatch | folderMismatch | repositoryMismatch)`.
5. **Erreurs sûres.** Les valeurs associées sont des entiers, booléens ou énumérations ; jamais de texte git, de chemin ni de secret. `code` stable pour le journal.
6. **Jeton GitHub.** `GitHubCredential` : octets, masqué (`description`, `debugDescription`, `Mirror`), `zeroize()` (stockage unique, `memset_s`), ni `Codable` ni `Equatable`. `withBytes` est `public` (HubCore et l'adaptateur XPC sont d'autres paquets : `package` ne suffit pas) mais réservé à ces consommateurs ; `last4` est le seul extrait affichable. L'appelant (`CloneService`) efface le jeton dès le retour de `startClone` : l'adaptateur DOIT avoir copié ou transmis les octets avant de rendre la main. `CloneRequest` n'est pas `Codable` ; le journal utilise `CloneRequestSummary` (sans jeton ni chemin). Le transport XPC doit envoyer le jeton comme argument `Data` séparé.
7. **Un clonage à la fois ; issue unique.** Seconde demande : `busy`, aucune tâche créée. Un état terminal absorbe toute entrée (annulation tardive : terminé OU annulé). `cleaned` n'est vrai que si le helper confirme la suppression du dossier partiel.

## Ce que le helper doit refuser

Version de protocole incompatible ; client non conforme à l'exigence de signature (`unauthorizedClient`, 4a-3) ; second clonage ; `registerProject` d'un dossier qui échoue `PathPolicy` ; lancement sans projet enregistré, avec preuve invalide ou au-delà du plafond ; changement de configuration hors bornes ; affaiblissement sans jeton valide, jeton rejoué ou lié à un autre changement ; toute entrée hors forme (`RepositoryReference`, `FolderName`, `ProjectLocation`, `AgentPrompt` ≤ 64 Kio).

## Correspondance F-01 / F-07 et tests

F-07.1 : test par réflexion (champs, mots interdits, `[String]`, `[String: String]`, `URL`) + lecture du source de `ProjectHelper.swift` (types des paramètres en liste blanche, nombre de méthodes figé à 11). Limites : la réflexion ne voit que les types échantillonnés et les noms ; un `String` baptisé `folderName` pouvant contenir un chemin n'est arrêté que par la validation de `FolderName` et par le helper ; la lecture du source est textuelle (une signature sur plusieurs lignes l'échapperait : le comptage de méthodes le signale). F-07.3 : tests de jeton (forgé, lié, rejoué). F-01 : tests des 5 refus. Secrets : tests `describing`/`reflecting`/`dump`/`Mirror`, non-`Encodable`, corpus git factice.

## Non tranché

- Preuve qu'un dossier vient d'un choix utilisateur : le contrat ne peut que l'exiger (le helper ne distingue pas un appel légitime d'une app compromise ; piste : confirmation native côté helper).
- ~~Péremption des `ConfirmationToken`~~ : tranchée (60 s, F-32). Reste : la façon dont le helper **émet** le consentement par projet (F-29, avant 4b-2).
- Transport XPC du jeton (argument `Data` séparé) et sérialisation de `CloneRequest` : 4a-3.
- Plafond de concurrence global (3) vs par projet ; le mock compte les lancements sans les terminer (pas de logique 4b).
- Interface `stopAgent`, `observeAgent`, `recoverRuns` et `detectCLI` : 4b (signatures non figées ici ; le §12 de l'architecture les place dans HubCore, le brief dans HubShared).
- Provenance du dépôt (`isThirdParty`, architecture §7.2, marquée [HYPOTHÈSE] ; E12, P-A8) : non ajoutée au contrat. `HelperConfiguration.repositoryConfigTrust` est un réglage global ; le passage automatique en mode isolé pour un dépôt tiers exige une provenance par projet, à définir avec la réponse de `registerProject` (4a-3/4b-2).
- Signal de nettoyage après arrêt brutal de l'app : le contrat n'a pas de méthode dédiée. `CloneService.recoverInterruptedClones` utilise `cancelClone(CloneID)` avec l'identifiant retrouvé dans `.hub-partial-<cloneID>` (jamais un chemin). Le helper doit répondre `unknownClone` s'il n'a plus aucun enregistrement et, pour un clonage d'une instance précédente, nettoyer SELON SON JOURNAL ET SES PROPRES CONTRÔLES ; sinon ajouter une méthode explicite (modifierait le nombre de méthodes figé à 11).
- ~~Flux demandé après la fin d'un clonage~~ : tranché. Comme le helper réel (voir « Transport XPC »), le mock rejoue à un observateur tardif la confirmation de nettoyage éventuelle puis l'issue, sans la progression ; après un arrêt brutal, aucune issue n'est inventée (flux vide, lu comme « helper mort »). `CloneService` appelle toujours `observeClone` tout de suite après `startClone`.

## Lot 4a-3 : ecarts au contrat gele, idempotence, transport (2026-12-02)

Le helper reel (`HubHelper.xpc`, package `HubHelperKit`) et l'adaptateur XPC (`XPCProjectHelperClient`, HubCore) implementent les 11 methodes
SANS en ajouter ni en retirer (le nombre de methodes reste fige a 11, test inchange). Ecarts assumes :

1. **Extension minimale, retro-compatible : `CloneEvent.cleanup(CloneCleanup)` (protocole 1.0 -> 1.1, meme majeure).** Avant : seule
   `cancelled(cleaned:)` disait si le dossier partiel avait ete supprime ; les causes `network`, `insufficientSpace`, `other`... affichaient
   « supprime » sans confirmation (E18). Desormais le helper emet `.cleanup(.confirmed | .notConfirmed)` JUSTE AVANT `.finished(.failed(...))`,
   `confirmed` seulement s'il a verifie la disparition du dossier partiel. `CloneStateMachine.failureCleanup` le memorise ; `CloneResult.failed`
   le porte (`failed(kind, cleanup:)`) ; **absence d'evenement (helper 1.0, flux perdu) = `notConfirmed`** : l'interface n'ecrit « supprime »
   qu'avec `confirmed`. Un helper 1.0 reste compatible (meme majeure). `CloneOutcome` et `CloneFailureKind` sont inchanges.
2. **`registerProject` est IDEMPOTENT par identite de dossier** (`st_dev`/`st_ino`) : meme dossier => meme `ProjectID`, meme `FolderIdentity`,
   aucune seconde entree (le registre ne grossit pas a chaque verification). Un dossier deplace garde son identifiant (chemin mis a jour) ;
   un autre dossier au meme chemin recoit un autre identifiant. Un dossier sans depot GitHub lisible (pas de `.git`, origine hors GitHub,
   identifiants integres) est INSPECTE mais pas stocke : `repository == nil`. Le helper ne lance jamais `git` dans ce dossier (lecture de
   `.git/config` comme un fichier). **Decision (d)** : `ProjectFolderService` garde `registerProject` pour l'inspection (aucune 12e methode) ;
   teste contre le vrai helper (`HelperXPCIntegrationTests.registerIsIdempotent`) et dans HubHelperKit (`RegistryTests`).
3. **Relance du service** : le contrat n'a pas de methode de relance. `XPCProjectHelperClient.reconnect()` (protocole HubCore `ReconnectableHelper`)
   ferme la connexion ; l'appel suivant en ouvre une neuve et launchd relance une instance si elle est morte (verifie : `kill -9` du service
   puis appel sur la meme connexion). Une instance vivante mais bloquee ne peut pas etre tuee depuis l'app sandboxee : il faudrait une methode
   `shutdown` (hors des 11, a decider). Le bouton existant « Reessayer la connexion » fait exactement cela ; pas de bouton « Relancer le service » distinct.
4. **« Recommencer » apres interruption** : `CloneStartRequest.restarting` (HubCore, hors contrat HubShared) reprend la ligne `interrupted`
   (`ProjectStore.resumeClone`) au lieu de la supprimer d'abord ; si la relance ne demarre pas, elle redevient `interrupted`.
5. **Provenance du depot (`isThirdParty`)** : toujours NON ajoutee au contrat (4b) ; `startAgent` valide projet et consentement puis repond `unavailable`.

### Transport XPC (`XPCWire.swift`)

Un seul appel `@objc` : `perform(_ request: Data, credential: Data?, reply:)` ; la requete est un `WireRequest` JSON (version de protocole +
`WireCall` = exactement les 11 methodes). Le jeton GitHub est l'argument `credential` SEPARE (jamais dans le JSON ; le helper l'ecrit dans le tube
de l'askpass AVANT de repondre, l'app efface le sien des le retour). Messages <= 256 Kio dans les deux sens, decodage strict, majeure de version
verifiee a CHAQUE appel. Les evenements de clonage sont pousses vers l'app par `HubHelperEventSink.deliver` (objet exporte par l'app) ; `observeClone`
rejoue l'issue d'un clonage deja termine (jamais un flux vide pris pour un helper mort). Exigence de signature des deux cotes :
`NSXPCConnection.setCodeSigningRequirement` avant `resume()`, `identifier "<id>" and anchor apple generic and certificate leaf[subject.OU] = "<TEAM>"`,
equipe lue dans l'Info.plist (`HubTeamIdentifier` <- `HUB_TEAM_ID` du xcconfig) ET egale a l'equipe de la signature du processus ; sans equipe, echec ferme.
