import SwiftUI

// Progression et etapes (SPEC C26). Le package ne porte ni texte ni accessibilite : l'appelant fournit les libelles et pose le
// nom, la valeur et les traits lus par VoiceOver.

/// Forme de la progression, separee de la vue pour etre verifiee sans animation.
enum HubProgressMode: Equatable {
    case determinate(Double)
    case indeterminate
    /// Duree inconnue sous « Reduire les animations » : texte seul.
    case textOnly

    init(percent: Int?, reduceMotion: Bool) {
        if let percent {
            self = .determinate(Double(min(max(percent, 0), 100)))
        } else {
            self = reduceMotion ? .textOnly : .indeterminate
        }
    }
}

/// Barre de progression NATIVE : aucune teinte forcee (D1, l'accent suit le reglage du Mac ; prune en « Multicolore »).
public struct HubProgress: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let percent: Int?
    private let reducedMotionText: Text

    /// - Parameters:
    ///   - percent: `nil` si la duree est inconnue.
    ///   - reducedMotionText: texte affiche a la place de la barre indeterminee sous « Reduire les animations ».
    public init(percent: Int?, reducedMotionText: Text) {
        self.percent = percent
        self.reducedMotionText = reducedMotionText
    }

    public var body: some View {
        switch HubProgressMode(percent: percent, reduceMotion: reduceMotion) {
        case .determinate(let value):
            ProgressView(value: value, total: 100)
        case .indeterminate:
            ProgressView().progressViewStyle(.linear)
        case .textOnly:
            reducedMotionText.hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
        }
    }
}

/// Avancement d'une etape.
public enum HubStepState: Sendable, Hashable, CaseIterable {
    case done
    case current
    case upcoming

    /// Symbole du repere ; `nil` pour l'etape en cours, dont la forme est le point ambre (`HubRunningDot`).
    var symbol: String? {
        switch self {
        case .done: "checkmark.circle.fill"
        case .current: nil
        case .upcoming: "circle"
        }
    }

    /// Couleur du symbole (l'etape en cours n'en a pas).
    var markerColor: Color { self == .done ? HubColor.ok : HubColor.ink3 }
    var titleColor: Color { self == .upcoming ? HubColor.ink3 : HubColor.ink }
    var titleWeight: HubFont.Weight { self == .current ? .semibold : .regular }
}

/// Une etape : repere decoratif (la forme distingue les trois etats), libelle, puis un complement (pourcentage).
public struct HubStepRow<Detail: View>: View {
    private let title: Text
    private let state: HubStepState
    private let detail: Detail

    public init(_ title: Text, state: HubStepState, @ViewBuilder detail: () -> Detail) {
        self.title = title
        self.state = state
        self.detail = detail()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: HubSpace.s2) {
            Group {
                if let symbol = state.symbol {
                    Image(systemName: symbol).foregroundStyle(state.markerColor)
                } else {
                    HubRunningDot()       // fixe sous « Reduire les animations »
                }
            }
            .frame(width: HubMetrics.stepMarkerWidth)
            .accessibilityHidden(true)
            title
                .hubFont(HubFont.callout.weight(state.titleWeight))
                .foregroundStyle(state.titleColor)
                .fixedSize(horizontal: false, vertical: true)
            detail
        }
    }
}

/// Liste d'etapes.
public struct HubStepList<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) { content }
    }
}

#if DEBUG
#Preview("Progression et etapes, clair") {
    HubComponentCatalogForms().preferredColorScheme(.light)
}

#Preview("Progression et etapes, sombre") {
    HubComponentCatalogForms().preferredColorScheme(.dark)
}
#endif
