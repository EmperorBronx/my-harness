import SwiftUI

/// Ligne de barre latérale (SPEC C12) : icone, libelle (semibold si actif), accessoire a droite. Sous la selection systeme
/// accentuee (`backgroundProminence`), texte et icone passent en `onAccent`. L'icone et le libelle suivent le reglage macOS
/// « Taille des icones de la barre latérale » (`sidebarRowSize`).
///
/// Dans une `List`, le systeme ajoute les marges (34 pt au total) et le fond est un `HubSelectionBackground(.sidebar)`. Hors liste
/// (pied « Reglages… »), appliquer `.buttonStyle(.hubSidebar)` au bouton qui la porte.
/// Les libelles et traits d'accessibilite sont poses par l'appelant.
public struct HubSidebarRow<Accessory: View>: View {
    public enum Icon: Sendable, Hashable, CaseIterable {
        /// Section disponible : `accentText`.
        case section
        /// Section a venir : `ink3`.
        case upcoming
        /// Action de pied (« Reglages… ») : `ink2`.
        case action

        var color: Color {
            switch self {
            case .section: HubColor.accentText
            case .upcoming: HubColor.ink3
            case .action: HubColor.ink2
            }
        }
    }

    @Environment(\.backgroundProminence) private var prominence
    @Environment(\.sidebarRowSize) private var rowSize
    private let title: Text
    private let systemImage: String
    private let icon: Icon
    private let isSelected: Bool
    private let accessory: Accessory

    public init(_ title: Text, systemImage: String, icon: Icon, isSelected: Bool = false,
                @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.systemImage = systemImage
        self.icon = icon
        self.isSelected = isSelected
        self.accessory = accessory()
    }

    private var onSelection: Bool { prominence == .increased }

    public var body: some View {
        let iconMetrics = HubSidebarIconMetrics(rowSize)
        let titleStyle = HubFont.body.resized(iconMetrics.text)
        return HStack(spacing: HubMetrics.sidebarRowSpacing) {
            Image(systemName: systemImage)
                .font(.system(size: iconMetrics.glyph))
                .foregroundStyle(onSelection ? HubColor.onAccent : icon.color)
                .frame(width: iconMetrics.column)
                .accessibilityHidden(true)
            title
                .hubFont(titleStyle.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(onSelection ? HubColor.onAccent : HubColor.ink)
                .lineLimit(1)
            Spacer(minLength: HubSpace.s1)
            accessory
        }
        .frame(maxWidth: .infinity, minHeight: HubMetrics.sidebarRowContentMinHeight, alignment: .leading)
    }
}

extension HubSidebarRow where Accessory == EmptyView {
    public init(_ title: Text, systemImage: String, icon: Icon, isSelected: Bool = false) {
        self.init(title, systemImage: systemImage, icon: icon, isSelected: isSelected) { EmptyView() }
    }
}

/// Glyphe, colonne de l'icone et taille du libelle selon `sidebarRowSize`. La colonne suit le glyphe : les libelles restent
/// alignes entre les lignes et le pied.
struct HubSidebarIconMetrics: Equatable {
    let glyph: CGFloat
    let column: CGFloat
    let text: CGFloat

    init(_ rowSize: SidebarRowSize) {
        switch rowSize {
        case .small:
            (glyph, column, text) = (HubMetrics.sidebarIconSizeSmall, HubMetrics.sidebarIconWidth - 2, HubMetrics.sidebarTextSizeSmall)
        case .large:
            (glyph, column, text) = (HubMetrics.sidebarIconSizeLarge, HubMetrics.sidebarIconWidth + 2, HubMetrics.sidebarTextSizeLarge)
        default:
            (glyph, column, text) = (HubMetrics.sidebarIconSize, HubMetrics.sidebarIconWidth, HubFont.body.size)
        }
    }
}

/// Bouton portant une ligne de barre latérale hors liste : marges de la charte, survol `hover`, appui a 0,97. L'anneau de focus
/// reste celui du systeme.
public struct HubSidebarButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HubSidebarButtonBody(configuration: configuration)
    }
}

extension ButtonStyle where Self == HubSidebarButtonStyle {
    public static var hubSidebar: HubSidebarButtonStyle { HubSidebarButtonStyle() }
}

private struct HubSidebarButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    let configuration: ButtonStyle.Configuration

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.medium, style: .continuous)
        configuration.label
            .padding(.horizontal, HubMetrics.sidebarRowPadding)
            .frame(maxWidth: .infinity, minHeight: HubMetrics.sidebarRowMinHeight, alignment: .leading)
            .background(hovering && isEnabled ? HubColor.hover : .clear, in: shape)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : HubMetrics.disabledOpacity)
            .scaleEffect(HubMotion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .animation(HubMotion.animation(HubMotion.easeOut(duration: HubMotion.press), reduceMotion: reduceMotion),
                       value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}

#if DEBUG
#Preview("Barre latérale, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Barre latérale, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
