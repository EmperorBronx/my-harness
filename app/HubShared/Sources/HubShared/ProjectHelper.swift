import Foundation

/// Contrat app <-> helper. Invariants (voir CONTRAT.md) : aucune methode n'accepte un chemin d'executable, un
/// argument de ligne de commande ni une variable d'environnement ; les projets sont designes par `ProjectID` ;
/// les reglages affaiblissants ne sont pas des parametres de lancement.
public protocol ProjectHelper: Sendable {
    /// Poignee de main : version incompatible = `HelperError.incompatibleProtocol`.
    func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo

    /// Etat des Outils en ligne de commande (git). Etat seulement : aucun chemin.
    func gitAvailability() async throws(HelperError) -> GitAvailability

    /// A n'appeler qu'apres un choix de dossier par l'utilisateur. Le helper calcule l'identite et le depot.
    func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject

    /// Un seul clonage a la fois : un second appel leve `.busy` et ne cree aucune tache.
    func startClone(_ request: CloneRequest) async throws(HelperError)
    /// Demande l'annulation. L'issue est unique : terminee OU annulee, jamais les deux.
    func cancelClone(_ id: CloneID) async throws(HelperError)
    /// Flux des evenements d'un clonage. Fin du flux sans `.finished` = helper mort (`interrupted` cote app).
    /// Observer ne controle pas le clonage : terminer l'iteration ne l'annule pas (utiliser `cancelClone`).
    func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent>

    /// Configuration courante validee cote helper.
    func configuration() async throws(HelperError) -> HelperConfiguration
    /// Applique une configuration NON affaiblissante ; sinon `.confirmationRequired`.
    func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError)
    /// Le helper emet un jeton (apres sa propre confirmation hors de l'app) pour CE changement precis.
    func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken
    /// Applique un affaiblissement ; refuse sans jeton valide, lie a ce changement, a usage unique.
    func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError)

    /// Extension 4b (signature seulement). Exige la preuve de consentement ; la logique d'agent n'est pas ici.
    func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt
}
