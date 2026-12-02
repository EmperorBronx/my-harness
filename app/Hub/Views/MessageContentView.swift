import SwiftUI
import AppKit

/// Corps d'une reponse terminee : prose de lecture (14 pt, interligne ~1,62) et blocs de code.
struct MessageContentView: View {
    let text: String
    @ScaledMetric(relativeTo: .body) private var proseSize = Theme.proseSize

    var body: some View {
        let blocks = MessageBlock.parse(text)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .prose(let value):
                    Text(Self.styled(value))
                        .font(.system(size: proseSize))
                        .lineSpacing(proseSize * Theme.readingLineSpacing / Theme.proseSize)
                        .foregroundStyle(Theme.ink)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .code(let language, let code):
                    CodeBlockView(language: language, code: code)
                }
            }
        }
    }

    /// Markdown sur (liens https seulement) puis style du code en ligne (`--bg-field-muted`, chasse fixe).
    static func styled(_ markdown: String) -> AttributedString {
        var attributed = SafeMarkdown.render(markdown)
        for run in attributed.runs {
            guard run.inlinePresentationIntent?.contains(.code) == true else { continue }
            attributed[run.range].backgroundColor = Theme.fieldMuted
            attributed[run.range].foregroundColor = Theme.ink
        }
        return attributed
    }
}

/// Bloc de code (`.code-card`) : en-tete (langage + bouton Copier avec icone), corps monospace colore, defilement horizontal.
struct CodeBlockView: View {
    let language: String?
    let code: String
    @State private var copied = false
    @ScaledMetric(relativeTo: .body) private var codeSize = Theme.codeSize

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if let language {
                    Text(verbatim: language)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Theme.ink3)
                } else {
                    Text("Code")
                        .font(.caption)
                        .foregroundStyle(Theme.ink3)
                }
                Spacer()
                copyButton
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.separator).frame(height: 1) }

            ScrollView(.horizontal) {
                Text(CodeHighlighter.highlight(code, language: language))
                    .font(.system(size: codeSize, design: .monospaced))
                    .lineSpacing(codeSize * Theme.codeLineSpacing / Theme.codeSize)
                    .foregroundStyle(Theme.ink)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.listBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.large))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(Theme.separator))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large))
        .accessibilityElement(children: .contain)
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
            .font(.caption.weight(.medium))
            .foregroundStyle(copied ? Theme.ok : Theme.ink2)
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.small).strokeBorder(Theme.separator))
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
