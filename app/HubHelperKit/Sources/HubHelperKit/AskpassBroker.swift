import Foundation
import Darwin
import Synchronization
import HubShared

public enum AskpassError: Error, Sendable, Hashable {
    case unsafeParameter
    case io(Int32)
}

/// Askpass EPHEMERE d'un clonage (architecture §4.3 point 3, F-10, F-36, spike S3/S5) :
/// - un script `0700` dans un dossier prive `0700`, a contenu FIXE et strict, SANS chemin ni jeton, supprime apres usage ;
/// - le jeton voyage dans un TUBE ANONYME dont l'extremite de lecture est un descripteur HERITE (fd 3 du fils `git`, puis de l'askpass) :
///   ni l'URL, ni argv, ni l'environnement, ni le disque, et aucun objet nomme du systeme de fichiers que quelqu'un pourrait ouvrir ;
/// - le script ne repond qu'aux deux invites EXACTES `Username for 'https://<hote>': ` et `Password for 'https://x-access-token@<hote>': `
///   (hote = github.com) ; toute autre invite (autre hote, redirection) = refus, le jeton n'est pas lu ;
/// - le tube est consomme une seule fois : une seconde invite lit la fin de fichier et echoue ;
/// - le script ne contient AUCUN chemin : un dossier personnel contenant une apostrophe ou une espace ne le casse plus.
public final class AskpassSession: Sendable {
    public static let username = "x-access-token"
    /// Numero du descripteur du jeton dans le fils (`git`), herite par l'askpass.
    public static let childDescriptor: Int32 = 3

    public let scriptPath: String
    private let directory: String
    private let tokenReadFD: Int32
    private let state = Mutex(State())

    private struct State {
        var cleaned = false
        var readEndClosed = false
    }

    /// `runDirectory` : dossier prive du helper. `host` : nom d'hote seul (regle stricte). Les octets du jeton sont ecrits dans le tube
    /// directement depuis le stockage effacable, sans copie en `String`.
    public init(runDirectory: String, scheme: String = "https", host: String, credential: GitHubCredential) throws(AskpassError) {
        guard Self.isAllowedScheme(scheme), Self.isSafeHost(host), Self.isUsablePath(runDirectory) else { throw .unsafeParameter }
        let directory = runDirectory + "/askpass-" + UUID().uuidString
        guard mkdir(directory, 0o700) == 0 else { throw .io(errno) }
        chmod(directory, 0o700)
        var ends: [Int32] = [0, 0]
        guard pipe(&ends) == 0 else {
            let failure = errno
            rmdir(directory)
            throw .io(failure)
        }
        // Les deux extremites sont CLOEXEC : aucun autre lancement ne les herite ; seule l'action `dup2` du lancement vers le fd 3 du fils
        // efface le drapeau, sur le fils uniquement.
        for fd in ends { _ = fcntl(fd, F_SETFD, FD_CLOEXEC) }
        // Numero eleve (>= 10) : jamais egal au fd 3 du fils, ni a un descripteur standard.
        let moved = fcntl(ends[0], F_DUPFD_CLOEXEC, 10)
        if moved >= 0 { close(ends[0]); ends[0] = moved }
        let readEnd = ends[0], writeEnd = ends[1]
        // Le jeton (+ fin de ligne) est depose dans le tampon du noyau puis l'extremite d'ecriture est FERMEE : le lecteur voit ensuite la fin
        // de fichier (seconde invite = echec immediat, jamais d'attente).
        let ok = credential.withBytes { raw -> Bool in
            guard let base = raw.baseAddress, raw.count > 0 else { return false }
            return write(writeEnd, base, raw.count) == raw.count
        }
        let newline: [UInt8] = [0x0A]
        let wroteNewline = ok && write(writeEnd, newline, 1) == 1
        close(writeEnd)
        guard wroteNewline else {
            close(readEnd); rmdir(directory)
            throw .io(EIO)
        }
        let script = directory + "/askpass.sh"
        let body = Self.scriptBody(scheme: scheme, host: host)
        let scriptFD = open(script, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o700)
        guard scriptFD >= 0 else {
            let failure = errno
            close(readEnd); rmdir(directory)
            throw .io(failure)
        }
        let written = body.withCString { write(scriptFD, $0, strlen($0)) }
        fchmod(scriptFD, 0o700)
        close(scriptFD)
        guard written > 0 else {
            close(readEnd); unlink(script); rmdir(directory)
            throw .io(EIO)
        }
        self.scriptPath = script
        self.directory = directory
        self.tokenReadFD = readEnd
    }

    /// Extremite de lecture a donner au fils (`SpawnSpec.inheritedDescriptors`). Valide tant que ni `closeReadEnd()` ni `cleanup()` n'ont eu lieu.
    public var readDescriptor: Int32 { tokenReadFD }

    /// Ferme la copie du PARENT (a appeler des que le fils est lance : le jeton ne vit plus que dans le fils). Idempotent.
    public func closeReadEnd() {
        let first = state.withLock { s -> Bool in
            if s.readEndClosed { return false }
            s.readEndClosed = true
            return true
        }
        if first { close(tokenReadFD) }
    }

    /// Supprime le script et le dossier ; ferme le tube (le jeton eventuellement non lu disparait avec lui). Idempotent.
    public func cleanup() {
        // Une seule fois : un second `close` fermerait un descripteur reutilise par un autre composant.
        let first = state.withLock { s -> Bool in
            if s.cleaned { return false }
            s.cleaned = true
            return true
        }
        guard first else { return }
        closeReadEnd()
        unlink(scriptPath)
        rmdir(directory)
    }

    /// Dossier de l'askpass (tests : verifier la suppression).
    public var directoryPath: String { directory }

    /// `http` n'existe que dans les builds DEBUG (serveur local des tests) : jamais dans le helper livre.
    static func isAllowedScheme(_ scheme: String) -> Bool {
        #if DEBUG
        scheme == "https" || scheme == "http"
        #else
        scheme == "https"
        #endif
    }

    static func isSafeHost(_ host: String) -> Bool {
        !host.isEmpty && host.utf8.count <= 100 && host.utf8.allSatisfy {
            ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x61 && $0 <= 0x7A) || $0 == 0x2E || $0 == 0x2D || $0 == 0x3A
        }
    }

    /// Chemin absolu utilisable : AUCUN caractere de controle, 900 octets au plus. L'apostrophe et l'espace sont acceptees (F-36) : le
    /// chemin n'est jamais interprete par un shell (le script ne le contient pas ; git execute le script directement).
    static func isUsablePath(_ path: String) -> Bool {
        path.hasPrefix("/") && path.utf8.count <= 900 && path.utf8.allSatisfy { $0 >= 0x20 && $0 != 0x7F }
    }

    /// Contenu du script. `host` est valide par `isSafeHost` : aucun guillemet ni caractere special. Le jeton est lu sur le descripteur 3.
    static func scriptBody(scheme: String, host: String) -> String {
        """
        #!/bin/sh
        # Askpass ephemere de Luina Harness : un seul usage, hote unique, jeton lu sur le descripteur herite \(childDescriptor) (jamais sur le disque).
        case "$1" in
          "Username for '\(scheme)://\(host)': ")
            printf '%s\\n' '\(username)'
            ;;
          "Password for '\(scheme)://\(username)@\(host)': ")
            IFS= read -r token <&\(childDescriptor) || exit 1
            printf '%s\\n' "$token"
            ;;
          *)
            exit 1
            ;;
        esac

        """
    }
}
