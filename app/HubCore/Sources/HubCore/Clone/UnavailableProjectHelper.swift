import Foundation
import HubShared

/// Helper de substitution tant que l'adaptateur XPC reel n'existe pas (lot 4a-3) : tout echoue en `.unavailable`.
/// Present en Release a la place du mock (qui n'y est jamais compile) : l'application affiche « service injoignable », elle ne simule rien.
public struct UnavailableProjectHelper: ProjectHelper {
    public init() {}

    public func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo { throw .unavailable }
    public func gitAvailability() async throws(HelperError) -> GitAvailability { throw .unavailable }
    public func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject { throw .unavailable }
    public func startClone(_ request: CloneRequest) async throws(HelperError) { throw .unavailable }
    public func cancelClone(_ id: CloneID) async throws(HelperError) { throw .unavailable }
    public func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> { throw .unavailable }
    public func configuration() async throws(HelperError) -> HelperConfiguration { throw .unavailable }
    public func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) { throw .unavailable }
    public func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken { throw .unavailable }
    public func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) { throw .unavailable }
    public func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt { throw .unavailable }
}
