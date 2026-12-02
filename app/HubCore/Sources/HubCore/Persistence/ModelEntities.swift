import Foundation
import SwiftData

/// Reglage local d'un modele (fournisseur + identifiant normalise). Existe pour :
/// - tout modele ajoute a la main (`isManual`) ;
/// - tout modele masque, renomme ou rejete par le fournisseur au dernier envoi (modele recupere ou manuel).
/// Aucun secret : un identifiant de modele n'est pas une cle. Public pour `@Query` ; ecritures par `ModelConfigStore` seulement.
@Model
public final class ModelEntryEntity {
    /// `fournisseur|identifiant en minuscules` : unicite insensible a la casse.
    @Attribute(.unique) public var key: String
    public var providerID: String
    /// Identifiant tel que saisi (casse conservee), sans espaces de bordure.
    public var modelID: String
    public var displayName: String?
    public var isManual: Bool
    public var isHidden: Bool
    public var isRejected: Bool
    public var addedAt: Date

    public init(providerID: String, modelID: String, displayName: String?, isManual: Bool, isHidden: Bool = false, isRejected: Bool = false, addedAt: Date = .now) {
        self.key = Self.makeKey(providerID: providerID, modelID: modelID)
        self.providerID = providerID
        self.modelID = modelID
        self.displayName = displayName
        self.isManual = isManual
        self.isHidden = isHidden
        self.isRejected = isRejected
        self.addedAt = addedAt
    }

    static func makeKey(providerID: String, modelID: String) -> String { providerID + "|" + modelID.lowercased() }
}

/// Derniere liste de modeles recuperee aupres d'un fournisseur (JSON), avec sa date : affichee quand l'actualisation echoue.
@Model
public final class ProviderListCacheEntity {
    @Attribute(.unique) public var providerID: String
    public var fetchedAt: Date
    public var payload: Data

    public init(providerID: String, fetchedAt: Date, payload: Data) {
        self.providerID = providerID
        self.fetchedAt = fetchedAt
        self.payload = payload
    }
}
