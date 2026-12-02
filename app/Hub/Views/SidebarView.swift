import SwiftUI
import HubDesign

struct SidebarView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        List(selection: Binding<AppSection?>(
            get: { app.section },
            set: { if let section = $0 { app.navigate(to: section) } }
        )) {
            ForEach(AppSection.allCases) { section in
                SidebarRow(section: section, isSelected: app.section == section)
                    .tag(section)
                    .listRowBackground(SidebarSelectionBackground(isSelected: app.section == section))
            }
        }
        .accessibilityLabel("Sections")
        .accessibilityIdentifier("sidebar")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                openSettings()
            } label: {
                Label("Réglages…", systemImage: "gearshape")
                    .foregroundStyle(Theme.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .help("Ouvre la fenêtre Réglages (⌘,)")
            .accessibilityLabel("Réglages")
            .accessibilityHint("Ouvre la fenêtre Réglages, ⌘,")
            .accessibilityIdentifier("sidebar-settings")
        }
    }
}

/// Element actif : teinte prune (`--bg-sel`) + barre ambre de 3 pt a gauche (`inset 3px 0 0 var(--amber)`).
/// La barre est decorative : l'etat reste porte par la teinte, le graissage et le trait « selectionne » pour VoiceOver.
private struct SidebarSelectionBackground: View {
    let isSelected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium)
        if isSelected {
            shape.fill(Theme.selection)
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.amber).frame(width: 3).padding(.vertical, 7).padding(.leading, 1)
                }
                .overlay(shape.strokeBorder(Theme.accent.opacity(0.22), lineWidth: 0.5))
                .padding(.horizontal, 2)
        } else {
            Color.clear
        }
    }
}

private struct SidebarRow: View {
    let section: AppSection
    let isSelected: Bool
    /// `.increased` quand la ligne porte la selection systeme (fond accent prune) : texte clair.
    @Environment(\.backgroundProminence) private var prominence

    private var onSelection: Bool { prominence == .increased }

    var body: some View {
        HStack {
            Label {
                Text(String(localized: section.title))
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(onSelection ? Theme.onAccent : Theme.ink)
            } icon: {
                Image(systemName: section.systemImage)
                    .foregroundStyle(onSelection ? Theme.onAccent : (isSelected ? Theme.accentText : Theme.ink2))
            }
            Spacer(minLength: 4)
            if !section.isAvailable {
                HubTag(Text("Bientôt"), tone: .upcoming)
            }
        }
        .frame(minHeight: 34 - 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(section.isAvailable
            ? String(localized: section.title)
            : String(localized: "\(String(localized: section.title)), bientôt disponible"))
        // Pas de trait « bouton » : l'activation (VoiceOver, AXPress) doit aller a la ligne de la liste, qui porte la selection.
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("section-\(section.rawValue)")
    }
}
