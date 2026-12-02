import Testing
import Foundation
@testable import HubShared

// MARK: - Aides de reflexion

/// Decoupe un identifiant camelCase/snake_case en mots minuscules.
func words(_ identifier: String) -> [String] {
    var result: [String] = []
    var current = ""
    for ch in identifier {
        if ch == "_" || ch == "." { if !current.isEmpty { result.append(current.lowercased()); current = "" }; continue }
        if ch.isUppercase, !current.isEmpty { result.append(current.lowercased()); current = "" }
        current.append(ch)
    }
    if !current.isEmpty { result.append(current.lowercased()) }
    return result
}

let forbiddenWords: Set<String> = [
    "executable", "exec", "argument", "arguments", "args", "argv", "env", "environment", "envp",
    "command", "binary", "launchpath", "shell", "program", "cli"
]

struct Finding: CustomStringConvertible {
    let path: String
    let reason: String
    var description: String { "\(path): \(reason)" }
}

/// Parcourt recursivement un echantillon : refuse les champs/cas dont le nom contient un mot interdit,
/// et les valeurs de forme `[String]`, `[String: String]`, `URL`.
func scan(_ value: Any, path: String, into findings: inout [Finding], depth: Int = 0) {
    guard depth < 8 else { return }
    let mirror = Mirror(reflecting: value)
    if value is [String] { findings.append(Finding(path: path, reason: "tableau de String (forme d'arguments)")) }
    if value is [String: String] { findings.append(Finding(path: path, reason: "dictionnaire String->String (forme d'environnement)")) }
    if value is URL { findings.append(Finding(path: path, reason: "URL (chemin libre possible)")) }
    for child in mirror.children {
        guard let label = child.label else { scan(child.value, path: path, into: &findings, depth: depth + 1); continue }
        if words(label).contains(where: forbiddenWords.contains) || label.lowercased().contains("launchpath") {
            findings.append(Finding(path: "\(path).\(label)", reason: "nom de champ interdit"))
        }
        scan(child.value, path: "\(path).\(label)", into: &findings, depth: depth + 1)
    }
}

/// Un echantillon par type qui traverse la frontiere app -> helper (requetes, preuves, configuration).
func contractSamples() -> [(String, Any)] {
    let project = RegisteredProject(id: ProjectID(), folder: projectFolder, repository: repo())
    return [
        ("CloneRequest", cloneRequest(credential: fakeCredential())),
        ("CloneRequestSummary", cloneRequest().summary),
        ("ProjectRegistration", ProjectRegistration(location: location())),
        ("AgentLaunchRequest", launchRequest(project, consent: proof(for: project))),
        ("ConsentProof", proof(for: project)),
        ("HelperConfiguration", HelperConfiguration.default),
        ("RegisteredProject", project),
        ("ConfirmationToken", ConfirmationToken(rawValue: Data(count: 32)) as Any),
        ("HelperProtocolVersion", HelperProtocolVersion.current),
        ("CloneEvent", CloneEvent.progress(.downloading(5)))
    ]
}

@Suite("Invariants de securite")
struct SecurityInvariantTests {
    // MARK: F-07 : aucun executable / argument / environnement

    @Test("Reflexion : aucun champ de type chemin d'executable, argument ou environnement")
    func noExecutableArgumentEnvironmentFields() {
        var findings: [Finding] = []
        for (name, sample) in contractSamples() { scan(sample, path: name, into: &findings) }
        #expect(findings.isEmpty, "\(findings)")
    }

    @Test("Reflexion : le detecteur detecte bien (temoin positif)")
    func scannerDetectsViolations() {
        struct Bad { let environment: [String: String]; let launchPath: String; let extra: [String] }
        var findings: [Finding] = []
        scan(Bad(environment: ["A": "b"], launchPath: "/bin/sh", extra: ["-c"]), path: "Bad", into: &findings)
        #expect(findings.count >= 4)
    }

    /// Complement de la reflexion : Swift ne reflechit pas sur les signatures d'un protocole. On lit donc le
    /// SOURCE de `ProjectHelper.swift` et on verifie chaque parametre de chaque methode.
    @Test("Source du protocole : chaque parametre est d'un type de l'allowlist, sans mot interdit")
    func protocolSignatureScan() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/HubShared/ProjectHelper.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        let allowed: Set<String> = [
            "HelperProtocolVersion", "ProjectRegistration", "CloneRequest", "CloneID",
            "HelperConfiguration", "ConfirmationToken", "AgentLaunchRequest"
        ]
        var methodCount = 0
        for raw in source.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("func "), let open = line.firstIndex(of: "("),
                  let close = line.firstIndex(of: ")") else { continue }
            methodCount += 1
            let params = line[line.index(after: open)..<close]
            for param in params.split(separator: ",") where !param.trimmingCharacters(in: .whitespaces).isEmpty {
                let parts = param.split(separator: ":", maxSplits: 1)
                #expect(parts.count == 2, "parametre illisible : \(param)")
                guard parts.count == 2 else { continue }
                let type = parts[1].trimmingCharacters(in: .whitespaces)
                #expect(allowed.contains(type), "type de parametre hors allowlist : \(type) dans \(line)")
                for label in parts[0].split(separator: " ") {
                    #expect(!words(String(label)).contains(where: forbiddenWords.contains), "libelle interdit : \(label)")
                }
            }
        }
        #expect(methodCount == 11, "nombre de methodes du protocole : toute nouvelle methode doit etre revue ici")
    }

    @Test("Aucun reglage affaiblissant dans les requetes de lancement")
    func launchRequestsCarryNoWeakeningSettings() {
        let project = RegisteredProject(id: ProjectID(), folder: projectFolder, repository: repo())
        let labels = Mirror(reflecting: launchRequest(project, consent: proof(for: project))).children.compactMap(\.label)
        #expect(Set(labels) == ["projectID", "prompt", "consent"])
        let configLabels = Set(Mirror(reflecting: HelperConfiguration.default).children.compactMap(\.label))
        #expect(configLabels.isDisjoint(with: Set(labels)))
    }

    // MARK: Jeton (F-07 / secrets)

    @Test("Le jeton factice n'apparait ni dans describing, ni dans reflecting, ni dans dump, ni dans Mirror")
    func tokenNeverAppears() throws {
        let credential = fakeCredential()
        let request = cloneRequest(credential: credential)
        let confirmation = try #require(ConfirmationToken(rawValue: Data(repeating: 0x5A, count: 32)))

        var dumped = ""
        dump(request, to: &dumped)
        dump(credential, to: &dumped)
        dump(confirmation, to: &dumped)

        var mirrored = ""
        func walk(_ v: Any, _ depth: Int = 0) {
            guard depth < 8 else { return }
            mirrored += "\(v)"
            for c in Mirror(reflecting: v).children { mirrored += c.label ?? ""; walk(c.value, depth + 1) }
        }
        walk(request); walk(credential); walk(confirmation)

        let texts = [
            String(describing: credential), String(reflecting: credential), "\(credential)",
            String(describing: request), String(reflecting: request), "\(request)",
            String(describing: confirmation), String(reflecting: confirmation),
            dumped, mirrored
        ]
        for text in texts {
            #expect(!text.contains(fakeTokenString))
            #expect(!text.contains("FAKEFAKE"))
            #expect(!text.contains(Data(fakeTokenString.utf8).base64EncodedString()))
            #expect(!text.contains("ZZZZ"))
        }
        #expect(Mirror(reflecting: credential).children.isEmpty)
        #expect(String(describing: credential) == "GitHubCredential(redacted)")
    }

    @Test("Le jeton n'est pas encodable ; le resume journalisable n'en contient aucune trace")
    func tokenNotCodable() throws {
        #expect((GitHubCredential.self as Any.Type) as? any Encodable.Type == nil)
        #expect((CloneRequest.self as Any.Type) as? any Encodable.Type == nil)
        let summary = cloneRequest(credential: fakeCredential()).summary
        let json = try String(decoding: JSONEncoder().encode(summary), as: UTF8.self)
        #expect(!json.contains("FAKE") && !json.contains("ghp_") && !json.contains("/Users"))
        #expect(summary.hasCredential)
    }

    @Test("zeroize efface le contenu pour tous les detenteurs de la reference")
    func zeroizeWipes() {
        let credential = fakeCredential()
        let alias = credential
        #expect(credential.withBytes { $0.count } == fakeTokenString.utf8.count)
        alias.zeroize()
        #expect(credential.isZeroized)
        #expect(credential.withBytes { Array($0).allSatisfy { $0 == 0 } })
        alias.zeroize()   // idempotent
    }

    // MARK: Erreurs sans texte git ni secret

    static let gitCorpus = [
        "fatal:", "remote:", "Authentication failed", "Repository not found", "https://", "http://", "git@",
        "ghp_", "github_pat_", "x-access-token", "Could not resolve host", "/Users/", "No space left", "terminal prompts disabled"
    ]

    static let helperErrors: [HelperError] = [
        .unavailable, .connectionLost, .unauthorizedClient, .incompatibleProtocol(helper: 1, app: 2), .gitUnavailable,
        .invalidRequest, .limitReached, .busy, .unknownProject, .unknownClone, .folderUnavailable,
        .consentInvalid(.malformed), .consentInvalid(.outdatedTextVersion), .consentInvalid(.textHashMismatch),
        .consentInvalid(.folderMismatch), .consentInvalid(.repositoryMismatch), .confirmationRequired, .confirmationInvalid
    ]

    @Test("Aucune chaine d'erreur ne contient de texte git brut ni de jeton (corpus factice)")
    func errorStringsAreSafe() throws {
        var texts: [String] = []
        for e in Self.helperErrors {
            texts += [e.description, e.code, String(reflecting: e), "\(e)", String(decoding: try JSONEncoder().encode(e), as: UTF8.self)]
        }
        for k in CloneFailureKind.allRepresentatives + [.cancelled(cleaned: false)] {
            texts += [String(describing: k), String(reflecting: k), String(decoding: try JSONEncoder().encode(k), as: UTF8.self)]
        }
        for r in [CloneRejection.busy, .notIdle] { texts.append(String(describing: r)) }
        for t in texts {
            for needle in Self.gitCorpus { #expect(!t.localizedCaseInsensitiveContains(needle), "\(needle) dans \(t)") }
            #expect(!t.contains(fakeTokenString))
        }
    }

    @Test("Les valeurs associees des erreurs sont des entiers, booleens ou enumerations : jamais de String")
    func errorPayloadsHaveNoStrings() {
        func check(_ v: Any, _ depth: Int = 0) {
            #expect(!(v is String), "String dans une valeur associee")
            guard depth < 6 else { return }
            for c in Mirror(reflecting: v).children { check(c.value, depth + 1) }
        }
        for e in Self.helperErrors { check(e) }
        for k in CloneFailureKind.allRepresentatives { check(k) }
        for k in [AgentFailureKind.nonZeroExit(2), .helperLost, .timeout] { check(k) }
    }

    @Test("Machine : aucune injection de texte, les etats terminaux ne portent que des causes typees")
    func stateTextIsSafe() {
        let text = String(describing: CloneState.failed(.network))
        #expect(!text.contains("fatal"))
    }
}

@Suite("GitHubCredential : extrait affichable et effacement")
struct CredentialSummaryTests {
    @Test("last4 : jamais plus de 4 caracteres, vide apres effacement ; withBytes rend les octets d'origine puis plus rien")
    func last4AndWipe() {
        let credential = fakeCredential()
        #expect(credential.last4 == String(fakeTokenString.suffix(4)) && credential.last4.count == 4)
        #expect(credential.withBytes { Data($0) } == Data(fakeTokenString.utf8))
        credential.zeroize()
        #expect(credential.isZeroized && credential.last4.isEmpty)
        #expect(credential.withBytes { $0.count } == 0)
        credential.zeroize()   // idempotent
    }
}
