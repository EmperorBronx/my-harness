import SwiftUI
import HubDesign

/// Etat vide : titre + explication + au plus une action principale (SPEC 4). Presentation : `HubEmptyState` (charte C29).
struct EmptyStateView<Actions: View>: View {
    /// `nil` : symbole de la marque (ecran d'identite « Par quoi commençons-nous ? »).
    var systemImage: String?
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var compact = false
    @ViewBuilder var actions: Actions

    var body: some View {
        HubEmptyState(
            systemImage.map { .symbol($0) } ?? .brand,
            title: Text(title),
            message: Text(message),
            isCompact: compact
        ) {
            actions
        }
    }
}

extension EmptyStateView where Actions == EmptyView {
    init(systemImage: String? = nil, title: LocalizedStringKey, message: LocalizedStringKey, compact: Bool = false) {
        self.init(systemImage: systemImage, title: title, message: message, compact: compact) { EmptyView() }
    }
}
