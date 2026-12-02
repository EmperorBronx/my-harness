import Foundation
import HubShared
import HubHelperKit
import Darwin

// Processus de TEST (jamais livre) : heberge un HelperService, lance UN clonage depuis une URL imposee (serveur local qui ne repond pas),
// annonce « READY <pid git> » puis attend d'etre tue (`kill -9`) par le test, pour verifier le Reaper (les enfants survivent a leur parent).
#if DEBUG
func argument(_ name: String) -> String? {
    let args = CommandLine.arguments
    guard let index = args.firstIndex(of: name), index + 1 < args.count else { return nil }
    return args[index + 1]
}

// `plant-orphan` : prepare un test d'integration du Reaper sur le VRAI helper : un enfant orphelin (`sleep`, chef de son groupe) et un
// dossier partiel `.hub-partial-<UUID>` journalises par une instance « morte ». Le script d'integration lance ensuite le vrai service,
// dont le Reaper de demarrage doit tuer l'enfant et supprimer le dossier.
if CommandLine.arguments.dropFirst().first == "plant-orphan" {
    guard let support = argument("--support"), let parentPath = argument("--parent"),
          let process = try? ProcessLauncher.spawn(SpawnSpec(executable: "/bin/sleep", arguments: ["600"], environment: ["PATH": "/usr/bin:/bin"])) else {
        FileHandle.standardError.write(Data("usage invalide\n".utf8))
        exit(2)
    }
    let inspector = SystemProcessInspector()
    var path = inspector.executablePath(of: process.pid)
    var spins = 0
    while path == nil && spins < 200 { usleep(10_000); path = inspector.executablePath(of: process.pid); spins += 1 }
    guard let start = inspector.start(of: process.pid) else { exit(3) }
    let id = CloneID()
    let partial = SafeFileSystem.partialName(for: id)
    try FileManager.default.createDirectory(atPath: parentPath + "/" + partial + "/objects", withIntermediateDirectories: true)
    let journal = try CloneJournal(directory: URL(fileURLWithPath: support))
    let dead = ProcessIdentity(pid: 2_000_000, start: ProcessStart(seconds: 1, microseconds: 1))
    await journal.append(JournalRecord(kind: .cloneStarted, instance: dead, cloneID: id.rawValue, parentPath: parentPath, partialName: partial))
    await journal.append(JournalRecord(kind: .gitSpawned, instance: dead, cloneID: id.rawValue, parentPath: parentPath, partialName: partial,
                                       git: ProcessIdentity(pid: process.pid, start: start), gitExecutable: path))
    print("PLANTED pid=\(process.pid) clone=\(id.rawValue.uuidString) partial=\(parentPath)/\(partial)")
    exit(0)
}

guard let support = argument("--support"), let parentPath = argument("--parent"), let url = argument("--url"),
      let name = argument("--name"), let folder = FolderName(name), let parent = ProjectLocation(path: parentPath),
      let repository = try? RepositoryReference(owner: "octo", name: "hello") else {
    FileHandle.standardError.write(Data("usage invalide\n".utf8))
    exit(2)
}

let fixedPolicy = PathPolicy(userID: getuid(), home: parentPath, allowedRoots: [parentPath.split(separator: "/").dropLast().map { "/" + $0 }.joined()],
                             deniedPrefixes: [])
let git = GitPolicy.testing(transport: .http, timeout: .seconds(600)) { _ in url }
let configuration = try HelperServiceConfiguration(
    supportDirectory: URL(fileURLWithPath: support), policy: fixedPolicy, git: git,
    tools: CommandLineToolsDetector(), consent: ConsentPolicy(currentTextVersion: 1, currentTextHash: ConsentTextHash(hex: String(repeating: "0", count: 64))!))
let service = try HelperService(configuration: configuration)
_ = await service.startUp()
try await service.startClone(CloneRequest(repository: repository, parent: parent, folderName: folder))
// Laisse git demarrer, puis annonce l'identite du service pour le test.
try await Task.sleep(for: .seconds(1))
print("READY \(getpid())")
fflush(stdout)
try await Task.sleep(for: .seconds(600))
#else
FileHandle.standardError.write(Data("HubHelperKitDriver n'existe qu'en DEBUG\n".utf8))
exit(2)
#endif
