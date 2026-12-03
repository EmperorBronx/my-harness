import SwiftUI

/// Liste d'informations de l'inspecteur (SPEC C28) : paires libelle / valeur espacees de 7 pt. Couche de contenu.
public struct HubInfoList<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Paire d'informations : libelle a gauche, valeur a droite ; empilees si la valeur ne tient pas (jamais tronquee), avec une
/// precision facultative dessous. Lue d'un bloc par VoiceOver (libelle puis valeur).
public struct HubInfoRow<Leading: View>: View {
    private let label: Text
    private let value: String
    private let isTabular: Bool
    private let isMonospaced: Bool
    private let note: String?
    private let spokenValue: String?
    private let tooltip: String?
    private let leading: Leading

    /// - Parameters:
    ///   - value: valeur deja mise en forme.
    ///   - isTabular: dates, compteurs, durees, pourcentages.
    ///   - isMonospaced: chemins et branches (mono sans ligatures, caractere par caractere).
    ///   - note: precision deja localisee, sous la paire.
    ///   - spokenValue: valeur lue par VoiceOver, a defaut `value` (l'appelant y joint la precision).
    ///   - tooltip: infobulle de la valeur (chemin complet).
    ///   - leading: repere decoratif devant la valeur (point d'un fournisseur).
    public init(_ label: Text, value: String, isTabular: Bool = false, isMonospaced: Bool = false, note: String? = nil,
                spokenValue: String? = nil, tooltip: String? = nil, @ViewBuilder leading: () -> Leading) {
        self.label = label
        self.value = value
        self.isTabular = isTabular
        self.isMonospaced = isMonospaced
        self.note = note
        self.spokenValue = spokenValue
        self.tooltip = tooltip
        self.leading = leading()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            pair
            if let note {
                Text(verbatim: note)
                    .hubFont(HubFont.caption.proportional())
                    .foregroundStyle(HubColor.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: spokenValue ?? value))
    }

    private var pair: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                labelText.fixedSize()
                Spacer(minLength: 0)
                valueView.fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                labelText
                valueView.fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var labelText: some View {
        label.hubFont(HubFont.callout).foregroundStyle(HubColor.ink3)
    }

    private var valueView: some View {
        let base = isMonospaced ? HubFont.code : HubFont.callout
        let style = base.weight(.medium)
        return HStack(spacing: 6) {
            leading
            tipped(
                Text(verbatim: value)
                    .hubFont(isTabular ? style.tabular() : style)
                    .foregroundStyle(HubColor.ink)
                    .textSelection(.enabled))
        }
    }

    @ViewBuilder
    private func tipped(_ content: some View) -> some View {
        if let tooltip { content.help(Text(verbatim: tooltip)) } else { content }
    }
}

extension HubInfoRow where Leading == EmptyView {
    public init(_ label: Text, value: String, isTabular: Bool = false, isMonospaced: Bool = false, note: String? = nil,
                spokenValue: String? = nil, tooltip: String? = nil) {
        self.init(label, value: value, isTabular: isTabular, isMonospaced: isMonospaced, note: note,
                  spokenValue: spokenValue, tooltip: tooltip) { EmptyView() }
    }
}
