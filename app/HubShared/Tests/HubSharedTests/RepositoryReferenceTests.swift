import Foundation
import Testing
@testable import HubShared

@Suite("RepositoryReference.parse")
struct RepositoryReferenceTests {
    @Test("Adresses valides : variantes acceptees et normalisees", arguments: [
        ("https://github.com/Acme/Widgets", "acme/widgets", "https://github.com/Acme/Widgets"),
        ("https://github.com/Acme/Widgets.git", "acme/widgets", "https://github.com/Acme/Widgets"),
        ("https://github.com/Acme/Widgets/", "acme/widgets", "https://github.com/Acme/Widgets"),
        ("https://github.com/Acme/Widgets.git/", "acme/widgets", "https://github.com/Acme/Widgets"),
        ("  https://github.com/acme/widgets\n", "acme/widgets", "https://github.com/acme/widgets"),
        ("HTTPS://GitHub.com/acme/widgets", "acme/widgets", "https://github.com/acme/widgets"),
        ("https://github.com/a-b/my.repo_1-x", "a-b/my.repo_1-x", "https://github.com/a-b/my.repo_1-x"),
        ("https://github.com/o/.github", "o/.github", "https://github.com/o/.github")
    ])
    func valid(input: String, key: String, canonical: String) throws {
        let reference = try RepositoryReference.parse(input)
        #expect(reference.repoKey == key)
        #expect(reference.canonicalURL == canonical)
        #expect(try RepositoryReference.parse(reference.canonicalURL) == reference, "la forme canonique se reanalyse a l'identique")
    }

    @Test("Chaque refus a son motif", arguments: [
        ("", RepositoryReferenceError.empty),
        ("   \n ", .empty),
        ("git@github.com:acme/widgets.git", .unsupportedScheme),
        ("ssh://git@github.com/acme/widgets", .unsupportedScheme),
        ("http://github.com/acme/widgets", .unsupportedScheme),
        ("git://github.com/acme/widgets", .unsupportedScheme),
        ("file:///etc/passwd", .unsupportedScheme),
        ("ext::sh", .unsupportedScheme),
        ("github.com/acme/widgets", .notRepositoryURL),
        ("https://user:pass@github.com/acme/widgets", .embeddedCredentials),
        ("https://jeton@github.com/acme/widgets", .embeddedCredentials),
        ("https://github.com@evil.example/acme/widgets", .embeddedCredentials),
        ("https://gitlab.com/acme/widgets", .unsupportedHost),
        ("https://evil.example/github.com/acme/widgets", .unsupportedHost),
        ("https://github.com.evil.example/acme/widgets", .unsupportedHost),
        ("https://www.github.com/acme/widgets", .unsupportedHost),
        ("https://github.com:443/acme/widgets", .unsupportedHost),
        ("https://github.com/acme/widgets/../other", .pathTraversal),
        ("https://github.com/acme/..", .pathTraversal),
        ("https://github.com/../widgets", .pathTraversal),
        ("https://github.com/acme/./widgets", .pathTraversal),
        ("https://github.com/acme/wid..gets", .pathTraversal),
        ("https://github.com/acme", .invalidPath),
        ("https://github.com/", .invalidPath),
        ("https://github.com", .invalidPath),
        ("https://github.com/acme/widgets/tree/main", .invalidPath),
        ("https://github.com//widgets", .invalidPath),
        ("https://github.com/acme//widgets", .invalidPath),
        ("--upload-pack=touch x", .optionInjection),
        ("-oProxyCommand=x", .optionInjection),
        ("https://github.com/-acme/widgets", .optionInjection),
        ("https://github.com/acme/-widgets", .optionInjection),
        ("https://github.com/acme/widgets\nhttps://evil.example", .controlCharacters),
        ("https://github.com/acme/widgets\u{0}", .controlCharacters),
        ("https://github.com/acme/wid\u{200B}gets", .controlCharacters),
        ("https://github.com/acme/wid\u{1B}[0mgets", .controlCharacters),
        ("https://github.com/acme/wid gets", .invalidCharacters),
        ("https://github.com/acme/%2e%2e", .invalidCharacters),
        ("https://github.com/acme/widgets?x=1", .invalidCharacters),
        ("https://github.com/acme/widgets#readme", .invalidCharacters),
        ("https://github.com/acme\\widgets", .invalidCharacters),
        ("https://github.com/ａcme/widgets", .invalidCharacters),
        ("https://gіthub.com/acme/widgets", .invalidCharacters),
        ("https://github.com/ac_me/widgets", .invalidOwner),
        ("https://github.com/acme/.git", .invalidName),
        ("https://github.com/\(String(repeating: "a", count: 40))/widgets", .invalidOwner),
        ("https://github.com/acme/\(String(repeating: "w", count: 101))", .invalidName),
        ("https://github.com/acme/" + String(repeating: "w", count: 300), .tooLong)
    ])
    func refusals(input: String, expected: RepositoryReferenceError) {
        #expect(throws: expected) { try RepositoryReference.parse(input) }
    }

    @Test("Les erreurs et le type ne recopient jamais l'entree (identifiants)")
    func neverEchoesInput() {
        let hostile = "https://alice:hunter2secret@github.com/acme/widgets"
        do {
            _ = try RepositoryReference.parse(hostile)
            Issue.record("doit etre refuse")
        } catch {
            let rendered = String(describing: error) + String(reflecting: error) + (error.errorDescription ?? "")
            #expect(!rendered.contains("hunter2secret") && !rendered.contains("alice"))
        }
    }

    @Test("Fuzzing deterministe : toute sortie acceptee respecte les invariants (https, github.com, sans identifiants ni traversee ni option)")
    func fuzz() {
        var generator = SplitMix64(seed: 0xC0FFEE)
        let atoms = ["https://", "http://", "github.com", "/", "..", ".", "acme", "widgets", ".git", "@", ":", "-", "--", "\n", "\u{0}", "%2e", "user:pw", "é", " ", "?", "#", "\\", "ext::", "git@"]
        var accepted = 0
        for _ in 0..<20_000 {
            // une entree sur deux part d'une adresse valide mutee, pour que le fuzzing produise aussi des acceptations
            let head = generator.next() % 2 == 0 ? "" : "https://github.com/acme/"
            let text = head + (0..<Int(generator.next() % 9) + 1).map { _ in atoms[Int(generator.next() % UInt64(atoms.count))] }.joined()
            guard let reference = try? RepositoryReference.parse(text) else { continue }
            accepted += 1
            let url = reference.canonicalURL
            #expect(url.hasPrefix("https://github.com/") && !url.contains("@") && !url.contains("..") && !url.contains(" "))
            #expect(!reference.owner.hasPrefix("-") && !reference.name.hasPrefix("-"))
            #expect(url.unicodeScalars.allSatisfy { $0.isASCII && $0.value > 0x20 })
        }
        #expect(accepted > 0, "le fuzzing doit aussi produire des entrees valides")
    }
}

extension RepositoryReferenceTests {
    @Test("Coherence : tout couple accepte par init(owner:name:) se reanalyse a l'identique depuis son URL canonique (fuzz)")
    func initMatchesParse() throws {
        var generator = SplitMix64(seed: 0xBEEF)
        let atoms = ["acme", "wid", "gets", ".", "..", "-", "_", ".git", "a", "Z", "9", "é", " ", "@", ":", "%", "?"]
        var accepted = 0
        for _ in 0..<20_000 {
            let owner = (0..<Int(generator.next() % 4) + 1).map { _ in atoms[Int(generator.next() % UInt64(atoms.count))] }.joined()
            let name = (0..<Int(generator.next() % 4) + 1).map { _ in atoms[Int(generator.next() % UInt64(atoms.count))] }.joined()
            guard let reference = try? RepositoryReference(owner: owner, name: name) else { continue }
            accepted += 1
            #expect(try RepositoryReference.parse(reference.canonicalURL) == reference, "\(owner)/\(name)")
            #expect(RepositoryKey(owner: owner, name: name)?.rawValue == reference.repoKey)
        }
        #expect(accepted > 0)
    }

    @Test("Un nom qui se terminerait par .git, un `..` ou un `-` initial est refuse par init comme par parse")
    func initRefusals() {
        #expect(throws: RepositoryReferenceError.invalidName) { try RepositoryReference(owner: "acme", name: "w.git") }
        #expect(throws: RepositoryReferenceError.pathTraversal) { try RepositoryReference(owner: "acme", name: "a..b") }
        #expect(throws: RepositoryReferenceError.optionInjection) { try RepositoryReference(owner: "-acme", name: "w") }
        #expect(throws: RepositoryReferenceError.invalidOwner) { try RepositoryReference(owner: "ac_me", name: "w") }
        #expect(throws: RepositoryReferenceError.invalidOwner) { try RepositoryReference(owner: String(repeating: "a", count: 40), name: "w") }
    }
}

struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
