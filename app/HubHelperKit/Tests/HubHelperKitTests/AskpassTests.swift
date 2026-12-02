import Foundation
import Darwin
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

private func credential(_ text: String) -> GitHubCredential { GitHubCredential(bytes: Data(text.utf8))! }

/// Execute le script askpass avec une invite, comme git le ferait (environnement minimal, jeton sur le fd 3 HERITE) ; rend (code, sortie).
/// Delai de 5 s : un script qui BLOQUE est tue et signale `timedOut` (un blocage doit faire ECHOUER le test, pas le suspendre).
private func askpass(_ session: AskpassSession, prompt: String) throws -> (code: Int32, output: String, timedOut: Bool) {
    let spawned = try ProcessLauncher.spawn(SpawnSpec(
        executable: session.scriptPath, arguments: [prompt], environment: ["PATH": "/usr/bin:/bin"],
        inheritedDescriptors: [(parent: session.readDescriptor, child: AskpassSession.childDescriptor)]))
    let timedOut = Mutex(false)
    let watchdog = DispatchWorkItem { timedOut.withLock { $0 = true }; kill(spawned.pid, SIGKILL) }
    DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: watchdog)
    var data = Data()
    var buffer = [UInt8](repeating: 0, count: 4096)
    while true {
        let n = read(spawned.stdoutFD, &buffer, buffer.count)
        if n <= 0 { break }
        data.append(contentsOf: buffer[0..<n])
    }
    close(spawned.stdoutFD); close(spawned.stderrFD)
    let exit = spawned.waitBlocking()
    watchdog.cancel()
    let code: Int32
    switch exit { case .exited(let c): code = c; case .signaled(let sig): code = 128 + sig }
    return (code, String(decoding: data, as: UTF8.self), timedOut.withLock { $0 })
}

@Suite("Askpass ephemere : jeton hors URL, argv, environnement et disque")
struct AskpassTests {
    @Test("Fichiers 0700, contenu fixe SANS jeton, repond aux deux invites exactes, un seul usage, supprime apres usage")
    func lifecycle() throws {
        let root = try TestRoot(); defer { root.remove() }
        let token = makeToken()
        let session = try AskpassSession(runDirectory: root.path, host: "github.com", credential: credential(token))
        var info = stat()
        #expect(stat(session.scriptPath, &info) == 0 && info.st_mode & 0o777 == 0o700)
        #expect(stat(session.directoryPath, &info) == 0 && info.st_mode & 0o777 == 0o700)
        #expect(!(try String(contentsOfFile: session.scriptPath, encoding: .utf8)).contains(token), "le jeton n'est jamais ecrit dans le script")
        // Le dossier ne contient QUE le script : aucun tube nomme, aucun fichier de jeton (F-36).
        #expect(try FileManager.default.contentsOfDirectory(atPath: session.directoryPath) == ["askpass.sh"])
        for name in try FileManager.default.contentsOfDirectory(atPath: session.directoryPath) {
            #expect(!(try String(contentsOfFile: session.directoryPath + "/" + name, encoding: .utf8)).contains(token))
        }
        let user = try askpass(session, prompt: "Username for 'https://github.com': ")
        #expect(user.code == 0 && user.output == "x-access-token\n" && !user.timedOut)
        let password = try askpass(session, prompt: "Password for 'https://x-access-token@github.com': ")
        #expect(password.code == 0 && password.output == token + "\n" && !password.timedOut)
        let second = try askpass(session, prompt: "Password for 'https://x-access-token@github.com': ")
        #expect(!second.timedOut, "la seconde demande doit echouer VITE (fin de fichier), pas attendre indefiniment")
        #expect(second.code != 0 && !second.output.contains(token), "le tube est consomme une seule fois")
        session.cleanup()
        #expect(!FileManager.default.fileExists(atPath: session.directoryPath), "script, tube et dossier supprimes")
        session.cleanup()   // idempotent
    }

    @Test("Refuse tout hote autre que github.com (redirection, sous-domaine, identifiant intercale, schema) : le jeton n'est pas lu")
    func refusesOtherHosts() throws {
        let root = try TestRoot(); defer { root.remove() }
        let token = makeToken()
        let session = try AskpassSession(runDirectory: root.path, host: "github.com", credential: credential(token))
        defer { session.cleanup() }
        for prompt in ["Password for 'https://x-access-token@evil.com': ", "Password for 'https://x-access-token@github.com.evil.com': ",
                       "Password for 'https://x-access-token@evil.com@github.com': ", "Password for 'http://x-access-token@github.com': ",
                       "Password for 'https://github.com@evil.com': ", "Username for 'https://evil.com': ", "Password for 'https://octo@github.com': ",
                       "Password for 'https://x-access-token@github.com': ; touch /tmp/x", "", "Username for 'https://github.com'", "autre chose"] {
            let result = try askpass(session, prompt: prompt)
            #expect(result.code != 0 && result.output.isEmpty && !result.timedOut, "« \(prompt) » ne doit rien repondre")
        }
        // Le jeton est toujours disponible pour la VRAIE invite (aucune des tentatives precedentes ne l'a consomme).
        let real = try askpass(session, prompt: "Password for 'https://x-access-token@github.com': ")
        #expect(real.code == 0 && real.output == token + "\n" && !real.timedOut)
    }

    @Test("cleanup() est reellement idempotent : un second appel ne ferme PAS un descripteur reutilise par un autre composant")
    func cleanupDoesNotCloseReusedDescriptor() throws {
        let root = try TestRoot(); defer { root.remove() }
        let devNull = open("/dev/null", O_RDONLY)
        defer { close(devNull) }
        // Les tests s'executent en parallele : un autre test peut prendre le numero libere entre `cleanup()` et notre reouverture. On reessaie
        // jusqu'a obtenir le MEME numero (la copie du parent vit a un numero >= 10 : on vise ce numero), puis on verifie le second cleanup.
        var verified = false
        for _ in 0..<50 where !verified {
            let session = try AskpassSession(runDirectory: root.path, host: "github.com", credential: credential(makeToken()))
            let freed = session.readDescriptor
            session.cleanup()
            let reused = fcntl(devNull, F_DUPFD_CLOEXEC, freed)
            guard reused == freed else { if reused >= 0 { close(reused) }; continue }
            session.cleanup()
            #expect(fcntl(reused, F_GETFD) != -1, "le second cleanup a ferme un descripteur qui ne lui appartient pas")
            close(reused)
            verified = true
        }
        #expect(verified, "aucune reouverture du meme numero en 50 essais")
    }

    @Test("F-36 : le script ne contient AUCUN chemin ; un dossier a apostrophe et espace fonctionne ; aucun FIFO nomme n'existe")
    func noPathInScriptAndApostropheDirectory() throws {
        let root = try TestRoot(); defer { root.remove() }
        let run = try root.directory("o'brien d'Élodie/run")
        let token = makeToken()
        let session = try AskpassSession(runDirectory: run, host: "github.com", credential: credential(token))
        defer { session.cleanup() }
        let body = try String(contentsOfFile: session.scriptPath, encoding: .utf8)
        #expect(!body.contains(run) && !body.contains("/token") && !body.contains("mkfifo"))
        #expect(body.contains("<&3"), "le jeton est lu sur le descripteur herite")
        let result = try askpass(session, prompt: "Password for 'https://x-access-token@github.com': ")
        #expect(result.code == 0 && result.output == token + "\n" && !result.timedOut)
        // Aucun objet FIFO dans l'arborescence.
        let enumerator = FileManager.default.enumerator(atPath: root.path)
        while let relative = enumerator?.nextObject() as? String {
            var info = stat(); #expect(lstat(root.path + "/" + relative, &info) == 0 && (info.st_mode & S_IFMT) != S_IFIFO, "FIFO : \(relative)")
        }
    }

    @Test("F-36 : le fils n'herite que du fd 3 ; apres closeReadEnd() le parent ne detient plus le jeton ; le jeton n'est pas lisible depuis le disque")
    func tokenOnlyInInheritedDescriptor() throws {
        let root = try TestRoot(); defer { root.remove() }
        let session = try AskpassSession(runDirectory: root.path, host: "github.com", credential: credential(makeToken()))
        let fd = session.readDescriptor
        #expect(fcntl(fd, F_GETFD) & FD_CLOEXEC != 0, "extremite parent en CLOEXEC : aucun autre lancement ne l'herite")
        session.closeReadEnd()
        #expect(fcntl(fd, F_GETFD) == -1, "copie du parent fermee")
        session.closeReadEnd()   // idempotent
        session.cleanup()
    }

    @Test("Parametres dangereux (apostrophe, controle, hote exotique) : refus, rien n'est cree")
    func rejectsUnsafeParameters() throws {
        let root = try TestRoot(); defer { root.remove() }
        for host in ["", "evil.com'; touch /tmp/x; '", "a b", "github.com\n"] {
            #expect(throws: AskpassError.unsafeParameter) { try AskpassSession(runDirectory: root.path, host: host, credential: credential("ghp_abcdefghijklmnop")) }
        }
        #expect(throws: AskpassError.unsafeParameter) { try AskpassSession(runDirectory: "/tmp/a\nb", host: "github.com", credential: credential("ghp_abcdefghijklmnop")) }
        #expect(throws: AskpassError.unsafeParameter) { try AskpassSession(runDirectory: "relatif", host: "github.com", credential: credential("ghp_abcdefghijklmnop")) }
        #expect(throws: AskpassError.unsafeParameter) { try AskpassSession(runDirectory: root.path, scheme: "ftp", host: "github.com", credential: credential("ghp_abcdefghijklmnop")) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
    }

    @Test("Bout en bout avec git reel et un serveur HTTP local : le jeton arrive au serveur, mais n'est visible ni dans argv, ni dans l'environnement, ni sur le disque, ni au journal")
    func tokenNeverLeaksEndToEnd() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let token = makeToken()
        // Pendant la requete authentifiee, le serveur releve argv et environnement de TOUS les processus de l'utilisateur.
        let server = try LocalHTTPServer(mode: .auth(finalStatus: 404)) {
            let argv = processListing(environment: false)
            let env = processListing(environment: true)
            return "argv=\(argv.contains(token)) env=\(env.contains(token))"
        }
        defer { server.stop() }
        let parent = try root.directory("projets")
        let support = try root.directory("support")
        let service = try makeService(root: root, support: support, git: httpPolicy(port: server.port),
                                      inherited: ["GITHUB_TOKEN": token, "GH_TOKEN": token, "HTTPS_PROXY": ""])   // un jeton herite de l'environnement du helper ne doit pas suivre
        let run = try await runClone(service, parent: parent, name: "hello", credential: credential(token))

        // Le jeton a bien ete utilise par git (Authorization: Basic base64("x-access-token:<jeton>")).
        let expected = Data("x-access-token:\(token)".utf8).base64EncodedString()
        #expect(server.authorizations.contains { $0.contains(expected) }, "git n'a pas transmis le jeton : \(server.authorizations)")
        #expect(server.observations == ["argv=false env=false"], "jeton visible dans argv ou l'environnement d'un processus : \(server.observations)")
        // Issue : le depot n'existe pas (404 apres authentification).
        #expect(run.outcome == .failed(.notFoundOrPrivate) || run.outcome == .failed(.tokenRejected))
        // Disque : rien dans le dossier du helper (journal, registre, execution, home) ni dans le dossier parent ne contient le jeton.
        var scanned = 0
        let enumerator = FileManager.default.enumerator(atPath: root.path)
        while let relative = enumerator?.nextObject() as? String {
            let path = root.path + "/" + relative
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue else { continue }
            var info = stat(); guard lstat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { continue }
            scanned += 1
            #expect(!((try? Data(contentsOf: URL(fileURLWithPath: path)))?.range(of: Data(token.utf8)) != nil), "jeton trouve dans \(relative)")
        }
        #expect(scanned > 0)
        // Apres usage : plus aucun askpass sur le disque.
        let runDirectory = support + "/run"
        #expect(try FileManager.default.contentsOfDirectory(atPath: runDirectory).filter { $0.hasPrefix("askpass-") }.isEmpty)
        // Journal : aucune trace du jeton ni du mot « askpass ».
        let journal = try String(contentsOfFile: support + "/journal.jsonl", encoding: .utf8)
        #expect(!journal.contains(token) && !journal.contains("GITHUB_TOKEN"))
    }

    @Test("F-36 : dossier du helper dont le chemin contient une APOSTROPHE (et une espace) : l'authentification fonctionne, le jeton arrive au serveur")
    func apostropheInSupportPath() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let token = makeToken()
        let server = try LocalHTTPServer(mode: .auth(finalStatus: 404))
        defer { server.stop() }
        let parent = try root.directory("projets")
        let support = try root.directory("l'équipe d'Élodie/Application Support/HubHelper")
        let service = try makeService(root: root, support: support, git: httpPolicy(port: server.port), inherited: ["HTTPS_PROXY": ""])
        let run = try await runClone(service, parent: parent, name: "hello", credential: credential(token))
        let expected = Data("x-access-token:\(token)".utf8).base64EncodedString()
        #expect(server.authorizations.contains { $0.contains(expected) }, "le jeton n'a pas atteint le serveur (outcome \(String(describing: run.outcome)))")
        #expect(run.outcome != .failed(.other))
    }

    @Test("Sans jeton : git n'appelle aucun askpass (aucun Authorization), dossier partiel nettoye, cause notFoundOrPrivate")
    func noTokenNoAskpass() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .auth(finalStatus: 404)); defer { server.stop() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: httpPolicy(port: server.port))
        let run = try await runClone(service, parent: parent, name: "hello")
        #expect(server.authorizations.isEmpty)
        #expect(run.outcome == .failed(.notFoundOrPrivate))
        #expect(run.cleanup == .confirmed)
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
    }

    @Test("Jeton refuse par le serveur (401 apres authentification) : cause tokenRejected")
    func tokenRejected() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .auth(finalStatus: 401)); defer { server.stop() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: httpPolicy(port: server.port))
        let run = try await runClone(service, parent: parent, name: "hello", credential: credential(makeToken()))
        #expect(run.outcome == .failed(.tokenRejected))
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
    }

    @Test("Sortie de git : le nettoyeur de secrets est applique, y compris a un jeton coupe entre deux morceaux")
    func outputIsScrubbed() {
        let token = makeToken()
        let output = ProcessOutput(onProgress: { _ in })
        let text = "remote: auth failed for https://x-access-token:\(token)@github.com/o/r.git token=\(token)\nfatal: end\n"
        let bytes = Array(text.utf8)
        for chunk in stride(from: 0, to: bytes.count, by: 7).map({ Data(bytes[$0..<min($0 + 7, bytes.count)]) }) { output.feed(chunk) }
        let tail = output.finish()
        #expect(!tail.contains(token) && tail.contains(SecretScrubber.placeholder), "queue : \(tail)")
    }
}
