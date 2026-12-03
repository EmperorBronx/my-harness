import SwiftUI

// Selecteur de modele (SPEC C9), contenu d'un `popover` NATIF : la matiere est celle du systeme, aucun `glassEffect` ajoute.

/// En-tete d'un groupe : point du fournisseur et nom, separe du groupe precedent.
public struct HubPickerGroupHeader: View {
    private let provider: HubProviderKind
    private let name: Text
    private let showsSeparator: Bool

    public init(provider: HubProviderKind, name: Text, showsSeparator: Bool = false) {
        self.provider = provider
        self.name = name
        self.showsSeparator = showsSeparator
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsSeparator {
                Divider().padding(.vertical, HubSpace.s1)
            }
            HStack(spacing: 6) {
                HubProviderDot(provider)
                name
                    .hubFont(HubFont.caption.weight(.semibold).proportional())
                    .foregroundStyle(HubColor.ink3)
            }
            .padding(.horizontal, HubSpace.s2)
            .padding(.top, 6)
            .padding(.bottom, HubSpace.s1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }
}

/// Ligne d'un choix : coche, titre, precision dessous, accessoire a droite.
///
/// La coche est decorative (la selection est portee par le trait `.isSelected`) ; l'appelant fournit le libelle d'accessibilite
/// complet et l'identifiant.
public struct HubPickerRow<Detail: View, Accessory: View>: View {
    private let title: Text
    private let isSelected: Bool
    private let action: () -> Void
    private let detail: Detail
    private let accessory: Accessory

    public init(
        _ title: Text,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder detail: () -> Detail,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
        self.detail = detail()
        self.accessory = accessory()
    }

    public var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: HubSpace.s2) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(HubColor.accentText)
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    title.hubFont(HubFont.body.weight(isSelected ? .semibold : .regular))
                    detail
                }
                Spacer(minLength: HubSpace.s3)
                accessory
            }
        }
        .buttonStyle(HubPickerRowStyle(isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Fond d'une ligne selon son etat.
enum HubPickerRowState: Equatable {
    case idle, hovering, selected, pressed

    /// Desactivee : ni survol ni appui ; la selection reste visible.
    init(isPressed: Bool, isSelected: Bool, isHovering: Bool, isEnabled: Bool = true) {
        self = isPressed && isEnabled ? .pressed : isSelected ? .selected : isHovering && isEnabled ? .hovering : .idle
    }

    var background: Color {
        switch self {
        case .idle: .clear
        case .hovering: HubColor.hover
        case .selected: HubColor.selection
        case .pressed: HubColor.selectionStrong
        }
    }
}

/// Style d'une ligne du selecteur (choix et actions de pied) : marges 6 x 8, rayon 7, cible d'au moins 28 pt.
public struct HubPickerRowStyle: ButtonStyle {
    private let isSelected: Bool

    public init(isSelected: Bool = false) {
        self.isSelected = isSelected
    }

    public func makeBody(configuration: Configuration) -> some View {
        HubPickerRowBody(isSelected: isSelected, configuration: configuration)
    }
}

private struct HubPickerRowBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityShowBorders) private var showBorders
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false
    let isSelected: Bool
    let configuration: ButtonStyleConfiguration

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubMetrics.pickerRowRadius, style: .continuous)
        let state = HubPickerRowState(
            isPressed: configuration.isPressed, isSelected: isSelected, isHovering: hovering, isEnabled: isEnabled)
        configuration.label
            .hubFont(HubFont.body)
            .foregroundStyle(HubColor.ink)
            .padding(.horizontal, HubSpace.s2)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: HubMetrics.minHitTarget, alignment: .leading)
            .background(state.background, in: shape)
            .overlay {
                if contrast == .increased && isSelected {
                    shape.strokeBorder(HubColor.focusRing)
                } else if showBorders {
                    shape.strokeBorder(HubColor.separatorStrong)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? 1 : HubMetrics.disabledOpacity)
            .onHover { hovering = $0 }
    }
}
