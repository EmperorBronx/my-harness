import Foundation

public enum CloneState: Sendable, Hashable {
    case idle
    case preparing
    case running(CloneProgress)
    case cancelling
    case completed(ClonedRepository)
    case failed(CloneFailureKind)       // jamais `.cancelled` : normalise en `cancelled(cleaned:)`
    case cancelled(cleaned: Bool)
    case interrupted

    public var isTerminal: Bool {
        switch self {
        case .completed, .failed, .cancelled, .interrupted: true
        case .idle, .preparing, .running, .cancelling: false
        }
    }

    public var isActive: Bool {
        switch self {
        case .preparing, .running, .cancelling: true
        case .idle, .completed, .failed, .cancelled, .interrupted: false
        }
    }
}

public enum CloneInput: Sendable, Hashable {
    case begin
    case started
    case progress(CloneProgress)
    case cancelRequested
    case outcome(CloneOutcome)
    /// Confirmation (ou non) du nettoyage d'un echec, recue AVANT l'issue. Sans effet sur l'etat.
    case cleanup(CloneCleanup)
    case connectionLost
}

public enum CloneRejection: Sendable, Hashable {
    /// Un clonage est deja actif.
    case busy
    /// L'etat est terminal : `reset()` explicite avant un nouveau clonage.
    case notIdle
}

public enum CloneTransition: Sendable, Hashable {
    case changed(CloneState)
    case unchanged
    case rejected(CloneRejection)
}

/// Machine a etats pure du clonage. Une seule transition vers un etat terminal par cycle : un etat terminal
/// absorbe toute entree (sauf `reset()`), donc une annulation tardive donne terminee OU annulee, jamais les deux.
public struct CloneStateMachine: Sendable {
    public private(set) var state: CloneState = .idle
    /// Nombre de transitions vers un etat terminal depuis le dernier `reset()` (0 ou 1 par construction).
    public private(set) var terminalTransitions = 0
    /// Derniere confirmation de nettoyage recue pour ce cycle (`nil` : le helper n'en a pas emis). Remise a zero par `reset()`.
    public private(set) var failureCleanup: CloneCleanup?

    public init() {}

    public mutating func reset() {
        state = .idle
        terminalTransitions = 0
        failureCleanup = nil
    }

    @discardableResult
    public mutating func apply(_ input: CloneInput) -> CloneTransition {
        switch state {
        case .completed, .failed, .cancelled, .interrupted:
            return input == .begin ? .rejected(.notIdle) : .unchanged
        case .idle:
            guard input == .begin else { return .unchanged }
            return move(to: .preparing)
        case .preparing, .running, .cancelling:
            return applyActive(input)
        }
    }

    private mutating func applyActive(_ input: CloneInput) -> CloneTransition {
        switch input {
        case .begin:
            return .rejected(.busy)
        case .started:
            guard case .preparing = state else { return .unchanged }
            return move(to: .running(.connecting))
        case .progress(let p):
            switch state {
            case .preparing:
                return move(to: .running(p))
            case .running(let current):
                guard p.stage.rank >= current.stage.rank else { return .unchanged }
                if p.stage == current.stage, let new = p.percent, let old = current.percent, new < old { return .unchanged }
                return p == current ? .unchanged : move(to: .running(p))
            default:
                return .unchanged   // `cancelling` : la progression tardive est ignoree
            }
        case .cancelRequested:
            if case .cancelling = state { return .unchanged }
            return move(to: .cancelling)
        case .outcome(let outcome):
            switch outcome {
            case .completed(let repo): return move(to: .completed(repo))
            case .failed(.cancelled(let cleaned)): return move(to: .cancelled(cleaned: cleaned))
            case .failed(let kind): return move(to: .failed(kind))
            case .interrupted: return move(to: .interrupted)
            }
        case .cleanup(let cleanup):
            failureCleanup = cleanup
            return .unchanged
        case .connectionLost:
            return move(to: .interrupted)
        }
    }

    private mutating func move(to new: CloneState) -> CloneTransition {
        state = new
        if new.isTerminal { terminalTransitions += 1 }
        return .changed(new)
    }

    /// Consomme un flux d'evenements du helper. Flux termine sans issue = helper mort : `interrupted`.
    public mutating func consume(_ events: AsyncStream<CloneEvent>) async {
        for await event in events {
            switch event {
            case .progress(let p): apply(.progress(p))
            case .cleanup(let c): apply(.cleanup(c))
            case .finished(let o): apply(.outcome(o))
            }
            if state.isTerminal { return }
        }
        if state.isActive { apply(.connectionLost) }
    }
}
