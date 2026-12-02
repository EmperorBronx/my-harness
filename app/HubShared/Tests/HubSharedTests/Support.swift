import Foundation
@testable import HubShared

/// Equipe FICTIVE bien formee (10 caracteres A-Z0-9) pour les tests d'exigence de signature : aucun identifiant d'equipe reel n'est code en
/// dur (F-38). `HUB_TEST_TEAM_ID` (environnement du test) la remplace si une valeur reelle est voulue ; sinon un placeholder.
let testTeamID: String = {
    if let value = ProcessInfo.processInfo.environment["HUB_TEST_TEAM_ID"], value.utf8.count == 10,
       value.utf8.allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) }) { return value }
    return "TESTTEAM01"
}()

/// Jeton factice : ressemble a un jeton GitHub, n'est PAS un secret reel.
let fakeTokenString = "ghp_FAKEFAKEFAKE0123456789abcdefABCDEF"

func fakeCredential() -> GitHubCredential {
    guard let c = GitHubCredential(bytes: Data(fakeTokenString.utf8)) else { fatalError("jeton factice invalide") }
    return c
}

func repo(_ owner: String = "octo", _ name: String = "Hello-World") -> RepositoryReference {
    do { return try RepositoryReference(owner: owner, name: name) } catch { fatalError("depot factice invalide") }
}

func location(_ path: String = "/Users/test/Projects") -> ProjectLocation {
    guard let l = ProjectLocation(path: path) else { fatalError("emplacement factice invalide") }
    return l
}

func folderName(_ s: String = "Hello-World") -> FolderName {
    guard let n = FolderName(s) else { fatalError("nom factice invalide") }
    return n
}

let goodHash: ConsentTextHash = {
    guard let h = ConsentTextHash(hex: String(repeating: "ab", count: 32)) else { fatalError() }
    return h
}()
let otherHash: ConsentTextHash = {
    guard let h = ConsentTextHash(hex: String(repeating: "cd", count: 32)) else { fatalError() }
    return h
}()

let policy = ConsentPolicy(currentTextVersion: 3, currentTextHash: goodHash)
let projectFolder = FolderIdentity(device: 16_777_231, inode: 424_242)

func cloneRequest(credential: GitHubCredential? = nil) -> CloneRequest {
    CloneRequest(repository: repo(), parent: location(), folderName: folderName(), credential: credential)
}

func makeMock(script: MockProjectHelper.CloneScript = .init(), git: GitAvailability = .available) -> MockProjectHelper {
    MockProjectHelper(
        consentPolicy: policy,
        folders: ["/Users/test/Projects/Hello-World": .init(identity: projectFolder, repository: repo())],
        git: git, script: script)
}

func registerProject(_ mock: MockProjectHelper) async throws -> RegisteredProject {
    try await mock.registerProject(ProjectRegistration(location: location("/Users/test/Projects/Hello-World")))
}

func proof(for project: RegisteredProject, version: Int = 3, hash: ConsentTextHash = goodHash,
           folder: FolderIdentity? = nil, repoKey: RepositoryKey? = nil) -> ConsentProof {
    ConsentProof(textVersion: version, textHash: hash, folder: folder ?? project.folder,
                 repoKey: repoKey ?? repo().key)
}

func launchRequest(_ project: RegisteredProject, consent: ConsentProof) -> AgentLaunchRequest {
    guard let prompt = AgentPrompt("Corrige le test") else { fatalError() }
    return AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: consent)
}

/// Mene un clonage jusqu'a son etat final via le mock et la machine.
func runClone(_ mock: MockProjectHelper, machine: inout CloneStateMachine) async throws {
    let request = cloneRequest()
    machine.apply(.begin)
    try await mock.startClone(request)
    machine.apply(.started)
    let stream = try await mock.observeClone(request.id)
    await mock.runToEnd()
    await machine.consume(stream)
}
