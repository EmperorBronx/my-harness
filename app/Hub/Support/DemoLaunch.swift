#if DEBUG
import Foundation
import HubCore
import HubShared

/// Mode demonstration (builds Debug uniquement) : fournisseurs factices, base et trousseau en memoire, helper de projets factice pilote.
/// Arguments de lancement : `-HubDemo` ; `-HubDemoKeys` (cles factices deja enregistrees) ; `-HubDemoSeed` (cles + conversations + projets d'exemple) ;
/// `-HubDemoSlowLoad` (liste chargee apres 1,5 s : etat squelettes) ; `-HubDemoFast` (reponses et clonages sans pause) ; `-HubDemoKeepState`.
/// Etats du service d'assistance : `-HubDemoNoTools` (outils en ligne de commande manquants), `-HubDemoServiceDown` (service injoignable),
/// `-HubDemoIncompatible` (version incompatible), `-HubDemoUnavailable` (comme en Release : pas de service dans cette version).
/// Mots-cles de clonage (dans le nom du depot) et de dossier : voir `DemoProjectHelper` et ARCHITECTURE.md §8.
enum DemoLaunch {
    @MainActor
    static func makeAppState() -> AppState? {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-HubDemo") else { return nil }
        let fast = args.contains("-HubDemoFast")
        let demoHelper = DemoProjectHelper(
            fast: fast, git: args.contains("-HubDemoNoTools") ? .commandLineToolsMissing : .available,
            protocolMajor: args.contains("-HubDemoIncompatible") ? HelperProtocolVersion.current.major + 1 : HelperProtocolVersion.current.major)
        let helper: any ProjectHelper = args.contains("-HubDemoUnavailable") ? UnavailableProjectHelper() : demoHelper
        guard let services = try? HubCoreServices.demo(slowReplies: !fast, draftsSuite: "com.bricecourault.luinaharness.demo", helper: helper) else { return nil }
        // Etat de navigation isole (ne touche pas aux preferences reelles).
        let defaults = UserDefaults(suiteName: "com.bricecourault.luinaharness.demo") ?? .standard
        if !args.contains("-HubDemoKeepState") { defaults.removePersistentDomain(forName: "com.bricecourault.luinaharness.demo") }
        let state = AppState(services: services, defaults: defaults)
        if args.contains("-HubDemoSlowLoad") { state.chat.artificialListDelay = .milliseconds(1500) }
        let seedKeys = args.contains("-HubDemoKeys") || args.contains("-HubDemoSeed")
        let seedConversations = args.contains("-HubDemoSeed")
        let serviceDown = args.contains("-HubDemoServiceDown")
        state.prepare = {
            if seedKeys { await services.seedDemoKeys() }
            if seedConversations {
                await services.seedDemoConversations()
                await seedProjects(services, helper: demoHelper)
            }
            if serviceDown { await demoHelper.simulateServiceDown() }
        }
        return state
    }

    /// Projets d'exemple (maquettes 24 et 28) : un projet normal avec branche, un dossier introuvable, un sans conversation, un au nom tres long.
    private static func seedProjects(_ services: HubCoreServices, helper: DemoProjectHelper) async {
        let samples: [(owner: String, name: String, path: String, label: String, missing: Bool, branch: String?)] = [
            ("mon-compte", "atelier-web", "/Users/demo/Developer/atelier-web", "~/Developer/atelier-web", false, "main"),
            ("mon-compte", "api-facturation", "/Users/demo/Developer/api-facturation", "~/Developer/api-facturation", false, "develop"),
            ("mon-compte", "carnet-recettes", "/Users/demo/Documents/carnet-recettes", "~/Documents/carnet-recettes", true, nil),
            ("mon-compte", "scripts-maison", "/Users/demo/Developer/scripts-maison", "~/Developer/scripts-maison", false, "main"),
            ("une-organisation", "outil-de-migration-des-donnees-clients-version-longue",
             "/Users/demo/Developer/une-organisation/outil-de-migration-des-donnees-clients-version-longue",
             "~/Developer/une-organisation/outil-de-migration-des-donnees-clients-version-longue", false, "main"),
        ]
        var created: [String: UUID] = [:]
        for (index, sample) in samples.enumerated() {
            guard let repository = try? RepositoryReference(owner: sample.owner, name: sample.name) else { continue }
            let inode = UInt64(100 + index)
            await helper.seed(path: sample.path, inode: inode, repository: repository, missing: sample.missing)
            guard let project = try? await services.projects.add(
                repository: repository, name: sample.name.count > 60 ? String(sample.name.prefix(60)) : sample.name,
                folderPath: sample.path, folderLabel: sample.label,
                folderIdentity: FolderIdentity(device: 1, inode: inode), createdByHub: true) else { continue }
            created[sample.name] = project.id
            try? await services.projects.setFolderState(project.id, state: sample.missing ? .missing : .available, branch: sample.branch)
        }
        // Rattachements : deux conversations a atelier-web, une au projet au dossier introuvable.
        let conversations = (try? await services.chat.conversations()) ?? []
        for conversation in conversations {
            if conversation.title.hasPrefix("Plan de migration") || conversation.title.hasPrefix("Revue de code"), let id = created["atelier-web"] {
                try? await services.projects.attach(conversation: conversation.id, to: id)
            } else if conversation.title.hasPrefix("Idées"), let id = created["carnet-recettes"] {
                try? await services.projects.attach(conversation: conversation.id, to: id)
            }
        }
    }
}
#endif
