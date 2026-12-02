import SwiftUI
import HubCore

/// Section Chat : liste des conversations | conversation (+ inspecteur).
/// `HSplitView` plutot qu'une 3e colonne de `NavigationSplitView` : les autres sections n'ont qu'une colonne (SPEC 2).
struct ChatSectionView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var chat = app.chat
        let collapsed = app.isConversationListCollapsed
        HSplitView {
            ConversationListView()
                .frame(
                    minWidth: collapsed ? ConversationListLayout.collapsedWidth : ConversationListLayout.minWidth,
                    idealWidth: collapsed ? ConversationListLayout.collapsedWidth : ConversationListLayout.idealWidth,
                    maxWidth: collapsed ? ConversationListLayout.collapsedWidth : ConversationListLayout.maxWidth
                )
                // 200 ms ; instantane avec Reduce Motion (SPEC 3.1).
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: collapsed)
            ConversationDetailView()
                .frame(minWidth: 440, maxWidth: .infinity)
        }
        // Echap ferme l'inspecteur superpose, quel que soit l'element qui a le focus (saisie, liste, fil).
        .onExitCommand(perform: app.showInspector && app.inspectorIsOverlay ? { app.showInspector = false } : nil)
        .sheet(item: Binding(get: { app.projects.pickerConversationID.map(PickerTarget.init) }, set: { app.projects.pickerConversationID = $0?.id })) { target in
            ProjectPickerSheet(conversationID: target.id)
        }
        .sheet(item: $chat.pendingDeletion) { target in
            ConfirmSheet(
                title: String(localized: "Supprimer « \(target.title) » ?"),
                message: String(localized: "Les messages de cette conversation seront supprimés de ce Mac. Cette action est définitive."),
                confirmTitle: "Supprimer"
            ) { chat.confirmDeletion() }
        }
    }
}

private struct PickerTarget: Identifiable { let id: UUID }
