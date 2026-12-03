import Foundation
import Security
import SwiftUI
import Testing
import HubCore
import HubShared
@testable import Hub

// Lot 4a-4 : presentation de la section Projets, du clonage, des Reglages GitHub, des menus et de l'accessibilite, contre le helper de
// DEMONSTRATION (mock pilote, aucun reseau). Les jetons et depots sont FICTIFS.

@MainActor
final class StubFolderPicker: FolderPicking {
    var next: String?
    private(set) var calls = 0
    func chooseFolder(message: String, prompt: String, canCreate: Bool) async -> String? {
        calls += 1
        return next
    }
}

/// Fenetre jamais mise a l'ecran, transparente et sans souris.
@MainActor
func makeHiddenWindow() -> NSWindow {
    let window = NSWindow(contentRect: NSRect(x: -30000, y: -30000, width: 80, height: 40), styleMask: [.borderless],
                          backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    window.alphaValue = 0
    window.ignoresMouseEvents = true
    return window
}

/// App au premier plan, clavier dans la fenetre principale : les tests n'activent pas l'app hote.
@MainActor
@discardableResult
func makeFrontmost(_ projects: ProjectsModel) -> NSWindow {
    let main = makeHiddenWindow()
    projects.isAppActive = { true }
    projects.mainWindow = main            // reference faible : la fermeture ci-dessous retient la fenetre
    projects.keyWindow = { main }
    return main
}

@MainActor
private func waitUntil(_ timeout: Duration = .seconds(10), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

private func testDefaults() -> UserDefaults {
    let name = "com.bricecourault.luinaharness.tests4a.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name) ?? .standard
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@MainActor
private struct Rig {
    let services: HubCoreServices
    let helper: DemoProjectHelper
    let model: ProjectsModel
    let picker: StubFolderPicker
    let defaults: UserDefaults

    static func make(git: GitAvailability = .available, helper override: (any ProjectHelper)? = nil, defaults: UserDefaults? = nil,
                     services existing: HubCoreServices? = nil, helperActor: DemoProjectHelper? = nil) throws -> Rig {
        let demoHelper = helperActor ?? DemoProjectHelper(fast: true, git: git)
        let services = try existing ?? HubCoreServices.demo(
            slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests4a.drafts.\(UUID().uuidString)", helper: override ?? demoHelper)
        let defaults = defaults ?? testDefaults()
        let model = ProjectsModel(services: services, defaults: defaults)
        let picker = StubFolderPicker()
        model.folderPicker = picker
        return Rig(services: services, helper: demoHelper, model: model, picker: picker, defaults: defaults)
    }

    /// Ajoute un projet directement par le cœur (donnees d'exemple).
    @discardableResult
    func addProject(_ name: String, owner: String = "mon-compte", path: String? = nil, missing: Bool = false) async throws -> ProjectSnapshot {
        let repository = try RepositoryReference(owner: owner, name: name)
        let folder = path ?? "/Users/test/Developer/\(name)"
        await helper.seed(path: folder, inode: UInt64(abs(name.hashValue) % 100_000) + 1, repository: repository, missing: missing)
        let project = try await services.projects.add(
            repository: repository, folderPath: folder, folderLabel: "~/Developer/\(name)",
            folderIdentity: FolderIdentity(device: 1, inode: UInt64(abs(name.hashValue) % 100_000) + 1), createdByHub: true)
        if missing { try await services.projects.setFolderState(project.id, state: .missing) }
        return project
    }

    /// Remplit la feuille de clonage comme l'utilisateur et valide.
    func submit(_ url: String, name: String? = nil) {
        model.form = CloneForm()
        model.form.urlText = url
        model.form.parentPath = "/Users/test/Developer"
        model.form.parentLabel = "~/Developer"
        if let name { model.form.name = name; model.form.nameEdited = true }
        model.submitClone()
    }
}

// MARK: - Liste, selection, restauration

@MainActor
@Suite("Projets : liste, selection, restauration")
struct ProjectsListTests {
    @Test("Sans projet : etat vide, aucune selection ; section Projets disponible (plus de « Bientot »)")
    func emptyState() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        #expect(rig.model.hasLoaded && rig.model.allProjects.isEmpty && rig.model.selectedID == nil)
        #expect(rig.model.service == .available && rig.model.canClone && rig.model.canAddFolder)
        #expect(AppSection.projects.isAvailable && !AppSection.mail.isAvailable && !AppSection.notes.isAvailable)
        if case .none = rig.model.detail {} else { Issue.record("le detail devrait etre vide") }
    }

    @Test("Liste triee par nom (cœur), premier projet selectionne, compteurs de conversations")
    func loadedAndSorted() async throws {
        let rig = try Rig.make()
        try await rig.addProject("zeta")
        try await rig.addProject("alpha")
        try await rig.addProject("Mu")
        await rig.model.start()
        #expect(rig.model.summaries.map(\.project.name) == ["alpha", "Mu", "zeta"])
        #expect(rig.model.selectedSummary?.project.name == "alpha")
        #expect(rig.model.summaries.allSatisfy { $0.conversationCount == 0 })
    }

    @Test("Selection restauree au relancement ; projet disparu : premier de la liste ; liste vide : etat vide")
    func selectionRestored() async throws {
        let defaults = testDefaults()
        let rig = try Rig.make(defaults: defaults)
        try await rig.addProject("alpha")
        let beta = try await rig.addProject("beta")
        await rig.model.start()
        await rig.model.select(beta.id)

        let relaunched = try Rig.make(defaults: defaults, services: rig.services, helperActor: rig.helper)
        await relaunched.model.start()
        #expect(relaunched.model.selectedID == beta.id)

        _ = try await rig.services.projects.remove(beta.id)          // projet supprime « hors app » avant le relancement
        let third = try Rig.make(defaults: defaults, services: rig.services, helperActor: rig.helper)
        await third.model.start()
        #expect(third.model.selectedSummary?.project.name == "alpha")

        let empty = try Rig.make(defaults: defaults)
        await empty.model.start()
        #expect(empty.model.selectedID == nil)
    }

    @Test("Recherche : filtre par le cœur (nom, depot), liste complete conservee pour les etiquettes")
    func search() async throws {
        let rig = try Rig.make()
        try await rig.addProject("alpha")
        try await rig.addProject("beta")
        await rig.model.start()
        rig.model.searchText = "alp"
        #expect(await waitUntil { rig.model.summaries.map(\.project.name) == ["alpha"] })
        #expect(rig.model.allProjects.count == 2)
    }

    @Test("Le dossier d'un projet est verifie au lancement : introuvable ou disponible, sans reseau")
    func folderStateAtLaunch() async throws {
        let rig = try Rig.make()
        try await rig.addProject("present")
        try await rig.addProject("perdu", missing: true)
        await rig.model.start()
        let states = Dictionary(uniqueKeysWithValues: rig.model.allProjects.map { ($0.project.name, $0.project.folderState) })
        #expect(states == ["present": .available, "perdu": .missing])
    }
}

// MARK: - Feuille de clonage : validation, progression, erreurs, annulation

@MainActor
@Suite("Clonage : feuille, progression, erreurs")
struct ProjectsCloneTests {
    @Test("Adresse : validation par RepositoryReference.parse ; le message ne recopie jamais l'adresse ni un secret")
    func urlValidation() {
        var form = CloneForm()
        #expect(form.urlValidation == .empty)
        form.urlText = "https://github.com/mon-compte/atelier-web.git/"
        guard case .valid(let repository) = form.urlValidation else { Issue.record("adresse valide refusee"); return }
        #expect(repository.repoKey == "mon-compte/atelier-web")
        #expect(form.effectiveName == "atelier-web", "nom pre-rempli tant que non modifie")
        form.name = "Mon nom"; form.nameEdited = true
        #expect(form.effectiveName == "Mon nom")

        let secret = "ghp_FAKESECRET0123456789abcdefghijklmn"
        form.urlText = "https://\(secret)@github.com/mon-compte/atelier-web"
        guard case .invalid(let message) = form.urlValidation else { Issue.record("identifiants integres acceptes"); return }
        #expect(!message.contains(secret) && !message.contains("ghp_"))
        form.urlText = "pas-une-adresse"
        #expect(form.urlValidation == .invalid(RepositoryReferenceError.notRepositoryURL.errorDescription ?? ""))
    }

    @Test("Nom invalide : regles du cœur (vide = nom du depot, 61 caracteres refuse avec le compte)")
    func nameValidation() {
        var form = CloneForm()
        form.nameEdited = true
        form.name = "   "
        #expect(form.nameValidation == nil)
        form.name = String(repeating: "a", count: 61)
        #expect(form.nameValidation == ProjectError.nameTooLong(length: 61).errorDescription)
        form.name = String(repeating: "a", count: 60)
        #expect(form.nameValidation == nil)
    }

    @Test("Clonage reussi : progression par etapes, projet pret, selectionne ; l'app reste utilisable pendant le clonage")
    func successfulClone() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-ok")
        #expect(await waitUntil { rig.model.cloneRun != nil })
        // Un seul clonage a la fois : ⇧⌘O, ⌘O et « + » sont indisponibles avec la raison.
        #expect(!rig.model.canClone && !rig.model.canAddFolder)
        #expect(rig.model.addUnavailableReason == "Indisponible pendant un clonage")
        var sawStage = false
        _ = await waitUntil { if rig.model.cloneRun?.progress != nil { sawStage = true }; return rig.model.cloneRun == nil }
        #expect(sawStage, "au moins une etape de progression a ete observee")
        #expect(await waitUntil { rig.model.allProjects.first?.project.cloneState == .ready })
        #expect(rig.model.attempt == nil && rig.model.selectedSummary?.project.name == "demo-ok")
        #expect(rig.model.sheet == nil && rig.model.canClone)
        #expect(await rig.helper.mockStartedCloneCount() == 1)
    }

    @Test("Clonage termine pendant que l'utilisateur est dans une autre section : bandeau « pret », sans changer la selection")
    func readyToastWhenElsewhere() async throws {
        let rig = try Rig.make()
        try await rig.addProject("existant")
        await rig.model.start()
        rig.model.isSectionActive = { false }
        rig.submit("https://github.com/mon-compte/demo-ailleurs")
        #expect(await waitUntil { rig.model.readyToast != nil })
        #expect(rig.model.readyToast?.name == "demo-ailleurs")
    }

    struct Case: Sendable, CustomTestStringConvertible {
        let keyword: String
        let kind: CloneFailureKind
        let title: String
        var testDescription: String { keyword }
    }

    nonisolated static let failureCases: [Case] = [
        Case(keyword: "introuvable", kind: .notFoundOrPrivate, title: "Dépôt introuvable ou inaccessible"),
        Case(keyword: "jeton", kind: .tokenRejected, title: "GitHub a refusé votre jeton d’accès"),
        Case(keyword: "reseau", kind: .network, title: "Impossible de joindre GitHub"),
        Case(keyword: "destination", kind: .destinationExists, title: "Le dossier de destination existe déjà"),
        Case(keyword: "disque", kind: .insufficientSpace, title: "Espace disque insuffisant"),
        Case(keyword: "autre", kind: .other, title: "Le clonage a échoué"),
    ]

    @Test("Chaque cause d'echec du helper donne un essai local avec la carte de l'addendum (jamais de texte git brut)", arguments: failureCases)
    func failureMapping(_ item: Case) async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-\(item.keyword)")
        #expect(await waitUntil { rig.model.attempt != nil })
        let attempt = try #require(rig.model.attempt)
        // Le helper de demonstration confirme le nettoyage (comme le helper reel) : l'essai le porte.
        #expect(attempt.problem == .failed(item.kind, cleanup: .confirmed))
        #expect(rig.model.content(for: attempt).title == item.title)
        #expect(rig.model.allProjects.isEmpty, "la reservation est retiree par le cœur : aucune ligne de projet fantome")
        #expect(rig.model.selectedID == attempt.id, "l'essai est affiche dans le detail")
        #expect(!rig.model.content(for: attempt).message.localizedCaseInsensitiveContains("fatal:"))
    }

    @Test("Textes exacts de l'addendum §6.1 (9 messages)")
    func exactMessages() {
        let c = CloneProblemContext(repository: "mon-compte/atelier-web", folderName: "atelier-web", parentLabel: "~/Developer", hasAccount: false)
        var withAccount = c
        withAccount.hasAccount = true
        func message(_ kind: CloneFailureKind, _ context: CloneProblemContext = c, cleanup: CloneCleanup = .notConfirmed) -> String {
            CloneProblemMessages.failure(kind, cleanup: cleanup, context: context).message
        }
        // « supprime » n'est ecrit QUE si le service d'assistance l'a confirme ; sinon le texte dit ce qui est vrai (E18).
        let unconfirmed = "Le service d’assistance n’a pas confirmé la suppression du dossier incomplet ; s’il subsiste, il commence par « .hub-partial- » dans « ~/Developer »."
        #expect(message(.notFoundOrPrivate) == "GitHub ne trouve pas « mon-compte/atelier-web », ou ce dépôt est privé et vous n’y avez pas accès. Aucun compte GitHub n’est configuré. Vérifiez l’adresse ; pour un dépôt privé, ajoutez un compte GitHub qui y a accès.")
        #expect(message(.notFoundOrPrivate, withAccount) == "GitHub ne trouve pas « mon-compte/atelier-web », ou votre compte GitHub n’y a pas accès. Vérifiez l’adresse et les droits du jeton sur ce dépôt.")
        #expect(message(.tokenRejected) == "Il a peut-être expiré, été révoqué, ou ne donne pas accès à ce dépôt. Modifiez-le dans Réglages > GitHub, puis réessayez.")
        #expect(message(.network, cleanup: .confirmed) == "Vérifiez votre connexion Internet, puis réessayez. Le dossier incomplet a été supprimé.")
        #expect(message(.network) == "Vérifiez votre connexion Internet, puis réessayez. " + unconfirmed)
        #expect(message(.destinationExists) == "Le dossier « atelier-web » existe déjà dans « ~/Developer » et n’est pas vide. Luina Harness ne l’écrase jamais et ne l’a pas modifié. Choisissez un autre nom ou un autre dossier.")
        #expect(message(.insufficientSpace, cleanup: .confirmed) == "Il n’y a pas assez d’espace libre sur ce Mac pour copier ce dépôt. Libérez de l’espace ou choisissez un autre disque, puis réessayez. Le dossier incomplet a été supprimé.")
        #expect(message(.insufficientSpace) == "Il n’y a pas assez d’espace libre sur ce Mac pour copier ce dépôt. Libérez de l’espace ou choisissez un autre disque, puis réessayez. " + unconfirmed)
        #expect(message(.cancelled(cleaned: true)) == "Vous avez annulé le clonage. Le dossier incomplet « atelier-web » a été supprimé de ce Mac.")
        #expect(message(.cancelled(cleaned: false)) == "Luina Harness n’a pas pu supprimer le dossier incomplet « atelier-web ». Vous pouvez le placer à la corbeille depuis le Finder.")
        #expect(message(.other, cleanup: .confirmed) == "Une erreur inattendue est survenue. Vérifiez l’adresse et votre connexion, puis réessayez. Le dossier incomplet a été supprimé. Si cela se reproduit, les détails sont enregistrés dans les journaux de Luina Harness, sans aucun jeton.")
        #expect(message(.other) == "Une erreur inattendue est survenue. Vérifiez l’adresse et votre connexion, puis réessayez. " + unconfirmed + " Si cela se reproduit, les détails sont enregistrés dans les journaux de Luina Harness, sans aucun jeton.")
        for kind in [CloneFailureKind.network, .insufficientSpace, .other] {
            #expect(!message(kind).contains("a été supprimé"), "jamais « supprime » sans confirmation du service (\(kind))")
        }
        // Actions : l'action principale corrige la cause.
        #expect(CloneProblemMessages.failure(.notFoundOrPrivate, context: c).primary == .editAddress)
        #expect(CloneProblemMessages.failure(.tokenRejected, context: c).primary == .openGitHubSettings)
        #expect(CloneProblemMessages.failure(.network, context: c).primary == .retry)
        #expect(CloneProblemMessages.failure(.destinationExists, context: c).primary == .editDestination)
        #expect(CloneProblemMessages.failure(.insufficientSpace, context: c).primary == .chooseOtherFolder)
        #expect(CloneProblemMessages.failure(.cancelled(cleaned: true), context: c).primary == .restart)
        #expect(CloneProblemMessages.failure(.cancelled(cleaned: false), context: c).primary == .revealInFinder)
        #expect(CloneProblemMessages.failure(.cancelled(cleaned: true), context: c).tone == .information)
        #expect(CloneProblemMessages.failure(.cancelled(cleaned: false), context: c).tone == .warning)
        #expect(CloneProblemMessages.failure(.network, context: c).symbol == "xmark.octagon")
    }

    @Test("Annulation : « Annuler le clonage » sans confirmation ; issue = annule et nettoye, projet retire de la liste")
    func cancel() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-annule")
        #expect(await waitUntil { rig.model.cloneRun?.progress != nil })
        #expect(rig.model.canCancelClone)
        rig.model.cancelClone()
        #expect(rig.model.cloneRun?.isCancelling == true && !rig.model.canCancelClone, "pas de double annulation")
        #expect(await waitUntil { rig.model.attempt != nil })
        #expect(rig.model.attempt?.problem == .failed(.cancelled(cleaned: true)))
        #expect(rig.model.content(for: try #require(rig.model.attempt)).title == "Clonage annulé")
        #expect(rig.model.allProjects.isEmpty)
    }

    @Test("Annulation sans nettoyage confirme : le projet reste (« dossier incomplet conserve »), jamais « supprime »")
    func cancelWithoutCleanup() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-nettoyage")
        #expect(await waitUntil { rig.model.cloneRun?.progress != nil })
        rig.model.cancelClone()
        // Synchronisation deterministe : l'issue est entierement presentee (etat ET carte) quand la tache du flux est terminee.
        // (Avant : sondage de l'etat `failed`, visible avant que la carte `projectProblems` soit posee -> course.)
        await rig.model.waitForCloneSettlement()
        #expect(rig.model.cloneRun == nil)
        let project = try #require(rig.model.allProjects.first?.project)
        #expect(project.cloneState == .failed)
        let content = rig.model.content(for: project)
        #expect(content.title == "Clonage annulé, dossier incomplet conservé")
        #expect(!content.message.contains("a été supprimé"))
    }

    @Test("Annulation tardive : terminee OU annulee, jamais les deux (ici : terminee)")
    func lateCancel() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-tardif")
        #expect(await waitUntil { rig.model.cloneRun?.progress != nil })
        rig.model.cancelClone()
        #expect(await waitUntil { rig.model.allProjects.first?.project.cloneState == .ready })
        #expect(rig.model.attempt == nil)
    }

    @Test("Service perdu pendant le clonage : « interrompu », projet conserve ; « Recommencer » REPREND la meme ligne (jamais supprimee avant la relance, pas de doublon)")
    func interruptedThenRestart() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-crash")
        // Deterministe : on attend la FIN du traitement de l'issue, pas un etat de base visible a mi-chemin (course sur la carte).
        await rig.model.waitForCloneSettlement()
        let project = try #require(rig.model.allProjects.first?.project)
        #expect(project.cloneState == .interrupted)
        #expect(rig.model.problem(for: project) == .interruptedByServiceLoss)
        let content = rig.model.content(for: project)
        #expect(content.title == "Clonage interrompu : service d’assistance injoignable")
        #expect(!content.message.contains("a été supprimé"), "jamais « supprime » sans confirmation du service")
        #expect(content.primary == .recheckService, "service muet : « Reessayer la connexion » avant « Recommencer »")

        await rig.helper.restartService()
        await rig.model.refreshService()
        rig.model.restart(project)
        await rig.model.waitForCloneSettlement()
        #expect(rig.model.alertMessage == nil, "aucune erreur duplicateRepository : la ligne interrompue est reprise, pas dupliquee")
        #expect(rig.model.allProjects.count == 1)
        #expect(rig.model.allProjects.first?.project.cloneState == .ready)
        #expect(rig.model.allProjects.first?.project.id == project.id, "la MEME ligne : jamais supprimee puis recreee")
    }

    @Test("« Recommencer » dont la relance ne demarre pas : la ligne interrompue est CONSERVEE (jamais supprimee avant le demarrage)")
    func restartThatCannotStartKeepsTheRow() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-crash")
        await rig.model.waitForCloneSettlement()
        let project = try #require(rig.model.allProjects.first?.project)
        #expect(project.cloneState == .interrupted)
        // Le service est toujours perdu : la relance ne peut pas demarrer.
        await rig.helper.simulateServiceDown()
        rig.model.restart(project)
        await rig.model.waitForCloneSettlement()
        let after = try #require(rig.model.allProjects.first?.project)
        #expect(rig.model.allProjects.count == 1 && after.id == project.id && after.cloneState == .interrupted, "la ligne est toujours la")
        #expect(rig.model.cloneRun == nil)
    }

    @Test("« Reessayer » sans service : l'essai reste affiche avec la carte du service (rien n'est perdu), Reessayer desactive")
    func retryWithoutService() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-reseau")
        #expect(await waitUntil { rig.model.attempt != nil })
        let attempt = try #require(rig.model.attempt)
        #expect(rig.model.isEnabled(.retry))
        await rig.helper.simulateServiceDown()
        rig.model.perform(.retry, attempt: attempt)
        #expect(await waitUntil { rig.model.attempt?.problem == .serviceUnavailable(.unreachable) })
        #expect(rig.model.service == .unreachable && !rig.model.isEnabled(.retry) && !rig.model.isEnabled(.restart))
        #expect(rig.model.selectedID == rig.model.attempt?.id)
    }

    @Test("Apres un arret brutal de l'app : le projet « cloning » devient « Clonage interrompu » au relancement")
    func interruptedAfterRestart() async throws {
        let rig = try Rig.make()
        let reserved = try await rig.services.projects.beginClone(
            repository: try RepositoryReference(owner: "mon-compte", name: "demo-ok"), name: nil,
            folderPath: "/Users/test/Developer/demo-ok", folderLabel: "~/Developer/demo-ok",
            partialPath: "/Users/test/Developer/.hub-partial-\(UUID().uuidString)")
        await rig.model.start()
        let project = try #require(rig.model.allProjects.first { $0.id == reserved.id }?.project)
        #expect(project.cloneState == .interrupted)
        let content = rig.model.content(for: project)
        #expect(content.title == "Clonage interrompu" && content.primary == .restart && content.secondary == [.removeFromList])
    }

    @Test("Double action : « Cloner » valide deux fois = une seule demande au cœur")
    func doubleActionClone() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.model.form = CloneForm()
        rig.model.form.urlText = "https://github.com/mon-compte/demo-ok"
        rig.model.form.parentPath = "/Users/test/Developer"
        rig.model.form.parentLabel = "~/Developer"
        rig.model.submitClone()
        rig.model.submitClone()      // double clic / ⇧⌘O repete / ↩ puis clic
        rig.model.submitClone()
        #expect(await waitUntil { rig.model.allProjects.first?.project.cloneState == .ready })
        #expect(rig.model.startCallCount == 1)
        #expect(rig.model.allProjects.count == 1)
    }

    @Test("Doublon de depot : refus affiche dans la feuille avec « Ouvrir le projet », rien ne demarre")
    func duplicateRepository() async throws {
        let rig = try Rig.make()
        let existing = try await rig.addProject("demo-ok")
        await rig.model.start()
        await rig.model.presentClone()          // la feuille est ouverte : l'erreur reste dans la feuille
        #expect(rig.model.sheet == .clone)
        rig.submit("https://github.com/mon-compte/demo-ok")
        #expect(await waitUntil { rig.model.form.startProblem != nil })
        #expect(rig.model.form.startProblem == .duplicate(ExistingProject(id: existing.id, name: "demo-ok"), isFolder: false))
        #expect(rig.model.cloneRun == nil && !rig.model.form.isStarting)
    }

    @Test("Adresse non reconnue au clic sur « Cloner » : rien ne demarre, le focus revient au champ")
    func invalidURLOnSubmit() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        let tick = rig.model.urlFocusTick
        rig.submit("pas une adresse")
        #expect(rig.model.startCallCount == 0 && rig.model.urlFocusTick == tick + 1 && rig.model.form.submitAttempted)
    }

    @Test("Le jeton n'est utilise que si un compte est configure (CloneAccess), jamais affiche")
    func accessMode() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        #expect(!rig.model.hasGitHubAccount)
        let save = await rig.services.githubAccount.verifyAndSave(token: Data("github_pat_FAKEACCESS000000001234".utf8))
        #expect(save.summary?.last4 == "1234")
        await rig.model.refreshService()
        #expect(rig.model.hasGitHubAccount)
        rig.submit("https://github.com/mon-compte/demo-ok")
        #expect(await waitUntil { rig.model.allProjects.first?.project.cloneState == .ready })
    }

    @Test("Quitter pendant un clonage : confirmation demandee ; sans clonage, aucune")
    func quitConfirmation() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        #expect(rig.model.shouldTerminate())
        rig.submit("https://github.com/mon-compte/demo-lent")
        #expect(await waitUntil { rig.model.cloneRun != nil })
        #expect(!rig.model.shouldTerminate() && rig.model.isConfirmingQuit)
        rig.model.cancelClone()
        #expect(await waitUntil { rig.model.cloneRun == nil })
    }
}

// MARK: - Etat du service (Release : service d'assistance absent)

@MainActor
@Suite("Service d'assistance : etats honnetes")
struct ProjectsServiceStateTests {
    @Test("Release (UnavailableProjectHelper) : « pas disponible dans cette version », Cloner et Ajouter desactives, aucun plantage")
    func notInstalled() async throws {
        let rig = try Rig.make(helper: UnavailableProjectHelper())
        await rig.model.start()
        #expect(rig.model.service == .notInstalled)
        #expect(!rig.model.canClone && !rig.model.canAddFolder)
        #expect(rig.model.addUnavailableReason == "Le service d’assistance n’est pas disponible dans cette version")
        await rig.model.presentClone()
        await rig.model.addExistingFolder()
        #expect(rig.model.sheet == nil && rig.picker.calls == 0, "aucune feuille, aucun panneau de dossier")
        let content = CloneProblemMessages.serviceContent(.notInstalled)
        #expect(content.title == "Le service d’assistance n’est pas disponible dans cette version" && content.tone == .warning)
    }

    @Test("Service injoignable et version incompatible : etats distincts, actions de l'ecran 43")
    func unreachableAndIncompatible() async throws {
        let down = try Rig.make()
        await down.helper.simulateServiceDown()
        await down.model.start()
        #expect(down.model.service == .unreachable && !down.model.canClone)
        #expect(CloneProblemMessages.serviceContent(.unreachable).primary == .recheckService)

        let old = try Rig.make(helperActor: DemoProjectHelper(fast: true, protocolMajor: 9))
        await old.model.start()
        #expect(old.model.service == .incompatible)
        #expect(CloneProblemMessages.serviceContent(.incompatible).title == "Mise à jour requise : relancez Luina Harness")
        #expect(CloneProblemMessages.serviceContent(.incompatible).primary == .quitApp)
    }

    @Test("Outils en ligne de commande manquants : la feuille s'ouvre avec les instructions ; ajouter un dossier reste possible")
    func toolsMissing() async throws {
        let rig = try Rig.make(git: .commandLineToolsMissing)
        await rig.model.start()
        #expect(rig.model.service == .commandLineToolsMissing && rig.model.canClone && rig.model.canAddFolder)
        await rig.model.presentClone()
        #expect(rig.model.sheet == .clone)
        let content = CloneProblemMessages.content(for: .toolsMissing, context: .init(repository: "", folderName: "", parentLabel: "", hasAccount: false))
        #expect(content.title == "Les outils en ligne de commande d’Apple sont requis")
        #expect(content.message.contains("xcode-select --install") && content.message.contains("Luina Harness n’installe rien à votre place"))
        #expect(content.primary == .recheckTools && content.secondary == [.copyCommand, .openTerminal])
    }
}

// MARK: - Dossier existant, relocalisation, retrait, renommage

@MainActor
@Suite("Dossiers : ajout, relocalisation, retrait")
struct ProjectsFolderTests {
    @Test("Ajout d'un dossier existant : panneau, feuille courte avec depot detecte, projet ajoute et selectionne")
    func addExisting() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.picker.next = "/Users/test/Developer/scripts-maison"
        await rig.model.addExistingFolder()
        #expect(rig.model.sheet == .addFolder)
        guard case .ready(let inspection)? = rig.model.addState else { Issue.record("dossier refuse"); return }
        #expect(inspection.repository.repoKey == "mon-compte/scripts-maison" && inspection.path == "/Users/test/Developer/scripts-maison")
        #expect(rig.model.addName == "scripts-maison")
        rig.model.confirmAddFolder()
        rig.model.confirmAddFolder()        // double action : une seule operation
        #expect(await waitUntil { rig.model.allProjects.count == 1 && rig.model.sheet == nil })
        #expect(rig.model.selectedSummary?.project.createdByHub == false)
    }

    @Test("Refus du cœur : dossier sans depot Git, dossier sensible, doublon ; messages de l'addendum")
    func refusals() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.picker.next = "/Users/test/Developer/pasgit"
        await rig.model.addExistingFolder()
        guard case .refused(let notGit)? = rig.model.addState else { Issue.record("accepte"); return }
        #expect(notGit.title == "Ce dossier n’est pas un dépôt Git")
        #expect(notGit.message == "Luina Harness n’ajoute que des dossiers qui contiennent un dépôt Git. Choisissez le dossier du dépôt lui-même, pas un dossier qui le contient.")
        rig.model.closeAddSheet()

        rig.picker.next = "/Users/test/Developer/refuse-secret"
        await rig.model.addExistingFolder()
        guard case .refused(let refused)? = rig.model.addState else { Issue.record("accepte"); return }
        #expect(refused.title == "Ce dossier ne peut pas être ajouté")
        rig.model.closeAddSheet()

        try await rig.addProject("deja")
        await rig.model.reload()
        rig.picker.next = "/Users/test/Developer/deja"
        await rig.model.addExistingFolder()
        guard case .refused(let duplicate)? = rig.model.addState else { Issue.record("accepte"); return }
        #expect(duplicate.existing?.name == "deja")
        #expect(duplicate.message == "Ce dépôt est déjà dans vos projets sous le nom « deja ».")
    }

    @Test("Relocalisation : meme depot accepte ; autre depot refuse avec le texte de l'addendum ; le projet reste « introuvable » apres un refus")
    func relocation() async throws {
        let rig = try Rig.make()
        let lost = try await rig.addProject("carnet-recettes", missing: true)
        await rig.model.start()
        await rig.model.select(lost.id)
        #expect(rig.model.selectedSummary?.project.folderState == .missing && !rig.model.selectedFolderAvailable)

        rig.picker.next = "/Users/test/Documents/autre-depot"
        rig.model.relocateSelected()
        await rig.model.waitForFolderWork()
        guard case .refused(let refusal)? = rig.model.relocationNotice else { Issue.record("accepte"); return }
        #expect(refusal.title == "Ce dossier ne correspond pas à ce projet")
        #expect(refusal.message == "Le dossier choisi contient un autre dépôt (github.com/demo/autre-depot). Choisissez le dossier de « mon-compte/carnet-recettes ».")
        #expect(rig.model.selectedSummary?.project.folderState == .missing)

        rig.picker.next = "/Users/test/Documents/Cuisine/carnet-recettes"
        rig.model.relocateSelected()
        // Deterministe : la notice « retrouve » est posee AVANT le rechargement de la liste ; on attend l'operation entiere.
        await rig.model.waitForFolderWork()
        if case .succeeded? = rig.model.relocationNotice {} else { Issue.record("relocalisation non reussie : \(String(describing: rig.model.relocationNotice))") }
        #expect(rig.model.selectedSummary?.project.folderState == .available)
        #expect(rig.model.selectedSummary?.project.folderPath == "/Users/test/Documents/Cuisine/carnet-recettes")
    }

    @Test("« Verifier a nouveau » : retrouve ou reste introuvable ; un service muet ne change rien")
    func recheck() async throws {
        let rig = try Rig.make()
        let project = try await rig.addProject("a-verifier", missing: true)
        await rig.model.start()
        await rig.model.select(project.id)
        rig.model.recheckSelected()
        #expect(await waitUntil { !rig.model.isWorkingOnFolder })
        #expect(rig.model.selectedSummary?.project.folderState == .missing)
        await rig.helper.simulateServiceDown()
        rig.model.recheckSelected()
        #expect(await waitUntil { !rig.model.isWorkingOnFolder })
        #expect(rig.model.selectedSummary?.project.folderState == .missing)
    }

    @Test("Retrait : textes (0, 1, N conversations, dossier introuvable, nom long), conversations conservees et detachees, aucun fichier concerne")
    func removal() async throws {
        let rig = try Rig.make()
        let project = try await rig.addProject("atelier-web")
        let conversation = try await rig.services.chat.createConversation(providerID: "anthropic", modelID: "demo-claude-sonnet", title: "Plan")
        try await rig.services.projects.attach(conversation: conversation.id, to: project.id)
        await rig.model.start()
        await rig.model.select(project.id)
        #expect(rig.model.tag(forConversation: conversation.id)?.name == "atelier-web")
        rig.model.requestRemoval()
        let request = try #require(rig.model.pendingRemoval)
        #expect(request.conversations == 1 && !request.folderMissing)
        #expect(ProjectText.removalTitle(name: "atelier-web") == "Retirer « atelier-web » de Luina Harness ?")
        #expect(ProjectText.removalMessage(name: "atelier-web", folderLabel: "~/Developer/atelier-web", folderMissing: false, conversations: 1)
            == "Le projet disparaît de la liste. Aucun fichier n’est supprimé : le dossier « ~/Developer/atelier-web » reste intact sur votre Mac. La conversation rattachée est conservée dans le Chat, sans projet.")
        #expect(ProjectText.removalMessage(name: "x", folderLabel: "~/x", folderMissing: false, conversations: 3).hasSuffix("Les 3 conversations rattachées sont conservées dans le Chat, sans projet."))
        #expect(ProjectText.removalMessage(name: "x", folderLabel: "~/x", folderMissing: false, conversations: 0) == "Le projet disparaît de la liste. Aucun fichier n’est supprimé : le dossier « ~/x » reste intact sur votre Mac.")
        #expect(ProjectText.removalMessage(name: "x", folderLabel: "~/x", folderMissing: true, conversations: 2)
            == "Le projet disparaît de la liste. Luina Harness ne supprime aucun fichier. Les 2 conversations rattachées sont conservées dans le Chat, sans projet.")
        let longName = String(repeating: "n", count: 55)
        #expect(ProjectText.removalTitle(name: longName) == "Retirer « " + String(repeating: "n", count: 40) + "… » de Luina Harness ?")
        #expect(ProjectText.removalMessage(name: longName, folderLabel: "~/x", folderMissing: false, conversations: 0).contains("Le projet « \(longName) » disparaît"))

        rig.model.confirmRemoval()
        #expect(await waitUntil { rig.model.allProjects.isEmpty })
        #expect(try await rig.services.chat.conversations().count == 1, "la conversation est conservee")
        #expect(rig.model.tag(forConversation: conversation.id) == nil)
        #expect(try await rig.services.projects.projectID(ofConversation: conversation.id) == nil)
    }

    @Test("Retrait pendant le clonage de CE projet : l'action devient « Annuler le clonage », pas la feuille de retrait")
    func removalDuringClone() async throws {
        let rig = try Rig.make()
        await rig.model.start()
        rig.submit("https://github.com/mon-compte/demo-annule")
        #expect(await waitUntil { rig.model.cloneRun?.progress != nil && rig.model.selectedSummary?.project.cloneState == .cloning })
        rig.model.requestRemoval()
        #expect(rig.model.pendingRemoval == nil && rig.model.cloneRun?.isCancelling == true)
        #expect(await waitUntil { rig.model.cloneRun == nil })
    }

    @Test("Renommage : 1 a 60 caracteres, erreur du cœur affichee, le dossier n'est pas renomme")
    func rename() async throws {
        let rig = try Rig.make()
        let project = try await rig.addProject("ancien")
        await rig.model.start()
        await rig.model.select(project.id)
        rig.model.beginRename()
        rig.model.renameText = String(repeating: "x", count: 61)
        rig.model.commitRename()
        #expect(await waitUntil { rig.model.renameProblem != nil })
        #expect(rig.model.renameProblem == ProjectError.nameTooLong(length: 61).errorDescription && rig.model.isRenaming)
        rig.model.renameText = "Nouveau nom"
        rig.model.commitRename()
        #expect(await waitUntil { !rig.model.isRenaming })
        #expect(rig.model.selectedSummary?.project.name == "Nouveau nom")
        #expect(rig.model.selectedSummary?.project.folderPath == "/Users/test/Developer/ancien")
    }
}

// MARK: - Selecteur de dossier : chemin transmis au helper

@Suite("Selecteur de dossier : chemin transmis au helper")
struct FolderPickerPathTests {
    // `URL(string:)` et non `URL(filePath:)` : ce dernier decompose les accents (« é » devient `e` + U+0301).
    @Test("Chemin d'un dossier choisi : sans « / » final (sauf racine), espaces et accents conserves octet pour octet", arguments: [
        ("file:///Users/test/Developer/", "/Users/test/Developer"),
        ("file:///Users/test/Developer", "/Users/test/Developer"),
        ("file:///Users/test/Documents/Mes%20d%C3%A9p%C3%B4ts/", "/Users/test/Documents/Mes d\u{00E9}p\u{00F4}ts"),
        ("file:///Volumes/Disque%20externe/", "/Volumes/Disque externe"),
        ("file:///", "/")
    ])
    func transmittedPath(address: String, expected: String) throws {
        let url = try #require(URL(string: address))
        let path = SystemFolderPicker.transmittedPath(for: url)
        // Comparaison par OCTETS : `==` sur `String` tiendrait pour egales les formes composee et decomposee.
        #expect(Array(path.utf8) == Array(expected.utf8), "obtenu : \(path)")
    }

    @Test("URL de dossier (NSURL, type rendu par AppKit) : aucun composant vide, que le helper refuserait comme non canonique")
    func directoryURL() throws {
        let url = NSURL(fileURLWithPath: "/Users/test/IA Projet", isDirectory: true) as URL
        #expect(url.hasDirectoryPath)
        let location = try #require(ProjectLocation(path: SystemFolderPicker.transmittedPath(for: url)))
        #expect(!PathComponentRules.components(of: location.path).contains(""))
        #expect(location.path == "/Users/test/IA Projet")
    }
}

// MARK: - Rattachement des conversations

@MainActor
@Suite("Rattachement des conversations")
struct ProjectsAttachmentTests {
    @Test("Rattacher, changer de projet, detacher ; etiquette de projet ; projet au dossier introuvable ; reference orpheline = aucun projet")
    func attachDetach() async throws {
        let rig = try Rig.make()
        let a = try await rig.addProject("alpha")
        let b = try await rig.addProject("perdu", missing: true)
        let conversation = try await rig.services.chat.createConversation(providerID: "anthropic", modelID: "demo-claude-sonnet", title: "Plan")
        await rig.model.start()
        #expect(rig.model.tag(forConversation: conversation.id) == nil)

        let summaryA = try #require(rig.model.allProjects.first { $0.id == a.id })
        rig.model.attach(conversation: conversation.id, to: summaryA)
        #expect(await waitUntil { rig.model.tag(forConversation: conversation.id)?.name == "alpha" })
        #expect(rig.model.tag(forConversation: conversation.id)?.accessibilitySegment == "projet alpha")

        let summaryB = try #require(rig.model.allProjects.first { $0.id == b.id })
        rig.model.attach(conversation: conversation.id, to: summaryB)       // remplace le premier, sans confirmation
        #expect(await waitUntil { rig.model.tag(forConversation: conversation.id)?.name == "perdu" })
        #expect(rig.model.tag(forConversation: conversation.id)?.folderMissing == true)
        #expect(rig.model.tag(forConversation: conversation.id)?.accessibilitySegment == "projet perdu, dossier introuvable")

        rig.model.detach(conversation: conversation.id)
        #expect(await waitUntil { rig.model.tag(forConversation: conversation.id) == nil })
    }

    @Test("« Nouvelle conversation dans ce projet » : cree la conversation rattachee et ouvre le Chat")
    func newConversationInProject() async throws {
        let rig = try Rig.make()
        await rig.services.seedDemoKeys()
        let project = try await rig.addProject("alpha")
        await rig.model.start()
        await rig.model.select(project.id)
        var opened: UUID?
        rig.model.canCreateConversation = { true }
        rig.model.openChat = { opened = $0 }
        #expect(rig.model.canStartConversationInProject)
        rig.model.newConversationInSelectedProject()
        #expect(await waitUntil { opened != nil })
        let id = try #require(opened)
        #expect(try await rig.services.projects.projectID(ofConversation: id) == project.id)
        #expect(rig.model.projectConversations.map(\.id) == [id])
    }

    @Test("⇧⌘N : une conversation vide deja rattachee a un autre projet n'est jamais deplacee ; une conversation neuve est creee")
    func newConversationKeepsAttachedConversationInPlace() async throws {
        let rig = try Rig.make()
        await rig.services.seedDemoKeys()
        let alpha = try await rig.addProject("alpha")
        let beta = try await rig.addProject("beta")
        let existing = try await rig.services.startNewConversation()          // vide
        try await rig.services.projects.attach(conversation: existing.id, to: alpha.id)
        await rig.model.start()
        await rig.model.select(beta.id)
        var opened: UUID?
        rig.model.canCreateConversation = { true }
        rig.model.openChat = { opened = $0 }
        rig.model.newConversationInSelectedProject()
        #expect(await waitUntil { opened != nil })
        let id = try #require(opened)
        #expect(id != existing.id)
        #expect(try await rig.services.projects.projectID(ofConversation: existing.id) == alpha.id, "rien n'est deplace")
        #expect(try await rig.services.projects.projectID(ofConversation: id) == beta.id)
    }

    @Test("Sans cle d'API : « Nouvelle conversation dans ce projet » est desactivee")
    func noKey() async throws {
        let rig = try Rig.make()
        let project = try await rig.addProject("alpha")
        await rig.model.start()
        await rig.model.select(project.id)
        rig.model.canCreateConversation = { false }
        #expect(!rig.model.canStartConversationInProject)
    }

    @Test("Projet retire pendant que la conversation est ouverte : message ponctuel, efface au changement de conversation")
    func removedNotice() async throws {
        let rig = try Rig.make()
        let project = try await rig.addProject("atelier-web")
        let conversation = try await rig.services.chat.createConversation(providerID: "anthropic", modelID: "demo-claude-sonnet", title: "Plan")
        try await rig.services.projects.attach(conversation: conversation.id, to: project.id)
        await rig.model.start()
        await rig.model.select(project.id)
        rig.model.currentChatSelection = { conversation.id }
        rig.model.requestRemoval()
        rig.model.confirmRemoval()
        #expect(await waitUntil { rig.model.removedProjectNotice != nil })
        #expect(rig.model.removedProjectNotice?.text == "Le projet « atelier-web » a été retiré de Luina Harness. Cette conversation est conservée, sans projet.")
        rig.model.chatSelectionChanged(to: UUID())
        #expect(rig.model.removedProjectNotice == nil)
    }
}

// MARK: - Reglages > GitHub

@MainActor
@Suite("Reglages GitHub : six etats, jeton jamais affiche en entier")
struct GitHubSettingsTests {
    private func make() throws -> (GitHubModel, HubCoreServices) {
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests4a.drafts.\(UUID().uuidString)")
        return (GitHubModel(services: services), services)
    }

    // Jetons FICTIFS ; le mot-cle choisit le scenario du transport de demonstration (aucun reseau).
    private static let validToken = "github_pat_FAKE0123456789ABCDEFGHIJKLMNZ9zQ"

    @Test("Non configure -> saisie -> test en cours -> valide : quatre etats, quatre derniers caracteres seulement")
    func happyPath() async throws {
        let (model, _) = try make()
        await model.load()
        #expect(model.state == .notConfigured && model.last4 == nil)
        await model.beginEditing()
        #expect(await waitUntil { model.state == .editing })
        model.saveAndTest("github_pat_FAKE_lent_0123456789ABCDEF")
        #expect(await waitUntil { model.state == .testing })
        model.cancelTest()
        #expect(await waitUntil { model.state != .testing })
        #expect(model.last4 == nil, "un test annule n'enregistre rien")

        model.saveAndTest(Self.validToken)
        #expect(await waitUntil { model.state == .valid })
        #expect(model.last4 == "Z9zQ")
        #expect(!model.showsWriteWarning && model.testedAt != nil)
    }

    @Test("Aucun jeton complet dans l'etat de presentation, les libelles accessibles ni la ligne masquee")
    func tokenNeverShown() async throws {
        let (model, _) = try make()
        await model.load()
        model.saveAndTest(Self.validToken)
        #expect(await waitUntil { model.state == .valid })
        let last4 = try #require(model.last4)
        #expect(last4.count == 4 && Self.validToken.hasSuffix(last4))
        let everything = [String(reflecting: model), String(describing: model), ProjectText.maskedToken(last4: last4),
                          ProjectText.maskedTokenAccessibilityLabel(last4: last4)]
        for text in everything {
            #expect(!text.contains(Self.validToken) && !text.contains("github_pat_") && !text.contains("FAKE0123456789"))
        }
        #expect(ProjectText.maskedToken(last4: "4fR2") == "••••••••••••••••4fR2")
        #expect(ProjectText.maskedTokenAccessibilityLabel(last4: "4fR2") == "Jeton d’accès enregistré, se terminant par 4, f, R, 2")
    }

    @Test("Premier ajout refuse : rien n'est enregistre (etat « saisie » + message), jeton existant conserve en cas de remplacement refuse")
    func rejection() async throws {
        let (model, _) = try make()
        await model.load()
        await model.beginEditing()
        model.saveAndTest("github_pat_FAKE_invalide_0123456789")
        #expect(await waitUntil { model.editFailure == .rejected })
        #expect(model.last4 == nil && model.state == .editing)

        model.saveAndTest(Self.validToken)
        #expect(await waitUntil { model.state == .valid })
        await model.beginEditing()
        model.saveAndTest("github_pat_FAKE_invalide_9999999999")
        #expect(await waitUntil { model.editFailure == .rejected })
        #expect(model.last4 == "Z9zQ", "l'ancien jeton est conserve")
    }

    @Test("Invalide (refuse au test), non verifie (hors ligne, jamais teste), droits d'ecriture detectes (avertissement non bloquant)")
    func otherStates() async throws {
        let (revoked, _) = try make()
        await revoked.load()
        revoked.saveAndTest("github_pat_FAKE_revoque_0123456789AB")
        #expect(await waitUntil { revoked.state == .valid })
        revoked.test()
        #expect(await waitUntil { revoked.state == .invalid })

        let (offline, _) = try make()
        await offline.load()
        offline.saveAndTest("github_pat_FAKE_coupure_0123456789AB")
        #expect(await waitUntil { offline.state == .valid })
        offline.test()
        #expect(await waitUntil { offline.state == .unverified })
        #expect(offline.unverifiedReason == .offline)

        let (writer, _) = try make()
        await writer.load()
        writer.saveAndTest("ghp_FAKE_ecriture_0123456789ABCDEF")
        #expect(await waitUntil { writer.state == .valid })
        #expect(writer.showsWriteWarning, "avertissement affiche, enregistrement non bloque")
        #expect(writer.last4 != nil)
    }

    @Test("Suppression : retour a « non configure »")
    func deletion() async throws {
        let (model, _) = try make()
        await model.load()
        model.saveAndTest(Self.validToken)
        #expect(await waitUntil { model.state == .valid })
        model.delete()
        #expect(await waitUntil { model.state == .notConfigured && model.last4 == nil })
    }
}

// MARK: - Alerte de migration au demarrage

@MainActor
@Suite("Alerte de demarrage typee (plus de repli silencieux)")
struct StartupIssueTests {
    @Test("Chaque erreur typee de HubCoreServices.live() devient un probleme presente, avec base temporaire en repli")
    func typedErrors() {
        let cases: [(HubCoreError, StartupIssue)] = [
            (.backupFailed, .backupFailed), (.migrationFailed(restored: true), .migrationFailed(restored: true)),
            (.migrationFailed(restored: false), .migrationFailed(restored: false)), (.storeUnavailable, .storeUnavailable),
        ]
        for (error, expected) in cases {
            let state = HubApp.makeAppState(open: { () throws(HubCoreError) -> HubCoreServices in throw error }, defaults: testDefaults())
            #expect(state.startupIssue == expected)
            #expect(state.usesTemporaryStore)
            #expect(!expected.title.isEmpty && expected.message.count > 40)
        }
    }

    @Test("Base ouverte normalement : aucune alerte, pas de base temporaire")
    func noIssue() {
        let state = HubApp.makeAppState(open: { () throws(HubCoreError) -> HubCoreServices in try HubCoreServices.live(inMemory: true) }, defaults: testDefaults())
        #expect(state.startupIssue == nil && !state.usesTemporaryStore)
    }

    @Test("Textes : migration restauree = rien de perdu ; restauration echouee = sauvegarde conservee ; jamais de chemin")
    func texts() {
        #expect(StartupIssue.migrationFailed(restored: true).message.contains("restaurées à l’identique"))
        #expect(StartupIssue.migrationFailed(restored: false).message.contains(".backups"))
        #expect(StartupIssue.backupFailed.message.contains("n’a pas été tentée"))
        for issue in [StartupIssue.backupFailed, .migrationFailed(restored: true), .migrationFailed(restored: false), .storeUnavailable] {
            #expect(!issue.message.contains("/Users") && !issue.message.contains("Application Support"))
            #expect(issue.message.contains("base temporaire"))
        }
        #expect(StartupIssue.quitTitle == "Quitter" && StartupIssue.continueTitle == "Continuer avec une base temporaire")
    }
}

// MARK: - Menus, raccourcis, accessibilite, entitlements

@MainActor
@Suite("Menus, raccourcis, accessibilite, entitlements")
struct ProjectsMenuAndAccessibilityTests {
    @Test("Aucune combinaison de raccourcis en double (⌘O, ⇧⌘O, ⇧⌘N compris) ; ⌘O n'est pas ⇧⌘O ; ⇧⌘N n'est pas ⌘N")
    func noShortcutConflict() {
        let signatures = HubShortcut.all.map(\.signature)
        #expect(Set(signatures).count == signatures.count, "doublon : \(signatures)")
        #expect(HubShortcut.addExistingFolder.signature != HubShortcut.cloneRepository.signature)
        #expect(HubShortcut.newConversationInProject.signature != HubShortcut.newConversation.signature)
        #expect(HubShortcut.cloneRepository.modifiers == [.command, .shift] && HubShortcut.cloneRepository.key == "o")
        #expect(HubShortcut.addExistingFolder.modifiers == .command && HubShortcut.addExistingFolder.key == "o")
        #expect(HubShortcut.newConversationInProject.modifiers == [.command, .shift] && HubShortcut.newConversationInProject.key == "n")
        // ⌘⌫ (Supprimer la conversation) et ⌘. (Arreter) ne sont pas reutilises pour retirer / annuler un clonage.
        #expect(Set(HubShortcut.all.map(\.name)).isDisjoint(with: ["removeProject", "cancelClone"]))
        // ⌘1 a ⌘4 : un raccourci par section.
        #expect(Set(AppSection.allCases.map { HubCommands.shortcut(for: $0).signature }).count == 4)
    }

    private func appState() throws -> AppState {
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests4a.drafts.\(UUID().uuidString)")
        return AppState(services: services, defaults: testDefaults())
    }

    @Test("Elements hors contexte grises : rien de « Projet » actif hors section Projets (sauf ⇧⌘N), liste vide : tout grise")
    func menuAvailability() async throws {
        let app = try appState()
        await app.projects.start()
        app.section = .chat
        var menu = MenuState(app)
        #expect(menu.cloneRepository && menu.addExistingFolder, "Cloner et Ajouter : depuis toute section")
        #expect(!menu.renameProject && !menu.revealProject && !menu.relocateProject && !menu.removeProject && !menu.newConversationInProject && !menu.cancelClone)
        #expect(!menu.attachConversation && !menu.detachConversation)

        _ = try await app.services.projects.add(
            repository: try RepositoryReference(owner: "mon-compte", name: "alpha"), folderPath: "/Users/test/alpha", folderLabel: "~/alpha",
            folderIdentity: FolderIdentity(device: 1, inode: 7), createdByHub: true)
        await app.projects.reload()
        await app.projects.select(app.projects.allProjects.first?.id)
        app.projects.canCreateConversation = { true }
        app.section = .chat
        menu = MenuState(app)
        #expect(menu.newConversationInProject, "⇧⌘N depuis le Chat quand un projet est selectionne")
        #expect(!menu.renameProject && !menu.relocateProject && !menu.removeProject, "les autres actions ne valent que dans la section Projets")
        app.section = .projects
        menu = MenuState(app)
        #expect(menu.renameProject && menu.relocateProject && menu.removeProject && menu.searchEnabled && menu.toggleListEnabled)
        #expect(!menu.removeIsCancelClone)
        app.section = .mail
        menu = MenuState(app)
        #expect(!menu.searchEnabled && !menu.toggleListEnabled && !menu.renameProject)
    }

    @Test("Pendant un clonage : Cloner et Ajouter grises, « Annuler le clonage » actif")
    func menuDuringClone() async throws {
        let rig = try Rig.make()
        let app = AppState(services: rig.services, defaults: testDefaults())
        await app.projects.start()
        app.projects.form.urlText = "https://github.com/mon-compte/demo-lent"
        app.projects.form.parentPath = "/Users/test/Developer"
        app.projects.submitClone()
        #expect(await waitUntil { app.projects.cloneRun?.progress != nil })
        let menu = MenuState(app)
        #expect(!menu.cloneRepository && !menu.addExistingFolder && menu.cancelClone)
        app.projects.cancelClone()
        #expect(await waitUntil { app.projects.cloneRun == nil })
    }

    @Test("Libelles VoiceOver de l'addendum §8.1 : ligne, pastille, progression, etapes")
    func accessibilityLabels() async throws {
        let rig = try Rig.make()
        let ok = try await rig.addProject("atelier-web")
        let lost = try await rig.addProject("carnet", missing: true)
        await rig.model.start()
        let okSummary = try #require(rig.model.allProjects.first { $0.id == ok.id })
        let lostSummary = try #require(rig.model.allProjects.first { $0.id == lost.id })
        #expect(ProjectText.rowAccessibilityLabel(okSummary, cloningPercent: nil) == "atelier-web, mon-compte/atelier-web, 0 conversation")
        #expect(ProjectText.rowAccessibilityLabel(lostSummary, cloningPercent: nil) == "carnet, mon-compte/carnet, 0 conversation. Dossier introuvable")
        #expect(ProjectText.badgeAccessibilityLabel(okSummary) == "atelier-web, 0 conversation")
        #expect(ProjectText.badgeAccessibilityLabel(lostSummary) == "carnet, dossier introuvable")
        #expect(ProjectText.progressAccessibilityValue(.downloading(42)) == "42 %, téléchargement des fichiers")
        #expect(ProjectText.progressAccessibilityValue(.downloading(nil)) == "En cours, durée inconnue")
        let steps = CloneStepRow.rows(for: .downloading(42))
        #expect(steps.map(\.state) == [.done, .current, .upcoming, .upcoming])
        #expect(steps.map { "\($0.title) : \($0.stateText)" } == [
            "Connexion à GitHub : terminé", "Téléchargement des fichiers : en cours", "Préparation du dossier : à venir", "Ajout du projet à Luina Harness : à venir"])
        #expect(CloneStepRow.rows(for: nil).map(\.state) == [.current, .upcoming, .upcoming, .upcoming])
    }

    @Test("Liste du Chat : etiquette de projet lue dans la ligne et la pastille, segment omis sans projet")
    func chatLabels() async throws {
        let rig = try Rig.make()
        let summary = try await rig.services.chat.createConversation(providerID: "anthropic", modelID: "demo-claude-sonnet", title: "Plan")
        let tag = ProjectTag(projectID: UUID(), name: "atelier-web", folderMissing: false)
        let withTag = ConversationRow.accessibilityLabel(summary: summary, modelName: "Claude", snippet: nil, projectTag: tag)
        #expect(withTag.contains(", projet atelier-web. "))
        #expect(!ConversationRow.accessibilityLabel(summary: summary, modelName: "Claude", snippet: nil, projectTag: nil).contains("projet"))
        #expect(ConversationBadgeText.accessibilityLabel(title: "Plan", modelName: "Claude", date: "hier", state: .normal, projectSegment: tag.accessibilitySegment)
            == "Plan, Claude, hier, projet atelier-web")
        #expect(ConversationBadgeText.accessibilityLabel(title: "Plan", modelName: "Claude", date: "hier", state: .generating) == "Plan, réponse en cours")
    }

    @Test("Entitlements du binaire : files.user-selected.read-only present, aucun read-write ni autre acces fichier")
    func entitlements() {
        guard let task = SecTaskCreateFromSelf(nil) else { Issue.record("SecTask indisponible"); return }
        func value(_ key: String) -> Any? { SecTaskCopyValueForEntitlement(task, key as CFString, nil) }
        #expect(value("com.apple.security.files.user-selected.read-only") as? Bool == true)
        #expect(value("com.apple.security.app-sandbox") as? Bool == true)
        #expect(value("com.apple.security.network.client") as? Bool == true)
        for forbidden in ["com.apple.security.files.user-selected.read-write", "com.apple.security.files.downloads.read-write",
                          "com.apple.security.files.all", "com.apple.security.temporary-exception.files.home-relative-path.read-write",
                          "com.apple.security.network.server", "com.apple.security.files.bookmarks.app-scope"] {
            #expect(value(forbidden) == nil, "\(forbidden) ne doit pas etre accorde")
        }
    }
}

// MARK: - Redirection vers Reglages > GitHub (clonage empeche par l'acces)

/// App complete sur les doubles (helper de demonstration, trousseau et transport en memoire) : section Projets active, fenetre
/// principale presente.
@MainActor
private struct RedirectRig {
    static let token = "github_pat_FAKE0123456789ABCDEFGHIJKLMNZ9zQ"
    static let otherToken = "github_pat_FAKEACCESS000000001234"

    let app: AppState
    let helper: DemoProjectHelper
    var projects: ProjectsModel { app.projects }
    var services: HubCoreServices { app.services }

    /// `fast: false` : un echec n'arrive qu'apres ~0,9 s, le temps d'agir PENDANT le clonage.
    static func make(fast: Bool = true) async throws -> RedirectRig {
        let helper = DemoProjectHelper(fast: fast)
        let services = try HubCoreServices.demo(
            slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests4a.drafts.\(UUID().uuidString)", helper: helper)
        let app = AppState(services: services, defaults: testDefaults())
        app.section = .projects
        app.projects.redirectViewPresenceChanged(true)
        makeFrontmost(app.projects)
        await app.github.load()
        await app.projects.start()
        return RedirectRig(app: app, helper: helper)
    }

    func fill(_ keyword: String, name: String? = nil) {
        projects.form.urlText = "https://github.com/mon-compte/demo-\(keyword)"
        projects.form.parentPath = "/Users/test/Developer"
        projects.form.parentLabel = "~/Developer"
        if let name { projects.form.name = name; projects.form.nameEdited = true }
    }

    /// Clonage lance hors feuille et mene jusqu'a son issue.
    func clone(_ keyword: String, name: String? = nil) async {
        projects.form = CloneForm()
        fill(keyword, name: name)
        projects.submitClone()
        await projects.waitForCloneSettlement()
    }

    /// Enregistrement comme depuis Reglages > GitHub (test reussi, puis notification des projets).
    func saveToken(_ value: String = RedirectRig.token) async -> Bool {
        let revision = projects.gitHubTokenRevision
        app.github.saveAndTest(value)
        return await waitUntil { projects.gitHubTokenRevision == revision + 1 && projects.hasGitHubAccount && app.github.state == .valid }
    }

    /// Projet que le cœur a laisse `interrupted` ou `failed`.
    func unfinishedProject(_ state: ProjectCloneState) async throws -> ProjectSnapshot {
        let reserved = try await services.projects.beginClone(
            repository: try RepositoryReference(owner: "mon-compte", name: "demo-ok"), name: nil,
            folderPath: "/Users/test/Developer/demo-ok", folderLabel: "~/Developer/demo-ok",
            partialPath: "/Users/test/Developer/.hub-partial-\(UUID().uuidString)")
        try await services.projects.markClone(reserved.id, state: state, keepPartialPath: false)
        await projects.reload()
        return try #require(projects.allProjects.first { $0.id == reserved.id }?.project)
    }
}

private func actions(of content: CloneProblemContent) -> [CloneProblemContent.Action] {
    [content.primary].compactMap { $0 } + content.secondary
}

@MainActor
@Suite("Clonage empeche : redirection vers Reglages > GitHub")
struct GitHubRedirectTests {
    private static let waitingTitle = "Jeton GitHub enregistré, pas encore essayé"

    @Test("Decision pure : seules les causes d'acces GitHub redirigent ; saisie ouverte pour « introuvable » sans jeton seulement",
          arguments: [false, true])
    func decision(hasToken: Bool) {
        func target(_ problem: CloneProblem) -> GitHubSettingsRedirect? {
            GitHubSettingsRedirect(problem: problem, hasStoredToken: hasToken)
        }
        for cleanup in [CloneCleanup.confirmed, .notConfirmed] {
            #expect(target(.failed(.notFoundOrPrivate, cleanup: cleanup)) == (hasToken ? .reviewToken : .addToken))
            #expect(target(.failed(.tokenRejected, cleanup: cleanup)) == .reviewToken)
            for kind in [CloneFailureKind.network, .destinationExists, .insufficientSpace, .cancelled(cleaned: true),
                         .cancelled(cleaned: false), .other] {
                #expect(target(.failed(kind, cleanup: cleanup)) == nil, "\(kind)")
            }
        }
        #expect(target(.tokenUnavailable) == .reviewToken)
        for problem in [CloneProblem.interruptedByServiceLoss, .interruptedByRestart, .toolsMissing, .serviceUnavailable(.unreachable),
                        .serviceUnavailable(.notInstalled), .serviceUnavailable(.incompatible), .unregistered] {
            #expect(target(problem) == nil, "\(problem)")
            #expect(CloneProblemMessages.contentAwaitingRetry(
                for: problem, context: .init(repository: "a/b", folderName: "b", parentLabel: "~", hasAccount: true)) == nil)
        }
    }

    struct Refusal: Sendable, CustomTestStringConvertible {
        let error: CloneStartError
        let redirect: GitHubSettingsRedirect?
        var testDescription: String { "\(error)" }
    }

    nonisolated static let refusals: [Refusal] = [
        Refusal(error: .tokenRequired, redirect: .reviewToken),
        Refusal(error: .tokenUnreadable, redirect: .reviewToken),
        Refusal(error: .failed(.tokenRejected), redirect: .reviewToken),
        Refusal(error: .failed(.notFoundOrPrivate), redirect: .addToken),
        Refusal(error: .failed(.network), redirect: nil),
        Refusal(error: .failed(.destinationExists), redirect: nil),
        Refusal(error: .failed(.insufficientSpace), redirect: nil),
        Refusal(error: .failed(.cancelled(cleaned: true)), redirect: nil),
        Refusal(error: .failed(.other), redirect: nil),
        Refusal(error: .busy, redirect: nil),
        Refusal(error: .cancelled, redirect: nil),
        Refusal(error: .commandLineToolsMissing, redirect: nil),
        Refusal(error: .helperUnreachable, redirect: nil),
        Refusal(error: .invalidDestination, redirect: nil),
        Refusal(error: .project(.nameEmpty), redirect: nil),
    ]

    @Test("Refus au demarrage (depuis la feuille ou non) : jeton requis ou illisible redirigent, les autres refus jamais",
          arguments: refusals)
    func startRefusal(_ item: Refusal) throws {
        for inSheet in [true, false] {
            let rig = try Rig.make()
            rig.model.isSectionActive = { true }
            rig.model.redirectViewPresenceChanged(true)
            makeFrontmost(rig.model)
            rig.model.sheet = inSheet ? .clone : nil
            let run = CloneRun(
                projectID: nil, repository: try RepositoryReference(owner: "mon-compte", name: "demo"), name: "demo",
                parentPath: "/Users/test/Developer", parentLabel: "~/Developer", folderName: "demo")
            rig.model.handleStartError(item.error, run: run)
            #expect(rig.model.gitHubSettingsRequest?.redirect == item.redirect, "feuille : \(inSheet)")
        }
    }

    @Test("Les autres causes reelles du clonage n'ouvrent rien",
          arguments: ["reseau", "destination", "disque", "annule", "nettoyage", "autre", "crash", "outils", "service"])
    func unrelatedFailures(keyword: String) async throws {
        let rig = try await RedirectRig.make()
        rig.fill(keyword)
        rig.projects.submitClone()
        if keyword == "annule" || keyword == "nettoyage" {
            #expect(await waitUntil { rig.projects.cloneRun?.progress != nil })
            rig.projects.cancelClone()
        }
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.attempt != nil || rig.projects.allProjects.first.map { $0.project.cloneState != .ready } == true,
                "l'echec a bien eu lieu")
        #expect(rig.projects.gitHubSettingsRequest == nil)
        #expect(!rig.app.prepareGitHubSettings() && rig.app.settingsTab == .accounts)
    }

    @Test("Introuvable sans jeton : onglet GitHub, saisie ouverte, une seule ouverture ; ni la reselection ni la carte n'en redemandent")
    func notFoundWithoutToken() async throws {
        let rig = try await RedirectRig.make()
        await rig.clone("introuvable")
        #expect(rig.projects.gitHubSettingsRequest?.redirect == .addToken)
        #expect(rig.app.prepareGitHubSettings())
        #expect(rig.app.settingsTab == .github)
        #expect(await waitUntil { rig.app.github.state == .editing })
        #expect(rig.app.github.tokenEntryHeld, "saisie ouverte, champ retenu jusqu'a un geste de l'utilisateur")
        #expect(!rig.app.prepareGitHubSettings(), "une seule ouverture par echec")

        let attempt = try #require(rig.projects.attempt)
        await rig.projects.select(nil)
        await rig.projects.select(attempt.id)
        let card = rig.projects.content(for: attempt)
        #expect(rig.projects.gitHubSettingsRequest == nil)
        #expect(card.title == "Dépôt introuvable ou inaccessible" && actions(of: card).contains(.openGitHubSettings),
                "la carte reste, avec son bouton vers les Reglages")

        // Nouvel echec : nouvelle ouverture possible ; la saisie deja ouverte est laissee, son champ de nouveau retenu.
        rig.app.github.releaseTokenEntry()
        rig.projects.perform(.retry, attempt: attempt)
        await rig.projects.waitForCloneSettlement()
        #expect(rig.app.prepareGitHubSettings())
        #expect(rig.app.github.tokenEntryHeld && rig.app.github.state == .editing)
    }

    @Test("Avec jeton (introuvable ou refuse) : carte GitHub actuelle, aucune saisie forcee, jeton conserve ; « Reessayer » rouvre",
          arguments: ["introuvable", "jeton"])
    func withToken(keyword: String) async throws {
        let rig = try await RedirectRig.make()
        try #require(await rig.saveToken())
        await rig.clone(keyword)
        let first = try #require(rig.projects.gitHubSettingsRequest)
        #expect(first.redirect == .reviewToken)
        #expect(rig.app.prepareGitHubSettings() && rig.app.settingsTab == .github)
        #expect(rig.app.github.state == .valid && rig.app.github.last4 == "Z9zQ", "aucune saisie forcee")

        let attempt = try #require(rig.projects.attempt)
        let card = rig.projects.content(for: attempt)
        #expect(card.title != Self.waitingTitle, "ce clonage avait le jeton : le refus le concerne")
        if keyword == "introuvable" { #expect(card.message.contains("votre compte GitHub n’y a pas accès")) }

        rig.projects.perform(.retry, attempt: attempt)
        await rig.projects.waitForCloneSettlement()
        let second = try #require(rig.projects.gitHubSettingsRequest)
        #expect(second.id != first.id && second.redirect == .reviewToken)
        #expect(await rig.services.githubAccount.hasStoredToken())
    }

    @Test("Utilisateur sorti de la section Projets pendant le clonage : aucune demande, meme en y revenant",
          arguments: ["introuvable", "jeton"])
    func leftSection(keyword: String) async throws {
        let rig = try await RedirectRig.make()
        rig.fill(keyword)
        rig.projects.submitClone()
        rig.app.section = .chat             // avant que la tache du clonage ne s'execute
        await rig.projects.waitForCloneSettlement()
        let attempt = try #require(rig.projects.attempt)
        #expect(rig.projects.gitHubSettingsRequest == nil)
        rig.app.section = .projects
        await rig.projects.select(nil)
        await rig.projects.select(attempt.id)
        #expect(rig.projects.gitHubSettingsRequest == nil && !rig.app.prepareGitHubSettings())
    }

    @Test("Lancement et reprise d'un clonage interrompu : aucune demande")
    func recoveryAtLaunch() async throws {
        let rig = try await RedirectRig.make()
        _ = try await rig.unfinishedProject(.cloning)
        await rig.projects.start()
        #expect(rig.projects.allProjects.first?.project.cloneState == .interrupted)
        #expect(rig.projects.gitHubSettingsRequest == nil)
    }

    @Test("Jeton ajoute apres « introuvable » : la carte ne l'accuse pas, « Reessayer » relance le MEME clonage avec le jeton")
    func retryAfterAddingToken() async throws {
        let rig = try await RedirectRig.make()
        await rig.clone("introuvable", name: "Mon projet")
        let attempt = try #require(rig.projects.attempt)
        #expect(rig.projects.content(for: attempt).message.contains("Aucun compte GitHub n’est configuré"))
        #expect(rig.app.prepareGitHubSettings())

        var said: [String] = []
        announcementObserver = { said.append($0) }
        defer { announcementObserver = nil }
        try #require(await rig.saveToken())
        #expect(said.contains("Jeton GitHub enregistré. Vous pouvez relancer le clonage."), "\(said)")
        #expect(rig.projects.gitHubSettingsRequest == nil, "enregistrer un jeton n'ouvre rien")

        let card = rig.projects.content(for: attempt)
        #expect(card.title == Self.waitingTitle && card.tone == .information)
        #expect(card.message.contains("mon-compte/demo-introuvable") && !card.message.contains("n’y a pas accès"))
        #expect(card.primary == .retry && card.secondary == [.editAddress, .openGitHubSettings, .close])
        #expect(rig.projects.isEnabled(.retry))

        let started = await rig.helper.mockStartedCloneCount()
        rig.projects.perform(.retry, attempt: attempt)
        await rig.projects.waitForCloneSettlement()
        #expect(await rig.helper.mockStartedCloneCount() == started + 2, "sans jeton, puis avec le jeton enregistre")
        let again = try #require(rig.projects.attempt)
        #expect(again.repository == attempt.repository && again.parentPath == attempt.parentPath && again.name == "Mon projet")
        // Le jeton a servi : la carte peut maintenant parler de ses droits.
        #expect(rig.projects.content(for: again).message.contains("votre compte GitHub n’y a pas accès"))
        #expect(rig.projects.gitHubSettingsRequest?.redirect == .reviewToken)
    }

    @Test("Jeton remplace apres un refus : la carte ne juge pas le nouveau ; jeton supprime ensuite : cas « aucun compte »")
    func replacedThenDeletedToken() async throws {
        let rig = try await RedirectRig.make()
        try #require(await rig.saveToken())
        await rig.clone("introuvable")
        let attempt = try #require(rig.projects.attempt)
        try #require(await rig.saveToken(RedirectRig.otherToken))
        let card = rig.projects.content(for: attempt)
        #expect(card.title == Self.waitingTitle && card.primary == .retry)
        #expect(!card.message.contains("n’y a pas accès"))

        rig.app.github.delete()
        #expect(await waitUntil { !rig.projects.hasGitHubAccount })
        #expect(rig.projects.content(for: attempt).message.contains("Aucun compte GitHub n’est configuré"))
    }

    @Test("Jeton requis depuis la feuille : la saisie est gardee ; apres enregistrement, « Cloner » suffit")
    func tokenRequiredInSheet() async throws {
        let rig = try await RedirectRig.make()
        try #require(await rig.saveToken())
        await rig.projects.presentClone()
        try await rig.services.githubAccount.delete()       // jeton disparu sans que l'app le sache encore
        rig.fill("ok", name: "Mon projet")
        rig.projects.submitClone()
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.sheet == .clone && rig.projects.form.startProblem == .token)
        #expect(rig.projects.gitHubSettingsRequest?.redirect == .reviewToken)
        #expect(rig.app.prepareGitHubSettings() && rig.app.settingsTab == .github)
        #expect(rig.app.github.state != .editing)

        try #require(await rig.saveToken())
        #expect(rig.projects.form.startProblem == nil, "le refus affiche n'a plus lieu d'etre")
        #expect(rig.projects.form.urlText == "https://github.com/mon-compte/demo-ok" && rig.projects.form.name == "Mon projet")
        rig.projects.submitClone()
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.allProjects.map(\.project.name) == ["Mon projet"])
        #expect(rig.projects.allProjects.first?.project.cloneState == .ready)
    }

    @Test("« Recommencer » refuse faute de jeton : apres enregistrement, « Reessayer » reprend la MEME ligne, sans doublon")
    func restartRefusedThenRetried() async throws {
        let rig = try await RedirectRig.make()
        let project = try await rig.unfinishedProject(.interrupted)
        try #require(await rig.saveToken())
        try await rig.services.githubAccount.delete()
        rig.projects.restart(project)
        await rig.projects.waitForCloneSettlement()
        let attempt = try #require(rig.projects.attempt)
        #expect(attempt.problem == .tokenUnavailable && attempt.restarting == project.id)
        #expect(rig.app.prepareGitHubSettings())

        try #require(await rig.saveToken())
        #expect(rig.projects.content(for: attempt).primary == .retry)
        rig.projects.perform(.retry, attempt: attempt)
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.alertMessage == nil && rig.projects.attempt == nil)
        #expect(rig.projects.allProjects.map(\.id) == [project.id])
        #expect(rig.projects.allProjects.first?.project.cloneState == .ready)
    }

    @Test("Carte portee par un projet : meme redirection, jeton ajoute jamais accuse, « Reessayer » reprend ce projet")
    func projectCard() async throws {
        let rig = try await RedirectRig.make()
        let project = try await rig.unfinishedProject(.failed)
        // Le cœur ne laisse une telle carte que si le retrait de la reservation echoue : on la pose par le chemin d'issue du modele.
        let run = CloneRun(
            projectID: project.id, repository: try RepositoryReference(owner: "mon-compte", name: "demo-ok"), name: project.name,
            parentPath: "/Users/test/Developer", parentLabel: "~/Developer", folderName: "demo-ok")
        await rig.projects.settleProblem(run, .failed(.notFoundOrPrivate), wasSelected: true)
        #expect(rig.projects.attempt == nil)
        #expect(rig.projects.content(for: project).message.contains("Aucun compte GitHub n’est configuré"))
        #expect(rig.projects.gitHubSettingsRequest?.redirect == .addToken)
        #expect(rig.app.prepareGitHubSettings())

        try #require(await rig.saveToken())
        let card = rig.projects.content(for: project)
        #expect(card.title == Self.waitingTitle && !card.message.contains("n’y a pas accès"))
        #expect(card.primary == .retry && card.secondary == [.openGitHubSettings, .close])

        rig.projects.restart(project)                       // action « Reessayer » de la carte du projet
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.allProjects.map(\.id) == [project.id])
        #expect(rig.projects.allProjects.first?.project.cloneState == .ready)
    }

    @Test("App masquee (⌘H) : rien ne s'ouvre, la demande est abandonnee et jamais rejouee, la carte d'echec reste")
    func hiddenApp() async throws {
        let rig = try await RedirectRig.make()
        var hidden = true
        rig.projects.isAppHidden = { hidden }
        await rig.clone("introuvable")
        #expect(rig.projects.gitHubSettingsRequest == nil && !rig.app.prepareGitHubSettings())
        #expect(rig.app.settingsTab == .accounts && rig.app.github.state == .notConfigured)
        let attempt = try #require(rig.projects.attempt)
        #expect(actions(of: rig.projects.content(for: attempt)).contains(.openGitHubSettings))

        hidden = false
        #expect(rig.projects.gitHubSettingsRequest == nil, "afficher l'app ne rejoue rien")
        rig.projects.perform(.retry, attempt: attempt)
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.gitHubSettingsRequest?.redirect == .addToken)
    }

    @Test("App inactive, Reglages ou autre fenetre au clavier, ou aucune : aucune demande, jamais differee ; la carte reste")
    func notFrontmost() async throws {
        let rig = try await RedirectRig.make()
        let main = try #require(rig.projects.mainWindow)
        let settings = makeHiddenWindow()
        var active = false
        var key: NSWindow? = main
        rig.projects.isAppActive = { active }
        rig.projects.keyWindow = { key }

        await rig.clone("introuvable")
        #expect(rig.projects.gitHubSettingsRequest == nil && !rig.app.prepareGitHubSettings(), "app inactive")
        active = true
        #expect(rig.projects.gitHubSettingsRequest == nil, "revenir au premier plan ne rejoue rien")

        for (other, label) in [(settings as NSWindow?, "Reglages ou autre fenetre"), (nil, "aucune fenetre au clavier")] {
            key = other
            await rig.clone("introuvable")
            #expect(rig.projects.gitHubSettingsRequest == nil && !rig.app.prepareGitHubSettings(), "\(label)")
        }
        key = main
        #expect(rig.projects.gitHubSettingsRequest == nil, "revenir a la fenetre principale ne rejoue rien")
        #expect(rig.app.settingsTab == .accounts && rig.app.github.state == .notConfigured && !rig.app.github.tokenEntryHeld)
        let attempt = try #require(rig.projects.attempt)
        #expect(actions(of: rig.projects.content(for: attempt)).contains(.openGitHubSettings), "la carte reste")

        // Fenetre principale inconnue : rien non plus.
        rig.projects.mainWindow = nil
        await rig.clone("introuvable")
        #expect(rig.projects.gitHubSettingsRequest == nil)
    }

    @Test("Feuille attachee a la fenetre principale (clonage), meme imbriquee : redirection ; feuille d'une autre fenetre : rien",
          arguments: [false, true])
    func sheets(startRefused: Bool) async throws {
        let rig = try await RedirectRig.make()
        if startRefused {
            try #require(await rig.saveToken())
            await rig.projects.presentClone()
            try await rig.services.githubAccount.delete()       // jeton disparu sans que l'app le sache encore
        }
        let main = try #require(rig.projects.mainWindow)
        let other = makeHiddenWindow()
        // Vraies feuilles AppKit, transparentes ; les fenetres porteuses ne sont jamais mises a l'ecran.
        let sheet = makeHiddenWindow(), nested = makeHiddenWindow(), elsewhere = makeHiddenWindow()
        main.beginSheet(sheet) { _ in }
        sheet.beginSheet(nested) { _ in }
        other.beginSheet(elsewhere) { _ in }
        defer {
            sheet.endSheet(nested)
            main.endSheet(sheet)
            other.endSheet(elsewhere)
            [nested, sheet, elsewhere].forEach { $0.orderOut(nil) }
        }
        try #require(sheet.sheetParent === main && nested.sheetParent === sheet)

        for (key, expected) in [(elsewhere, false), (sheet, true), (nested, true)] {
            rig.projects.keyWindow = { key }
            if startRefused {
                rig.fill("ok")
                rig.projects.submitClone()
                await rig.projects.waitForCloneSettlement()
                #expect(rig.projects.sheet == .clone && rig.projects.form.startProblem == .token)
            } else {
                await rig.clone("introuvable")
            }
            #expect((rig.projects.gitHubSettingsRequest != nil) == expected, "\(expected)")
            _ = rig.app.prepareGitHubSettings()
        }
    }

    @Test("Vue de redirection absente : aucune demande ; une demande non prise est abandonnee quand la vue part ou revient")
    func withoutRedirectView() async throws {
        let rig = try await RedirectRig.make()
        await rig.clone("introuvable")
        #expect(rig.projects.gitHubSettingsRequest != nil)
        rig.projects.redirectViewPresenceChanged(false)
        #expect(rig.projects.gitHubSettingsRequest == nil)
        await rig.clone("introuvable")
        #expect(rig.projects.gitHubSettingsRequest == nil && rig.projects.attempt != nil)
        rig.projects.redirectViewPresenceChanged(true)
        #expect(rig.projects.gitHubSettingsRequest == nil && !rig.app.prepareGitHubSettings())
    }

    @Test("Jeton enregistre pendant un clonage lance sans jeton : ni redirection ni annonce « verifier le jeton »")
    func tokenSavedDuringCloneWithoutToken() async throws {
        let rig = try await RedirectRig.make(fast: false)
        rig.fill("introuvable")
        rig.projects.submitClone()
        try #require(await waitUntil { rig.projects.cloneRun != nil })
        try #require(await rig.saveToken())
        try #require(rig.projects.cloneRun != nil, "jeton enregistre avant l'issue du clonage")
        var said: [String] = []
        announcementObserver = { said.append($0) }
        defer { announcementObserver = nil }
        await rig.projects.waitForCloneSettlement()
        #expect(rig.projects.gitHubSettingsRequest == nil)
        #expect(said.contains("Clonage échoué : Dépôt introuvable ou inaccessible"), "\(said)")
        let attempt = try #require(rig.projects.attempt)
        #expect(rig.projects.content(for: attempt).title == Self.waitingTitle)
    }

    @Test("La redirection suit l'acces de CE clonage : jeton remplace ou non utilise, rien ; supprime entre-temps, en ajouter un")
    func redirectFollowsCloneCredential() async throws {
        let rig = try await RedirectRig.make()
        try #require(await rig.saveToken())
        var run = CloneRun(
            projectID: nil, repository: try RepositoryReference(owner: "mon-compte", name: "demo"), name: "demo",
            parentPath: "/Users/test/Developer", parentLabel: "~/Developer", folderName: "demo")
        run.credential = CloneCredentialContext(usedStoredToken: true, tokenRevision: rig.projects.gitHubTokenRevision)
        try #require(await rig.saveToken(RedirectRig.otherToken))      // remplace pendant le clonage
        for problem in [CloneProblem.failed(.tokenRejected), .failed(.notFoundOrPrivate)] {
            await rig.projects.settleProblem(run, problem, wasSelected: true)
            #expect(rig.projects.gitHubSettingsRequest == nil, "jeton remplace : \(problem)")
        }

        run.credential = CloneCredentialContext(usedStoredToken: false, tokenRevision: rig.projects.gitHubTokenRevision)
        await rig.projects.settleProblem(run, .failed(.notFoundOrPrivate), wasSelected: true)
        #expect(rig.projects.gitHubSettingsRequest == nil, "jeton present, jamais utilise par ce clonage")

        run.credential = CloneCredentialContext(usedStoredToken: true, tokenRevision: rig.projects.gitHubTokenRevision)
        rig.app.github.delete()
        try #require(await waitUntil { !rig.projects.hasGitHubAccount })
        await rig.projects.settleProblem(run, .failed(.notFoundOrPrivate), wasSelected: true)
        #expect(rig.projects.gitHubSettingsRequest?.redirect == .addToken, "jeton supprime pendant le clonage")
    }

    @Test("Carte portee par un projet : aucune action sans effet, meme en principale",
          arguments: [CloneFailureKind.notFoundOrPrivate, .destinationExists, .insufficientSpace])
    func projectCardHasOnlyWorkingActions(kind: CloneFailureKind) async throws {
        let rig = try await RedirectRig.make()
        let project = try await rig.unfinishedProject(.failed)
        let run = CloneRun(
            projectID: project.id, repository: try RepositoryReference(owner: "mon-compte", name: "demo-ok"), name: project.name,
            parentPath: "/Users/test/Developer", parentLabel: "~/Developer", folderName: "demo-ok")
        await rig.projects.settleProblem(run, .failed(kind), wasSelected: true)
        let card = rig.projects.content(for: project)
        // Les actions que la vue du projet traite (`ProjectContentView`).
        let handled: [CloneProblemContent.Action] = [.restart, .retry, .removeFromList, .close, .openGitHubSettings, .recheckService,
                                                     .copyDiagnostic, .revealInFinder]
        #expect(card.primary != nil && actions(of: card).allSatisfy(handled.contains), "\(actions(of: card))")
        if kind == .notFoundOrPrivate { #expect(card.primary == .openGitHubSettings && card.secondary == [.close]) }
    }

    @Test("Carte portee par un projet : le texte ne demande jamais une action absente de ses boutons ; l'essai garde ses textes",
          arguments: [false, true])
    func projectCardTexts(hasToken: Bool) async throws {
        let rig = try await RedirectRig.make()
        if hasToken { try #require(await rig.saveToken()) }
        let project = try await rig.unfinishedProject(.failed)
        var run = CloneRun(
            projectID: project.id, repository: try RepositoryReference(owner: "mon-compte", name: "demo-ok"), name: project.name,
            parentPath: "/Users/test/Developer", parentLabel: "~/Developer", folderName: "demo-ok")
        run.credential = CloneCredentialContext(usedStoredToken: hasToken, tokenRevision: rig.projects.gitHubTokenRevision)
        let gone = ["Choisissez un autre nom", "choisissez un autre disque", "Vérifiez l’adresse"]
        let context = CloneProblemContext(
            repository: "mon-compte/demo-ok", folderName: "demo-ok", parentLabel: "~/Developer", hasAccount: hasToken)
        let kinds: [CloneFailureKind] = [.notFoundOrPrivate, .destinationExists, .insufficientSpace, .other]
        for kind in kinds {
            await rig.projects.settleProblem(run, .failed(kind), wasSelected: true)
            let card = rig.projects.content(for: project)
            #expect(!gone.contains { card.message.contains($0) }, "\(kind) : \(card.message)")
            let original = CloneProblemMessages.content(for: .failed(kind), context: context)
            #expect(card.title == original.title && card.tone == original.tone)
            #expect(gone.contains { original.message.contains($0) }, "feuille et essai local : texte inchange (\(kind))")
            // Le texte ne nomme un bouton que s'il est la.
            if card.message.contains("« Fermer »") { #expect(actions(of: card).contains(.close), "\(kind)") }
            if card.message.contains("réessayez") { #expect(actions(of: card).contains(.retry), "\(kind)") }
        }
    }

    @Test("Les nouveaux textes ont leur traduction anglaise dans l'app")
    func englishStrings() throws {
        let path = try #require(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: path))
        for key in ["Jeton GitHub enregistré, pas encore essayé",
                    "Jeton GitHub enregistré. Vous pouvez relancer le clonage.",
                    "Le clonage de « %@ » a échoué sans avoir essayé ce jeton. Réessayez : l’adresse, la destination et le nom du projet sont conservés.",
                    "Ouverture de Réglages > GitHub pour ajouter un jeton. Activez le champ du jeton pour le saisir.",
                    "Ouverture de Réglages > GitHub pour vérifier le jeton.",
                    "Cliquez pour saisir le jeton", "Activez pour saisir le jeton.", "Réponse du fournisseur :",
                    "%@ : requête refusée par le fournisseur, clé non enregistrée", "%@ : requête refusée par le fournisseur",
                    "%@ : clé sans espace de travail", "Nouvelle clé enregistrée",
                    "Une nouvelle clé d’API %@ est enregistrée. Réessayez pour obtenir la réponse. Votre message est conservé.",
                    "GitHub ne trouve pas « %@ », ou votre compte GitHub n’y a pas accès. Vérifiez les droits du jeton sur ce dépôt. Si l’adresse est erronée, choisissez « Fermer », puis clonez de nouveau avec la bonne adresse.",
                    "GitHub ne trouve pas « %@ », ou ce dépôt est privé et vous n’y avez pas accès. Aucun compte GitHub n’est configuré. Pour un dépôt privé, ajoutez un compte GitHub qui y a accès. Si l’adresse est erronée, choisissez « Fermer », puis clonez de nouveau avec la bonne adresse.",
                    "Le dossier « %@ » existe déjà dans « %@ » et n’est pas vide. Luina Harness ne l’écrase jamais et ne l’a pas modifié. « Fermer » retire ce projet de la liste sans toucher aux fichiers ; vous pourrez ensuite cloner le dépôt dans un autre dossier.",
                    "Il n’y a pas assez d’espace libre sur ce Mac pour copier ce dépôt. Libérez de l’espace, puis réessayez. Pour utiliser un autre disque, choisissez « Fermer », puis clonez de nouveau le dépôt.",
                    "Une erreur inattendue est survenue. Vérifiez votre connexion, puis réessayez."] {
            let value = english.localizedString(forKey: key, value: "absent", table: nil)
            #expect(value != "absent" && value != key, "\(key)")
        }
    }
}
