---
name: using-cryptokit-in-swift
description: Guides the use of the native CryptoKit framework in Swift 6—SHA-2 hashing, HMAC, SymmetricKey, AES-GCM and ChaChaPoly authenticated encryption, P256/Curve25519 signatures and key agreement, HKDF, Secure Enclave keys, Keychain storage of keys and export-compliance notes. Use when a feature hashes, signs, encrypts or authenticates data locally on iOS 17+.
---

# Utiliser CryptoKit en Swift 6

## Objectif principal
Fournir à `developer-swift` les API CryptoKit confirmées pour hacher, authentifier, chiffrer et signer, en Swift 6 strict, avec les règles de prudence cryptographique. Le client ne **décide** d'aucune autorisation : la cryptographie protège des données locales ou prouve une identité au serveur, qui reste maître des droits.

## Déclencheurs
- Empreinte (SHA-256), code d'authentification (HMAC), vérification d'intégrité.
- Chiffrement local de données (AES-GCM, ChaChaPoly), dérivation de clés (HKDF).
- Signature/échange de clés (P256, Curve25519), clé dans la Secure Enclave.
- Génération de nonce aléatoire (ex. Sign in with Apple).

## Données d'entrée
- **Obligatoire :** objectif (intégrité, confidentialité, signature) et donnée concernée.
- **Optionnel :** iOS minimal (défaut : 17), interopérabilité avec le serveur (format, algorithme imposé).

## Disponibilité
- `import CryptoKit` ; iOS 13.0 pour `SHA256/384/512`, `HMAC`, `SymmetricKey`, `AES.GCM`, `ChaChaPoly`, `P256`, `Curve25519`, `SecureEnclave`, `Insecure` ; `HKDF` : **iOS 14.0**.
- **Post-quantique :** `MLKEM768`, `XWingMLKEM768X25519`, `MLDSA65` : **iOS 26.0** (confirmé) ; non utilisables si le minimum est 17 sans `#available`. Ne pas les adopter sans besoin serveur explicite.
- Aucune permission ni capacité Xcode. Conformité export : la doc propose « Complying with Encryption Export Regulations » (page non lue) ; clé `ITSAppUsesNonExemptEncryption` : **à vérifier** avec `developer-swift-delivery`.

## Instructions de fonctionnement
- **Hachage :** `SHA256.hash(data:)` retourne un `Digest` ; conformité `HashFunction`. `Insecure` (MD5, SHA-1) : uniquement pour la compatibilité avec un service existant, jamais pour du neuf (confirmé).
- **HMAC :** `HMAC<SHA256>.authenticationCode(for:using:)` ; vérifier avec `HMAC<SHA256>.isValidAuthenticationCode(_:authenticating:using:)` (comparaison dédiée, ne pas comparer à la main). Un HMAC authentifie mais ne chiffre pas (confirmé).
- **Clé symétrique :** `SymmetricKey(size: .bits256)` (génération aléatoire, `SymmetricKeySize`). Ne jamais coder une clé en dur ni la dériver d'un mot de passe sans KDF adapté ; `HKDF<SHA256>.deriveKey(inputKeyMaterial:salt:info:outputByteCount:)` dérive des clés à partir d'un secret **déjà fort** (RFC 5869).
- **Chiffrement authentifié :** `AES.GCM.seal(_:using:nonce:) throws -> AES.GCM.SealedBox` (nonce optionnel : généré si `nil`), `AES.GCM.open(_:using:)` déchiffre et **vérifie l'authenticité** ; `SealedBox.combined` (nonce + texte chiffré + tag) pour le stockage. `ChaChaPoly` : même schéma. **Ne jamais réutiliser un nonce** avec une clé (confirmé) : laisser CryptoKit le générer.
- **Signature :** `P256.Signing.PrivateKey()` → `signature(for:)` ; `P256.Signing.PublicKey.isValidSignature(_:for:)` (signature exacte : à vérifier). `Curve25519` pour Ed25519/X25519.
- **Secure Enclave :** `SecureEnclave.isAvailable` ; `SecureEnclave.P256.Signing.PrivateKey(compactRepresentable:accessControl:authenticationContext:)`, `dataRepresentation` (blob opaque à stocker, la clé ne quitte pas la puce), `publicKey`, `signature(for:)`. Clé non exportable et non migrable vers un autre appareil.
- **Stockage des clés :** ne pas les écrire sur disque en clair ; le Keychain via conversions décrites dans l'exemple Apple « Storing CryptoKit Keys in the Keychain » (clés NIST : représentation X9.63, `SecKey`). Utiliser `developer-swift-params` pour la frontière des secrets.
- **Swift 6 :** les clés et digests sont des valeurs ; leur conformité `Sendable` n'est pas confirmée ici (à vérifier) : les envelopper dans un acteur `KeyStore` ou ne transférer que des `Data`. Opérations rapides : sinon les exécuter hors `@MainActor` (`Task.detached` ou acteur).
- **Accessibilité :** sans objet direct ; un échec cryptographique doit produire un message localisé compréhensible.
- **Confidentialité :** ne pas journaliser clés, nonces, texte clair, empreintes de données personnelles.

## Déroulé
1. Identifier le besoin (intégrité, confidentialité, signature) et l'algorithme imposé par le serveur.
2. Choisir l'API la plus haut niveau (`AES.GCM`, pas de primitive maison).
3. Placer les clés dans le Keychain / Secure Enclave ; jamais en dur.
4. Gérer les erreurs (`CryptoKitError`) ; tester avec vecteurs connus et aller-retour seal/open.

## Format de sortie
Code Swift 6 + schéma des clés (origine, stockage, rotation) + points à valider (export, interopérabilité).

## Règles de qualité
- **Pas de cryptographie maison, pas de secret en clair** (clé, sel, jeton) dans code, logs, `UserDefaults` ou dépôt.
- **Décision d'autorisation côté serveur :** une signature ou un HMAC local ne prouve rien au serveur sans vérification serveur ; le client n'implémente pas de règles d'accès.
- Données chiffrées localement = cache d'une donnée distante : afficher le cache déchiffré d'abord, serveur = source de vérité ; prévoir la perte de clé (réinitialiser le cache).
- Textes d'erreur dans `Localizable.xcstrings`. Swift 6 strict. Pas de bibliothèque cryptographique tierce.

## Gestion des exceptions
- **Authentification échouée à `open` :** donnée altérée ou mauvaise clé : rejeter, ne rien afficher partiellement.
- **Secure Enclave indisponible (simulateur, appareils anciens) :** `SecureEnclave.isAvailable == false` : repli Keychain, ne pas échouer silencieusement ; comportement du simulateur à vérifier.
- **Clé perdue (réinstallation, nouvel appareil) :** prévoir ré-synchronisation depuis le serveur.
- **Dépréciations :** aucune confirmée ; `Insecure.*` à éviter ; API PQ (iOS 26) derrière `#available`.

## Exemples pratiques (non compilés)
```swift
import CryptoKit
import Foundation

func fingerprint(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

func encrypt(_ plaintext: Data, key: SymmetricKey) throws -> Data {
    let box = try AES.GCM.seal(plaintext, using: key)   // nonce généré
    guard let combined = box.combined else { throw CocoaError(.coderInvalidValue) }
    return combined
}

func decrypt(_ combined: Data, key: SymmetricKey) throws -> Data {
    let box = try AES.GCM.SealedBox(combined: combined)
    return try AES.GCM.open(box, using: key)             // vérifie le tag
}
```
`SealedBox.combined` optionnel et signature exacte de `init(combined:)` : à vérifier à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/cryptokit (+ `/sha256`, `/hmac`, `/symmetrickey`, `/aes/gcm`, `/aes/gcm/seal(_:using:nonce:)`, `/aes/gcm/open(_:using:)`, `/aes/gcm/nonce`, `/chachapoly`, `/p256`, `/curve25519`, `/hkdf`, `/insecure`, `/secureenclave`, `/mlkem768`, `/mldsa65`)
- https://developer.apple.com/documentation/cryptokit/storing-cryptokit-keys-in-the-keychain
- Non lus : export regulations, WWDC, `CryptoKitError`. Référence : iOS 17 cible, doc avec API iOS 26 ; Xcode non vérifié.
