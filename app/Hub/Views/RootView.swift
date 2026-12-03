import SwiftUI
import HubCore
import HubDesign

extension View {
    /// Ouvre les Reglages quand un echec de clonage tient a l'acces GitHub, une fois par echec. A poser sur la vue principale, presente
    /// tant que sa fenetre l'est (la carte d'echec, elle, peut ne pas etre affichee).
    /// - Parameter open: action `openSettings` de l'environnement (injectee : les tests n'ouvrent aucune fenetre).
    func redirectsToGitHubSettings(_ app: AppState, open: @escaping () -> Void) -> some View {
        modifier(GitHubSettingsRedirection(app: app, open: open))
    }
}

/// La demande est observee dans CE `body`. L'absence d'`initial: true` ne suffit pas a ignorer une demande anterieure : fenetre fermee,
/// SwiftUI garde la vue et rejoue `onChange` a la reouverture. La presence de la vue est donc signalee au modele, qui ne pose aucune
/// demande sans elle et abandonne celle qui n'a pas ete prise.
private struct GitHubSettingsRedirection: ViewModifier {
    let app: AppState
    let open: () -> Void

    func body(content: Content) -> some View {
        content
            // Fenetre principale : la redirection n'a lieu que si elle (ou sa feuille) a le clavier.
            .background(HostWindowReader { app.projects.mainWindow = $0 })
            .onAppear { app.projects.redirectViewPresenceChanged(true) }
            .onDisappear { app.projects.redirectViewPresenceChanged(false) }
            .onChange(of: app.projects.gitHubSettingsRequest) {
                if app.prepareGitHubSettings() { open() }
            }
    }
}

/// Signale la fenetre qui heberge la vue. Sans dessin ni accessibilite. Le depart n'est pas signale : une fenetre fermee n'a jamais
/// le clavier, et le modele ne la retient pas (reference faible).
private struct HostWindowReader: NSViewRepresentable {
    let onChange: @MainActor (NSWindow) -> Void

    final class Probe: NSView {
        var onChange: (@MainActor (NSWindow) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { onChange?(window) }
        }
    }

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.onChange = onChange
        return probe
    }

    func updateNSView(_ probe: Probe, context: Context) { probe.onChange = onChange }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var app = app
        NavigationSplitView(columnVisibility: $app.sidebarVisibility) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
        } detail: {
            switch app.section {
            case .chat: ChatSectionView()
            case .projects: ProjectsSectionView()
            case .mail, .notes: ComingSoonView(section: app.section)
            }
        }
        // Bandeau « pret » : visible dans toute section, sans voler le focus.
        .overlay(alignment: .bottom) { ReadyToastView() }
        // Base temporaire : l'utilisateur sait en permanence que rien n'est conserve (apres avoir choisi de continuer).
        .safeAreaInset(edge: .top, spacing: 0) {
            if app.usesTemporaryStore, app.startupIssue == nil { TemporaryStoreBanner() }
        }
        .frame(minWidth: 900, minHeight: 600)
        // Aucune teinte de fenetre (decision D1) : les controles natifs suivent la couleur d'accentuation choisie dans macOS, qui
        // est la prune (`AccentColor`) tant que ce reglage reste « Multicolore ». Les composants de la charte fixent la leur.
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { app.windowWidth = $0 }
        .task { await app.start() }
        .redirectsToGitHubSettings(app) { openSettings() }
        // Probleme de demarrage TYPE (sauvegarde, migration, base inaccessible) : quitter, ou continuer en base temporaire.
        .alert(
            app.startupIssue?.title ?? "",
            isPresented: Binding(get: { app.startupIssue != nil }, set: { _ in }),
            presenting: app.startupIssue,
            actions: { _ in
                Button(StartupIssue.quitTitle, role: .cancel) { NSApp.terminate(nil) }
                Button(StartupIssue.continueTitle) { app.startupIssue = nil }
            },
            message: { issue in Text(issue.message) }
        )
        .sheet(isPresented: Binding(get: { app.projects.isConfirmingQuit }, set: { app.projects.isConfirmingQuit = $0 })) {
            ConfirmSheet(
                title: String(localized: "Interrompre le clonage de « \(app.projects.cloneRun?.name ?? "") » ?"),
                message: String(localized: "Si vous quittez maintenant, le clonage est annulé et le service d’assistance supprimera le dossier incomplet, au plus tard au prochain démarrage. Vous pourrez recommencer plus tard."),
                confirmTitle: "Quitter et annuler le clonage",
                cancelTitle: "Continuer le clonage"
            ) { Task { await app.projects.confirmQuitAndCancel() } }
        }
        .alert(
            "Une erreur est survenue",
            isPresented: Binding(get: { app.projects.alertMessage != nil }, set: { if !$0 { app.projects.alertMessage = nil } }),
            actions: { Button("OK") { app.projects.alertMessage = nil } },
            message: { Text(app.projects.alertMessage ?? "") }
        )
        .alert(
            "Une erreur est survenue",
            isPresented: Binding(get: { app.chat.alertMessage != nil }, set: { if !$0 { app.chat.alertMessage = nil } }),
            actions: { Button("OK") { app.chat.alertMessage = nil } },
            message: { Text(app.chat.alertMessage ?? "") }
        )
    }
}

/// Section sans contenu au lot 1 (SPEC 9 : etat « bientot disponible », 1 colonne).
struct ComingSoonView: View {
    let section: AppSection

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: section.title), systemImage: section.systemImage)
        } description: {
            Text("Bientôt disponible")
            Text("Cette section arrivera dans une prochaine version de Luina Harness.")
        }
        .navigationTitle(Text(section.title))
        .accessibilityIdentifier("coming-soon-\(section.rawValue)")
    }
}

#Preview("Bientôt") {
    ComingSoonView(section: .notes).frame(width: 500, height: 400)
}

/// Bande permanente quand la base est temporaire (choix « Continuer » a l'ouverture).
struct TemporaryStoreBanner: View {
    var body: some View {
        HubBanner(.warning, layout: .strip, message: Text("Base temporaire : vos conversations et vos projets ne seront pas conservés à la fermeture."))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("temporary-store-banner")
    }
}
