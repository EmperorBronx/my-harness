import SwiftUI

/// Etat vide : titre + explication + au plus une action principale (SPEC 4).
struct EmptyStateView<Actions: View>: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var compact = false
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: compact ? 22 : 30, weight: .regular))
                .foregroundStyle(Theme.accentText)
                .frame(width: compact ? 48 : 68, height: compact ? 48 : 68)
                .background(Theme.selection, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.callout)
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            actions
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
    }
}

extension EmptyStateView where Actions == EmptyView {
    init(systemImage: String, title: LocalizedStringKey, message: LocalizedStringKey, compact: Bool = false) {
        self.init(systemImage: systemImage, title: title, message: message, compact: compact) { EmptyView() }
    }
}
