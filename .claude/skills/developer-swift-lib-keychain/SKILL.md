---
name: using-keychain-in-swift
description: Guides the use of the native Security framework Keychain services in Swift 6—SecItemAdd, SecItemCopyMatching, SecItemUpdate, SecItemDelete, kSecClass items, accessibility classes (ThisDeviceOnly), access control, access groups, iCloud Keychain sync, error codes and a Sendable keychain wrapper. Use when a feature stores tokens, passwords or small secrets on iOS 17+.
---

# Utiliser le Keychain (Security) en Swift 6

## Objectif principal
Fournir à `developer-swift` le stockage sûr de petits secrets (jetons d'accès/rafraîchissement, mots de passe, clés) via les Keychain services, en Swift 6 strict. Le Keychain ne remplace ni `UserDefaults` pour les préférences ni la base locale pour les données ; le serveur reste maître de l'authentification et des droits.

## Déclencheurs
- Stockage d'un jeton d'authentification ou d'un mot de passe, d'une clé de chiffrement ; partage entre app et extension (access group).
- Lecture protégée par biométrie (`SecAccessControl`), suppression à la déconnexion.
- Audit des secrets : voir `security-mobile-audit` et `developer-swift-params` (frontière des secrets).

## Données d'entrée
- **Obligatoire :** nature du secret, durée de vie, appareils concernés (cet appareil seulement ou synchronisé).
- **Optionnel :** partage entre cibles, protection biométrique, iOS minimal (défaut : 17).

## Disponibilité
- `import Security` ; API C (`SecItem*`) disponibles depuis **iOS 2.0** ; `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` iOS 4.0, `kSecAttrSynchronizable` iOS 7.0, `kSecAttrAccessGroup` iOS 3.0, `SecAccessControlCreateWithFlags` iOS 8.0, `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly` iOS 8.0 (confirmé).
- **Aucune permission Info.plist.** Capacité *Keychain Sharing* (entitlement `keychain-access-groups`, confirmé) seulement pour partager entre apps/extensions ; Face ID dans `SecAccessControl` : `NSFaceIDUsageDescription` (clé confirmée).
- Pas de wrapper Swift natif : l'API est en C avec `CFDictionary` ; ne pas ajouter de bibliothèque tierce (décision utilisateur).

## Instructions de fonctionnement
- **Classe d'item :** `kSecClass` = `kSecClassGenericPassword` (secrets applicatifs), `kSecClassInternetPassword`, `kSecClassKey`, `kSecClassCertificate`, `kSecClassIdentity` (noms de classes : à vérifier dans « Item attribute keys and values »). Identifier un item par `kSecAttrService` + `kSecAttrAccount` (+ `kSecAttrAccessGroup`).
- **Ajouter :** `SecItemAdd(_:_:)` avec `kSecValueData` ; `errSecDuplicateItem` si l'item existe (confirmé) → faire `SecItemUpdate`.
- **Lire :** `SecItemCopyMatching(_:_:)` avec `kSecReturnData: true`, `kSecMatchLimit: kSecMatchLimitOne` ; `errSecItemNotFound` = absent (confirmé), pas une erreur fatale.
- **Mettre à jour :** `SecItemUpdate(_:_:)` (requête, attributs à modifier). **Supprimer :** `SecItemDelete(_:)` (déconnexion, révocation).
- **Accessibilité :** choisir `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` par défaut (jamais migré vers une sauvegarde/un autre appareil) ; `…AfterFirstUnlock…` si l'accès en arrière-plan est requis (BackgroundTasks, notifications) ; `…WhenPasscodeSetThisDeviceOnly` (confirmé) exige un code de l'appareil.
- **Protection biométrique :** `SecAccessControlCreateWithFlags(_:_:_:_:)` (confirmé) + `LAContext` (skill `developer-swift-lib-localauthentication`) ; l'accès déclenche l'invite d'authentification.
- **Synchronisation iCloud :** `kSecAttrSynchronizable: true` (confirmé) incompatible avec `ThisDeviceOnly` ; à réserver aux secrets qui doivent suivre l'utilisateur.
- **Clés cryptographiques :** voir `developer-swift-lib-cryptokit` ; page Apple « Storing Keys in the Keychain » (existe).
- **Swift 6 :** les dictionnaires `CFDictionary`/`[String: Any]` ne sont pas `Sendable` : les construire localement dans la fonction. Exposer un **`struct KeychainStore: Sendable`** (ne contenant que `service`/`accessGroup` en `String`) ou un acteur ; fonctions synchrones et rapides, mais `SecItemCopyMatching` avec contrôle d'accès peut bloquer sur l'invite : l'appeler hors `@MainActor` (`async`).
- **Accessibilité :** sans UI propre ; messages d'échec d'authentification clairs et localisés.
- **Confidentialité :** ne jamais journaliser valeurs ni jetons ; supprimer les items à la déconnexion ; le Keychain **persiste après désinstallation** (comportement connu, à vérifier pour iOS 26) : prévoir un marqueur de première exécution.

## Déroulé
1. Choisir classe d'item, accessibilité et groupe d'accès.
2. Écrire un wrapper `add/read/update/delete` unique, converti en erreur Swift typée (`OSStatus` → `KeychainError`).
3. Utiliser « upsert » (ajout puis mise à jour sur `errSecDuplicateItem`).
4. Tester sur appareil (le simulateur diffère pour le partage et la biométrie), purger à la déconnexion.

## Format de sortie
Wrapper Swift 6 + tableau des items (service, compte, accessibilité, groupe) + erreurs gérées.

## Règles de qualité
- **Aucun secret en dur** (clé API, sel, jeton) dans le code, `Info.plist`, `UserDefaults` ou dépôt ; le Keychain contient des secrets reçus du serveur ou générés sur l'appareil.
- Autorisation et expiration des jetons décidées par le serveur ; le client ne fait que stocker et présenter.
- Jeton absent ou expiré : afficher le cache local non sensible d'abord, puis réauthentifier ; textes dans `Localizable.xcstrings`.
- Swift 6 strict, aucune API inventée, aucune dépendance tierce.

## Gestion des exceptions
- **`errSecItemNotFound` :** absence normale. **`errSecDuplicateItem` :** passer à la mise à jour. **`errSecInteractionNotAllowed` / appareil verrouillé :** réessayer plus tard (code non lu : à vérifier).
- **Biométrie annulée ou modifiée :** l'item peut devenir inaccessible (`.biometryCurrentSet`) : redemander une connexion.
- **Partage d'extension :** mêmes `kSecAttrAccessGroup` et entitlement des deux côtés.
- **Dépréciations :** aucune confirmée pour `SecItem*`.

## Exemples pratiques (non compilés)
```swift
import Security
import Foundation

struct KeychainStore: Sendable {
    let service: String

    enum KeychainError: Error { case status(OSStatus) }

    func save(_ data: Data, account: String) throws {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        let attributes: [String: Any] = [kSecValueData as String: data,
                                         kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status = SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
        guard status == errSecSuccess else { throw KeychainError.status(status) }
    }

    func read(account: String) throws -> Data? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.status(status) }
        return item as? Data
    }
}
```

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/security (+ `/secitemadd(_:_:)`, `/secitemcopymatching(_:_:)`, `/secitemupdate(_:_:)`, `/secitemdelete(_:)`, `/ksecclass`, `/ksecattraccessiblewhenunlockedthisdeviceonly`, `/ksecattrsynchronizable`, `/ksecattraccessgroup`, `/secaccesscontrolcreatewithflags(_:_:_:_:)`, `/errsecitemnotfound`, `/errsecduplicateitem`)
- Pages existantes non lues en détail : `/keychain-services`, `/item-attribute-keys-and-values`, `/adding-a-password-to-the-keychain`, `/searching-for-keychain-items`, `/sharing-access-to-keychain-items-among-a-collection-of-apps`
- https://developer.apple.com/documentation/bundleresources/entitlements/keychain-access-groups
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
