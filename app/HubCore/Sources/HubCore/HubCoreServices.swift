import Foundation
import SwiftData
import HubShared

public enum HubCoreError: Error, Sendable, Hashable {
    /// Le magasin n'a pas pu etre ouvert ; il est laisse tel quel (jamais remplace par une base vide).
    case storeUnavailable
    /// La sauvegarde prealable a la migration a echoue : aucune migration n'a ete tentee, le magasin est intact.
    case backupFailed
    /// La migration a echoue. `restored == true` : le magasin a ete remis a l'identique d'avant la tentative ;
    /// `false` : la restauration a echoue aussi, la sauvegarde reste dans le dossier `.backups` voisin du magasin.
    case migrationFailed(restored: Bool)
}

extension HubCoreError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .storeUnavailable:
            String(localized: "La base locale est inaccessible.", bundle: .module)
        case .backupFailed:
            String(localized: "La sauvegarde de la base locale a échoué ; la mise à jour de vos données n’a pas été tentée.", bundle: .module)
        case .migrationFailed(restored: true):
            String(localized: "La mise à jour de la base locale a échoué ; vos données ont été restaurées à l’identique.", bundle: .module)
        case .migrationFailed(restored: false):
            String(localized: "La mise à jour de la base locale a échoué et la restauration automatique aussi ; une sauvegarde est conservée à côté de la base.", bundle: .module)
        }
    }
}

/// Racine de composition : seul point qui connait les implementations concretes.
/// L'application ne manipule que ces facades (`chat`, `credentials`, `providers`) et le `modelContainer` (pour `@Query`).
public struct HubCoreServices: Sendable {
    /// Service du Trousseau du jeton GitHub : DISTINCT de celui des cles d'IA (`com.bricecourault.luinaharness.api-keys`).
    public static let githubKeychainService = "com.bricecourault.luinaharness.github"

    public let chat: ChatService
    public let credentials: CredentialsService
    public let providers: ProviderRegistry
    public let models: ModelCatalogService
    public let modelSettings: ModelConfigStore
    public let projects: ProjectService
    public let githubAccount: GitHubAccount
    public let cloneService: CloneService
    public let projectFolders: ProjectFolderService
    public let drafts: DraftStore
    public let modelContainer: ModelContainer

    package init(
        store: any CredentialStore,
        transport: any HTTPTransport,
        extraProviders: [any AIProvider] = [],
        replacingProviders: [any AIProvider]? = nil,
        githubStore: any GitHubCredentialStore = InMemoryGitHubCredentialStore(),
        helper: any ProjectHelper = UnavailableProjectHelper(),
        modelContainer: ModelContainer,
        logSink: any HubLogSink,
        drafts: DraftStore = DraftStore()
    ) {
        let registry = ProviderRegistry(providers: replacingProviders ?? ([
            AnthropicProvider(credentials: store, transport: transport, logSink: logSink),
            GeminiProvider(credentials: store, transport: transport, logSink: logSink),
            OpenAIProvider(credentials: store, transport: transport, logSink: logSink)
        ] + extraProviders))
        self.providers = registry
        let credentials = CredentialsService(store: store, registry: registry)
        self.credentials = credentials
        let modelSettings = ModelConfigStore(modelContainer: modelContainer)
        self.modelSettings = modelSettings
        self.models = ModelCatalogService(registry: registry, credentials: credentials, store: modelSettings)
        self.drafts = drafts
        let projects = ProjectService(store: ProjectStore(modelContainer: modelContainer))
        self.projects = projects
        let githubAccount = GitHubAccount(store: githubStore, transport: transport, logSink: logSink)
        self.githubAccount = githubAccount
        self.cloneService = CloneService(helper: helper, projects: projects, github: githubAccount, logSink: logSink)
        self.projectFolders = ProjectFolderService(helper: helper, projects: projects)
        self.chat = ChatService(registry: registry, store: ConversationStore(modelContainer: modelContainer), modelStore: modelSettings, logSink: logSink)
        self.modelContainer = modelContainer
    }

    /// Conteneur SwiftData (fichier dans Application Support, ou memoire).
    /// Sur disque : sauvegarde avant migration, restauration automatique en cas d'echec, et JAMAIS de base vide recreee en silence
    /// (voir `StoreOpener`). Le repli eventuel en memoire est une decision de l'application, pas de ce module.
    public static func makeContainer(storeURL: URL?, inMemory: Bool = false) throws(HubCoreError) -> ModelContainer {
        let schema = Schema(versionedSchema: HubSchemaV3.self)
        if inMemory {
            do {
                return try ModelContainer(for: schema, migrationPlan: HubMigrationPlan.self, configurations: [makeConfiguration(schema: schema, storeURL: nil, inMemory: true)])
            } catch {
                throw .storeUnavailable
            }
        }
        let url = storeURL ?? ModelConfiguration(schema: schema, cloudKitDatabase: .none).url
        return try StoreOpener.open(storeURL: url)
    }

    /// Configuration SwiftData. `cloudKitDatabase: .none` est explicite : les conversations ne quittent jamais ce Mac
    /// (le defaut `.automatic` synchroniserait avec iCloud si l'app obtenait un jour l'entitlement CloudKit).
    static func makeConfiguration(schema: Schema, storeURL: URL?, inMemory: Bool) -> ModelConfiguration {
        if inMemory {
            return ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else if let storeURL {
            return ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        } else {
            return ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }
    }

    /// Fichier de la base : `Application Support/Luina Harness/Luina Harness.store`. Un nom propre a l'app evite le `default.store` generique de SwiftData,
    /// que toute autre app non sandboxee du meme dossier partagerait (schemas en conflit).
    static func defaultStoreURL() -> URL? {
        guard let support = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return nil }
        let directory = support.appending(path: "Luina Harness", directoryHint: .isDirectory)
        guard (try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)) != nil else { return nil }
        return directory.appending(path: "Luina Harness.store")
    }

    /// Configuration de production : Keychain, `URLSession`, base locale. Le helper par defaut est l'ADAPTATEUR XPC du service embarque
    /// (`XPCProjectHelperClient`, lot 4a-3) ; il est injectable. Aucun mock en Release.
    /// - Parameter keychainDataProtection: trousseau « data protection » (necessite une app signee avec identite d'equipe ; requis pour le Mac App Store).
    public static func live(
        keychainService: String = "com.bricecourault.luinaharness.api-keys",
        githubKeychainService: String = HubCoreServices.githubKeychainService,
        helper: (any ProjectHelper)? = nil,
        keychainDataProtection: Bool = false,
        storeURL: URL? = nil,
        inMemory: Bool = false
    ) throws(HubCoreError) -> HubCoreServices {
        let container = try makeContainer(storeURL: storeURL ?? (inMemory ? nil : defaultStoreURL()), inMemory: inMemory)
        let services = HubCoreServices(
            store: KeychainCredentialStore(service: keychainService, dataProtection: keychainDataProtection),
            transport: URLSessionTransport(),
            githubStore: KeychainGitHubCredentialStore(service: githubKeychainService, dataProtection: keychainDataProtection),
            helper: helper ?? XPCProjectHelperClient(),
            modelContainer: container,
            logSink: OSLogSink()
        )
        return services
    }

    /// Purge les sauvegardes d'avant migration du magasin (conversations en clair) : a appeler par toute action « tout effacer ». `true` si
    /// plus rien ne subsiste. `storeURL` : magasin concerne (defaut : celui de l'application). Aucune action de l'interface ne l'appelle
    /// encore (`ChatService.deleteAll()` non plus : pas de « tout effacer » dans l'app a ce jour).
    @discardableResult
    public static func purgeStoreBackups(storeURL: URL? = nil) -> Bool {
        guard let url = storeURL ?? defaultStoreURL() else { return true }
        return StoreBackup.purgeAll(for: url, fileManager: .default)
    }

    /// Cree (ou reutilise si vide) une conversation avec le modele par defaut : le dernier utilise, sinon le premier disponible.
    /// Leve `ChatError.noModelAvailable` si aucun fournisseur n'a de cle.
    public func startNewConversation() async throws -> ConversationSummary {
        let catalog = await models.catalog()
        let last = try await chat.lastUsedModel()
        guard let model = ModelCatalogService.defaultModel(in: catalog, lastUsed: last) else { throw ChatError.noModelAvailable }
        return try await chat.startConversation(providerID: model.providerID, modelID: model.id)
    }

    /// ⇧⌘N : conversation neuve rattachee au projet. `startNewConversation` reutilise la conversation vide la plus recente, qui peut deja
    /// etre rattachee a un AUTRE projet : elle n'est alors jamais deplacee, une conversation neuve est creee a la place. Deja rattachee
    /// au projet demande : reutilisee telle quelle (aucun deplacement). Aucune conversation n'est deplacee sans demande explicite.
    public func startNewConversation(inProject projectID: UUID) async throws -> ConversationSummary {
        var conversation = try await startNewConversation()
        if let owner = try await projects.projectID(ofConversation: conversation.id) {
            if owner == projectID { return conversation }
            conversation = try await chat.createConversation(providerID: conversation.providerID, modelID: conversation.modelID)
        }
        try await projects.attach(conversation: conversation.id, to: projectID)
        return conversation
    }

#if DEBUG
    /// Politique de consentement du helper factice (hachage fictif de demonstration, valide par construction).
    private static var demoConsentPolicy: ConsentPolicy {
        guard let hash = ConsentTextHash(hex: String(repeating: "0", count: 64)) else { preconditionFailure("hachage constant invalide") }
        return ConsentPolicy(currentTextVersion: ConsentRules.currentTextVersion, currentTextHash: hash)
    }

    /// Assemblage de demonstration : aucun reseau, cles en memoire, base en memoire. Scenarios selon le texte envoye
    /// (voir `DemoScenario`). Pour tests, previews et verification manuelle de tous les etats.
    public static func demo(slowReplies: Bool = true, draftsSuite: String? = nil, helper: (any ProjectHelper)? = nil) throws(HubCoreError) -> HubCoreServices {
        let container = try makeContainer(storeURL: nil, inMemory: true)
        return HubCoreServices(
            store: InMemoryCredentialStore(),
            transport: DemoGitHubTransport(),     // aucun reseau, meme pour le test du jeton GitHub (mots-cles du jeton factice)
            extraProviders: [],
            replacingProviders: DemoScenario.providers(slow: slowReplies),
            githubStore: InMemoryGitHubCredentialStore(),
            helper: helper ?? MockProjectHelper(consentPolicy: demoConsentPolicy),
            modelContainer: container,
            logSink: NullLogSink(),
            drafts: DraftStore(suiteName: draftsSuite)
        )
    }
#endif
}
