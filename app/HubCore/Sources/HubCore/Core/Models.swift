import Foundation

/// Identifiant stable d'un fournisseur d'IA (ex. « anthropic », « gemini »).
public struct ProviderID: RawRepresentable, Hashable, Sendable, Codable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
    public var description: String { rawValue }
}

/// Description d'un fournisseur (noms de marque : non localises).
public struct ProviderDescriptor: Sendable, Hashable, Identifiable {
    public let id: ProviderID
    public let displayName: String
    /// Page ou obtenir une cle (nil si inconnue).
    public let keyHelpURL: URL?
    /// Prefixe attendu des cles (sert uniquement a un avertissement de forme, jamais a bloquer).
    public let keyPrefix: String?
    /// Libelle (localise) du lien vers la page officielle de gestion des cles, ex. « Créer une clé dans la Console Anthropic ».
    public let keyHelpTitle: String?
    /// Aide (localisee) sur la facturation de l'API, distincte d'un eventuel abonnement grand public.
    public let billingNote: String?
    public init(
        id: ProviderID, displayName: String, keyHelpURL: URL? = nil, keyPrefix: String? = nil,
        keyHelpTitle: String? = nil, billingNote: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.keyHelpURL = keyHelpURL
        self.keyPrefix = keyPrefix
        self.keyHelpTitle = keyHelpTitle
        self.billingNote = billingNote
    }

    /// Faux si la cle ne ressemble pas au format attendu (avertissement non bloquant).
    public func keyFormatLooksPlausible(_ raw: String) -> Bool {
        guard let keyPrefix else { return true }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.hasPrefix(keyPrefix)
    }
}

/// Modele propose par un fournisseur.
public struct ModelInfo: Sendable, Hashable, Identifiable {
    public let id: String
    public let displayName: String
    public let providerID: ProviderID
    /// Vrai si le modele a ete ajoute a la main et n'est pas (encore) publie par le fournisseur.
    public let isManual: Bool
    public init(id: String, displayName: String, providerID: ProviderID, isManual: Bool = false) {
        self.id = id
        self.displayName = displayName
        self.providerID = providerID
        self.isManual = isManual
    }
}

public enum ChatRole: String, Sendable, Codable, Hashable {
    case system
    case user
    case assistant
}

public struct ChatMessage: Sendable, Hashable {
    public let role: ChatRole
    public let text: String
    public init(role: ChatRole, text: String) {
        self.role = role
        self.text = text
    }
}

/// Requete de conversation, independante du fournisseur.
public struct ChatRequest: Sendable, Hashable {
    public let model: String
    public let messages: [ChatMessage]
    public let systemPrompt: String?
    public let maxOutputTokens: Int?

    public init(model: String, messages: [ChatMessage], systemPrompt: String? = nil, maxOutputTokens: Int? = nil) {
        self.model = model
        self.messages = messages
        self.systemPrompt = systemPrompt
        self.maxOutputTokens = maxOutputTokens
    }
}

/// Informations de fin de generation.
public struct FinishInfo: Sendable, Hashable {
    public let stopReason: String?
    public let outputTokens: Int?
    public init(stopReason: String? = nil, outputTokens: Int? = nil) {
        self.stopReason = stopReason
        self.outputTokens = outputTokens
    }
}

/// Evenement d'un flux de reponse.
public enum ChatStreamEvent: Sendable, Hashable {
    case delta(String)
    case finished(FinishInfo)
}
