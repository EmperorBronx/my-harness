import Foundation

/// Masque les secrets dans un texte (corps d'erreur serveur, messages de journal, sortie d'agent).
///
/// IMPORTANT (honnetete) : ce n'est PAS une frontiere de securite. Il reconnait des FORMES connues de secrets et des valeurs
/// explicitement fournies ; un secret de forme inconnue, encode, fragmente ou reformule passe a travers. C'est une defense en
/// profondeur contre les fuites accidentelles, jamais une garantie. Aucune interface ne doit laisser croire le contraire.
///
/// Les motifs ont des quantificateurs BORNES partout ou un retour arriere pourrait devenir quadratique (une ligne de 1 Mio
/// hostile doit rester traitee en temps lineaire) ; voir le test de performance.
public enum SecretScrubber {
    public static let placeholder = "[redacted]"

    /// Comment un secret tronque par une coupure de flux doit continuer a etre ignore.
    enum Continuation: Sendable { case token, pem }

    struct Rule: Sendable {
        let regex: NSRegularExpression
        /// Modele de remplacement ICU ; `nil` = `placeholder` pour toute la correspondance.
        let template: String?
        let continuation: Continuation

        init(_ pattern: String, template: String? = nil, continuation: Continuation = .token) {
            // Les motifs sont des constantes du module : une erreur de syntaxe est une faute de programmation detectee par les tests.
            guard let regex = try? NSRegularExpression(pattern: pattern) else { preconditionFailure("motif invalide : \(pattern)") }
            self.regex = regex
            self.template = template
            self.continuation = continuation
        }
    }

    static let pemEndPattern = "-----END [A-Z0-9 ]{0,40}PRIVATE KEY(?: BLOCK)?-----"

    // Formes connues de secrets (corpus d'exemples FICTIFS dans les tests).
    static let rules: [Rule] = [
        Rule("sk-ant-[A-Za-z0-9_\\-]{6,}"),
        Rule("AIza[0-9A-Za-z_\\-]{16,}"),
        Rule("sk-[A-Za-z0-9_\\-]{16,}"),
        Rule("Bearer\\s{1,64}[A-Za-z0-9._~+/\\-]{8,}=*"),
        // GitHub : jetons classiques (ghp_, gho_, ghu_, ghs_, ghr_) et a granularite fine (github_pat_).
        Rule("gh[pousr]_[A-Za-z0-9]{16,}"),
        Rule("github_pat_[A-Za-z0-9_]{16,}"),
        // npm (jetons d'acces), GitLab (jetons personnels glpat-), Google OAuth (jetons d'acces ya29.) : defense en profondeur (F-45).
        Rule("npm_[A-Za-z0-9]{16,}"),
        Rule("glpat-[A-Za-z0-9_\\-]{16,}"),
        Rule("ya29\\.[A-Za-z0-9_\\-]{16,}"),
        // AWS : identifiants d'acces (permanents AKIA, temporaires ASIA).
        Rule("(?<![A-Z0-9])(?:AKIA|ASIA)[A-Z0-9]{16}(?![A-Z0-9])"),
        // Slack, Stripe (cles secretes et restreintes de production).
        Rule("xox[baprs]-[A-Za-z0-9-]{10,}"),
        Rule("(?:sk|rk)_live_[A-Za-z0-9]{10,}"),
        // JWT : en-tete.charge.signature (signature eventuellement vide).
        Rule("eyJ[A-Za-z0-9_\\-]{5,}\\.[A-Za-z0-9_\\-]{5,}\\.[A-Za-z0-9_\\-]*"),
        // Blocs PEM de cle privee, multilignes ; un bloc sans fin est masque jusqu'a la fin du texte.
        Rule("-----BEGIN [A-Z0-9 ]{0,40}PRIVATE KEY(?: BLOCK)?-----[\\s\\S]*?(?:\\Q-----END\\E [A-Z0-9 ]{0,40}PRIVATE KEY(?: BLOCK)?-----|\\z)", continuation: .pem),
        // URL avec identifiants : schema://utilisateur:motdepasse@hote (ou jeton@hote). Le reste de l'URL est conserve.
        Rule("([A-Za-z][A-Za-z0-9+.\\-]{1,10}://)[^\\s/@]{1,256}@", template: "$1[redacted]@"),
        // En-tete HTTP Basic.
        Rule("(?i)(Authorization\\s{0,8}:\\s{0,8}Basic\\s{1,16})[A-Za-z0-9+/]{6,}={0,2}", template: "$1[redacted]"),
        // Affectations de type .env : NOM_EVOCATEUR=valeur (KEY, TOKEN, SECRET, PASSWORD, PASSWD ; faux positifs assumes).
        // Le nom est conserve, la valeur masquee. Valeur entre guillemets ou jusqu'au premier espace.
        Rule("(?i)(?<![A-Za-z0-9_])([A-Za-z0-9_]{0,40}(?:KEY|TOKEN|SECRET|PASSWORD|PASSWD)[A-Za-z0-9_]{0,40}[ \\t]{0,4}=[ \\t]{0,4})(?:\"[^\"\\r\\n]*\"|'[^'\\r\\n]*'|[^\\s\"']+)", template: "$1[redacted]")
    ]

    struct Hit: Sendable {
        var range: NSRange
        var replacement: String
        var continuation: Continuation
        var end: Int { NSMaxRange(range) }
    }

    public static func scrub(_ text: String, secrets: [String] = []) -> String {
        guard !text.isEmpty else { return text }
        let ns = text as NSString
        return apply(hits(in: ns, secrets: secrets), to: ns, upTo: ns.length)
    }

    /// Correspondances triees, disjointes. Deux correspondances qui se chevauchent sont fusionnees (remplacement complet).
    static func hits(in ns: NSString, secrets: [String]) -> [Hit] {
        let whole = NSRange(location: 0, length: ns.length)
        var found: [Hit] = []
        for secret in secrets where secret.count >= 4 {
            var searchRange = whole
            while searchRange.length > 0 {
                let r = ns.range(of: secret, options: [.literal], range: searchRange)
                guard r.location != NSNotFound else { break }
                found.append(Hit(range: r, replacement: placeholder, continuation: .token))
                searchRange = NSRange(location: NSMaxRange(r), length: ns.length - NSMaxRange(r))
            }
        }
        let string = ns as String
        for rule in rules {
            for match in rule.regex.matches(in: string, range: whole) {
                let replacement = rule.template.map { rule.regex.replacementString(for: match, in: string, offset: 0, template: $0) } ?? placeholder
                found.append(Hit(range: match.range, replacement: replacement, continuation: rule.continuation))
            }
        }
        found.sort { ($0.range.location, -$0.range.length) < ($1.range.location, -$1.range.length) }
        var merged: [Hit] = []
        for hit in found {
            guard var last = merged.last else { merged.append(hit); continue }
            if hit.range.location >= last.end {
                merged.append(hit)
            } else if hit.end > last.end {
                // chevauchement partiel : union, remplacement complet (jamais de morceau de secret conserve)
                last.range = NSRange(location: last.range.location, length: hit.end - last.range.location)
                last.replacement = placeholder
                last.continuation = hit.continuation
                merged[merged.count - 1] = last
            }
        }
        return merged
    }

    /// Texte `[0, limit)` avec les correspondances terminant avant `limit` remplacees.
    static func apply(_ hits: [Hit], to ns: NSString, upTo limit: Int) -> String {
        var output = ""
        var cursor = 0
        for hit in hits where hit.end <= limit {
            output += ns.substring(with: NSRange(location: cursor, length: hit.range.location - cursor))
            output += hit.replacement
            cursor = hit.end
        }
        output += ns.substring(with: NSRange(location: cursor, length: limit - cursor))
        return output
    }
}

/// Variante « flux » : nettoie un texte recu par morceaux (sortie d'un processus, flux reseau) quand un secret peut etre
/// COUPE entre deux morceaux. Un tampon de recouvrement retient la fin du texte non emis ; tout secret a cheval sur la
/// coupure est retenu en entier jusqu'a ce qu'il soit complet. Meme avertissement que `SecretScrubber` : pas une frontiere de securite.
///
/// Usage : `push` pour chaque morceau (la partie sure est retournee), puis `finish` a la fin du flux.
/// La concatenation des retours equivaut a `SecretScrubber.scrub` du texte complet (verifie par test sur un corpus).
public struct SecretStreamScrubber: Sendable {
    private let secrets: [String]
    private let holdback: Int
    private let maxPending: Int
    private var pending = ""
    private var swallowing: SecretScrubber.Continuation?
    /// Plancher du recouvrement : couvre le prefixe d'un nom de variable (.env) et le plus long motif minimal.
    static let minimumHoldback = 128

    /// - Parameters:
    ///   - holdback: caracteres (UTF-16) toujours retenus ; doit depasser la longueur minimale du plus long motif ou secret.
    ///   - maxPending: borne de memoire retenue. Un secret plus long est masque puis le reste est IGNORE jusqu'a sa fin
    ///     (espace pour un jeton, `-----END ...-----` pour un bloc PEM), ce qui evite toute fuite de la suite.
    public init(secrets: [String] = [], holdback: Int = 512, maxPending: Int = 65_536) {
        self.secrets = secrets
        self.holdback = max(holdback, Self.minimumHoldback, secrets.map { $0.utf16.count }.max() ?? 0)
        self.maxPending = max(maxPending, self.holdback * 2)
    }

    /// Partie du texte dont le nettoyage est definitif ; le reste est retenu.
    public mutating func push(_ chunk: String) -> String {
        var buffer = pending + chunk
        pending = ""
        if let mode = swallowing {
            buffer = consume(buffer, mode: mode)
            if swallowing != nil { return "" }
        }
        let ns = buffer as NSString
        let length = ns.length
        guard length > holdback else { pending = buffer; return "" }

        let hits = SecretScrubber.hits(in: ns, secrets: secrets)
        var cut = length - holdback
        var swallowAfter: SecretScrubber.Continuation?
        if let crossing = hits.first(where: { $0.range.location < cut && $0.end > cut }) {
            if length - crossing.range.location > maxPending {
                // Secret demesure : masque, puis la suite est ignoree jusqu'a sa fin.
                cut = crossing.end
                if crossing.end == length { swallowAfter = crossing.continuation }
            } else {
                cut = crossing.range.location
            }
        }
        if cut > 0, cut < length, UTF16.isTrailSurrogate(ns.character(at: cut)) { cut -= 1 }
        let output = SecretScrubber.apply(hits, to: ns, upTo: cut)
        if let swallowAfter {
            swallowing = swallowAfter
            pending = ""
        } else {
            pending = ns.substring(from: cut)
        }
        return output
    }

    /// Fin du flux : vide le tampon (un secret incomplet y est masque tel quel).
    public mutating func finish() -> String {
        defer { pending = ""; swallowing = nil }
        guard swallowing == nil else { return "" }
        return SecretScrubber.scrub(pending, secrets: secrets)
    }

    /// Ecarte la suite d'un secret deja masque ; garde un petit tampon pour reperer une marque de fin coupee.
    private mutating func consume(_ buffer: String, mode: SecretScrubber.Continuation) -> String {
        let ns = buffer as NSString
        switch mode {
        case .token:
            if let end = buffer.firstIndex(where: { $0.isWhitespace }) {
                swallowing = nil
                return String(buffer[end...])
            }
            return ""
        case .pem:
            if let regex = try? NSRegularExpression(pattern: SecretScrubber.pemEndPattern),
               let match = regex.firstMatch(in: buffer, range: NSRange(location: 0, length: ns.length)) {
                swallowing = nil
                return ns.substring(from: NSMaxRange(match.range))
            }
            var keep = min(80, ns.length)
            if keep < ns.length, UTF16.isTrailSurrogate(ns.character(at: ns.length - keep)) { keep -= 1 }
            pending = ns.substring(from: ns.length - keep)
            return ""
        }
    }
}

