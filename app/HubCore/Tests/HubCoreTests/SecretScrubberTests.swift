import Foundation
import Testing
@testable import HubCore

/// Corpus FICTIF : chaque « secret » est fabrique a partir de « FakeExample0123 » repete (jamais une vraie valeur).
private func fake(_ length: Int, alphabet: String = "FakeExample0123") -> String {
    String((0..<length).map { Array(alphabet)[$0 % alphabet.count] })
}

private struct Sample: Sendable {
    let name: String
    let text: String
    /// Partie qui ne doit JAMAIS survivre au nettoyage.
    let secret: String
}

private let pemBody = (0..<5).map { _ in fake(64, alphabet: "FAKEfakeKEY0123/+") }.joined(separator: "\n")

private let corpus: [Sample] = {
    let gh = fake(36)
    let pat = fake(40, alphabet: "FakePAT0123_")
    let aws = "AKIA" + fake(16, alphabet: "FAKEEXAMPLE0123").uppercased()
    let jwtHeader = "eyJ" + fake(30, alphabet: "FakeHdr0123_-")
    let jwtBody = fake(40, alphabet: "FakeBody0123_-")
    let jwtSig = fake(30, alphabet: "FakeSig0123_-")
    return [
        Sample(name: "sk-ant", text: "cle sk-ant-api03-\(fake(30)) fin", secret: fake(30)),
        Sample(name: "AIza", text: "key AIza\(fake(35)) fin", secret: fake(35)),
        Sample(name: "sk-", text: "token sk-proj-\(fake(30)) fin", secret: fake(30)),
        Sample(name: "Bearer", text: "Authorization: Bearer \(fake(30)) fin", secret: fake(30)),
        Sample(name: "ghp_", text: "jeton ghp_\(gh) fin", secret: gh),
        Sample(name: "gho_", text: "jeton gho_\(gh) fin", secret: gh),
        Sample(name: "ghu_", text: "jeton ghu_\(gh) fin", secret: gh),
        Sample(name: "ghs_", text: "jeton ghs_\(gh) fin", secret: gh),
        Sample(name: "ghr_", text: "jeton ghr_\(gh) fin", secret: gh),
        Sample(name: "github_pat_", text: "jeton github_pat_\(pat) fin", secret: pat),
        Sample(name: "AWS AKIA", text: "aws_id \(aws) fin", secret: aws),
        // F-45 : jetons npm, GitLab, OAuth Google (defense en profondeur, pas une frontiere de securite).
        Sample(name: "npm_", text: "registre npm_\(fake(36)) fin", secret: fake(36)),
        Sample(name: "glpat-", text: "gitlab glpat-\(fake(24, alphabet: "FakeGL0123_-")) fin", secret: fake(24, alphabet: "FakeGL0123_-")),
        Sample(name: "ya29.", text: "oauth ya29.\(fake(60, alphabet: "FakeYa0123_-")) fin", secret: fake(60, alphabet: "FakeYa0123_-")),
        Sample(name: "Slack", text: "slack xoxb-\(fake(24, alphabet: "FakeSlack0123")) fin", secret: fake(24, alphabet: "FakeSlack0123")),
        Sample(name: "Stripe sk_live", text: "stripe sk_live_\(fake(24)) fin", secret: fake(24)),
        Sample(name: "Stripe rk_live", text: "stripe rk_live_\(fake(24)) fin", secret: fake(24)),
        Sample(name: "JWT", text: "jwt \(jwtHeader).\(jwtBody).\(jwtSig) fin", secret: jwtBody),
        Sample(name: "PEM", text: "avant\n-----BEGIN RSA PRIVATE KEY-----\n\(pemBody)\n-----END RSA PRIVATE KEY-----\napres", secret: pemBody),
        Sample(name: "URL identifiants", text: "git clone https://alice:\(fake(20))@example.com/x/y.git fin", secret: fake(20)),
        Sample(name: "URL jeton seul", text: "remote https://\(fake(20))@example.com/x fin", secret: fake(20)),
        Sample(name: "Basic", text: "Authorization: Basic \(fake(24, alphabet: "FakeBasic0123")) fin", secret: fake(24, alphabet: "FakeBasic0123")),
        Sample(name: ".env KEY", text: "API_KEY=\(fake(24)) fin", secret: fake(24)),
        Sample(name: ".env TOKEN guillemets", text: "GITHUB_TOKEN=\"\(fake(24)) avec espace\" fin", secret: fake(24)),
        Sample(name: ".env SECRET apostrophes", text: "client_secret = '\(fake(24))' fin", secret: fake(24)),
        Sample(name: ".env PASSWORD", text: "DB_PASSWORD=\(fake(24)) fin", secret: fake(24))
    ]
}()

@Suite("SecretScrubber : motifs, flux, performance")
struct SecretScrubberTests {
    @Test("Chaque motif du corpus factice est masque", arguments: corpus)
    private func eachPattern(_ sample: Sample) {
        let output = SecretScrubber.scrub(sample.text)
        #expect(!output.contains(sample.secret), "motif « \(sample.name) » non masque : \(output)")
        #expect(output.contains(SecretScrubber.placeholder))
        #expect(SecretScrubber.scrub(output) == output, "le nettoyage doit etre idempotent")
    }

    @Test("Non-regression : motifs historiques et texte ordinaire intact")
    func legacyAndProse() {
        let legacy = SecretScrubber.scrub("Authorization: Bearer abcdefgh12345678 et sk-proj-AAAAAAAAAAAAAAAAAAAA, sk-ant-abcdef12 AIzaSyA-fake-0123456789abcdef")
        #expect(!legacy.contains("abcdefgh12345678") && !legacy.contains("AAAAAAAAAAAAAAAAAAAA") && !legacy.contains("abcdef12") && !legacy.contains("0123456789abcdef"))
        let prose = "Bonjour, voici une phrase normale : le token est expiré, la clé USB et le mot de passe oublié. sk-court, Bearer, ghp_x, https://github.com/o/r, PATH=/usr/bin, a=b."
        #expect(SecretScrubber.scrub(prose) == prose)
        #expect(SecretScrubber.scrub("") == "")
    }

    @Test("Valeurs explicites : masquees ; moins de 4 caracteres ignorees")
    func explicitSecrets() {
        #expect(SecretScrubber.scrub("mot de passe: hunter2xyz fin", secrets: ["hunter2xyz"]) == "mot de passe: [redacted] fin")
        #expect(SecretScrubber.scrub("abc", secrets: ["abc"]) == "abc")
    }

    @Test("Les noms et l'hote sont conserves, seule la valeur est masquee")
    func keepsContext() {
        #expect(SecretScrubber.scrub("API_KEY=\(fake(20)) x") == "API_KEY=[redacted] x")
        #expect(SecretScrubber.scrub("https://alice:\(fake(20))@example.com/p") == "https://[redacted]@example.com/p")
        #expect(SecretScrubber.scrub("Authorization: Basic \(fake(20))") == "Authorization: Basic [redacted]")
    }

    @Test("PEM sans ligne de fin : masque jusqu'a la fin du texte")
    func unterminatedPEM() {
        let output = SecretScrubber.scrub("debut\n-----BEGIN PRIVATE KEY-----\n\(pemBody)")
        #expect(output == "debut\n[redacted]")
    }

    // MARK: Flux

    private func streamed(_ text: String, chunk: Int, secrets: [String] = []) -> String {
        var scrubber = SecretStreamScrubber(secrets: secrets)
        var output = ""
        var buffer = ""
        for character in text {
            buffer.append(character)
            if buffer.count == chunk { output += scrubber.push(buffer); buffer = "" }
        }
        if !buffer.isEmpty { output += scrubber.push(buffer) }
        return output + scrubber.finish()
    }

    @Test("Secret coupe entre deux morceaux : nettoye, a toutes les positions et tailles de morceaux, identique au nettoyage global", arguments: corpus)
    private func splitSecret(_ sample: Sample) {
        for lead in stride(from: 0, to: 330, by: 19) {
            let filler = String(String(repeating: "lorem ", count: lead / 6 + 1).prefix(lead))
            let text = filler + " " + sample.text + " " + String(repeating: "fin de ligne. ", count: 15)
            let expected = SecretScrubber.scrub(text)
            for chunk in [3, 11, 64] {
                let output = streamed(text, chunk: chunk)
                #expect(!output.contains(sample.secret), "« \(sample.name) » fuit (lead \(lead), morceaux \(chunk))")
                #expect(output == expected, "« \(sample.name) » : flux different du nettoyage global (lead \(lead), morceaux \(chunk))")
            }
        }
        // morceaux d'un seul caractere, un decalage
        let text = String(repeating: "lorem ", count: 40) + sample.text + String(repeating: " ipsum", count: 40)
        #expect(!streamed(text, chunk: 1).contains(sample.secret))
    }

    @Test("Coupure au milieu d'un caractere compose (emoji) : texte intact")
    func emojiBoundary() {
        let text = String(repeating: "🙂é", count: 200) + " API_KEY=\(fake(20)) " + String(repeating: "🙂", count: 200)
        let output = streamed(text, chunk: 7)
        #expect(output == SecretScrubber.scrub(text) && !output.contains(fake(20)))
    }

    @Test("Valeur explicite coupee entre deux morceaux")
    func explicitSecretSplit() {
        let secret = "hunter2-" + fake(30)
        let text = String(repeating: "lorem ", count: 60) + secret + String(repeating: " ipsum", count: 60)
        for chunk in [1, 5, 40] { #expect(!streamed(text, chunk: chunk, secrets: [secret]).contains(secret)) }
    }

    @Test("Secret demesure (300 Kio) : masque, et la suite n'est pas divulguee, fin de texte preservee")
    func oversizedSecrets() {
        var token = SecretStreamScrubber(maxPending: 4096)
        var output = token.push("avant ghp_")
        for _ in 0..<30 { output += token.push(fake(10_000)) }
        output += token.push(" apres") + token.finish()
        #expect(!output.contains("FakeExample") && output.hasPrefix("avant ") && output.hasSuffix(" apres") && output.contains(SecretScrubber.placeholder))

        var pem = SecretStreamScrubber(maxPending: 4096)
        var pemOut = pem.push("avant\n-----BEGIN PRIVATE KEY-----\n")
        for _ in 0..<30 { pemOut += pem.push(fake(10_000, alphabet: "FAKEfakeKEY0123/+") + "\n") }
        pemOut += pem.push("-----END PRIVATE KEY-----\napres") + pem.finish()
        #expect(!pemOut.contains("FAKEfake") && pemOut.hasPrefix("avant\n") && pemOut.hasSuffix("\napres"))
    }

    // MARK: Performance

    /// Ligne de 1 Mio (UTF-16 ~ 1 048 576 unites) melant du texte, des secrets et des motifs hostiles.
    private func hostileLines() -> [(name: String, text: String)] {
        let mebi = 1_048_576
        func repeated(_ unit: String) -> String { String(repeating: unit, count: mebi / unit.count + 1).prefix(mebi).description }
        var mixed = ""
        var index = 0
        while mixed.utf16.count < mebi {
            mixed += "ligne \(index) lorem ipsum dolor sit amet "
            if index % 500 == 0 { mixed += "ghp_\(fake(36)) API_KEY=\(fake(20)) https://u:\(fake(12))@h.example/x " }
            index += 1
        }
        return [
            ("melange realiste", mixed),
            ("KEY repete", repeated("KEY")),
            ("sk- repete", repeated("sk-")),
            ("Bearer et espaces", "Bearer" + String(repeating: " ", count: mebi)),
            ("BEGIN PEM repete", repeated("-----BEGIN PRIVATE KEY-----")),
            ("eyJ repete", repeated("eyJabcdef.")),
            ("schema:// repete", repeated("a://xxxxxxxx")),
            ("un seul mot", String(repeating: "a", count: mebi)),
            ("NOM_TOKEN= repete", repeated("A_TOKEN=\"")),
        ]
    }

    /// Seuil volontairement large : le test detecte une explosion (quadratique), pas une variation de machine.
    /// Les mesures reelles sont rapportees a part ; ce seuil est de 15 s par ligne en configuration Debug.
    static let lineBudget: Duration = .seconds(15)

    @Test("Ligne de 1 Mio (texte, secrets, motifs hostiles) : nettoyage et flux dans le budget de temps")
    func megabyteLinePerformance() {
        let clock = ContinuousClock()
        for line in hostileLines() {
            var output = ""
            let elapsed = clock.measure { output = SecretScrubber.scrub(line.text) }
            #expect(elapsed < Self.lineBudget, "« \(line.name) » : \(elapsed)")
            #expect(!output.contains("ghp_FakeExample"))
            var scrubber = SecretStreamScrubber()
            var streamedOutput = ""
            let streamElapsed = clock.measure {
                var start = line.text.startIndex
                while start < line.text.endIndex {
                    let end = line.text.index(start, offsetBy: 8192, limitedBy: line.text.endIndex) ?? line.text.endIndex
                    streamedOutput += scrubber.push(String(line.text[start..<end]))
                    start = end
                }
                streamedOutput += scrubber.finish()
            }
            #expect(streamElapsed < Self.lineBudget, "flux « \(line.name) » : \(streamElapsed)")
            #expect(!streamedOutput.contains("ghp_FakeExample"))
        }
    }
}
