import SwiftUI
import AppKit
import HubCore
import HubDesign

/// Delegue AppKit : seule raison d'etre, la confirmation de ⌘Q pendant un clonage (SwiftUI n'a pas d'equivalent).
@MainActor
final class HubAppDelegate: NSObject, NSApplicationDelegate {
    /// `false` : la fermeture est suspendue, la feuille de confirmation est affichee (defaut = continuer le clonage).
    static var allowsTermination: (@MainActor () -> Bool)?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        (Self.allowsTermination?() ?? true) ? .terminateNow : .terminateCancel
    }
}

@main
struct HubApp: App {
    @NSApplicationDelegateAdaptor(HubAppDelegate.self) private var delegate
    @State private var app: AppState

    init() {
        // Polices de la charte : enregistrees pour ce processus seulement (repli systeme en cas d'echec).
        HubFont.registerBundledFonts()
        let state: AppState
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            // Hote des tests unitaires : l'app lancee par `xcodebuild test` ne doit toucher ni la base reelle, ni le Trousseau, ni le
            // reseau, ni le helper XPC. Services de demonstration (tout en memoire, helper factice) et preferences a part.
            let suite = "com.bricecourault.luinaharness.testhost"
            // Echec ferme : jamais de repli sur la composition de production.
            guard let defaults = UserDefaults(suiteName: suite),
                  let services = try? HubCoreServices.demo(slowReplies: false, draftsSuite: suite) else {
                fatalError("Hote de tests : composition isolee impossible")
            }
            defaults.removePersistentDomain(forName: suite)
            state = AppState(services: services, defaults: defaults)
        } else {
            state = HubApp.makeAppState()
        }
        #else
        state = HubApp.makeAppState()
        #endif
        _app = State(initialValue: state)
        HubAppDelegate.allowsTermination = { state.projects.shouldTerminate() }
    }

    var body: some Scene {
        Window("Luina Harness", id: "main") {
            RootView()
                .environment(app)
        }
        .defaultSize(width: 1280, height: 800)
        .defaultPosition(.center)
        .commands { HubCommands(app: app) }

        Settings {
            SettingsView()
                .environment(app)
        }
        .windowResizability(.contentSize)
    }

    /// Composition : base locale persistante. Si l'ouverture echoue (sauvegarde, migration, base inaccessible), l'erreur TYPEE est
    /// conservee et presentee (`StartupIssue`) : l'utilisateur choisit entre quitter et continuer avec une base temporaire (memoire).
    /// Jamais de repli silencieux ni de base vide recreee a la place de la sienne.
    @MainActor
    static func makeAppState(
        open: () throws(HubCoreError) -> HubCoreServices = { try HubCoreServices.live() },
        defaults: UserDefaults = .standard
    ) -> AppState {
        #if DEBUG
        if let demo = DemoLaunch.makeAppState() { return demo }
        #endif
        let issue: StartupIssue
        do throws(HubCoreError) {
            return AppState(services: try open(), defaults: defaults)
        } catch {
            issue = StartupIssue(error)
        }
        guard let fallback = try? HubCoreServices.live(inMemory: true) else {
            fatalError("Impossible de creer meme une base en memoire") // echec de programmation, pas d'environnement
        }
        return AppState(services: fallback, usesTemporaryStore: true, startupIssue: issue, defaults: defaults)
    }
}
