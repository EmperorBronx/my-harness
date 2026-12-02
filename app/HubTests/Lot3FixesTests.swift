import Foundation
import SwiftUI
import Testing
import HubCore
@testable import Hub

@Suite("Liens Markdown du modele (filtrage)")
struct SafeMarkdownTests {
    private func links(_ markdown: String) -> [URL] {
        SafeMarkdown.render(markdown).runs.compactMap(\.link)
    }

    private func plain(_ markdown: String) -> String {
        String(SafeMarkdown.render(markdown).characters)
    }

    @Test("https avec hote : cliquable ; le libelle different expose l'hote")
    func httpsClickable() {
        #expect(links("[x](https://example.com)") == [URL(string: "https://example.com")!])
        #expect(plain("[x](https://example.com)") == "x (example.com)")
        #expect(links("[HTTPS://Example.com/a](HTTPS://Example.com/a)").count == 1)
        #expect(plain("[https://example.com](https://example.com)") == "https://example.com")
    }

    @Test("Hote visible sur le piege « user@hote » : c'est le vrai hote qui est affiche")
    func hostTrick() {
        #expect(plain("[https://banque.fr](https://banque.fr@evil.example/x)").hasSuffix("(evil.example)"))
    }

    @Test("file, hub, javascript, http, ftp, sans hote : non cliquables, destination ecrite en clair")
    func unsafeNotClickable() {
        let cases = ["file:///etc/hosts", "hub://x", "javascript:alert(1)", "http://example.com", "ftp://example.com", "https://", "mailto:a@b.c", "/relatif"]
        for destination in cases {
            let markdown = "[x](\(destination))"
            #expect(links(markdown).isEmpty, "\(destination) ne doit pas etre cliquable")
            #expect(plain(markdown).hasPrefix("x ("), "\(destination) doit etre visible")
        }
        #expect(plain("[x](file:///etc/hosts)") == "x (file:///etc/hosts)")
    }

    @Test("Texte sans lien et mise en forme : inchangés ; destination geante tronquee")
    func plainAndTruncation() {
        #expect(plain("Du **gras** et `code`") == "Du gras et code")
        let long = "javascript:" + String(repeating: "a", count: 500)
        #expect(plain("[x](\(long))").count < 120)
    }
}

@Suite("Saisie : retour a la ligne a la position du curseur")
struct ComposerEditingTests {
    @Test("Au milieu du texte : insere au curseur, curseur apres le retour")
    func middle() {
        let text = "HelloWorld"
        let caret = text.index(text.startIndex, offsetBy: 5)
        let result = ComposerEditing.insertNewline(in: text, range: caret..<caret)
        #expect(result.text == "Hello\nWorld")
        #expect(result.caretOffset == 6)
    }

    @Test("Debut, fin, et sans selection connue (fin)")
    func edges() {
        #expect(ComposerEditing.insertNewline(in: "ab", range: "ab".startIndex..<"ab".startIndex).text == "\nab")
        #expect(ComposerEditing.insertNewline(in: "ab", range: "ab".endIndex..<"ab".endIndex).text == "ab\n")
        let none = ComposerEditing.insertNewline(in: "ab", range: nil)
        #expect(none.text == "ab\n" && none.caretOffset == 3)
    }

    @Test("Selection non vide : remplacee par le retour a la ligne ; emoji et accents")
    func replacesSelection() {
        let text = "été 👨‍👩‍👧 fin"
        let start = text.index(text.startIndex, offsetBy: 3)
        let end = text.index(start, offsetBy: 3) // « 👨‍👩‍👧 » compte pour un seul caractere
        let result = ComposerEditing.insertNewline(in: text, range: start..<end)
        #expect(result.text == "été\nfin")
        #expect(result.caretOffset == 4)
    }

    @Test("TextSelection : curseur recalcule apres insertion")
    func textSelection() {
        let text = "ab"
        let caret = text.index(after: text.startIndex)
        let edited = ComposerEditing.insertNewline(in: text, selection: TextSelection(insertionPoint: caret))
        #expect(edited.text == "a\nb")
        if case .selection(let range) = edited.selection.indices {
            #expect(edited.text.distance(from: edited.text.startIndex, to: range.lowerBound) == 2)
        } else { Issue.record("selection simple attendue") }
    }
}

@MainActor
@Suite("Brouillon : ecriture regroupee")
struct DraftDebounceTests {
    private func makeModel(delay: Duration) throws -> (ChatModel, HubCoreServices) {
        let name = "com.bricecourault.luinaharness.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests.drafts.\(UUID().uuidString)")
        let model = ChatModel(services: services, defaults: defaults)
        model.draftPersistDelay = delay
        return (model, services)
    }

    @Test("Rafale de frappes : memoire a jour a chaque touche, une seule valeur finale ecrite apres la pause")
    func burst() async throws {
        let (model, services) = try makeModel(delay: .milliseconds(150))
        let id = UUID()
        for text in ["a", "ab", "abc"] {
            model.setDraft(text, for: id)
            #expect(model.draft(for: id) == text)
            #expect(services.drafts.draft(for: id).isEmpty, "rien n'est ecrit pendant la frappe")
        }
        try await Task.sleep(for: .milliseconds(600))
        #expect(services.drafts.draft(for: id) == "abc")
    }

    @Test("flushDrafts ecrit tout de suite ; un brouillon vide est efface sans attendre ; suppression : rien n'est reecrit")
    func flushAndClear() async throws {
        let (model, services) = try makeModel(delay: .seconds(30))
        let id = UUID()
        model.setDraft("en attente", for: id)
        #expect(services.drafts.draft(for: id).isEmpty)
        model.flushDrafts()
        #expect(services.drafts.draft(for: id) == "en attente")
        model.setDraft("", for: id)
        #expect(services.drafts.draft(for: id).isEmpty)
    }
}
