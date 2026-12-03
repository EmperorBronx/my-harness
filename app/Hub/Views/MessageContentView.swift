import SwiftUI
import AppKit
import HubDesign

/// Lien actif d'une reponse (deja filtre par `SafeMarkdown`), expose comme element a VoiceOver.
struct ProseLink: Identifiable, Equatable {
    let id: Int
    let title: String
    let url: URL

    /// Hote lu apres le titre, quand celui-ci ne le montre pas.
    var spokenDestination: String {
        guard let host = url.host(percentEncoded: false), !title.localizedCaseInsensitiveContains(host) else { return "" }
        return host
    }
}

/// Corps d'une reponse terminee : prose de lecture (14 pt, interligne ~1,62) et blocs de code.
struct MessageContentView: View {
    let text: String
    /// Dans le fil, le conteneur de la reponse porte deja tout le texte : seuls les liens et les boutons « Copier » restent exposes
    /// (aucune lecture en double).
    var exposesOnlyControls = false
    @ScaledMetric(relativeTo: .body) private var proseSize = HubFont.prose.size

    var body: some View {
        let blocks = MessageBlock.parse(text)
        // 10 pt : marge d'un bloc de code (`.code-card`).
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .prose(let value):
                    let styled = Self.styled(value, size: proseSize)
                    Text(styled)
                        .hubFont(HubFont.prose)
                        .foregroundStyle(HubColor.ink)
                        // Liens en `accentText` : `accent` en couleur de texte est illisible en sombre (R-C3).
                        .tint(HubColor.accentText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .modifier(ProseAccessibility(links: Self.links(in: styled), exposesOnlyLinks: exposesOnlyControls))
                case .code(let language, let code):
                    CodeBlockView(language: language, code: code, exposesOnlyControls: exposesOnlyControls)
                }
            }
        }
    }

    /// Markdown sur (liens https seulement), liens soulignes, puis style du code en ligne (`--bg-field-muted`, chasse fixe a 0,92
    /// fois la prose).
    static func styled(_ markdown: String, size: CGFloat = HubFont.prose.size) -> AttributedString {
        var attributed = SafeMarkdown.render(markdown)
        for run in attributed.runs {
            // La teinte seule ne distingue pas un lien du texte (1,61:1 en sombre) : le soulignement le porte aussi.
            if run.link != nil { attributed[run.range].underlineStyle = Text.LineStyle.single }
            guard let intent = run.inlinePresentationIntent, intent.contains(.code) else { continue }
            attributed[run.range].font = HubFont.inlineCode(
                surroundingSize: size, weight: intent.contains(.stronglyEmphasized) ? .semibold : .regular)
            attributed[run.range].backgroundColor = HubColor.fieldMuted
            attributed[run.range].foregroundColor = HubColor.ink
        }
        return attributed
    }

    /// Liens encore actifs du texte rendu, dans l'ordre.
    static func links(in attributed: AttributedString) -> [ProseLink] {
        attributed.runs[\.link].compactMap { link, range in link.map { (url: $0, range: range) } }
            .enumerated()
            .map { index, found in ProseLink(id: index, title: String(attributed[found.range].characters), url: found.url) }
    }

    /// La reponse porte-t-elle un bloc de code ou un lien actif, donc un controle a rendre atteignable a VoiceOver ?
    static func hasControls(_ text: String) -> Bool {
        MessageBlock.parse(text).contains { block in
            switch block {
            case .code:
                true
            case .prose(let value):
                // Seul un lien `https` reste actif : rendu inutile sans lui (« & » : schema ecrit en entites).
                (value.range(of: "https", options: .caseInsensitive) != nil || value.contains("&"))
                    && !links(in: SafeMarkdown.render(value)).isEmpty
            }
        }
    }
}

private struct ProseAccessibility: ViewModifier {
    let links: [ProseLink]
    let exposesOnlyLinks: Bool

    func body(content: Content) -> some View {
        if !exposesOnlyLinks {
            content
        } else if links.isEmpty {
            content.accessibilityHidden(true)
        } else {
            content.accessibilityRepresentation {
                VStack {
                    ForEach(links) { link in
                        Link(destination: link.url) { Text(verbatim: link.title) }
                            .accessibilityValue(Text(verbatim: link.spokenDestination))
                    }
                }
            }
        }
    }
}

/// Bloc de code (`.code-card`) : en-tete (langage + bouton Copier avec icone), corps monospace colore, defilement horizontal.
struct CodeBlockView: View {
    let language: String?
    let code: String
    var exposesOnlyControls = false
    @State private var copied = false
    @ScaledMetric(relativeTo: .body) private var codeSize = HubFont.code.size

    var body: some View {
        HubCodeCard(
            language: language.map { Text(verbatim: $0) } ?? Text("Code"),
            code: CodeHighlighter.highlight(code, language: language, size: codeSize),
            codeSize: codeSize,
            isTextAccessibilityHidden: exposesOnlyControls
        ) {
            copyButton
        }
    }

    private var copyButton: some View {
        Button {
            copy()
        } label: {
            Label {
                if copied { Text("Copié") } else { Text("Copier") }
            } icon: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
            }
        }
        .buttonStyle(HubCodeCopyButtonStyle(isCopied: copied))
        .help("Copier le bloc de code")
        .accessibilityLabel(copied ? Text("Copié") : Text("Copier le bloc de code"))
        .accessibilityIdentifier("code-copy")
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            copied = false
        }
    }
}
