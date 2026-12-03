import Foundation
import HubCore
import HubShared

// Presentation des projets : TEXTES et libelles d'accessibilite, sous forme de fonctions pures (testables).
// Aucune regle metier ici : les causes (`CloneFailureKind`, `ProjectError`, ...) sont decidees par HubCore / le helper ;
// ce fichier ne fait que les mettre en mots (addendum projets §6 et §8.1). Jamais de texte git brut, de chemin complet ni de jeton.

// MARK: - Problemes de clonage (CloneFailureCard)

/// Ce qui remplace la carte de progression : une des 7 causes du contrat, ou un cas hors des 7 (outils manquants, service, jeton).
enum CloneProblem: Equatable {
    /// `cleanup` : le service d'assistance a-t-il CONFIRME la suppression du dossier partiel ? Sans confirmation, jamais « supprime ».
    case failed(CloneFailureKind, cleanup: CloneCleanup = .notConfirmed)
    /// Flux termine sans issue alors que l'app tourne : le service d'assistance a ete perdu (ecran 43, cas A).
    case interruptedByServiceLoss
    /// Arret brutal de l'app pendant un clonage, constate au relancement (ecran 26, « Clonage interrompu »).
    case interruptedByRestart
    case toolsMissing
    case serviceUnavailable(ProjectServiceStatus)
    case tokenUnavailable
    /// Clone, mais l'enregistrement local a echoue : rien n'est supprime.
    case unregistered
}

extension CloneProblem {
    /// La cause TYPEE tient-elle a l'acces GitHub (depot introuvable ou prive, jeton refuse, requis ou illisible) ? Les causes sont
    /// celles du service et de HubCore ; aucun texte n'est analyse. `switch` exhaustifs : une cause nouvelle doit etre classee ici.
    var concernsGitHubAccess: Bool {
        switch self {
        case .failed(let kind, _):
            switch kind {
            case .notFoundOrPrivate, .tokenRejected: true
            case .network, .destinationExists, .insufficientSpace, .cancelled, .other: false
            }
        case .tokenUnavailable: true
        case .interruptedByServiceLoss, .interruptedByRestart, .toolsMissing, .serviceUnavailable, .unregistered: false
        }
    }
}

/// Redirection vers Reglages > GitHub apres un echec de clonage (addendum projets §6.4) : navigation seulement.
enum GitHubSettingsRedirect: Equatable {
    /// Aucun jeton enregistre : la saisie est ouverte.
    case addToken
    /// La carte GitHub est montree telle quelle : rien n'est force ni supprime.
    case reviewToken

    /// `nil` : la cause ne tient pas a l'acces GitHub, on ne redirige pas.
    init?(problem: CloneProblem, hasStoredToken: Bool) {
        guard problem.concernsGitHubAccess else { return nil }
        if case .failed(.notFoundOrPrivate, _) = problem, !hasStoredToken { self = .addToken } else { self = .reviewToken }
    }

    /// Ajoute a l'annonce VoiceOver de l'echec.
    var spokenNotice: String {
        switch self {
        // Le champ n'est pas focalise : l'annonce dit le geste a faire.
        case .addToken: String(localized: "Ouverture de Réglages > GitHub pour ajouter un jeton. Activez le champ du jeton pour le saisir.")
        case .reviewToken: String(localized: "Ouverture de Réglages > GitHub pour vérifier le jeton.")
        }
    }
}

/// Valeurs interpolees dans les messages. `repository` = « proprietaire/depot » ; `folderName` = nom du dossier du depot ;
/// `parentLabel` = dossier parent ABREGE (« ~/Developer »), jamais le chemin complet.
struct CloneProblemContext: Equatable {
    var repository: String
    var folderName: String
    var parentLabel: String
    var hasAccount: Bool
    /// Carte d'un projet : elle n'a ni « Modifier l'adresse… », ni « Modifier la destination… », ni « Choisir un autre dossier… » ;
    /// son texte ne les demande donc pas.
    var onProjectCard = false
}

struct CloneProblemContent: Equatable {
    enum Tone: Equatable { case error, information, warning }
    enum Action: Hashable {
        case editAddress, openGitHubSettings, retry, editDestination, chooseOtherFolder, restart, revealInFinder
        case removeFromList, close, recheckService, copyDiagnostic, recheckTools, copyCommand, openTerminal, quitApp
    }

    let title: String
    let message: String
    let tone: Tone
    /// Action principale : celle qui corrige la cause (teintee).
    let primary: Action?
    let secondary: [Action]

    /// Annoncee a l'apparition (« {Titre}. {Message} »).
    var announcement: String { "\(title). \(message)" }
    var symbol: String {
        switch tone {
        case .error: "xmark.octagon"
        case .warning: "exclamationmark.triangle"
        case .information: "info.circle"
        }
    }
}

enum CloneProblemMessages {
    /// Commande affichee et copiee quand `git` manque (aucune installation n'est declenchee par Luina Harness).
    static let toolsCommand = "xcode-select --install"

    static func content(for problem: CloneProblem, context c: CloneProblemContext) -> CloneProblemContent {
        switch problem {
        case .failed(let kind, let cleanup): return failure(kind, cleanup: cleanup, context: c)
        case .interruptedByServiceLoss:
            return .init(
                title: String(localized: "Clonage interrompu : service d’assistance injoignable"),
                message: String(localized: "Luina Harness a perdu la connexion avec son service d’assistance pendant le clonage de « \(c.folderName) ». Le clonage est interrompu et rien n’a été ajouté à vos projets. Le dossier incomplet sera nettoyé au prochain démarrage du service ; Luina Harness ne le supprime pas lui-même, et ne dit « supprimé » qu’une fois le nettoyage confirmé. Vous n’avez rien à faire dessus : il commence par « .hub-partial- » dans « \(c.parentLabel) »."),
                tone: .error, primary: .recheckService, secondary: [.restart, .removeFromList, .copyDiagnostic])
        case .interruptedByRestart:
            // [ECART assume] l'addendum §6.2 dit « a ete supprime » ; le projet persiste n'a aucune confirmation de nettoyage
            // (voir ecran 43 : jamais « supprime » sans confirmation du service). Le texte est donc prudent.
            return .init(
                title: String(localized: "Clonage interrompu"),
                message: String(localized: "Luina Harness s’est arrêté pendant le clonage de « \(c.folderName) ». Le dossier incomplet est nettoyé par le service d’assistance ; il commence par « .hub-partial- » dans « \(c.parentLabel) »."),
                tone: .information, primary: .restart, secondary: [.removeFromList])
        case .toolsMissing:
            return .init(
                title: String(localized: "Les outils en ligne de commande d’Apple sont requis"),
                message: String(localized: "Pour cloner un dépôt, Luina Harness utilise Git, qui fait partie des outils en ligne de commande d’Apple. Ils ne sont pas installés sur ce Mac. Ouvrez le Terminal, tapez \(toolsCommand) et suivez les étapes d’Apple, puis revenez ici. Luina Harness n’installe rien à votre place. Ajouter un dossier existant reste possible."),
                tone: .warning, primary: .recheckTools, secondary: [.copyCommand, .openTerminal])
        case .serviceUnavailable(let status):
            return serviceContent(status)
        case .tokenUnavailable:
            return .init(
                title: String(localized: "Le jeton GitHub n’a pas pu être utilisé"),
                message: String(localized: "Le jeton GitHub n’a pas pu être lu dans le Trousseau. Vérifiez-le dans Réglages > GitHub, puis réessayez."),
                tone: .error, primary: .openGitHubSettings, secondary: [.retry, .close])
        case .unregistered:
            return .init(
                title: String(localized: "Dépôt cloné, projet non enregistré"),
                message: String(localized: "Le dépôt a été copié sur ce Mac, mais Luina Harness n’a pas pu l’enregistrer dans vos projets. Rien n’a été supprimé. Utilisez « Ajouter un dossier existant… » pour l’ajouter."),
                tone: .warning, primary: .close, secondary: [])
        }
    }

    /// Meme echec, mais le jeton enregistre depuis n'a pas servi a ce clonage : la carte ne dit rien de ses droits et propose de
    /// relancer. Les autres actions de la carte d'origine restent. `nil` : la cause ne tient pas au jeton, carte inchangee.
    static func contentAwaitingRetry(for problem: CloneProblem, context c: CloneProblemContext) -> CloneProblemContent? {
        guard problem.concernsGitHubAccess else { return nil }
        let original = content(for: problem, context: c)
        return .init(
            title: String(localized: "Jeton GitHub enregistré, pas encore essayé"),
            message: String(localized: "Le clonage de « \(c.repository) » a échoué sans avoir essayé ce jeton. Réessayez : l’adresse, la destination et le nom du projet sont conservés."),
            tone: .information, primary: .retry,
            secondary: ([original.primary].compactMap { $0 } + original.secondary).filter { $0 != .retry })
    }

    /// Les 7 causes (9 messages avec les variantes), textes de l'addendum §6.1.
    /// Phrase finale des causes qui laissent un dossier partiel (reseau, espace, autre). « supprime » n'est ecrit que si le service
    /// d'assistance l'a CONFIRME (`CloneCleanup.confirmed`) ; sinon le texte dit ce qui est vrai et ou regarder.
    static func cleanupSentence(_ cleanup: CloneCleanup, context c: CloneProblemContext) -> String {
        switch cleanup {
        case .confirmed:
            String(localized: "Le dossier incomplet a été supprimé.")
        case .notConfirmed:
            String(localized: "Le service d’assistance n’a pas confirmé la suppression du dossier incomplet ; s’il subsiste, il commence par « .hub-partial- » dans « \(c.parentLabel) ».")
        }
    }

    static func failure(_ kind: CloneFailureKind, cleanup: CloneCleanup = .notConfirmed, context c: CloneProblemContext) -> CloneProblemContent {
        switch kind {
        case .notFoundOrPrivate:
            let message = switch (c.onProjectCard, c.hasAccount) {
            case (false, true):
                String(localized: "GitHub ne trouve pas « \(c.repository) », ou votre compte GitHub n’y a pas accès. Vérifiez l’adresse et les droits du jeton sur ce dépôt.")
            case (false, false):
                String(localized: "GitHub ne trouve pas « \(c.repository) », ou ce dépôt est privé et vous n’y avez pas accès. Aucun compte GitHub n’est configuré. Vérifiez l’adresse ; pour un dépôt privé, ajoutez un compte GitHub qui y a accès.")
            case (true, true):
                String(localized: "GitHub ne trouve pas « \(c.repository) », ou votre compte GitHub n’y a pas accès. Vérifiez les droits du jeton sur ce dépôt. Si l’adresse est erronée, choisissez « Fermer », puis clonez de nouveau avec la bonne adresse.")
            case (true, false):
                String(localized: "GitHub ne trouve pas « \(c.repository) », ou ce dépôt est privé et vous n’y avez pas accès. Aucun compte GitHub n’est configuré. Pour un dépôt privé, ajoutez un compte GitHub qui y a accès. Si l’adresse est erronée, choisissez « Fermer », puis clonez de nouveau avec la bonne adresse.")
            }
            return .init(title: String(localized: "Dépôt introuvable ou inaccessible"), message: message, tone: .error,
                         primary: .editAddress, secondary: [.openGitHubSettings, .close])
        case .tokenRejected:
            return .init(
                title: String(localized: "GitHub a refusé votre jeton d’accès"),
                message: String(localized: "Il a peut-être expiré, été révoqué, ou ne donne pas accès à ce dépôt. Modifiez-le dans Réglages > GitHub, puis réessayez."),
                tone: .error, primary: .openGitHubSettings, secondary: [.retry, .close])
        case .network:
            return .init(
                title: String(localized: "Impossible de joindre GitHub"),
                message: String(localized: "Vérifiez votre connexion Internet, puis réessayez.") + " " + cleanupSentence(cleanup, context: c),
                tone: .error, primary: .retry, secondary: [.close])
        case .destinationExists:
            return .init(
                title: String(localized: "Le dossier de destination existe déjà"),
                message: c.onProjectCard
                    ? String(localized: "Le dossier « \(c.folderName) » existe déjà dans « \(c.parentLabel) » et n’est pas vide. Luina Harness ne l’écrase jamais et ne l’a pas modifié. « Fermer » retire ce projet de la liste sans toucher aux fichiers ; vous pourrez ensuite cloner le dépôt dans un autre dossier.")
                    : String(localized: "Le dossier « \(c.folderName) » existe déjà dans « \(c.parentLabel) » et n’est pas vide. Luina Harness ne l’écrase jamais et ne l’a pas modifié. Choisissez un autre nom ou un autre dossier."),
                tone: .error, primary: .editDestination, secondary: [.close])
        case .insufficientSpace:
            return .init(
                title: String(localized: "Espace disque insuffisant"),
                message: (c.onProjectCard
                    ? String(localized: "Il n’y a pas assez d’espace libre sur ce Mac pour copier ce dépôt. Libérez de l’espace, puis réessayez. Pour utiliser un autre disque, choisissez « Fermer », puis clonez de nouveau le dépôt.")
                    : String(localized: "Il n’y a pas assez d’espace libre sur ce Mac pour copier ce dépôt. Libérez de l’espace ou choisissez un autre disque, puis réessayez.")) + " " + cleanupSentence(cleanup, context: c),
                tone: .error, primary: .chooseOtherFolder, secondary: [.retry, .close])
        case .cancelled(let cleaned):
            if cleaned {
                return .init(
                    title: String(localized: "Clonage annulé"),
                    message: String(localized: "Vous avez annulé le clonage. Le dossier incomplet « \(c.folderName) » a été supprimé de ce Mac."),
                    tone: .information, primary: .restart, secondary: [.close])
            }
            return .init(
                title: String(localized: "Clonage annulé, dossier incomplet conservé"),
                message: String(localized: "Luina Harness n’a pas pu supprimer le dossier incomplet « \(c.folderName) ». Vous pouvez le placer à la corbeille depuis le Finder."),
                tone: .warning, primary: .revealInFinder, secondary: [.close])
        case .other:
            return .init(
                title: String(localized: "Le clonage a échoué"),
                message: (c.onProjectCard
                    ? String(localized: "Une erreur inattendue est survenue. Vérifiez votre connexion, puis réessayez.")
                    : String(localized: "Une erreur inattendue est survenue. Vérifiez l’adresse et votre connexion, puis réessayez.")) + " " + cleanupSentence(cleanup, context: c) + " " + String(localized: "Si cela se reproduit, les détails sont enregistrés dans les journaux de Luina Harness, sans aucun jeton."),
                tone: .error, primary: .retry, secondary: [.close])
        }
    }

    /// Etat du service d'assistance, dans le style de l'ecran 43. `available` n'a pas de carte.
    static func serviceContent(_ status: ProjectServiceStatus) -> CloneProblemContent {
        switch status {
        case .notInstalled:
            return .init(
                title: String(localized: "Le service d’assistance n’est pas disponible dans cette version"),
                message: String(localized: "Cloner un dépôt et ajouter un dossier demandent le service d’assistance de Luina Harness, qui n’est pas inclus dans cette version. Vos conversations et vos réglages ne sont pas affectés."),
                tone: .warning, primary: nil, secondary: [])
        case .unreachable:
            return .init(
                title: String(localized: "Service d’assistance injoignable"),
                message: String(localized: "Luina Harness ne parvient pas à joindre son service d’assistance. Cloner un dépôt et ajouter un dossier sont indisponibles. Vos projets et vos conversations restent consultables."),
                tone: .error, primary: .recheckService, secondary: [.copyDiagnostic])
        case .incompatible:
            return .init(
                title: String(localized: "Mise à jour requise : relancez Luina Harness"),
                message: String(localized: "La version du service d’assistance ne correspond plus à celle de l’application, probablement parce que Luina Harness a été mis à jour pendant qu’il était ouvert. Quittez puis rouvrez Luina Harness pour continuer. En attendant, le clonage est indisponible."),
                tone: .error, primary: .quitApp, secondary: [.copyDiagnostic])
        case .available, .commandLineToolsMissing:
            return content(for: .toolsMissing, context: .init(repository: "", folderName: "", parentLabel: "", hasAccount: false))
        }
    }

    static func label(for action: CloneProblemContent.Action) -> String {
        switch action {
        case .editAddress: String(localized: "Modifier l’adresse…")
        case .openGitHubSettings: String(localized: "Ouvrir Réglages > GitHub")
        case .retry: String(localized: "Réessayer")
        case .editDestination: String(localized: "Modifier la destination…")
        case .chooseOtherFolder: String(localized: "Choisir un autre dossier…")
        case .restart: String(localized: "Recommencer")
        case .revealInFinder: String(localized: "Afficher dans le Finder")
        case .removeFromList: String(localized: "Retirer de la liste")
        case .close: String(localized: "Fermer")
        case .recheckService: String(localized: "Réessayer la connexion")
        case .copyDiagnostic: String(localized: "Copier le diagnostic")
        case .recheckTools: String(localized: "Vérifier à nouveau")
        case .copyCommand: String(localized: "Copier la commande")
        case .openTerminal: String(localized: "Ouvrir le Terminal")
        case .quitApp: String(localized: "Quitter Luina Harness")
        }
    }

    /// Diagnostic copiable : codes stables seulement, sans chemin ni secret.
    static func diagnostic(for status: ProjectServiceStatus) -> String {
        "Luina Harness : service d’assistance, état = \(status)"
    }
}

// MARK: - Etapes de clonage

enum CloneStepState: Equatable { case done, current, upcoming }

struct CloneStepRow: Equatable, Identifiable {
    enum Step: Int, CaseIterable { case connecting, downloading, preparing, registering }
    let step: Step
    let state: CloneStepState
    var id: Int { step.rawValue }

    var title: String {
        switch step {
        case .connecting: String(localized: "Connexion à GitHub")
        case .downloading: String(localized: "Téléchargement des fichiers")
        case .preparing: String(localized: "Préparation du dossier")
        case .registering: String(localized: "Ajout du projet à Luina Harness")
        }
    }

    var stateText: String {
        switch state {
        case .done: String(localized: "terminé")
        case .current: String(localized: "en cours")
        case .upcoming: String(localized: "à venir")
        }
    }

    /// Table fixe du cœur (`CloneStage`) : la 4e etape (« Ajout du projet ») n'est jamais « en cours » avant la fin, elle est `upcoming`.
    static func rows(for progress: CloneProgress?) -> [CloneStepRow] {
        let current: Step = switch progress?.stage {
        case .none, .connecting: .connecting
        case .downloading: .downloading
        case .preparing: .preparing
        }
        return Step.allCases.map { step in
            let state: CloneStepState = step.rawValue < current.rawValue ? .done : (step == current ? .current : .upcoming)
            return CloneStepRow(step: step, state: state)
        }
    }
}

// MARK: - Libelles d'accessibilite et textes courts (addendum §8.1)

enum ProjectText {
    static func conversationCount(_ n: Int) -> String { String(localized: "\(n) conversations") }

    /// Chemin « {proprietaire}/{depot} » depuis une cle de depot canonique.
    static func repositoryLabel(_ snapshot: ProjectSnapshot) -> String { "\(snapshot.repoOwner)/\(snapshot.repoName)" }

    /// « github.com/proprietaire/depot » (detail).
    static func originLabel(_ snapshot: ProjectSnapshot) -> String { "github.com/\(snapshot.repoOwner)/\(snapshot.repoName)" }

    static func progressText(_ progress: CloneProgress?) -> String {
        if let percent = progress?.percent { return String(localized: "\(percent) %") }
        return String(localized: "En cours")
    }

    /// Valeur de la barre : « 42 %, telechargement des fichiers » ; sans pourcentage : « En cours, duree inconnue ».
    static func progressAccessibilityValue(_ progress: CloneProgress?) -> String {
        if let percent = progress?.percent { return String(localized: "\(percent) %, téléchargement des fichiers") }
        return String(localized: "En cours, durée inconnue")
    }

    /// Une seule cellule de lecture : « {Nom}, {proprietaire}/{depot}, {N conversations}. {etat} ».
    static func rowAccessibilityLabel(_ summary: ProjectSummary, cloningPercent: Int?) -> String {
        let p = summary.project
        let base = "\(p.name), \(repositoryLabel(p)), \(conversationCount(summary.conversationCount))"
        switch (p.cloneState, p.folderState) {
        case (.cloning, _):
            let progress = cloningPercent.map { String(localized: "Clonage en cours, \($0) %") } ?? String(localized: "Clonage en cours")
            return "\(base). \(progress)"
        case (.failed, _), (.interrupted, _): return base + ". " + String(localized: "Échec du clonage")
        case (.ready, .missing): return base + ". " + String(localized: "Dossier introuvable")
        case (.ready, .available): return base
        }
    }

    /// Pastille de la liste reduite : « {Nom}, {N conversations} » ; « {Nom}, dossier introuvable » ; « {Nom}, clonage en cours ».
    static func badgeAccessibilityLabel(_ summary: ProjectSummary) -> String {
        let p = summary.project
        switch (p.cloneState, p.folderState) {
        case (.cloning, _): return String(localized: "\(p.name), clonage en cours")
        case (.failed, _), (.interrupted, _): return String(localized: "\(p.name), échec du clonage")
        case (.ready, .missing): return String(localized: "\(p.name), dossier introuvable")
        case (.ready, .available): return "\(p.name), \(conversationCount(summary.conversationCount))"
        }
    }

    /// Jeton masque : 4 derniers caracteres seulement, lus un a un.
    static func maskedTokenAccessibilityLabel(last4: String) -> String {
        String(localized: "Jeton d’accès enregistré, se terminant par \(last4.map(String.init).joined(separator: ", "))")
    }

    static func maskedToken(last4: String) -> String { String(repeating: "•", count: 16) + last4 }

    /// Titre de confirmation : nom tronque a 40 caracteres + « … » ; le nom complet est dans le texte.
    static func removalTitle(name: String) -> String {
        let shown = name.count > 40 ? String(name.prefix(40)) + "…" : name
        return String(localized: "Retirer « \(shown) » de Luina Harness ?")
    }

    /// Texte de retrait (variantes : dossier introuvable, 0 / 1 / N conversations, nom long). Les fichiers ne sont JAMAIS supprimes.
    static func removalMessage(name: String, folderLabel: String, folderMissing: Bool, conversations: Int) -> String {
        let longName = name.count > 40
        let head: String
        if folderMissing {
            head = String(localized: "Le projet disparaît de la liste. Luina Harness ne supprime aucun fichier.")
        } else if longName {
            head = String(localized: "Le projet « \(name) » disparaît de la liste. Aucun fichier n’est supprimé : son dossier reste intact sur votre Mac.")
        } else {
            head = String(localized: "Le projet disparaît de la liste. Aucun fichier n’est supprimé : le dossier « \(folderLabel) » reste intact sur votre Mac.")
        }
        switch conversations {
        case 0: return head
        case 1: return head + " " + String(localized: "La conversation rattachée est conservée dans le Chat, sans projet.")
        default: return head + " " + String(localized: "Les \(conversations) conversations rattachées sont conservées dans le Chat, sans projet.")
        }
    }

    /// Nom court pour l'annonce « Projet X retire. N conversations conservees. ».
    static func removalAnnouncement(name: String, conversations: Int) -> String {
        String(localized: "Projet \(name) retiré. \(conversationCount(conversations)) conservées.")
    }
}

/// Etiquette de projet d'une conversation (liste du Chat, inspecteur). `nil` si aucun projet ; une reference orpheline est traitee comme « aucun ».
struct ProjectTag: Equatable {
    let projectID: UUID
    let name: String
    let folderMissing: Bool

    /// Segment ajoute au libelle de la ligne : « projet {Nom} » (+ « , dossier introuvable »).
    var accessibilitySegment: String {
        folderMissing ? String(localized: "projet \(name), dossier introuvable") : String(localized: "projet \(name)")
    }
}

// MARK: - Refus d'un dossier (ajout, relocalisation)

struct ExistingProject: Equatable {
    let id: UUID
    let name: String
}

/// Refus d'un dossier choisi (ajout d'un dossier existant, relocalisation) : les decisions viennent du cœur et du helper.
struct FolderRefusal: Equatable {
    let title: String
    let message: String
    /// Projet deja present (doublon) : propose « Ouvrir le projet ».
    let existing: ExistingProject?
    /// Vrai pour un refus du service lui-meme (injoignable, absent) : « Choisir un autre dossier… » n'aiderait pas.
    let isServiceProblem: Bool

    /// `project` : projet concerne par une relocalisation (« Choisissez le dossier de « proprietaire/depot » »).
    static func content(for error: ProjectFolderError, relocating project: ProjectSnapshot? = nil) -> FolderRefusal {
        switch error {
        case .notAGitRepository:
            return .init(
                title: String(localized: "Ce dossier n’est pas un dépôt Git"),
                message: String(localized: "Luina Harness n’ajoute que des dossiers qui contiennent un dépôt Git. Choisissez le dossier du dépôt lui-même, pas un dossier qui le contient."),
                existing: nil, isServiceProblem: false)
        case .differentRepository(let other):
            let expected = project.map { "\($0.repoOwner)/\($0.repoName)" } ?? ""
            return .init(
                title: String(localized: "Ce dossier ne correspond pas à ce projet"),
                message: String(localized: "Le dossier choisi contient un autre dépôt (github.com/\(other.owner)/\(other.name)). Choisissez le dossier de « \(expected) »."),
                existing: nil, isServiceProblem: false)
        case .project(.duplicateFolder(let id, let name)):
            return .init(
                title: String(localized: "Ce dossier est déjà un projet"),
                message: String(localized: "Le dossier choisi est déjà utilisé par le projet « \(name) ». Un même dossier ne peut être ajouté qu’une fois."),
                existing: ExistingProject(id: id, name: name), isServiceProblem: false)
        case .project(.duplicateRepository(let id, let name)):
            return .init(
                title: String(localized: "Ce dépôt est déjà un projet"),
                message: String(localized: "Ce dépôt est déjà dans vos projets sous le nom « \(name) »."),
                existing: ExistingProject(id: id, name: name), isServiceProblem: false)
        case .project(let projectError):
            return .init(
                title: String(localized: "Le projet n’a pas pu être ajouté"),
                message: projectError.errorDescription ?? String(localized: "Enregistrement local impossible."),
                existing: nil, isServiceProblem: false)
        case .serviceNotInstalled, .serviceUnreachable, .serviceIncompatible:
            let status: ProjectServiceStatus = error == .serviceNotInstalled ? .notInstalled : (error == .serviceUnreachable ? .unreachable : .incompatible)
            let content = CloneProblemMessages.serviceContent(status)
            return .init(title: content.title, message: content.message, existing: nil, isServiceProblem: true)
        case .folderRefused, .invalidFolder:
            // [PJ-12 ouvert : texte provisoire, a concevoir] refus de `PathPolicy` ou dossier illisible.
            return .init(
                title: String(localized: "Ce dossier ne peut pas être ajouté"),
                message: String(localized: "Luina Harness ne peut pas utiliser ce dossier. Choisissez un autre dossier."),
                existing: nil, isServiceProblem: false)
        }
    }
}
