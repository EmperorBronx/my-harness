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
                    // Element actif : teinte prune et barre ambre (charte C12) ; la selection systeme est conservee (D3).
                    .listRowBackground(HubSelectionBackground(.sidebar, isSelected: app.section == section))
            }
        }
        .accessibilityLabel("Sections")
        .accessibilityIdentifier("sidebar")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                openSettings()
            } label: {
                HubSidebarRow(Text("Réglages…"), systemImage: "gearshape", icon: .action)
            }
            .buttonStyle(.hubSidebar)
            // Aligne sur la selection des lignes de la liste.
            .padding(.horizontal, HubMetrics.sidebarSelectionInset)
            .padding(.vertical, HubSpace.s2)
            .help("Ouvre la fenêtre Réglages (⌘,)")
            .accessibilityLabel("Réglages")
            .accessibilityHint("Ouvre la fenêtre Réglages, ⌘,")
            .accessibilityIdentifier("sidebar-settings")
        }
    }
}

private struct SidebarRow: View {
    let section: AppSection
    let isSelected: Bool

    var body: some View {
        HubSidebarRow(
            Text(String(localized: section.title)),
            systemImage: section.systemImage,
            icon: section.isAvailable ? .section : .upcoming,
            isSelected: isSelected
        ) {
            if !section.isAvailable {
                HubTag(Text("Bientôt"), tone: .upcoming)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(section.isAvailable
            ? String(localized: section.title)
            : String(localized: "\(String(localized: section.title)), bientôt disponible"))
        // Pas de trait « bouton » : l'activation (VoiceOver, AXPress) doit aller a la ligne de la liste, qui porte la selection.
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("section-\(section.rawValue)")
    }
}
