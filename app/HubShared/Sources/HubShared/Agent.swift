import Foundation

// Points d'extension 4b : TYPES SEULEMENT (aucune logique d'agent dans ce paquet).

public enum AgentFailureKind: Sendable, Hashable, Codable {
    case cliMissing, notSignedIn, versionIncompatible, untrustedBinary
    case launchFailed, nonZeroExit(Int32), reportedError, timeout, folderUnavailable, helperLost
}

public enum AgentRunState: Sendable, Hashable, Codable {
    case pending, running, completed, failed(AgentFailureKind), stopped, interrupted

    public var isTerminal: Bool {
        switch self {
        case .pending, .running: false
        case .completed, .failed, .stopped, .interrupted: true
        }
    }
}

/// Demande de lancement : un projet DEJA enregistre, une consigne, la preuve de consentement. Ni executable,
/// ni argument, ni environnement, ni reglage affaiblissant (ils vivent dans `HelperConfiguration`).
public struct AgentLaunchRequest: Sendable, Hashable, Codable {
    public let projectID: ProjectID
    public let prompt: AgentPrompt
    public let consent: ConsentProof
    public init(projectID: ProjectID, prompt: AgentPrompt, consent: ConsentProof) {
        self.projectID = projectID
        self.prompt = prompt
        self.consent = consent
    }
}

public struct AgentLaunchReceipt: Sendable, Hashable, Codable {
    public let runID: AgentRunID
    public let state: AgentRunState
    public init(runID: AgentRunID, state: AgentRunState) {
        self.runID = runID
        self.state = state
    }
}
