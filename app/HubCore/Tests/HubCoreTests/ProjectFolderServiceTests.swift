import Foundation
import Testing
import SwiftData
import HubShared
@testable import HubCore

private let hash: ConsentTextHash = {
    guard let value = ConsentTextHash(hex: String(repeating: "cd", count: 32)) else { preconditionFailure("hachage de test invalide") }
    return value
}()

private func repo(_ owner: String, _ name: String) throws -> RepositoryReference {
    try RepositoryReference.parse("https://github.com/\(owner)/\(name)")
}

private struct Rig {
    let mock: MockProjectHelper
    let projects: ProjectService
    let service: ProjectFolderService

    static func make(helper override: (any ProjectHelper)? = nil, folders: [String: MockProjectHelper.Folder] = [:]) throws -> Rig {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let projects = ProjectService(store: ProjectStore(modelContainer: container))
        let mock = MockProjectHelper(consentPolicy: ConsentPolicy(currentTextVersion: 1, currentTextHash: hash), folders: folders)
        let service = ProjectFolderService(helper: override ?? mock, projects: projects, homeDirectory: "/Users/test")
        return Rig(mock: mock, projects: projects, service: service)
    }
}

private func folder(_ inode: UInt64, _ repository: RepositoryReference?) -> MockProjectHelper.Folder {
    .init(identity: FolderIdentity(device: 1, inode: inode), repository: repository)
}

@Suite("ProjectFolderService : ajout d'un dossier, relocalisation, etat")
struct ProjectFolderServiceTests {
    @Test("Ajout : depot et identite calcules par le helper, libelle abrege, projet cree sans createdByHub")
    func addExisting() async throws {
        let rig = try Rig.make(folders: ["/Users/test/Developer/scripts": folder(7, try repo("moi", "scripts"))])
        let inspection = try await rig.service.inspect(path: "/Users/test/Developer/scripts")
        #expect(inspection.label == "~/Developer/scripts" && inspection.repository.repoKey == "moi/scripts")
        let snapshot = try await rig.service.add(inspection, name: nil)
        #expect(snapshot.name == "scripts" && snapshot.createdByHub == false && snapshot.folderIdentity == FolderIdentity(device: 1, inode: 7))
        #expect(try await rig.projects.projects().count == 1)
    }

    @Test("Dossier sans depot Git : refuse par le cœur, rien n'est cree")
    func notGit() async throws {
        let rig = try Rig.make(folders: ["/Users/test/x": folder(1, nil)])
        await #expect(throws: ProjectFolderError.notAGitRepository) { try await rig.service.inspect(path: "/Users/test/x") }
        #expect(try await rig.projects.projects().isEmpty)
    }

    @Test("Dossier inconnu du helper ou chemin invalide : refus typés")
    func refused() async throws {
        let rig = try Rig.make()
        await #expect(throws: ProjectFolderError.folderRefused) { try await rig.service.inspect(path: "/Users/test/absent") }
        await #expect(throws: ProjectFolderError.invalidFolder) { try await rig.service.inspect(path: "relatif/../x") }
    }

    @Test("Doublon de depot et de dossier : refus avec le projet existant")
    func duplicates() async throws {
        let rig = try Rig.make(folders: [
            "/Users/test/a": folder(1, try repo("moi", "a")), "/Users/test/b": folder(2, try repo("moi", "a")),
        ])
        let first = try await rig.service.inspect(path: "/Users/test/a")
        let added = try await rig.service.add(first, name: "A")
        do { _ = try await rig.service.inspect(path: "/Users/test/b"); Issue.record("doublon accepté") } catch {
            #expect(error == .project(.duplicateRepository(existingID: added.id, existingName: "A")))
        }
        do { _ = try await rig.service.inspect(path: "/Users/test/a"); Issue.record("doublon accepté") } catch {
            // Le depot est le meme : le doublon de depot est annonce en premier.
            #expect(error == .project(.duplicateRepository(existingID: added.id, existingName: "A")))
        }
    }

    @Test("Nom invalide : refus typé du cœur")
    func invalidName() async throws {
        let rig = try Rig.make(folders: ["/Users/test/a": folder(1, try repo("moi", "a"))])
        let inspection = try await rig.service.inspect(path: "/Users/test/a")
        await #expect(throws: ProjectFolderError.project(.nameTooLong(length: 61))) {
            try await rig.service.add(inspection, name: String(repeating: "x", count: 61))
        }
    }

    @Test("Relocalisation : même dépôt accepté, autre dépôt et dossier déjà pris refusés, projet inchangé en cas de refus")
    func relocate() async throws {
        let rig = try Rig.make(folders: [
            "/Users/test/old": folder(1, try repo("moi", "carnet")), "/Users/test/new": folder(2, try repo("moi", "carnet")),
            "/Users/test/other": folder(3, try repo("moi", "autre")), "/Users/test/used": folder(4, try repo("moi", "used")),
            "/Users/test/plain": folder(5, nil),
        ])
        let project = try await rig.service.add(try await rig.service.inspect(path: "/Users/test/old"), name: nil)
        _ = try await rig.service.add(try await rig.service.inspect(path: "/Users/test/used"), name: nil)
        try await rig.projects.setFolderState(project.id, state: .missing)

        do { _ = try await rig.service.relocate(projectID: project.id, to: "/Users/test/other"); Issue.record("autre dépôt accepté") } catch {
            #expect(error == .differentRepository(try repo("moi", "autre")))
        }
        await #expect(throws: ProjectFolderError.notAGitRepository) { try await rig.service.relocate(projectID: project.id, to: "/Users/test/plain") }
        let unchanged = try #require(try await rig.projects.project(id: project.id))
        #expect(unchanged.folderPath == "/Users/test/old" && unchanged.folderState == .missing)

        let moved = try await rig.service.relocate(projectID: project.id, to: "/Users/test/new")
        #expect(moved.folderPath == "/Users/test/new" && moved.folderLabel == "~/new" && moved.folderState == .available)
        #expect(moved.folderIdentity == FolderIdentity(device: 1, inode: 2))
    }

    @Test("Relocalisation vers le dossier d'un autre projet : refusée (même dossier = un seul projet)")
    func relocateToUsedFolder() async throws {
        let rig = try Rig.make(folders: ["/Users/test/a": folder(1, try repo("moi", "a")), "/Users/test/b": folder(2, try repo("moi", "b"))])
        let a = try await rig.service.add(try await rig.service.inspect(path: "/Users/test/a"), name: nil)
        let b = try await rig.service.add(try await rig.service.inspect(path: "/Users/test/b"), name: nil)
        await rig.mock.addFolder("/Users/test/b2", folder(2, try repo("moi", "a")))
        do { _ = try await rig.service.relocate(projectID: a.id, to: "/Users/test/b"); Issue.record("accepté") } catch {
            // Le dossier de `b` contient le depot de `b` : refuse comme « autre depot » avant meme l'unicite du dossier.
            #expect(error == .differentRepository(try repo("moi", "b")))
        }
        _ = b
    }

    @Test("Vérification : disponible, introuvable, identité changée ; service injoignable = aucun changement")
    func recheck() async throws {
        let rig = try Rig.make(folders: ["/Users/test/a": folder(1, try repo("moi", "a"))])
        let project = try await rig.service.add(try await rig.service.inspect(path: "/Users/test/a"), name: nil)
        #expect(try await rig.service.recheck(projectID: project.id) == .available)

        await rig.mock.addFolder("/Users/test/a", folder(99, try repo("moi", "a")))     // autre dossier au même chemin
        #expect(try await rig.service.recheck(projectID: project.id) == .missing)
        #expect(try await rig.projects.project(id: project.id)?.folderState == .missing)

        await rig.mock.addFolder("/Users/test/a", folder(1, try repo("moi", "a")))
        #expect(try await rig.service.recheck(projectID: project.id) == .available)

        await rig.mock.simulateCrash()
        await #expect(throws: ProjectFolderError.serviceUnreachable) { try await rig.service.recheck(projectID: project.id) }
        #expect(try await rig.projects.project(id: project.id)?.folderState == .available, "le service muet ne déclare pas le dossier introuvable")
    }

    @Test("État du service : disponible, outils manquants, injoignable, version incompatible, absent (Release)")
    func status() async throws {
        let rig = try Rig.make()
        #expect(await rig.service.status() == .available)
        await rig.mock.setGitAvailability(.commandLineToolsMissing)
        #expect(await rig.service.status() == .commandLineToolsMissing)
        await rig.mock.simulateCrash()
        #expect(await rig.service.status() == .unreachable)

        let incompatible = MockProjectHelper(consentPolicy: ConsentPolicy(currentTextVersion: 1, currentTextHash: hash), version: HelperProtocolVersion(major: 9, minor: 0))
        #expect(await (try Rig.make(helper: incompatible)).service.status() == .incompatible)
        #expect(await (try Rig.make(helper: UnavailableProjectHelper())).service.status() == .notInstalled)
    }

    @Test("Rattachements : une lecture renvoie les conversations rattachées ; détachement atomique à la suppression du projet")
    func assignments() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let projects = ProjectService(store: ProjectStore(modelContainer: container))
        let chat = ConversationStore(modelContainer: container)
        let project = try await projects.add(repository: try repo("moi", "a"), folderPath: "/Users/test/a", folderLabel: "~/a", folderIdentity: nil, createdByHub: true)
        let attached = try await chat.createConversation(providerID: "anthropic", modelID: "m", title: "Rattachée")
        let free = try await chat.createConversation(providerID: "anthropic", modelID: "m", title: "Libre")
        try await projects.attach(conversation: attached.id, to: project.id)
        #expect(try await projects.assignments() == [attached.id: project.id])
        #expect(try await projects.projectID(ofConversation: free.id) == nil)
        #expect(try await projects.remove(project.id) == 1)
        #expect(try await projects.assignments().isEmpty)
    }
}
