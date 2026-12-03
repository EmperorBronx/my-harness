import AppKit
import SwiftUI
import Synchronization
import Testing
import HubDesign
import HubShared
// `@testable` : les instantanes de message n'ont pas d'initialiseur public.
@testable import HubCore
@testable import Hub

@Suite("Refonte visuelle : decoupage et coloration du code")
struct RedesignTests {
    @Test func splitsProseAndCode() {
        let blocks = MessageBlock.parse("Avant\n```swift\nlet x = 1\n```\nApres")
        #expect(blocks == [.prose("Avant"), .code(language: "swift", text: "let x = 1"), .prose("Apres")])
    }

    @Test func unterminatedFenceStaysCode() {
        #expect(MessageBlock.parse("```\nabc") == [.code(language: nil, text: "abc")])
    }

    @Test func plainTextIsOneProseBlock() {
        #expect(MessageBlock.parse("Bonjour") == [.prose("Bonjour")])
    }

    @Test func highlighterKeepsTextIntact() {
        let code = "func f() -> Int { // note\n  return Foo.bar\n}"
        #expect(String(CodeHighlighter.highlight(code, language: "swift").characters) == code)
    }

    /// Couleur de la premiere occurrence de `piece` dans le code colore (`nil` : texte ordinaire).
    private func color(of piece: String, in code: String, language: String? = "swift") -> Color? {
        let output = CodeHighlighter.highlight(code, language: language)
        #expect(String(output.characters) == code, "le texte du bloc ne doit jamais changer")
        guard let range = output.range(of: piece) else {
            Issue.record("« \(piece) » introuvable")
            return nil
        }
        return output[range].runs.first?.foregroundColor
    }

    @Test("Chaines en `tokenString`, y compris ce qui ressemble a un mot-cle ou a un commentaire")
    func stringsAreColored() {
        #expect(color(of: "\"abc\"", in: "let x = \"abc\"") == HubColor.tokenString)
        #expect(color(of: "return // non", in: "let x = \"return // non\"") == HubColor.tokenString)
        #expect(color(of: "`a ${b}`", in: "const x = `a ${b}`", language: "js") == HubColor.tokenString)
        #expect(color(of: "'abc'", in: "x = f'abc'", language: "python") == HubColor.tokenString)
        #expect(color(of: "\"a\\\"b\"", in: "let x = \"a\\\"b\" + y") == HubColor.tokenString)
        #expect(color(of: "let", in: "let x = \"abc\"") == HubColor.tokenKeyword)
    }

    @Test("Chaine non refermee, apostrophe et duree de vie Rust : jamais colorees comme des chaines")
    func falseStringsStayPlain() {
        #expect(color(of: "return", in: "let x = \"abc return\nlet y = 1") == nil)
        #expect(color(of: "let y", in: "let x = \"abc\nlet y = 1") == HubColor.tokenKeyword)
        #expect(color(of: "t stop", in: "don't stop 'now'", language: nil) == nil)
        let lifetimes = "fn first<'a>(x: &'a str) -> &'a str { x }"
        let output = CodeHighlighter.highlight(lifetimes, language: "rust")
        #expect(String(output.characters) == lifetimes)
        #expect(!output.runs.contains { $0.foregroundColor == HubColor.tokenString })
        #expect(color(of: "'c'", in: "let x = 'c';", language: "rust") == HubColor.tokenString)
        #expect(color(of: "'\\n'", in: "let x = '\\n';", language: "rs") == HubColor.tokenString)
    }

    @Test("Ligne hostile (apostrophes echappees en Rust) : cout lineaire, texte intact, aucune chaine")
    func hostileLineStaysLinear() throws {
        // Petite taille d'abord : un cout quadratique y depasse deja la borne et arrete le test sans attendre la grande.
        for (length, limit) in [(20_000, Duration.milliseconds(500)), (200_000, .seconds(5))] {
            let line = String(repeating: "\\'", count: length / 2)
            var output = AttributedString()
            let elapsed = ContinuousClock().measure { output = CodeHighlighter.highlight(line, language: "rust") }
            try #require(elapsed < limit, "\(length) caracteres : \(elapsed)")
            #expect(String(output.characters) == line)
            #expect(!output.runs.contains { $0.foregroundColor == HubColor.tokenString })
        }
    }

    @Test("Etiquette composee : seul le premier mot designe le langage", arguments: ["rust,ignore", "Rust no_run", "rs{.line-numbers}"])
    func compoundLanguageTag(tag: String) {
        let code = "fn first<'a>(x: &'a str) -> &'a str { x }"
        let output = CodeHighlighter.highlight(code, language: tag)
        #expect(String(output.characters) == code)
        #expect(!output.runs.contains { $0.foregroundColor == HubColor.tokenString })
        #expect(color(of: "'c'", in: "let x = 'c';", language: tag) == HubColor.tokenString)
    }

    @Test("Prefixes de chaine : Python (et `b'…'` en Rust) seulement ; primes et variables de type Haskell / OCaml en texte")
    func stringPrefixesDependOnLanguage() {
        #expect(color(of: "'abc'", in: "x = rb'abc'", language: "py") == HubColor.tokenString)
        #expect(color(of: "'a'", in: "let x = b'a';", language: "rust") == HubColor.tokenString)
        for (code, language) in [("let r' = f' x in g r'", "haskell"), ("let x'' = x' + f' y", "hs"),
                                 ("val map : ('a -> 'b) -> 'a list -> 'b list", "ocaml"), ("let f' = r' ^ f' in f'", "ml"),
                                 ("f'(x) + g'(r)", nil), ("y = f' + u'", "js")] as [(String, String?)] {
            let output = CodeHighlighter.highlight(code, language: language)
            #expect(String(output.characters) == code)
            #expect(!output.runs.contains { $0.foregroundColor == HubColor.tokenString }, "\(language ?? "-") : \(code)")
        }
        #expect(color(of: "'c'", in: "f' 'c'", language: "haskell") == HubColor.tokenString)
        #expect(color(of: "'\\n'", in: "let nl = '\\n'", language: "ocaml") == HubColor.tokenString)
    }

    @Test("Antislash en fin de ligne : la chaine ne saute jamais le saut de ligne", arguments: ["\"", "'", "`"])
    func trailingBackslashStaysOnItsLine(quote: String) {
        let code = "x = \(quote)abc \\\nlet y = \(quote)z\(quote)"
        #expect(color(of: "abc", in: code, language: nil) == nil)
        #expect(color(of: "let", in: code, language: nil) == HubColor.tokenKeyword)
        #expect(color(of: "\(quote)z\(quote)", in: code, language: nil) == HubColor.tokenString)
    }

    @Test("CRLF : un commentaire ou une chaine non refermee s'arrete a la fin de SA ligne ; texte intact",
          arguments: ["\r\n", "\r", "\n"])
    func windowsLineEndings(newline: String) {
        let code = ["x = 1 // note", "let y = \"z\"", "let a = \"abc", "let b = 2"].joined(separator: newline)
        let output = CodeHighlighter.highlight(code, language: "swift")
        #expect(Array(String(output.characters).utf8) == Array(code.utf8), "les octets du bloc ne changent jamais")
        #expect(output.runs.filter { $0.foregroundColor == HubColor.tokenComment }.map { String(output[$0.range].characters) }
            == ["// note"])
        #expect(output.runs.filter { $0.foregroundColor == HubColor.tokenString }.map { String(output[$0.range].characters) }
            == ["\"z\""])
        #expect(output.runs.filter { $0.foregroundColor == HubColor.tokenKeyword }.count == 3)
        let python = CodeHighlighter.highlight(["# titre", "def f(): pass"].joined(separator: newline), language: "python")
        #expect(python.range(of: "def").flatMap { python[$0].runs.first?.foregroundColor } == HubColor.tokenKeyword)
    }

    @Test("CRLF : une cloture de bloc sans langage ne produit pas d'etiquette faite d'un retour chariot")
    func windowsFences() {
        let blocks = MessageBlock.parse("Avant\r\n```\r\nx\r\n```\r\nApres")
        guard blocks.count == 3, case .code(let language, let text) = blocks[1] else {
            Issue.record("decoupage inattendu : \(blocks)")
            return
        }
        #expect(language == nil && text.hasPrefix("x"))
    }

    @Test("Prose : les liens autorises sont soulignes (jamais la teinte seule), le reste non ; liens inchanges")
    @MainActor
    func linksAreUnderlined() throws {
        let markdown = "Voir [la doc](https://example.com), **[gras `code`](https://example.com/b)** et [non](file:///etc/hosts) ici"
        let styled = MessageContentView.styled(markdown)
        let safe = SafeMarkdown.render(markdown)
        #expect(String(styled.characters) == String(safe.characters))
        #expect(styled.runs.compactMap(\.link) == safe.runs.compactMap(\.link))
        #expect(styled.runs.contains { $0.link != nil })
        for run in styled.runs {
            #expect((run.swiftUI.underlineStyle != nil) == (run.link != nil), "\(String(styled[run.range].characters))")
        }
    }

    @Test("Commentaires, types et mots-cles gardent leurs jetons ; commentaire italique et mot-cle medium ont leur police")
    func otherTokens() throws {
        let output = CodeHighlighter.highlight("let value: Int = other // note", language: "swift")
        let comment = try #require(output.range(of: "// note"))
        let keyword = try #require(output.range(of: "let"))
        let type = try #require(output.range(of: "Int"))
        let plain = try #require(output.range(of: "value"))
        #expect(output[comment].runs.first?.foregroundColor == HubColor.tokenComment)
        #expect(output[keyword].runs.first?.foregroundColor == HubColor.tokenKeyword)
        #expect(output[type].runs.first?.foregroundColor == HubColor.tokenType)
        #expect(output[comment].runs.first?.font != nil && output[keyword].runs.first?.font != nil)
        #expect(output[plain].runs.first?.font == nil && output[plain].runs.first?.foregroundColor == nil)
    }

    @Test("Prose : code en ligne style (chasse fixe, fond), politique de liens inchangee")
    @MainActor
    func inlineCodeStyle() throws {
        let styled = MessageContentView.styled("Un `code` et [ok](https://example.com) puis [non](file:///etc/hosts)")
        let code = try #require(styled.range(of: "code"))
        let run = try #require(styled[code].runs.first)
        #expect(run.backgroundColor == HubColor.fieldMuted && run.foregroundColor == HubColor.ink && run.font != nil)
        #expect(styled.runs.compactMap(\.link) == SafeMarkdown.render("[ok](https://example.com)").runs.compactMap(\.link))
        #expect(String(styled.characters).contains("(file:///etc/hosts)"))
    }
}

@Suite("Refonte visuelle : coque et listes")
@MainActor
struct ShellAndListsRedesignTests {
    @Test("Pastille d'une conversation : point pendant la generation, octogone en echec, rien sinon")
    func conversationIndicator() {
        #expect(ConversationBadge.indicator(for: .normal) == nil)
        #expect(ConversationBadge.indicator(for: .generating) == .running)
        #expect(ConversationBadge.indicator(for: .failed) == .error)
    }

    @Test("Pastille d'un projet : clonage, echec ou interruption priment sur le dossier ; triangle si dossier introuvable")
    func projectIndicator() {
        for folder in [ProjectFolderState.available, .missing] {
            #expect(ProjectBadge.indicator(clone: .cloning, folder: folder) == .running)
            #expect(ProjectBadge.indicator(clone: .failed, folder: folder) == .error)
            #expect(ProjectBadge.indicator(clone: .interrupted, folder: folder) == .error)
        }
        #expect(ProjectBadge.indicator(clone: .ready, folder: .available) == nil)
        #expect(ProjectBadge.indicator(clone: .ready, folder: .missing) == .warning)
    }
}

// Fixtures FICTIVES : aucune cle ni aucun jeton reel.
@Suite("Refonte visuelle : Reglages et Projets")
@MainActor
struct SettingsAndProjectsRedesignTests {
    @Test("Resultat d'un test de cle : cadre pour l'erreur, barre pour l'avertissement, neutre si le test n'a pas eu lieu (R-S1, R-S2)")
    func accountResults() throws {
        func status(_ outcome: ConnectionTestOutcome) -> HubStatus? {
            ResultMessage.content(for: outcome, providerName: "Claude")?.status
        }
        #expect([.rejected, .malformedKey, .storageFailed, .keyNotScopedToWorkspace].map(status) == [.error, .error, .error, .error])
        #expect(status(.refused(message: "m")) == .neutral(symbol: "exclamationmark.circle"))
        #expect(status(.validButLimited) == .warning)
        #expect(status(.unreachable) == .neutral(symbol: "wifi.slash"))
        #expect(status(.timedOut) == .neutral(symbol: "clock"))
        #expect(status(.unavailable) == .neutral(symbol: "exclamationmark.circle"))
        #expect([.missingKey, .valid, .cancelled].allSatisfy { status($0) == nil })

        let first = try #require(ResultMessage.content(for: .rejected, providerName: "Claude", firstAdd: true))
        let replacement = try #require(ResultMessage.content(for: .rejected, providerName: "Claude"))
        #expect(first.message.contains("Claude") && first.message.contains("n’a pas été enregistrée"))
        #expect(replacement.message.contains("Claude") && replacement.message != first.message)

        let typed = try #require(ResultMessage.content(for: .keyNotScopedToWorkspace, providerName: "Claude", isCandidate: true))
        let stored = try #require(ResultMessage.content(for: .keyNotScopedToWorkspace, providerName: "Claude"))
        #expect(typed.message == "Cette clé n’est pas limitée à un espace de travail. Créez une clé limitée à un espace de travail dans la Console Anthropic, puis collez-la ici.")
        #expect(stored.message == "Cette clé n’est pas limitée à un espace de travail. Créez une clé limitée à un espace de travail dans la Console Anthropic, puis remplacez-la avec « Modifier la clé… ».")
        let refused = try #require(ResultMessage.content(for: .refused(message: "Texte du serveur"), providerName: "Claude"))
        #expect(refused.message == "Le fournisseur a refusé la requête." && refused.detail == "Texte du serveur")
        #expect(ResultMessage.content(for: .refused(message: ""), providerName: "Claude")?.detail == nil)
        #expect(AccountsModel.Reason.refused(message: "m").outcome == .refused(message: "m"))
        #expect(AccountsModel.Reason.keyNotScopedToWorkspace.outcome == .keyNotScopedToWorkspace)
    }

    @Test("Resultat d'un test de jeton GitHub : memes regles ; « jamais teste » reste une simple phrase")
    func gitHubResults() {
        func status(_ outcome: GitHubTestOutcome) -> HubStatus? {
            GitHubSettingsView.failureContent(for: outcome, firstAdd: true)?.status
        }
        #expect([.rejected, .malformedToken, .storageFailed].map(status) == [.error, .error, .error])
        #expect(status(.unreachable) == .neutral(symbol: "wifi.slash"))
        #expect(status(.timedOut) == .neutral(symbol: "clock"))
        #expect(status(.unavailable) == .neutral(symbol: "exclamationmark.circle"))
        #expect([.busy, .cancelled].allSatisfy { status($0) == nil })
        #expect(GitHubSettingsView.unverifiedContent(for: .offline)?.status == .neutral(symbol: "wifi.slash"))
        #expect(GitHubSettingsView.unverifiedContent(for: .timeout)?.status == .neutral(symbol: "clock"))
        #expect(GitHubSettingsView.unverifiedContent(for: .unavailable)?.status == .neutral(symbol: "exclamationmark.circle"))
        #expect(GitHubSettingsView.unverifiedContent(for: .notTested) == nil)
        #expect(GitHubSettingsView.unverifiedContent(for: nil) == nil)
    }

    @Test("Seul un refus ou une saisie mal formee met le champ en erreur (jamais le reseau ni le Trousseau)")
    func fieldErrorsOnly() {
        let keys: [ConnectionTestOutcome] = [.valid, .validButLimited, .rejected, .unreachable, .timedOut, .unavailable,
                                             .missingKey, .malformedKey, .storageFailed, .cancelled,
                                             .keyNotScopedToWorkspace, .refused(message: "m")]
        #expect(keys.filter(ResultMessage.isFieldError) == [.rejected, .malformedKey, .keyNotScopedToWorkspace])
        let tokens: [GitHubTestOutcome] = [.rejected, .unreachable, .timedOut, .unavailable, .malformedToken, .storageFailed,
                                           .busy, .cancelled]
        #expect(tokens.filter(GitHubSettingsView.isFieldError) == [.rejected, .malformedToken])
    }

    @Test("Indice d'un champ : l'aide, puis « invalide. {message} » ; vide sans erreur (C7, H5)")
    func fieldHint() {
        #expect(FieldErrorText.spoken([]) == "" && FieldErrorText.hint(errors: []) == "")
        #expect(FieldErrorText.hint("Aide.", errors: []) == "Aide.")
        #expect(FieldErrorText.spoken(["Nom trop long."]) == "invalide. Nom trop long.")
        #expect(FieldErrorText.hint("Aide.", errors: ["Un.", "Deux."]) == "Aide. invalide. Un. Deux.")
    }

    @Test("Feuille « Cloner » : erreur sous le bon champ ; ni l'erreur ni l'indice ne recopient la saisie")
    func cloneFieldErrors() throws {
        var form = CloneForm()
        #expect(CloneFieldErrors.address(form) == nil && CloneFieldErrors.duplicate(form) == nil)
        #expect(CloneFieldErrors.destination(form) == nil && CloneFieldErrors.name(form) == nil)
        form.submitAttempted = true
        #expect(CloneFieldErrors.address(form)?.contains("Exemple") == true)

        form.urlText = "https://github_pat_FAKE0123456789@github.com/mon-compte/atelier-web"
        let message = try #require(CloneFieldErrors.address(form))
        #expect(!FieldErrorText.hint(errors: [message]).contains("github_pat_FAKE"))

        form.startProblem = .destination("Choisissez un dossier.")
        #expect(CloneFieldErrors.destination(form) == "Choisissez un dossier." && CloneFieldErrors.duplicate(form) == nil)
        form.startProblem = .duplicate(ExistingProject(id: UUID(), name: "atelier-web"), isFolder: false)
        #expect(CloneFieldErrors.duplicate(form)?.contains("atelier-web") == true && CloneFieldErrors.destination(form) == nil)
        form.nameProblem = "Nom refusé."
        #expect(CloneFieldErrors.name(form) == "Nom refusé.")
    }

    @Test("Etapes du clonage : la traduction vers les reperes de la charte conserve l'ordre fait, en cours, a venir")
    func cloneSteps() {
        #expect(CloneStepRow.rows(for: .downloading(42)).map(\.state.hubState) == [.done, .current, .upcoming, .upcoming])
    }
}

/// Mesure en serie : les durees ne doivent pas se disputer les cœurs entre elles.
@Suite("Coloration : cout sur de grandes entrees denses", .serialized)
struct HighlighterCostTests {
    /// Meilleure de deux mesures, et texte rendu verifie a l'identique.
    private func duration(of code: String, language: String) -> Duration {
        var best = Duration.seconds(3600)
        for _ in 0..<2 {
            var output = AttributedString()
            best = min(best, ContinuousClock().measure { output = CodeHighlighter.highlight(code, language: language) })
            #expect(String(output.characters) == code)
        }
        return best
    }

    @Test("Chaines courtes, mots-cles, types, commentaires (LF et CRLF) : duree proportionnelle a la taille", arguments: [
        ("\"a\" ", "swift"), ("'a' ", "python"), ("`a` ", "js"), ("\"\\\"\" ", "swift"), ("let var if ", "swift"), ("A B C ", "swift"),
        ("//x\n", "swift"), ("#x\n", "python"), ("//x\r\nlet\r\n", "swift"),
    ])
    func denseInputs(unit: String, language: String) throws {
        let small = String(repeating: unit, count: 4_000 / unit.utf8.count)
        let large = String(repeating: unit, count: 40_000 / unit.utf8.count)
        let smallTime = duration(of: small, language: language)
        try #require(smallTime < .seconds(1), "4 000 octets : \(smallTime)")
        let largeTime = duration(of: large, language: language)
        #expect(largeTime < .seconds(8), "40 000 octets : \(largeTime)")
        // Dix fois la taille : environ 10 fois la duree si le cout est lineaire, 100 fois s'il est quadratique.
        #expect(largeTime < smallTime * 30 + .milliseconds(200), "4 000 : \(smallTime) ; 40 000 : \(largeTime)")
    }
}

@Suite("Finitions : etat « invalide » et annonces des champs")
@MainActor
struct FieldErrorStateTests {
    @Test("Annonce : un ancien message n'est jamais redit quand un nouveau le rejoint")
    func onlyNewMessages() {
        var announcer = FieldErrorAnnouncer()
        #expect(announcer.announcements(marked: ["Doublon."], shown: ["Doublon."]) == ["Doublon."])
        // Autre adresse : le doublon reste affiche sans marquer le champ, puis l'adresse est refusee a son tour.
        #expect(announcer.announcements(marked: [], shown: ["Doublon."]) == [])
        #expect(announcer.announcements(marked: ["Adresse."], shown: ["Adresse.", "Doublon."]) == ["Adresse."])
        #expect(announcer.announcements(marked: [], shown: ["Adresse."]) == [])
        #expect(announcer.announcements(marked: ["Adresse."], shown: ["Adresse."]) == [])
        // Message disparu du champ, puis revenu : de nouveau annonce.
        #expect(announcer.announcements(marked: [], shown: []) == [])
        #expect(announcer.announcements(marked: ["Adresse."], shown: ["Adresse."]) == ["Adresse."])
        announcer.newAttempt()
        #expect(announcer.announcements(marked: ["Adresse."], shown: ["Adresse."]) == ["Adresse."])
    }

    @Test("Nom trop long : annonce a l'apparition de l'erreur seulement, bien que le message change a chaque frappe")
    func nameLengthAnnouncedOnce() {
        var announcer = FieldErrorAnnouncer()
        var form = CloneForm()
        form.nameEdited = true
        var announced: [String] = []
        func type(_ length: Int) {
            form.name = String(repeating: "n", count: length)
            let errors = [CloneFieldErrors.name(form)].compactMap { $0 }
            announced += announcer.announcements(marked: errors, shown: errors, policy: .appearance)
        }
        (55...70).forEach(type)
        #expect(announced.count == 1 && announced.first?.contains("61") == true, "\(announced)")
        type(20)
        type(61)
        #expect(announced.count == 2)
    }

    @Test("Adresse : le message est affiche des la frappe, le champ n'est en erreur qu'apres une pause ou un envoi")
    func addressMarkedAfterPauseOrSubmit() {
        var form = CloneForm()
        form.urlText = "h"
        #expect(CloneFieldErrors.address(form) != nil)
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: nil) == [])
        let paused = form.urlRevision
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: paused).count == 1)
        form.urlText = "ht"
        #expect(CloneFieldErrors.address(form) != nil && CloneFieldErrors.addressMarks(form, pausedRevision: paused) == [])
        form.submitAttempted = true
        form.submittedURLRevision = form.urlRevision
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: nil).count == 1)
        form.urlText = "htt"
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: nil) == [])
        form.urlText = "https://github.com/mon-compte/atelier-web"
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: form.urlRevision) == [])
        #expect(CloneFieldErrors.typingPause == .seconds(1))
    }

    @Test("Adresse : le doublon d'un envoi ne met plus le champ en erreur des que l'adresse change ; son message reste")
    func duplicateClearsWhenAddressChanges() {
        var form = CloneForm()
        form.urlText = "https://github.com/mon-compte/atelier-web"
        form.submittedURLRevision = form.urlRevision
        form.startProblem = .duplicate(ExistingProject(id: UUID(), name: "atelier-web"), isFolder: false)
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: nil).count == 1)
        form.urlText = "https://github.com/mon-compte/autre"
        #expect(CloneFieldErrors.duplicate(form) != nil)
        #expect(CloneFieldErrors.addressMarks(form, pausedRevision: form.urlRevision) == [])
        form.urlText = "git"
        let marks = CloneFieldErrors.addressMarks(form, pausedRevision: form.urlRevision)
        #expect(marks.count == 1 && marks.first?.contains("atelier-web") == false)
    }

    @Test("Cle et jeton : contour et indice retires a la premiere modification, rendus au prochain envoi ; aucune valeur retenue")
    func secretFieldMark() {
        var mark = FieldErrorMark()
        #expect(mark.marks(["Refusee."]) == ["Refusee."])
        mark.inputChanged()
        #expect(mark.marks(["Refusee."]) == [])
        mark.submitted()
        #expect(mark.marks(["Refusee."]) == ["Refusee."] && mark.attempts == 1)
        #expect(Mirror(reflecting: mark).children.allSatisfy { $0.value is Bool || $0.value is Int })
    }
}

// MARK: - Comportement des vraies vues, hors ecran

/// Fenetre hors ecran, jamais ordonnee a l'ecran, qui se presente comme active.
private final class OffscreenKeyWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { true }
}

@MainActor
private struct Offscreen {
    let window: NSWindow
    let host: NSView

    init<V: View>(_ view: V, width: CGFloat, height: CGFloat, app: AppState? = nil) async throws {
        // Sans client d'accessibilite, SwiftUI ne construit pas son arbre : activation pour CE processus de test seulement.
        // Appel par selecteur : l'attribut n'a pas d'equivalent non deprecie.
        _ = NSApp.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"),
                          with: NSNumber(value: true), with: "AXEnhancedUserInterface" as NSString)
        let sized = view.frame(width: width, height: height)
        let host = app.map { NSHostingView(rootView: AnyView(sized.environment($0))) } ?? NSHostingView(rootView: AnyView(sized))
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        let window = OffscreenKeyWindow(contentRect: NSRect(x: -20000, y: -20000, width: width, height: height),
                                        styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        self.window = window
        self.host = host
        try await settle()
    }

    func settle(_ milliseconds: Int = 250) async throws {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(milliseconds))
        host.layoutSubtreeIfNeeded()
    }

    /// Attend (10 s au plus) que l'interface remplisse la condition.
    func wait(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try await settle(50)
        }
        return condition()
    }

    func close() {
        window.orderOut(nil)
        window.contentView = nil
    }

    var secureField: NSSecureTextField? {
        func find(_ view: NSView) -> NSSecureTextField? {
            (view as? NSSecureTextField) ?? view.subviews.lazy.compactMap(find).first
        }
        return find(host)
    }

    /// Un texte est en cours de saisie dans la fenetre : tout ce qui serait tape y tomberait.
    var isEditingText: Bool { window.firstResponder is NSText }

    /// Mise a l'ecran INVISIBLE (transparente, sans souris), sans activer l'app : c'est la qu'AppKit choisit de lui-meme un premier
    /// repondeur.
    func orderFrontInvisibly() async throws {
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.makeKeyAndOrderFront(nil)
        try await settle(600)
    }

    /// Frappes envoyees a la fenetre, comme au clavier (valeurs fictives) ; « \r » est la touche Entree.
    func type(_ characters: String) async throws {
        for character in characters {
            let text = String(character)
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
                isARepeat: false, keyCode: text == "\r" ? 36 : 0))
            window.sendEvent(event)
        }
        try await settle()
    }

    static func text(_ object: NSObject, _ name: String) -> String {
        guard object.responds(to: NSSelectorFromString(name)) else { return "" }
        let raw = object.value(forKey: name)
        return (raw as? String) ?? (raw as? NSAttributedString)?.string ?? ""
    }

    /// Tous les elements d'accessibilite sous `root` (par defaut, la vue entiere), `root` compris.
    func elements(under root: NSObject? = nil) -> [NSObject] {
        var found: [NSObject] = []
        func walk(_ element: Any, _ depth: Int) {
            guard let object = element as? NSObject, depth < 45 else { return }
            found.append(object)
            let role = Self.text(object, "accessibilityRole")
            let key = role == "AXOutline" || role == "AXTable" ? "accessibilityRows" : "accessibilityChildren"
            guard object.responds(to: NSSelectorFromString(key)), let children = object.value(forKey: key) as? [Any] else { return }
            children.forEach { walk($0, depth + 1) }
        }
        walk(root ?? host, 0)
        return found
    }

    func element(_ identifier: String) -> NSObject? { elements().first { Self.text($0, "accessibilityIdentifier") == identifier } }

    /// Pression d'accessibilite : meme action que le clic.
    func press(_ identifier: String) throws {
        let button = try #require(element(identifier), "\(identifier) absent")
        let action = NSSelectorFromString("accessibilityPerformPress")
        try #require(button.responds(to: action))
        _ = button.perform(action)
    }

    /// Indice (VoiceOver) du champ ; vide s'il est introuvable.
    func hint(_ identifier: String) -> String { element(identifier).map { Self.text($0, "accessibilityHelp") } ?? "" }

    /// Etat actif annonce par l'element (VoiceOver) ; `nil` s'il est introuvable.
    func isEnabled(_ identifier: String) -> Bool? {
        guard let object = element(identifier), object.responds(to: NSSelectorFromString("isAccessibilityEnabled")) else { return nil }
        return object.value(forKey: "accessibilityEnabled") as? Bool
    }

    /// Saisie au clavier dans le champ securise de la vue (valeur fictive).
    func typeInSecureField(_ characters: String) async throws {
        func find(_ view: NSView) -> NSSecureTextField? {
            (view as? NSSecureTextField) ?? view.subviews.lazy.compactMap(find).first
        }
        let field = try #require(find(host))
        window.makeFirstResponder(field)
        let editor = try #require(window.firstResponder as? NSTextView)
        editor.insertText(characters, replacementRange: NSRange(location: NSNotFound, length: 0))
        try await settle()
    }
}

private struct CardHost: View {
    @Environment(AppState.self) private var app
    let id: ProviderID

    var body: some View {
        if let card = app.accounts.cards.first(where: { $0.id == id }) { ProviderCardView(card: card) }
    }
}

@MainActor
private final class FolderStub: FolderPicking {
    let path: String
    init(_ path: String) { self.path = path }
    func chooseFolder(message: String, prompt: String, canCreate: Bool) async -> String? { path }
}

@MainActor
private final class Announcements {
    private(set) var all: [String] = []
    init() { announcementObserver = { [weak self] in if $0.hasPrefix("invalide.") { self?.all.append($0) } } }
}

@Suite("Finitions : comportement des vues hors ecran", .serialized)
@MainActor
struct FinishingViewTests {
    private static let longName = String(repeating: "n", count: 61)

    private func makeApp(helper: DemoProjectHelper = DemoProjectHelper(fast: true)) throws -> (AppState, HubCoreServices) {
        let name = "com.bricecourault.luinaharness.tests.finitions.\(UUID().uuidString)"
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: name + ".drafts", helper: helper)
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return (AppState(services: services, defaults: defaults), services)
    }

    private func makeProject() async throws -> (AppState, HubCoreServices, ProjectSnapshot) {
        let helper = DemoProjectHelper(fast: true)
        let (app, services) = try makeApp(helper: helper)
        let repository = try RepositoryReference(owner: "mon-compte", name: "atelier-web")
        await helper.seed(path: "/Users/test/Developer/atelier-web", inode: 41, repository: repository)
        let project = try await services.projects.add(
            repository: repository, name: "atelier-web", folderPath: "/Users/test/Developer/atelier-web",
            folderLabel: "~/Developer/atelier-web", folderIdentity: FolderIdentity(device: 1, inode: 41), createdByHub: true)
        await app.projects.start()
        return (app, services, project)
    }

    @Test("Cloner : adresse annoncee apres une pause, doublon annonce une fois et retire des que l'adresse change")
    func cloneAddress() async throws {
        let (app, _, _) = try await makeProject()
        let projects = app.projects
        await projects.presentClone()
        projects.form.parentPath = "/Users/test/Developer"
        projects.form.parentLabel = "~/Developer"
        let announced = Announcements()
        defer { announcementObserver = nil }
        let screen = try await Offscreen(CloneSheet(), width: 520, height: 760, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("clone-url") != nil })

        // Premier caractere : message affiche, mais ni indice « invalide » ni annonce avant la pause (1 s ; marge large ici).
        projects.form.urlText = "h"
        try await screen.settle(150)
        #expect(screen.element("clone-url-error") != nil)
        #expect(!screen.hint("clone-url").contains("invalide") && announced.all.isEmpty, "\(announced.all)")
        #expect(try await screen.wait { screen.hint("clone-url").contains("invalide") })
        try await screen.settle()
        #expect(announced.all.count == 1, "\(announced.all)")

        // Doublon apres un envoi.
        projects.form.urlText = "https://github.com/mon-compte/atelier-web"
        try await screen.settle()
        projects.submitClone()
        await projects.waitForCloneSettlement()
        #expect(try await screen.wait { screen.hint("clone-url").contains("atelier-web") }, "\(screen.hint("clone-url"))")
        try await screen.settle()
        #expect(announced.all.filter { $0.contains("sous le nom") }.count == 1, "\(announced.all)")

        // Autre adresse : le champ n'est plus en erreur, rien n'est redit.
        let before = announced.all.count
        projects.form.urlText = "https://github.com/mon-compte/autre"
        try await screen.settle()
        #expect(!screen.hint("clone-url").contains("invalide"), "\(screen.hint("clone-url"))")
        #expect(announced.all.count == before)

        // Adresse refusee : seul son message est annonce, apres la pause.
        projects.form.urlText = "git"
        try await screen.settle(150)
        #expect(!screen.hint("clone-url").contains("invalide") && announced.all.count == before)
        #expect(try await screen.wait { screen.hint("clone-url").contains("invalide") })
        try await screen.settle()
        #expect(announced.all.count == before + 1 && announced.all.last?.contains("sous le nom") == false, "\(announced.all)")
    }

    @Test("Cloner : nom trop long annonce une seule fois pendant la frappe")
    func cloneLongName() async throws {
        let (app, _, _) = try await makeProject()
        let projects = app.projects
        await projects.presentClone()
        let announced = Announcements()
        defer { announcementObserver = nil }
        let screen = try await Offscreen(CloneSheet(), width: 520, height: 760, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("clone-name") != nil })
        for length in 58...66 {
            projects.form.name = String(repeating: "n", count: length)
            projects.form.nameEdited = true
            try await screen.settle(60)
        }
        try await screen.settle()
        #expect(screen.hint("clone-name").contains("66"))
        #expect(announced.all.count == 1, "\(announced.all)")
    }

    @Test("Ajouter un dossier : « invalide » retire des que le nom change, rendu et annonce au refus suivant")
    func addFolderName() async throws {
        let (app, _) = try makeApp()
        let projects = app.projects
        projects.folderPicker = FolderStub("/Users/test/Developer/mon-depot")
        await projects.start()
        await projects.addExistingFolder()
        let announced = Announcements()
        defer { announcementObserver = nil }
        let screen = try await Offscreen(AddFolderSheet(), width: 480, height: 460, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("add-name") != nil })

        projects.addName = Self.longName
        projects.confirmAddFolder()
        #expect(try await screen.wait { screen.hint("add-name").contains("invalide") })
        try await screen.settle()
        #expect(announced.all.count == 1)

        projects.addName = "corrige"
        try await screen.settle()
        #expect(!screen.hint("add-name").contains("invalide"), "\(screen.hint("add-name"))")
        #expect(projects.addNameProblem != nil, "le message visible reste")

        // Meme refus, signale de nouveau : meme message, de nouveau en erreur et annonce.
        projects.addName = Self.longName
        projects.confirmAddFolder()
        #expect(try await screen.wait { screen.hint("add-name").contains("invalide") })
        try await screen.settle()
        #expect(announced.all.count == 2, "\(announced.all)")
    }

    @Test("Renommer : « invalide » retire des que le nom change")
    func renameName() async throws {
        let (app, _, project) = try await makeProject()
        let projects = app.projects
        await projects.select(project.id)
        projects.beginRename()
        let screen = try await Offscreen(ProjectDetailView(), width: 700, height: 700, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("rename-field") != nil })
        projects.renameText = Self.longName
        projects.commitRename()
        #expect(try await screen.wait { screen.hint("rename-field").contains("invalide") })
        projects.renameText = "corrige"
        try await screen.settle()
        #expect(!screen.hint("rename-field").contains("invalide"), "\(screen.hint("rename-field"))")
        #expect(projects.renameProblem != nil && projects.isRenaming)
    }

    @Test("Cle d'API (fictive) : « invalide » retire des la premiere saisie ; le message sous le champ reste")
    func apiKeyField() async throws {
        let (app, _) = try makeApp()
        await app.start()
        let id = AnthropicProvider.providerID
        app.accounts.beginEditing(id)
        let screen = try await Offscreen(CardHost(id: id), width: 600, height: 480, app: app)
        defer { screen.close() }
        let field = "key-field-\(id.rawValue)"
        try #require(try await screen.wait { screen.element(field) != nil })
        app.accounts.saveAndTest(id, rawKey: "cle-fictive-invalide")
        #expect(try await screen.wait { screen.hint(field).contains("invalide.") })
        try await screen.typeInSecureField("x")
        #expect(!screen.hint(field).contains("invalide."), "\(screen.hint(field))")
        #expect(app.accounts.cards.first { $0.id == id }?.editFailure == .rejected)
        #expect(screen.element("edit-failure-\(id.rawValue)") != nil)
    }

    @Test("Jeton GitHub (fictif) : « invalide » retire des la premiere saisie")
    func gitHubTokenField() async throws {
        let (app, _) = try makeApp()
        await app.start()
        await app.github.load()
        await app.github.beginEditing()
        try #require(await waitFor { app.github.state == .editing })
        let screen = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("github-token-field") != nil })
        app.github.saveAndTest("jeton-fictif-invalide")
        try #require(await waitFor { app.github.editFailure != nil && app.github.state == .editing })
        #expect(try await screen.wait { screen.hint("github-token-field").contains("invalide.") })
        try await screen.typeInSecureField("x")
        #expect(!screen.hint("github-token-field").contains("invalide."), "\(screen.hint("github-token-field"))")
        #expect(app.github.editFailure != nil)
    }

    /// Clonage fictif mene jusqu'a son issue (helper de demonstration, aucun reseau).
    private func clone(_ keyword: String, with projects: ProjectsModel) async {
        projects.form = CloneForm()
        projects.form.urlText = "https://github.com/mon-compte/demo-\(keyword)"
        projects.form.parentPath = "/Users/test/Developer"
        projects.form.parentLabel = "~/Developer"
        projects.submitClone()
        await projects.waitForCloneSettlement()
    }

    /// App au premier plan et clavier dans la fenetre que la vue de redirection a signalee.
    private func frontmost(_ app: AppState, _ screen: Offscreen) {
        app.projects.isAppActive = { true }
        app.projects.keyWindow = { [window = screen.window] in window }
    }

    @Test("Redirection : la vue ouvre les Reglages une fois par echec ; ni a la reselection, ni hors section, ni a l'apparition")
    func redirectOpensOncePerFailure() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        let projects = app.projects
        var opened = 0
        let screen = try await Offscreen(Color.clear.redirectsToGitHubSettings(app) { opened += 1 }, width: 100, height: 100)
        defer { screen.close() }
        try #require(projects.mainWindow === screen.window, "la vue signale sa fenetre")
        frontmost(app, screen)

        await clone("introuvable", with: projects)
        #expect(try await screen.wait { opened == 1 })
        #expect(app.settingsTab == .github && projects.gitHubSettingsRequest == nil)
        let attempt = try #require(projects.attempt)
        await projects.select(nil)
        await projects.select(attempt.id)
        try await screen.settle()
        #expect(opened == 1)

        projects.perform(.retry, attempt: attempt)
        await projects.waitForCloneSettlement()
        #expect(try await screen.wait { opened == 2 })

        app.section = .chat
        projects.perform(.retry, attempt: try #require(projects.attempt))
        await projects.waitForCloneSettlement()
        try await screen.settle()
        app.section = .projects
        await clone("reseau", with: projects)
        try await screen.settle()
        #expect(opened == 2)

        // Sans vue pour la prendre, aucune demande n'est posee : rien a rejouer quand une vue apparait ensuite.
        let (closed, _) = try makeApp()
        await closed.start()
        closed.section = .projects
        makeFrontmost(closed.projects)
        await clone("introuvable", with: closed.projects)
        #expect(closed.projects.gitHubSettingsRequest == nil && closed.projects.attempt != nil)
        var late = 0
        let reopened = try await Offscreen(Color.clear.redirectsToGitHubSettings(closed) { late += 1 }, width: 100, height: 100)
        defer { reopened.close() }
        try await reopened.settle()
        #expect(late == 0)
    }

    @Test("Redirection sans jeton : saisie ouverte sans champ ; un geste sur son emplacement le presente et lui donne le focus")
    func redirectThenGestureFocusesTokenField() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        app.projects.redirectViewPresenceChanged(true)
        makeFrontmost(app.projects)
        // Reglages deja ouverts, sur la carte « Non configure ».
        let screen = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("github-add") != nil })
        await clone("introuvable", with: app.projects)
        #expect(app.prepareGitHubSettings())
        try #require(try await screen.wait { screen.element("github-token-activate") != nil })
        try await screen.settle(600)
        #expect(screen.secureField == nil && !screen.isEditingText && screen.element("github-token-field") == nil)
        #expect(screen.element("github-save") != nil, "la saisie est ouverte")
        #expect(Offscreen.text(try #require(screen.element("github-token-activate")), "accessibilityLabel") == "Nouveau jeton d’accès")

        // Geste explicite (pression d'accessibilite, comme le clic) : le champ apparait et prend le focus.
        try screen.press("github-token-activate")
        #expect(try await screen.wait { screen.element("github-token-field") != nil && screen.isEditingText })
        #expect(!app.github.tokenEntryHeld)

        // L'echec suivant le retire de nouveau, aussitot.
        await clone("introuvable", with: app.projects)
        #expect(app.prepareGitHubSettings())
        #expect(!screen.isEditingText)
        #expect(try await screen.wait { screen.element("github-token-activate") != nil })
        #expect(screen.secureField == nil)
    }

    @Test("Hors redirection : « Ajouter un jeton… » donne le focus au champ, et le refus d'un envoi le lui rend")
    func addButtonFocusesTokenField() async throws {
        let (app, _) = try makeApp()
        await app.start()
        let screen = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("github-add") != nil })
        try screen.press("github-add")
        #expect(try await screen.wait { screen.element("github-token-field") != nil && screen.isEditingText })
        try await screen.type("jeton-fictif-invalide\r")
        try #require(await waitFor { app.github.editFailure != nil && app.github.state == .editing })
        #expect(try await screen.wait { screen.isEditingText })
    }

    @Test("Un geste a la touche, apres une redirection, ne donne pas le focus ; le pointeur et VoiceOver, si")
    func keyActivationDoesNotFocus() {
        #expect(!GitHubSettingsView.focusesTokenField(after: .keyDown) && !GitHubSettingsView.focusesTokenField(after: .keyUp))
        for event in [NSEvent.EventType.leftMouseUp, .leftMouseDown, .applicationDefined, nil] as [NSEvent.EventType?] {
            #expect(GitHubSettingsView.focusesTokenField(after: event))
        }
    }

    @Test("Redirection : la fenetre Reglages qui s'ouvre, puis se reaffiche, ne met le clavier dans aucun champ ; rien de tape n'est envoye")
    func redirectNeverFocusesNewSettingsWindow() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        app.projects.redirectViewPresenceChanged(true)
        makeFrontmost(app.projects)
        await clone("introuvable", with: app.projects)
        #expect(app.prepareGitHubSettings())
        try #require(await waitFor { app.github.state == .editing })
        let screen = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { screen.close() }
        try await screen.orderFrontInvisibly()          // premier repondeur par defaut d'AppKit
        #expect(!screen.isEditingText, "\(String(describing: screen.window.firstResponder))")
        try await screen.type("texte-destine-ailleurs\r")
        #expect(app.github.state == .editing && app.github.editFailure == nil, "rien n'a ete envoye a GitHub")

        // Reaffichage (fenetre fermee puis rouverte, onglet quitte puis repris).
        screen.window.contentView = nil
        try await screen.settle()
        screen.window.contentView = screen.host
        try await screen.settle(600)
        #expect(!screen.isEditingText)
        try await screen.type("encore\r")
        #expect(app.github.state == .editing)
        #expect(screen.secureField == nil)

        // Le champ demande ensuite par l'utilisateur est vide : rien de ce qui a ete tape ne s'y trouve.
        try screen.press("github-token-activate")
        #expect(try await screen.wait { screen.secureField != nil && screen.isEditingText })
        #expect(screen.secureField?.stringValue == "")
    }

    @Test("Redirection, Reglages deja ouverts avec le champ en saisie : le clavier lui est retire aussitot, la saisie est conservee")
    func redirectResignsFocusedTokenField() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        app.projects.redirectViewPresenceChanged(true)
        makeFrontmost(app.projects)
        await app.github.beginEditing()
        try #require(await waitFor { app.github.state == .editing })
        let screen = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { screen.close() }
        try await screen.orderFrontInvisibly()
        // L'utilisateur avait lui-meme clique dans le champ.
        let field = try #require(screen.secureField)
        screen.window.makeFirstResponder(field)
        try await screen.type("abc")
        try #require(screen.isEditingText && screen.secureField?.stringValue == "abc")

        await clone("introuvable", with: app.projects)
        #expect(app.prepareGitHubSettings())
        #expect(!screen.isEditingText, "retire avant meme que la fenetre Reglages ne vienne devant")
        try await screen.settle(600)
        #expect(!screen.isEditingText)
        try await screen.type("zz\r")
        #expect(!screen.isEditingText && app.github.state == .editing && app.github.editFailure == nil)
        // La saisie de l'utilisateur est conservee, sans les frappes venues apres la redirection.
        try screen.press("github-token-activate")
        #expect(try await screen.wait { screen.isEditingText })
        #expect(screen.secureField?.stringValue == "abc")
    }

    @Test("Redirection, jeton a moitie tape : « Enregistrer et tester » est inactif tant que le champ n'est pas presente")
    func redirectDisablesSaveWhileTokenIsHeld() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        app.projects.redirectViewPresenceChanged(true)
        makeFrontmost(app.projects)
        await app.github.beginEditing()
        try #require(await waitFor { app.github.state == .editing })
        let screen = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { screen.close() }
        try await screen.orderFrontInvisibly()
        let field = try #require(screen.secureField)
        screen.window.makeFirstResponder(field)
        try await screen.type("abc")                    // valeur fictive, acceptee par le transport de demonstration
        #expect(try await screen.wait { screen.isEnabled("github-save") == true })

        await clone("introuvable", with: app.projects)
        #expect(app.prepareGitHubSettings())
        try #require(try await screen.wait { screen.element("github-token-activate") != nil })
        #expect(try await screen.wait { screen.isEnabled("github-save") == false })
        // La saisie n'est pas visible : une pression (clic, VoiceOver) ne l'envoie pas.
        try screen.press("github-save")
        try await screen.settle(600)
        #expect(app.github.state == .editing && app.github.last4 == nil, "rien n'a ete envoye a GitHub")

        // Champ de nouveau presente : bouton de nouveau actif, saisie intacte.
        try screen.press("github-token-activate")
        #expect(try await screen.wait { screen.element("github-token-field") != nil && screen.isEnabled("github-save") == true })
        #expect(screen.secureField?.stringValue == "abc")
    }

    @Test("Redirection avec jeton : carte actuelle, sans saisie ; la carte d'echec propose « Reessayer » apres un nouveau jeton")
    func redirectKeepsStoredCard() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        app.projects.redirectViewPresenceChanged(true)
        makeFrontmost(app.projects)
        app.github.saveAndTest("github_pat_FAKE0123456789ABCDEFGHIJKLMNZ9zQ")
        try #require(await waitFor { app.github.state == .valid && app.projects.hasGitHubAccount })
        await clone("introuvable", with: app.projects)
        #expect(app.prepareGitHubSettings())
        let settings = try await Offscreen(GitHubSettingsView(), width: 640, height: 820, app: app)
        defer { settings.close() }
        try #require(try await settings.wait { settings.element("github-edit") != nil })
        #expect(settings.element("github-token-field") == nil && settings.element("github-delete") != nil)

        let detail = try await Offscreen(ProjectDetailView(), width: 700, height: 700, app: app)
        defer { detail.close() }
        try #require(try await detail.wait { detail.element("problem-action-openGitHubSettings") != nil })
        #expect(detail.element("problem-action-retry") == nil)
        app.github.saveAndTest("github_pat_FAKEACCESS000000001234")
        #expect(try await detail.wait { detail.element("problem-action-retry") != nil })
        #expect(detail.element("problem-action-openGitHubSettings") != nil)
    }

    @Test("Fenetre principale fermee pendant un clonage : aucune demande posee, rien de rejoue a son retour, meme depuis le Chat")
    func redirectDroppedWithoutMainWindow() async throws {
        let (app, _) = try makeApp()
        await app.start()
        app.section = .projects
        var opened = 0
        let screen = try await Offscreen(Color.clear.redirectsToGitHubSettings(app) { opened += 1 }, width: 100, height: 100)
        defer { screen.close() }
        frontmost(app, screen)
        screen.window.contentView = nil             // fenetre fermee : la vue quitte la fenetre, SwiftUI la garde
        try await screen.settle()
        await clone("introuvable", with: app.projects)
        #expect(app.projects.gitHubSettingsRequest == nil && app.projects.attempt != nil)

        app.section = .chat
        screen.window.contentView = screen.host     // reouverture, depuis le Chat
        try await screen.settle()
        #expect(opened == 0 && app.settingsTab == .accounts)

        try #require(app.projects.mainWindow === screen.window)
        frontmost(app, screen)
        app.section = .projects                     // la vue revenue sert de nouveau
        await clone("introuvable", with: app.projects)
        #expect(try await screen.wait { opened == 1 })
    }

    @Test("Apres une redirection, chaque acces a « Comptes IA » repose cet onglet avant d'ouvrir les Reglages")
    func accountsEntryPoints() async throws {
        let (app, services) = try makeApp()
        await app.start()
        /// Presse le bouton `identifier` alors que le dernier onglet des Reglages est GitHub.
        func press<V: View>(_ identifier: String, in view: V) async throws {
            app.settingsTab = .github
            let screen = try await Offscreen(view, width: 600, height: 700, app: app)
            defer { screen.close() }
            try #require(try await screen.wait { screen.element(identifier) != nil }, "\(identifier) absent")
            let button = try #require(screen.element(identifier))
            let action = NSSelectorFromString("accessibilityPerformPress")
            try #require(button.responds(to: action))
            _ = button.perform(action)
            _ = try await screen.wait { app.settingsTab == .accounts }
            #expect(app.settingsTab == .accounts, "\(identifier)")
        }
        func banner(_ kind: ChatFailureKind, model: ManagedModel? = nil) -> StatusBannerView {
            StatusBannerView(failure: .init(kind: kind), providerName: "Claude", hasPartialText: false, partialText: "", model: model)
        }
        try #require(app.chat.hasNoAccount && app.chat.conversations.isEmpty)
        try await press("open-accounts", in: ConversationDetailView())
        try await press("banner-open-accounts", in: banner(.keyRejected))
        let manual = ManagedModel(
            providerID: AnthropicProvider.providerID, modelID: "modele-fictif", providerName: nil, customName: "Fictif",
            isManual: true, isHidden: false, isRejected: false, addedAt: nil)
        try await press("banner-edit-model", in: banner(.modelNotFound(detail: ""), model: manual))
        let conversation = try await services.chat.createConversation(
            providerID: AnthropicProvider.providerID, modelID: "demo-claude-sonnet", title: "Plan")
        try await press("picker-manage-models", in: ModelListView(conversation: conversation))
        try await press("picker-add-key", in: ModelListView(conversation: conversation))
        try await press("inspector-manage-models", in: InspectorView(conversation: conversation))
    }

    private func waitFor(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<500 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    private func message(_ text: String, status: MessageStatus = .complete) -> MessageSnapshot {
        MessageSnapshot(id: UUID(), role: .assistant, text: text, status: status, sequence: 1,
                        createdAt: Date(timeIntervalSinceReferenceDate: 0))
    }

    private static let richText = "Voir [la doc](https://example.com/guide) et [non](file:///etc/hosts) :\n\n```swift\nlet x = 1\n```\n\nFin."

    @Test("Fil : liens et « Copier le bloc de code » atteignables, meme libelle complet, aucun texte lu en double")
    func threadControls() async throws {
        let screen = try await Offscreen(
            MessageView(message: message(Self.richText), modelName: "Claude", providerID: AnthropicProvider.providerID, live: nil),
            width: 600, height: 420)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("message-assistant") != nil })
        let root = try #require(screen.element("message-assistant"))
        #expect(Offscreen.text(root, "accessibilityLabel").hasPrefix("Claude, "))
        #expect(Offscreen.text(root, "accessibilityLabel").hasSuffix(Self.richText))
        let inside = screen.elements(under: root).dropFirst()
        let links = inside.filter { Offscreen.text($0, "accessibilityRole") == "AXLink" }
        #expect(links.map { Offscreen.text($0, "accessibilityLabel") } == ["la doc"], "seul le lien https reste actif")
        let buttons = inside.filter { Offscreen.text($0, "accessibilityRole") == "AXButton" }
        #expect(buttons.map { Offscreen.text($0, "accessibilityIdentifier") } == ["code-copy"])
        #expect(buttons.first.map { Offscreen.text($0, "accessibilityLabel") } == "Copier le bloc de code")
        #expect(!inside.contains { Offscreen.text($0, "accessibilityRole") == "AXStaticText" })
    }

    @Test("Fil : sans lien ni code, ou arretee, la reponse reste un seul element")
    func threadPlainMessage() async throws {
        for status in [MessageStatus.complete, .cancelled] {
            let screen = try await Offscreen(
                MessageView(message: message("Bonjour, voici la reponse.", status: status), modelName: "Claude",
                            providerID: AnthropicProvider.providerID, live: nil),
                width: 600, height: 200)
            defer { screen.close() }
            try #require(try await screen.wait { screen.element("message-assistant") != nil })
            let root = try #require(screen.element("message-assistant"))
            #expect(screen.elements(under: root).count == 1)
        }
        #expect(!MessageContentView.hasControls("Voir [non](file:///etc/hosts) et http://example.com"))
        #expect(MessageContentView.hasControls("Voir https://example.com"))
        #expect(MessageContentView.hasControls("```\nx"))
    }

    @Test("Fil : pendant le flux, un seul element au libelle stable, meme avec un lien et un bloc de code recus")
    func threadStreaming() async throws {
        let snapshot = message("", status: .streaming)
        var labels: [String] = []
        for text in ["Voir", Self.richText] {
            let screen = try await Offscreen(
                MessageView(message: snapshot, modelName: "Claude", providerID: AnthropicProvider.providerID,
                            live: ChatModel.Live(assistantID: snapshot.id, text: text)),
                width: 600, height: 420)
            defer { screen.close() }
            try #require(try await screen.wait { screen.element("message-assistant") != nil })
            let root = try #require(screen.element("message-assistant"))
            #expect(screen.elements(under: root).count == 1)
            labels.append(Offscreen.text(root, "accessibilityLabel"))
        }
        #expect(labels == ["Claude, réponse en cours", "Claude, réponse en cours"])
    }

    @Test("Conversations d'un projet : la pression d'accessibilite ouvre la conversation, comme le clic")
    func projectConversationPress() async throws {
        let (app, services, project) = try await makeProject()
        let conversation = try await services.chat.createConversation(
            providerID: AnthropicProvider.providerID, modelID: "demo-claude-sonnet", title: "Plan")
        try await services.projects.attach(conversation: conversation.id, to: project.id)
        await app.projects.reload()
        await app.projects.select(nil)
        await app.projects.select(project.id)
        var opened: [UUID] = []
        app.projects.openChat = { opened.append($0) }
        let summary = try #require(app.projects.selectedSummary)
        let screen = try await Offscreen(ProjectConversationsSection(summary: summary), width: 600, height: 300, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("project-conversation") != nil })
        let row = try #require(screen.element("project-conversation"))
        let press = NSSelectorFromString("accessibilityPerformPress")
        try #require(row.responds(to: press))
        _ = row.perform(press)
        _ = try await screen.wait { !opened.isEmpty }
        #expect(opened == [conversation.id])
    }

    @Test("« Informations » est expose avec son texte d'origine, en en-tete (C16)")
    func sectionLabelIsNotUppercased() async throws {
        let (app, _, _) = try await makeProject()
        let summary = try #require(app.projects.selectedSummary)
        let screen = try await Offscreen(InfoCard(summary: summary), width: 500, height: 400, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("project-info") != nil })
        let headings = screen.elements().filter { Offscreen.text($0, "accessibilityRole") == "AXHeading" }
        #expect(headings.map { Offscreen.text($0, "accessibilityLabel") } == ["Informations"])
    }

    @Test("Inspecteur : le menu de projet offre une cible d'au moins 28 pt (R-L2)")
    func inspectorProjectMenuTarget() async throws {
        let (app, _) = try makeApp()
        await app.start()
        let screen = try await Offscreen(ProjectInspectorRow(conversationID: UUID()), width: 252, height: 120, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("inspector-project") != nil })
        let menu = try #require(screen.element("inspector-project"))
        let frame = try #require((menu.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue)
        #expect(frame.height >= HubMetrics.minHitTarget && frame.width >= HubMetrics.minHitTarget, "\(frame.size)")
        // Sur un bouton de menu, SwiftUI expose le nom accessible en titre.
        #expect(Offscreen.text(menu, "accessibilityTitle") == "Projet : aucun. Rattacher à un projet")
    }
}

// MARK: - Option A : cle refusee par le fournisseur, raison visible sur la fiche d'un projet

/// Reponse HTTP fixe : aucun reseau. Cles et corps FICTIFS.
private struct FixedReplyTransport: HTTPTransport {
    let status: Int
    let body: String

    func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead) {
        (Data(body.utf8), HTTPResponseHead(status: status))
    }

    func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>) {
        let (stream, continuation) = AsyncThrowingStream<String, any Error>.makeStream()
        continuation.yield(body)
        continuation.finish()
        return (HTTPResponseHead(status: status), stream)
    }
}

/// Reponse HTTP que le test change en cours de route : aucun reseau.
private final class SwitchableTransport: HTTPTransport {
    private let reply: Mutex<FixedReplyTransport>

    init(status: Int, body: String) { reply = Mutex(FixedReplyTransport(status: status, body: body)) }

    func set(status: Int, body: String) { reply.withLock { $0 = FixedReplyTransport(status: status, body: body) } }

    func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead) {
        try await reply.withLock { $0 }.data(for: request)
    }

    func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>) {
        try await reply.withLock { $0 }.lines(for: request)
    }
}

@Suite("Option A : cle refusee et raison visible, vues hors ecran", .serialized)
@MainActor
struct KeyRefusalViewTests {
    private static let fakeKey = "sk-ant-test-FAKE0000000000000000"
    private static let id = AnthropicProvider.providerID
    private static let field = "key-field-anthropic"
    /// Corps EXACT releve par l'utilisateur (`request_id` fictif).
    private static let unscopedBody = #"{"type":"error","error":{"type":"invalid_request_error","message":"This API key is not scoped to a workspace, so this request must include the anthropic-workspace-id header with the ID of the workspace to use. Add the header, or use an API key that is scoped to a workspace."},"request_id":"req_x"}"#
    /// Texte serveur hostile : Markdown, lien, caractere de controle.
    private static let hostileBody = #"{"type":"error","error":{"type":"invalid_request_error","message":"Refus [lien](https://evil.example) **gras**\u0007 fin"}}"#
    private static let needsKey = "Ajoutez d’abord une clé d’API dans Réglages > Comptes IA."

    /// Vrais fournisseurs, reponses fixes ; cles, base et preferences isolees.
    private func makeApp(status: Int = 200, body: String = #"{"data":[]}"#, helper: DemoProjectHelper = DemoProjectHelper(fast: true))
        throws -> (AppState, HubCoreServices) {
        let name = "com.bricecourault.luinaharness.tests.refus.\(UUID().uuidString)"
        let services = try HubCoreServices(
            store: InMemoryCredentialStore(), transport: FixedReplyTransport(status: status, body: body), helper: helper,
            modelContainer: HubCoreServices.makeContainer(storeURL: nil, inMemory: true), logSink: NullLogSink(),
            drafts: DraftStore(suiteName: name + ".drafts"))
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return (AppState(services: services, defaults: defaults), services)
    }

    /// Textes exposes a l'accessibilite (valeur et libelle de chaque element).
    private func texts(_ screen: Offscreen) -> [String] {
        screen.elements().flatMap { [Offscreen.text($0, "accessibilityValue"), Offscreen.text($0, "accessibilityLabel")] }
            .filter { !$0.isEmpty }
    }

    private func waitFor(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<500 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    private func card(_ app: AppState) -> AccountsModel.Card? { app.accounts.cards.first { $0.id == Self.id } }

    @Test("400 « espace de travail » a la saisie : erreur de champ explicite, annoncee une fois ; rien n'est enregistre")
    func unscopedKeyIsAFieldError() async throws {
        let (app, services) = try makeApp(status: 400, body: Self.unscopedBody)
        await app.start()
        app.accounts.beginEditing(Self.id)
        let announced = Announcements()
        defer { announcementObserver = nil }
        let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element(Self.field) != nil })
        app.accounts.saveAndTest(Self.id, rawKey: Self.fakeKey)
        #expect(try await screen.wait { screen.hint(Self.field).contains("invalide.") }, "\(screen.hint(Self.field))")
        let hint = screen.hint(Self.field)
        #expect(hint.contains("n’est pas limitée à un espace de travail") && hint.contains("collez-la ici"), "\(hint)")
        try await screen.settle()
        #expect(announced.all.count == 1 && announced.all.first?.contains("espace de travail") == true, "\(announced.all)")
        #expect(texts(screen).contains { $0.contains("collez-la ici") })
        #expect(!texts(screen).contains { $0.contains("momentanément indisponible") })
        #expect(try await services.credentials.summary(for: Self.id) == nil)
        #expect(card(app)?.last4 == nil)
    }

    @Test("Cle deja enregistree, meme refus : texte sans « collez-la ici », statut « Non verifiee », cle conservee")
    func storedUnscopedKey() async throws {
        let (app, services) = try makeApp(status: 400, body: Self.unscopedBody)
        try await services.credentials.save(rawKey: Self.fakeKey, for: Self.id)
        await app.start()
        app.accounts.test(Self.id)
        try #require(await waitFor { card(app)?.status != .testing && card(app)?.status != .untested })
        guard case .unverified = card(app)?.status else {
            Issue.record("statut « Non verifiee » attendu : \(String(describing: card(app)?.status))")
            return
        }
        let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("masked-key-anthropic") != nil })
        let all = texts(screen)
        #expect(all.contains { $0.contains("n’est pas limitée à un espace de travail") && $0.contains("Modifier la clé…") }, "\(all)")
        #expect(!all.contains { $0.contains("collez-la ici") || $0.contains("momentanément indisponible") })
        #expect(try await services.credentials.summary(for: Self.id)?.last4 == "0000")
    }

    @Test("Autre refus : « Le fournisseur a refuse la requete » puis le message serveur en texte brut, sans controle ni lien")
    func refusalShowsServerMessageVerbatim() async throws {
        let (app, services) = try makeApp(status: 422, body: Self.hostileBody)
        await app.start()
        app.accounts.beginEditing(Self.id)
        let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element(Self.field) != nil })
        app.accounts.saveAndTest(Self.id, rawKey: Self.fakeKey)
        try #require(await waitFor { card(app)?.editFailure != nil })
        #expect(try await screen.wait { texts(screen).contains { $0.contains("Le fournisseur a refusé la requête") } }, "\(texts(screen))")
        let all = texts(screen)
        // Brut : le Markdown n'est pas interprete et le caractere de controle a disparu. Libelle et message lus d'un bloc.
        #expect(all.contains("Réponse du fournisseur : Refus [lien](https://evil.example) **gras** fin"), "\(all)")
        #expect(!all.contains { $0.unicodeScalars.contains("\u{7}") })
        let links = screen.elements().filter { Offscreen.text($0, "accessibilityRole") == "AXLink" }
            .map { Offscreen.text($0, "accessibilityLabel") }
        #expect(!links.contains { $0.contains("lien") || $0.contains("evil") }, "\(links)")
        #expect(!screen.hint(Self.field).contains("invalide."), "un autre refus n'est pas une erreur de champ")
        #expect(try await services.credentials.summary(for: Self.id) == nil)
    }

    @Test("Corps sans message (page d'un mandataire) : titre seul, ni libelle « Reponse du fournisseur » ni extrait du corps")
    func refusalWithoutMessageShowsTitleOnly() async throws {
        let (app, _) = try makeApp(status: 422, body: "<html><body>Mandataire, utilisateur jdoe</body></html>")
        await app.start()
        app.accounts.beginEditing(Self.id)
        let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element(Self.field) != nil })
        app.accounts.saveAndTest(Self.id, rawKey: Self.fakeKey)
        try #require(await waitFor { card(app)?.editFailure != nil })
        #expect(card(app)?.editFailure == .refused(message: ""))
        #expect(try await screen.wait { texts(screen).contains { $0.contains("Le fournisseur a refusé la requête") } })
        #expect(screen.element("provider-reply") == nil)
        #expect(!texts(screen).contains { $0.contains("jdoe") || $0.contains("Réponse du fournisseur") || $0.contains("<html>") }, "\(texts(screen))")
    }

    @Test("Envoi d'un message, cle sans espace de travail : bandeau explicite, sans « Reessayer » ni « collez-la ici »")
    func chatBannerForUnscopedKey() async throws {
        let (app, services) = try makeApp(status: 400, body: Self.unscopedBody)
        try await services.credentials.save(rawKey: Self.fakeKey, for: Self.id)
        let conversation = try await services.chat.createConversation(providerID: Self.id, modelID: "claude-sonnet-5-5", title: "Plan")
        await app.start()
        await app.chat.select(conversation.id)
        app.chat.setDraft("Bonjour", for: conversation.id)
        app.chat.send()
        try #require(await waitFor { app.chat.failures[conversation.id] != nil })
        let failure = try #require(app.chat.failures[conversation.id])
        let screen = try await Offscreen(
            StatusBannerView(failure: failure, providerName: "Claude (Anthropic)", hasPartialText: false, partialText: ""),
            width: 600, height: 320, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("banner-open-accounts") != nil || screen.element("retry-button") != nil })
        let all = texts(screen)
        #expect(all.contains { $0.contains("n’est pas limitée à un espace de travail") && $0.contains("Réglages > Comptes IA") }, "\(all)")
        #expect(!all.contains { $0.contains("collez-la ici") || $0.contains("indisponible") }, "\(all)")
        #expect(screen.element("banner-open-accounts") != nil && screen.element("retry-button") == nil)
        #expect(screen.element("banner-change-model") == nil)
    }

    private static let refusedBody = #"{"type":"error","error":{"type":"invalid_request_error","message":"texte-brut-du-serveur"}}"#

    @Test("VoiceOver : « refusee » a la saisie, une seule annonce par echec, jamais le texte du serveur")
    func refusedAtEntryIsAnnouncedOnce() async throws {
        let (app, _) = try makeApp(status: 422, body: Self.refusedBody)
        await app.start()
        app.accounts.beginEditing(Self.id)
        let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element(Self.field) != nil })
        var said: [String] = []
        announcementObserver = { said.append($0) }
        defer { announcementObserver = nil }
        let expected = "Claude (Anthropic) : requête refusée par le fournisseur, clé non enregistrée"
        for round in 1...2 {                    // un second echec identique se redit, une fois
            app.accounts.saveAndTest(Self.id, rawKey: Self.fakeKey)
            try #require(await waitFor { card(app)?.editFailure != nil })
            try await screen.settle()
            #expect(said == Array(repeating: expected, count: round), "\(said)")
        }
    }

    @Test("VoiceOver : « sans espace de travail » a la saisie reste annonce une seule fois, par le champ")
    func unscopedAtEntryIsAnnouncedOnce() async throws {
        let (app, _) = try makeApp(status: 400, body: Self.unscopedBody)
        await app.start()
        app.accounts.beginEditing(Self.id)
        let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element(Self.field) != nil })
        var said: [String] = []
        announcementObserver = { said.append($0) }
        defer { announcementObserver = nil }
        app.accounts.saveAndTest(Self.id, rawKey: Self.fakeKey)
        try #require(await waitFor { card(app)?.editFailure != nil })
        try await screen.settle(600)
        #expect(said.count == 1 && said.first?.hasPrefix("invalide.") == true, "\(said)")
    }

    @Test("VoiceOver : au retest d'une cle enregistree, « sans espace de travail » et « refusee » sont annonces une fois")
    func storedKeyOutcomesAreAnnounced() async throws {
        let cases = [(400, Self.unscopedBody, "Claude (Anthropic) : clé sans espace de travail"),
                     (422, Self.refusedBody, "Claude (Anthropic) : requête refusée par le fournisseur")]
        for (status, body, expected) in cases {
            let (app, services) = try makeApp(status: status, body: body)
            try await services.credentials.save(rawKey: Self.fakeKey, for: Self.id)
            await app.start()
            // La carte est a l'ecran pendant le test : une annonce de la vue s'ajouterait a celle du modele.
            let screen = try await Offscreen(CardHost(id: Self.id), width: 600, height: 620, app: app)
            defer { screen.close() }
            try #require(try await screen.wait { screen.element("test-\(Self.id.rawValue)") != nil })
            var said: [String] = []
            announcementObserver = { said.append($0) }
            defer { announcementObserver = nil }
            app.accounts.test(Self.id)
            try #require(await waitFor { card(app)?.status != .testing && card(app)?.status != .untested })
            try await screen.settle(600)
            #expect(said == [expected], "\(status) : \(said)")
        }
    }

    struct KeyFailure: Sendable, CustomTestStringConvertible {
        let status: Int
        let body: String
        let kind: ChatFailureKind
        var testDescription: String { "\(kind)" }
    }

    nonisolated private static let keyFailures = [
        KeyFailure(status: 400, body: #"{"type":"error","error":{"type":"invalid_request_error","message":"This API key is not scoped to a workspace, add the anthropic-workspace-id header or use a key scoped to a workspace."}}"#, kind: .keyNotScopedToWorkspace),
        KeyFailure(status: 401, body: #"{"type":"error","error":{"type":"authentication_error","message":"non"}}"#, kind: .keyRejected),
    ]

    @Test("Cle remplacee par une cle valide : le bandeau du Chat ne demande plus de la remplacer, il propose « Reessayer »",
          arguments: keyFailures)
    func chatBannerAfterKeyReplacement(item: KeyFailure) async throws {
        let rejected = #"{"error":{"type":"authentication_error","message":"non"}}"#
        let transport = SwitchableTransport(status: 401, body: rejected)
        let name = "com.bricecourault.luinaharness.tests.remplacement.\(UUID().uuidString)"
        let services = try HubCoreServices(
            store: InMemoryCredentialStore(), transport: transport, helper: DemoProjectHelper(fast: true),
            modelContainer: HubCoreServices.makeContainer(storeURL: nil, inMemory: true), logSink: NullLogSink(),
            drafts: DraftStore(suiteName: name + ".drafts"))
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let app = AppState(services: services, defaults: defaults)
        let openAI = OpenAIProvider.providerID
        try await services.credentials.save(rawKey: Self.fakeKey, for: Self.id)
        try await services.credentials.save(rawKey: "sk-proj-test-FAKE0000000000000000", for: openAI)
        let other = try await services.chat.createConversation(providerID: openAI, modelID: "gpt-6-luna", title: "Autre")
        let conversation = try await services.chat.createConversation(providerID: Self.id, modelID: "claude-sonnet-5-5", title: "Plan")
        await app.start()

        func fail(_ id: UUID) async throws {
            await app.chat.select(id)
            app.chat.setDraft("Bonjour", for: id)
            app.chat.send()
            try #require(await waitFor { app.chat.failures[id] != nil && !app.chat.isGenerating(id) })
        }
        try await fail(other.id)                 // un autre fournisseur, cle refusee
        transport.set(status: item.status, body: item.body)
        try await fail(conversation.id)
        #expect(app.chat.failures[conversation.id]?.kind == item.kind)

        // Remplacement dans Reglages par une cle acceptee (fictive).
        transport.set(status: 200, body: #"{"data":[]}"#)
        app.accounts.beginEditing(Self.id)
        app.accounts.saveAndTest(Self.id, rawKey: "sk-ant-test-FAKE0000000000001111")
        try #require(await waitFor { card(app)?.last4 == "1111" })
        _ = await waitFor { app.chat.failures[conversation.id]?.kind != item.kind }
        let current = try #require(app.chat.current)
        let failure = try #require(app.chat.failure(for: current))
        #expect(failure.kind == .keyUpdated, "\(failure.kind)")
        #expect(failure.kind.canRetry && !failure.kind.suggestsAccounts)
        #expect(app.chat.failures[other.id]?.kind == .keyRejected, "l'echec d'un autre fournisseur ne change pas")
        #expect(app.chat.badgeState(for: conversation.id) == .failed, "la reponse manque toujours")

        let screen = try await Offscreen(
            StatusBannerView(failure: failure, providerName: "Claude (Anthropic)", hasPartialText: false, partialText: ""),
            width: 600, height: 320, app: app)
        defer { screen.close() }
        try #require(try await screen.wait { screen.element("retry-button") != nil })
        #expect(screen.element("banner-open-accounts") == nil && screen.element("banner-change-model") == nil)
        let all = texts(screen)
        #expect(all.contains { $0.contains("Nouvelle clé enregistrée") && $0.contains("Réessayez") }, "\(all)")
        #expect(!all.contains { $0.contains("remplacez") || $0.contains("Réglages") || $0.contains("Connexion interrompue") }, "\(all)")
    }

    @Test("Projet pret sans cle : raison ecrite sous le bouton, lue une seule fois ; absente avec une cle et avant le chargement")
    func projectExplainsMissingKey() async throws {
        let helper = DemoProjectHelper(fast: true)
        let (app, services) = try makeApp(helper: helper)
        let repository = try RepositoryReference(owner: "mon-compte", name: "atelier-web")
        await helper.seed(path: "/Users/test/Developer/atelier-web", inode: 41, repository: repository)
        let project = try await services.projects.add(
            repository: repository, name: "atelier-web", folderPath: "/Users/test/Developer/atelier-web",
            folderLabel: "~/Developer/atelier-web", folderIdentity: FolderIdentity(device: 1, inode: 41), createdByHub: true)
        await app.projects.start()
        await app.projects.select(project.id)
        let screen = try await Offscreen(ProjectDetailView(), width: 700, height: 700, app: app)
        defer { screen.close() }
        let button = "new-conversation-in-project"
        let reason = "new-conversation-needs-key"
        try #require(try await screen.wait { screen.element(button) != nil })
        // Comptes pas encore charges : aucune raison affichee (pas de clignotement au lancement).
        #expect(screen.element(reason) == nil && !texts(screen).contains(Self.needsKey))

        await app.chat.start()
        #expect(try await screen.wait { screen.element(reason) != nil }, "\(texts(screen))")
        try await screen.settle()
        let spoken = screen.elements().filter {
            Offscreen.text($0, "accessibilityValue") == Self.needsKey || Offscreen.text($0, "accessibilityLabel") == Self.needsKey
        }
        #expect(spoken.count == 1, "\(texts(screen))")
        #expect(!screen.hint(button).contains("Ajoutez d’abord"), "pas de doublon en indice : « \(screen.hint(button)) »")
        // Sous le bouton (coordonnees d'ecran : l'axe vertical monte).
        func frame(_ identifier: String) throws -> NSRect {
            try #require((screen.element(identifier)?.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue)
        }
        let buttonFrame = try frame(button), reasonFrame = try frame(reason)
        #expect(reasonFrame.maxY <= buttonFrame.minY + 0.5 && buttonFrame.minY - reasonFrame.maxY < 24, "\(buttonFrame) \(reasonFrame)")

        try await services.credentials.save(rawKey: Self.fakeKey, for: Self.id)
        await app.chat.accountsChanged()
        #expect(try await screen.wait { screen.element(reason) == nil && !texts(screen).contains(Self.needsKey) })
        #expect(screen.hint(button).contains("⇧⌘N"), "\(screen.hint(button))")
    }
}
