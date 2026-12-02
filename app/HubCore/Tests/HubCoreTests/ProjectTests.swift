import Foundation
import Testing
import SwiftData
import Synchronization
@testable import HubCore
import HubShared

private func makeServices() throws -> (container: ModelContainer, store: ProjectStore, service: ProjectService, chat: ConversationStore) {
    let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
    let store = ProjectStore(modelContainer: container)
    return (container, store, ProjectService(store: store), ConversationStore(modelContainer: container))
}

private func repo(_ owner: String = "acme", _ name: String = "widgets") throws -> RepositoryReference {
    try RepositoryReference.parse("https://github.com/\(owner)/\(name)")
}

private let identityA = FolderIdentity(device: 16_777_231, inode: 1001)

@discardableResult
private func addProject(
    _ service: ProjectService, owner: String = "acme", name: String = "widgets", display: String? = nil,
    folder: String? = nil, identity: FolderIdentity? = identityA
) async throws -> ProjectSnapshot {
    try await service.add(
        repository: repo(owner, name), name: display, folderPath: folder ?? "/Users/test/\(owner)/\(name)",
        folderLabel: "~/\(owner)/\(name)", folderIdentity: identity, createdByHub: true
    )
}

// MARK: - Regles de nom

@Suite("Projets : regles de nom")
struct ProjectRulesTests {
    @Test("Bordures ignorees, 1 a 60 caracteres, controle interne refuse")
    func names() throws {
        #expect(try ProjectRules.normalize(name: "  Mon projet \n") == "Mon projet")
        #expect(try ProjectRules.normalize(name: "x") == "x")
        #expect(try ProjectRules.normalize(name: String(repeating: "é", count: 60)).count == 60)
        #expect(throws: ProjectError.nameEmpty) { try ProjectRules.normalize(name: "  \n\t ") }
        #expect(throws: ProjectError.nameEmpty) { try ProjectRules.normalize(name: "") }
        #expect(throws: ProjectError.nameTooLong(length: 61)) { try ProjectRules.normalize(name: String(repeating: "a", count: 61)) }
        #expect(throws: ProjectError.nameTooLong(length: 61)) { try ProjectRules.normalize(name: "  " + String(repeating: "a", count: 61) + "  ") }
        #expect(throws: ProjectError.nameContainsControlCharacters) { try ProjectRules.normalize(name: "a\nb") }
        #expect(throws: ProjectError.nameContainsControlCharacters) { try ProjectRules.normalize(name: "a\u{0}b") }
        #expect(try ProjectRules.normalize(name: "👩‍👩‍👧‍👦 Famille").count == 9, "les emojis composes comptent comme un caractere")
    }

    @Test("Nom par defaut : nom du depot, tronque a 60")
    func defaultName() throws {
        #expect(ProjectRules.defaultName(for: try repo("a", "widgets")) == "widgets")
        #expect(ProjectRules.defaultName(for: try repo("a", String(repeating: "r", count: 100))).count == 60)
    }
}

// MARK: - Store et service

@Suite("Projets : stockage, doublons, renommage, rattachement, suppression")
struct ProjectStoreTests {
    @Test("Creation : instantane complet, nom par defaut, nom saisi normalise ; aucun chemin dans l'URL d'origine")
    func create() async throws {
        let (_, _, service, _) = try makeServices()
        let first = try await addProject(service)
        #expect(first.name == "widgets" && first.repoKey == "acme/widgets" && first.originURL == "https://github.com/acme/widgets")
        #expect(first.folderIdentity == identityA && first.cloneState == .ready && first.folderState == .available)
        #expect(first.configTrust == .notLoaded && first.nativeSandbox)
        let second = try await addProject(service, owner: "acme", name: "gadgets", display: "  Mes gadgets ")
        #expect(second.name == "Mes gadgets")
        #expect(try await service.project(id: first.id) == first)
    }

    @Test("Ajout depuis une adresse saisie : adresse refusee = erreur typee ; identifiants refuses")
    func addFromURL() async throws {
        let (_, _, service, _) = try makeServices()
        await #expect(throws: ProjectError.invalidRepository(.embeddedCredentials)) {
            try await service.add(repositoryURL: "https://u:p@github.com/a/b", folderPath: "/x", folderLabel: "x", folderIdentity: nil, createdByHub: true)
        }
        await #expect(throws: ProjectError.invalidRepository(.unsupportedHost)) {
            try await service.add(repositoryURL: "https://gitlab.com/a/b", folderPath: "/x", folderLabel: "x", folderIdentity: nil, createdByHub: true)
        }
        let ok = try await service.add(repositoryURL: "https://github.com/a/b.git", folderPath: "/x", folderLabel: "x", folderIdentity: nil, createdByHub: false)
        #expect(ok.repoKey == "a/b" && !ok.createdByHub)
        #expect(try await service.projects().count == 1)
    }

    @Test("Unicite : meme depot (casse differente) ou meme dossier refuse avec le projet existant ; une seule ligne")
    func uniqueness() async throws {
        let (container, _, service, _) = try makeServices()
        let first = try await addProject(service, display: "Premier")
        await #expect(throws: ProjectError.duplicateRepository(existingID: first.id, existingName: "Premier")) {
            try await addProject(service, owner: "ACME", name: "Widgets", folder: "/ailleurs")
        }
        await #expect(throws: ProjectError.duplicateFolder(existingID: first.id, existingName: "Premier")) {
            try await addProject(service, owner: "autre", name: "depot", folder: first.folderPath)
        }
        #expect(try await MainActor.run { try container.mainContext.fetchCount(FetchDescriptor<ProjectEntity>()) } == 1)
        // messages exploitables
        let message = ProjectError.duplicateRepository(existingID: first.id, existingName: "Premier").errorDescription
        #expect(message?.contains("Premier") == true)
    }

    @Test("Creations simultanees du meme depot : une seule reussit")
    func concurrentCreation() async throws {
        let (container, _, service, _) = try makeServices()
        let results = await withTaskGroup(of: Bool.self) { group in
            for index in 0..<8 {
                group.addTask { (try? await addProject(service, folder: "/dossier/\(index)")) != nil }
            }
            var successes = 0
            for await ok in group where ok { successes += 1 }
            return successes
        }
        #expect(results == 1)
        #expect(try await MainActor.run { try container.mainContext.fetchCount(FetchDescriptor<ProjectEntity>()) } == 1)
    }

    @Test("Filet SwiftData : la contrainte d'unicite fusionne au lieu de lever (d'ou le controle explicite du store)")
    @MainActor
    func swiftDataConstraintMergesSilently() throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let context = ModelContext(container)
        for index in 0..<2 {
            context.insert(ProjectEntity(
                name: "n\(index)", repoOwner: "a", repoName: "b", repoKey: "a/b", originDisplay: "https://github.com/a/b",
                folderPath: "/p\(index)", folderLabel: "p", folderIdentity: nil, createdByHub: true
            ))
        }
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ProjectEntity>()) == 1, "contrainte active : jamais deux projets pour un meme repoKey")
    }

    @Test("Tri par nom (casse et accents ignores, nombres naturels), recherche par nom, doublons de nom autorises")
    func listAndSearch() async throws {
        let (_, _, service, _) = try makeServices()
        for (index, name) in ["bravo", "Alpha", "école", "Zèbre", "Projet 10", "Projet 2", "alpha"].enumerated() {
            try await addProject(service, owner: "o", name: "r\(index)", display: name)
        }
        let names = try await service.projects().map(\.project.name)
        // « Alpha » et « alpha » sont equivalents pour le tri ; leur ordre mutuel depend de la locale, il est seulement deterministe.
        #expect(Set(names[0...1]) == ["Alpha", "alpha"])
        #expect(Array(names[2...]) == ["bravo", "école", "Projet 2", "Projet 10", "Zèbre"])
        #expect(try await service.projects(matching: "ecole").map(\.project.name) == ["école"])
        #expect(try await service.projects(matching: "  ALPHA ").map(\.project.name).count == 2)
        #expect(try await service.projects(matching: "o/r3").count == 1, "recherche aussi par proprietaire/depot")
        #expect(try await service.projects(matching: "introuvable").isEmpty)
        #expect(try await service.projects(matching: "   ").count == 7)
    }

    @Test("Lecture depuis le cache local : les projets survivent a la reouverture du magasin disque")
    func persistsOnDisk() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "hub-proj-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Hub.store")
        let id: UUID
        do {
            let service = ProjectService(store: ProjectStore(modelContainer: try HubCoreServices.makeContainer(storeURL: url)))
            id = try await addProject(service, display: "Persistant").id
        }
        let service = ProjectService(store: ProjectStore(modelContainer: try HubCoreServices.makeContainer(storeURL: url)))
        let list = try await service.projects()
        #expect(list.map(\.id) == [id] && list.first?.project.name == "Persistant" && list.first?.project.folderIdentity == identityA)
    }

    @Test("Renommage : normalise, borne 60, inconnu, doublon de nom permis, dates mises a jour")
    func rename() async throws {
        let ticks = Counter()
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let service = ProjectService(store: ProjectStore(modelContainer: container), now: { Date(timeIntervalSince1970: Double(1_000 + ticks.next())) })
        let project = try await addProject(service, display: "Ancien")
        let renamed = try await service.rename(project.id, to: "  Nouveau  ")
        #expect(renamed.name == "Nouveau" && renamed.updatedAt > project.updatedAt && renamed.repoKey == project.repoKey)
        #expect(try await service.rename(project.id, to: String(repeating: "n", count: 60)).name.count == 60)
        await #expect(throws: ProjectError.nameTooLong(length: 61)) { try await service.rename(project.id, to: String(repeating: "n", count: 61)) }
        await #expect(throws: ProjectError.nameEmpty) { try await service.rename(project.id, to: " ") }
        await #expect(throws: ProjectError.projectNotFound) { try await service.rename(UUID(), to: "x") }
        let other = try await addProject(service, owner: "b", name: "c", display: "Autre")
        #expect(try await service.rename(other.id, to: String(repeating: "n", count: 60)).name.count == 60, "deux projets au meme nom : permis")
        #expect(try await service.project(id: project.id)?.name.count == 60)
    }

    @Test("Rattachement et detachement d'une conversation ; erreurs typees ; deplacement entre projets")
    func attachDetach() async throws {
        let (_, _, service, chat) = try makeServices()
        let a = try await addProject(service, owner: "o", name: "a")
        let b = try await addProject(service, owner: "o", name: "b")
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m", title: "C")
        try await service.attach(conversation: conversation.id, to: a.id)
        #expect(try await service.conversationIDs(in: a.id) == [conversation.id])
        try await service.attach(conversation: conversation.id, to: b.id)
        #expect(try await service.conversationIDs(in: a.id).isEmpty)
        #expect(try await service.conversationIDs(in: b.id) == [conversation.id])
        #expect(try await service.projects().first { $0.id == b.id }?.conversationCount == 1)
        try await service.detach(conversation: conversation.id)
        try await service.detach(conversation: conversation.id) // idempotent
        #expect(try await service.conversationIDs(in: b.id).isEmpty)
        await #expect(throws: ProjectError.conversationNotFound) { try await service.attach(conversation: UUID(), to: a.id) }
        await #expect(throws: ProjectError.projectNotFound) { try await service.attach(conversation: conversation.id, to: UUID()) }
        await #expect(throws: ProjectError.conversationNotFound) { try await service.detach(conversation: UUID()) }
    }

    @Test("Suppression d'un projet : conversations detachees (jamais supprimees), messages intacts, consentement supprime")
    func deleteDetaches() async throws {
        let (container, _, service, chat) = try makeServices()
        let doomed = try await addProject(service, owner: "o", name: "doomed")
        let kept = try await addProject(service, owner: "o", name: "kept")
        let c1 = try await chat.createConversation(providerID: "mock", modelID: "m", title: "Un")
        let c2 = try await chat.createConversation(providerID: "mock", modelID: "m", title: "Deux")
        let c3 = try await chat.createConversation(providerID: "mock", modelID: "m", title: "Trois")
        try await chat.appendMessage(to: c1.id, role: .user, text: "garde-moi")
        for c in [c1, c2] { try await service.attach(conversation: c.id, to: doomed.id) }
        try await service.attach(conversation: c3.id, to: kept.id)
        try await service.grantConsent(projectID: doomed.id, observed: ConsentObservation(originURL: doomed.originURL, folderIdentity: identityA, configTrust: .notLoaded, nativeSandbox: true))

        #expect(try await service.remove(doomed.id) == 2)
        #expect(try await service.project(id: doomed.id) == nil)
        #expect(try await service.consents().isEmpty)
        let conversations = try await chat.conversations()
        #expect(Set(conversations.map(\.id)) == [c1.id, c2.id, c3.id], "aucune conversation supprimee")
        let snapshot = try #require(try await chat.snapshot(of: c1.id))
        #expect(snapshot.messages.map(\.text) == ["garde-moi"])
        let projectIDs = try await MainActor.run {
            try container.mainContext.fetch(FetchDescriptor<ConversationEntity>()).reduce(into: [UUID: UUID?]()) { $0[$1.id] = $1.projectID }
        }
        #expect(projectIDs[c1.id] == .some(nil) && projectIDs[c2.id] == .some(nil) && projectIDs[c3.id] == .some(kept.id))
        await #expect(throws: ProjectError.projectNotFound) { try await service.remove(doomed.id) }
    }

    @Test("Suppression ATOMIQUE : une interruption avant l'enregistrement ne change rien (projet, liens, consentement)")
    func deleteIsAtomic() async throws {
        let (_, store, service, chat) = try makeServices()
        let project = try await addProject(service)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m", title: "C")
        try await service.attach(conversation: conversation.id, to: project.id)
        try await service.grantConsent(projectID: project.id, observed: ConsentObservation(originURL: project.originURL, folderIdentity: identityA, configTrust: .notLoaded, nativeSandbox: true))

        struct Interruption: Error {}
        await #expect(throws: ProjectError.storageFailed) { try await store.delete(project.id, beforeSave: { throw Interruption() }) }
        #expect(try await service.project(id: project.id) == project)
        #expect(try await service.conversationIDs(in: project.id) == [conversation.id])
        #expect(try await service.consents().count == 1)
        // et la suppression reelle reussit ensuite
        #expect(try await service.remove(project.id) == 1)
    }
}

/// Horloge deterministe de test (Mutex : pas de `@unchecked Sendable`).
final class Counter: Sendable {
    private let value = Mutex(0)
    func next() -> Int { value.withLock { $0 += 1; return $0 } }
}

// MARK: - Consentement par projet (F-01)

private func observation(
    _ origin: String = "https://github.com/acme/widgets", identity: FolderIdentity? = identityA, trust: ConfigTrustLevel = .notLoaded,
    sandbox: Bool = true, text: Int = ConsentRules.currentTextVersion
) -> ConsentObservation {
    ConsentObservation(originURL: origin, folderIdentity: identity, configTrust: trust, nativeSandbox: sandbox, textVersion: text)
}

@Suite("Consentement par projet : regles pures et service")
struct ConsentTests {
    private func granted(trust: ConfigTrustLevel = .notLoaded, sandbox: Bool = true) async throws -> (ProjectService, ProjectSnapshot) {
        let (_, _, service, _) = try makeServices()
        let project = try await addProject(service)
        try await service.grantConsent(projectID: project.id, observed: observation(trust: trust, sandbox: sandbox))
        return (service, project)
    }

    @Test("Sans accord : invalide (noConsent) ; avec accord et etat inchange : valide")
    func validAndMissing() async throws {
        let (_, _, service, _) = try makeServices()
        let project = try await addProject(service)
        #expect(try await service.consentStatus(projectID: project.id, observed: observation()) == .invalid(.noConsent))
        let record = try await service.grantConsent(projectID: project.id, observed: observation())
        #expect(record.projectID == project.id && record.textVersion == ConsentRules.currentTextVersion && record.configTrust == .notLoaded && record.nativeSandbox)
        #expect(try await service.consentStatus(projectID: project.id, observed: observation()) == .valid)
        #expect(try await service.consentStatus(projectID: project.id, observed: observation("https://github.com/Acme/Widgets.git")) == .valid,
                "meme origine ecrite autrement (casse, .git) : toujours valide")
    }

    @Test("Invalidation : changement d'origine")
    func originChange() async throws {
        let (service, project) = try await granted()
        for other in ["https://github.com/attacker/widgets", "https://github.com/acme/other", "https://gitlab.com/acme/widgets", "git@evil.example:acme/widgets.git"] {
            #expect(try await service.consentStatus(projectID: project.id, observed: observation(other)) == .invalid(.originChanged), "\(other)")
        }
    }

    @Test("Invalidation : changement d'identite du dossier (peripherique, inode, inconnue)")
    func folderChange() async throws {
        let (service, project) = try await granted()
        for identity in [FolderIdentity(device: identityA.device, inode: 2002), FolderIdentity(device: 1, inode: identityA.inode), nil] {
            #expect(try await service.consentStatus(projectID: project.id, observed: observation(identity: identity)) == .invalid(.folderChanged))
        }
    }

    @Test("Invalidation : nouvelle version du texte")
    func textVersion() async throws {
        let (service, project) = try await granted()
        let next = ConsentRules.currentTextVersion + 1
        #expect(try await service.consentStatus(projectID: project.id, observed: observation(text: next)) == .invalid(.textVersionChanged))
        #expect(try await service.consentStatus(projectID: project.id, observed: observation(text: 0)) == .invalid(.textVersionChanged))
    }

    @Test("Invalidation : niveau de confiance affaibli ; renforce = reste valide")
    func trust() async throws {
        let (service, project) = try await granted(trust: .notLoaded)
        #expect(try await service.consentStatus(projectID: project.id, observed: observation(trust: .repository)) == .invalid(.trustWeakened))
        #expect(try await service.consentStatus(projectID: project.id, observed: observation(trust: .isolated)) == .valid)
        let (strict, p2) = try await granted(trust: .isolated)
        #expect(try await strict.consentStatus(projectID: p2.id, observed: observation(trust: .notLoaded)) == .invalid(.trustWeakened))
        // `repository` (non livre en v1, E12) n'est jamais valide a l'observation, quel que soit l'accord.
        let (loose, p3) = try await granted(trust: .notLoaded)
        for level in ConfigTrustLevel.activable { #expect(try await loose.consentStatus(projectID: p3.id, observed: observation(trust: level)) == .valid) }
        #expect(try await loose.consentStatus(projectID: p3.id, observed: observation(trust: .repository)) == .invalid(.trustWeakened))
    }

    @Test("« Confiance au depot » (repository) : jamais activable, accord refuse ; ancien accord stocke jamais valide ; correspondance avec le contrat helper")
    func repositoryTrustNeverActivable() async throws {
        #expect(ConfigTrustLevel.activable == [.isolated, .notLoaded])
        #expect(!ConfigTrustLevel.repository.isActivable && ConfigTrustLevel.repository.helperLevel == nil)
        #expect(ConfigTrustLevel.allCases.compactMap(\.helperLevel) == RepositoryConfigTrust.allCases)
        for level in RepositoryConfigTrust.allCases { #expect(ConfigTrustLevel(helperLevel: level).helperLevel == level) }

        let (_, store, service, _) = try makeServices()
        let project = try await addProject(service)
        await #expect(throws: ProjectError.configTrustNotAvailable) {
            try await service.grantConsent(projectID: project.id, observed: observation(trust: .repository))
        }
        #expect(try await service.consents().isEmpty, "aucun accord ecrit")
        // Un enregistrement ancien (schema V3 deja ecrit avec `repository`) reste lisible mais ne rend jamais rien valide.
        let legacy = ConsentRecord(projectID: project.id, repoKey: "acme/widgets", originHash: ConsentRules.originIdentity(of: "https://github.com/acme/widgets").hash,
                                   folderIdentity: identityA, textVersion: ConsentRules.currentTextVersion, configTrust: .repository, nativeSandbox: true, grantedAt: .now)
        try await store.saveConsent(legacy)
        #expect(try await service.consents().first?.configTrust == .repository)
        for level in ConfigTrustLevel.allCases {
            let expected: ConsentValidity = level.isActivable ? .valid : .invalid(.trustWeakened)
            #expect(try await service.consentStatus(projectID: project.id, observed: observation(trust: level)) == expected)
        }
    }

    @Test("Invalidation : bac a sable natif retire ; ajoute = reste valide ; accorde sans bac a sable = indifferent")
    func sandbox() async throws {
        let (service, project) = try await granted(sandbox: true)
        #expect(try await service.consentStatus(projectID: project.id, observed: observation(sandbox: false)) == .invalid(.sandboxWeakened))
        let (without, p2) = try await granted(sandbox: false)
        #expect(try await without.consentStatus(projectID: p2.id, observed: observation(sandbox: true)) == .valid)
        #expect(try await without.consentStatus(projectID: p2.id, observed: observation(sandbox: false)) == .valid)
    }

    @Test("Jamais transferable : l'accord du projet A ne vaut pas pour B, meme depot/dossier/etat identiques")
    func notTransferable() async throws {
        let (_, _, service, _) = try makeServices()
        let a = try await addProject(service, owner: "o", name: "a", folder: "/a")
        let b = try await addProject(service, owner: "o", name: "b", folder: "/b")
        let recordA = try await service.grantConsent(projectID: a.id, observed: observation("https://github.com/o/a"))
        #expect(try await service.consentStatus(projectID: b.id, observed: observation("https://github.com/o/b")) == .invalid(.noConsent))
        #expect(try await service.consentStatus(projectID: b.id, observed: observation("https://github.com/o/a")) == .invalid(.noConsent))
        // regle pure : un enregistrement d'un autre projet est refuse meme si tout le reste est identique
        #expect(ConsentRules.evaluate(recordA, for: b.id, observed: observation("https://github.com/o/a")) == .invalid(.wrongProject))
        #expect(ConsentRules.evaluate(recordA, for: a.id, observed: observation("https://github.com/o/a")) == .valid)
        // accorder B ne change pas A
        try await service.grantConsent(projectID: b.id, observed: observation("https://github.com/o/b"))
        #expect(try await service.consents().count == 2)
        try await service.revokeConsent(projectID: a.id)
        #expect(try await service.consentStatus(projectID: b.id, observed: observation("https://github.com/o/b")) == .valid)
        #expect(try await service.consentStatus(projectID: a.id, observed: observation("https://github.com/o/a")) == .invalid(.noConsent))
    }

    @Test("Revocation : accord retire, deuxieme revocation = false, nouvel accord possible ; un seul enregistrement par projet")
    func revoke() async throws {
        let (service, project) = try await granted()
        #expect(try await service.revokeConsent(projectID: project.id))
        #expect(try await service.consentStatus(projectID: project.id, observed: observation()) == .invalid(.noConsent))
        #expect(try await !service.revokeConsent(projectID: project.id))
        try await service.grantConsent(projectID: project.id, observed: observation())
        try await service.grantConsent(projectID: project.id, observed: observation(trust: .isolated, sandbox: false))
        let records = try await service.consents()
        #expect(records.count == 1 && records[0].configTrust == .isolated && !records[0].nativeSandbox)
        #expect(try await service.consentStatus(projectID: project.id, observed: observation(trust: .isolated, sandbox: false)) == .valid)
    }

    @Test("Octroi refuse : projet inconnu, texte perime, depot different, identite du dossier absente")
    func grantGuards() async throws {
        let (_, _, service, _) = try makeServices()
        let project = try await addProject(service)
        await #expect(throws: ProjectError.projectNotFound) { try await service.grantConsent(projectID: UUID(), observed: observation()) }
        await #expect(throws: ProjectError.consentTextOutdated) { try await service.grantConsent(projectID: project.id, observed: observation(text: 0)) }
        await #expect(throws: ProjectError.consentContextMismatch) { try await service.grantConsent(projectID: project.id, observed: observation("https://github.com/autre/depot")) }
        await #expect(throws: ProjectError.folderIdentityRequired) { try await service.grantConsent(projectID: project.id, observed: observation(identity: nil)) }
        #expect(try await service.consents().isEmpty, "aucun accord enregistre apres un refus")
    }

    @Test("Le consentement survit a la reouverture du magasin disque et reste lie au projet")
    func persists() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "hub-consent-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Hub.store")
        let id: UUID
        do {
            let service = ProjectService(store: ProjectStore(modelContainer: try HubCoreServices.makeContainer(storeURL: url)))
            id = try await addProject(service).id
            try await service.grantConsent(projectID: id, observed: observation(trust: .isolated, sandbox: true))
        }
        let service = ProjectService(store: ProjectStore(modelContainer: try HubCoreServices.makeContainer(storeURL: url)))
        #expect(try await service.consentStatus(projectID: id, observed: observation(trust: .isolated)) == .valid)
        #expect(try await service.consentStatus(projectID: id, observed: observation(trust: .notLoaded)) == .invalid(.trustWeakened))
    }

    @Test("Le hachage d'origine est stable, insensible a la casse et a .git, et ne contient pas l'URL")
    func originHash() {
        let a = observation("https://github.com/Acme/Widgets.git")
        let b = observation("https://github.com/acme/widgets")
        #expect(a.originHash == b.originHash && a.originHash.count == 64 && !a.originHash.contains("acme"))
        #expect(a.originHash != observation("https://github.com/acme/widgets2").originHash)
    }
}
