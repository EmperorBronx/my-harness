---
name: using-devicecheck-in-swift
description: Guides the use of the native DeviceCheck framework in Swift 6—App Attest (DCAppAttestService key generation, attestation, assertions bound to a server challenge) and DCDevice per-device tokens, App Attest environment entitlement, server-side verification and graceful fallback. Use when a feature must prove to the backend that requests come from a genuine app instance on genuine Apple hardware on iOS 17+.
---

# Utiliser DeviceCheck / App Attest en Swift 6

## Objectif principal
Fournir à `developer-swift` le côté client d'App Attest (et le jeton `DCDevice`), en Swift 6 strict. Principe central confirmé par Apple : **l'app ne peut pas se vérifier elle-même** (une app compromise falsifierait le résultat) ; toute décision de confiance se prend **côté serveur** à partir de l'attestation et des assertions. Complément : `security-mobile-audit`, `developer-nodejs-back-api`.

## Déclencheurs
- Protéger des actions sensibles (création de compte, promotion, anti-fraude) contre des clients modifiés/automatisés.
- Associer 2 bits d'état par appareil (`DCDevice`) pour détecter un abus (ex. essai déjà utilisé).

## Données d'entrée
- **Obligatoire :** actions à protéger et contrat serveur (challenge, vérification).
- **Optionnel :** environnement (développement/production), iOS minimal (défaut : 17).

## Disponibilité
- `import DeviceCheck` ; framework **iOS 11.0** ; `DCDevice` iOS 11.0 ; **`DCAppAttestService` iOS 14.0** (confirmés).
- **Entitlement :** `com.apple.developer.devicecheck.appattest-environment` (« App Attest Environment », iOS 14, confirmé) : `development` ou `production` (valeurs à vérifier) ; capacité *App Attest* dans Xcode.
- Aucune permission utilisateur ni clé `Info.plist`. Disponibilité variable selon l'appareil : tester `DCAppAttestService.shared.isSupported` (confirmé).

## Instructions de fonctionnement (flux confirmé)
1. **Disponibilité :** `DCAppAttestService.shared.isSupported` ; sinon, contourner proprement **et** adapter le serveur (qui ne doit plus exiger d'assertion).
2. **Clé :** `generateKey(completionHandler:)` → `keyId`. **Une clé par compte utilisateur et par appareil** ; ne pas partager entre utilisateurs. Persister `keyId` (on ne peut pas le retrouver) — par ex. Keychain (`developer-swift-lib-keychain`).
3. **Attestation :** obtenir un **challenge à usage unique du serveur**, calculer son hachage (`SHA256`, CryptoKit : `developer-swift-lib-cryptokit`), appeler `attestKey(_:clientDataHash:completionHandler:)`. Erreur `serverUnavailable` : réessayer plus tard avec la même clé ; autre erreur : jeter la clé et en créer une nouvelle. Envoyer l'objet d'attestation au serveur (Base64 si requête textuelle) ; le serveur le vérifie. Conserver `keyId`, pas l'attestation.
4. **Assertion :** pour chaque requête sensible, challenge serveur + hachage de la requête, `generateAssertion(_:clientDataHash:completionHandler:)` ; envoyer l'assertion avec la requête ; le serveur vérifie signature et compteur.
5. **`DCDevice` :** `generateToken(completionHandler:)` (iOS 11) fournit un jeton envoyé au serveur, qui interroge Apple pour lire/écrire 2 bits (page « Accessing and modifying per-device data »).
- **Swift 6 :** les API sont à fermetures : les convertir en `async` avec `withCheckedThrowingContinuation` (des formes `async` importées peuvent exister : à vérifier) et les placer dans un acteur `AttestationService` ; `Data` et `String` seuls traversent les isolations.
- **Accessibilité :** aucune UI propre ; en cas d'échec bloquant, message clair et alternative (support).
- **Confidentialité :** le service ne révèle pas d'identité utilisateur ; ne pas journaliser les objets d'attestation ; documenter l'usage anti-fraude dans la politique de confidentialité.

## Déroulé
1. Définir avec le serveur : challenge, format de l'assertion, politique en cas de non-support.
2. Activer la capacité et l'environnement ; générer et attester la clé à la première utilisation.
3. Signer les requêtes sensibles par assertion ; gérer rotation de clé.
4. Tester sur appareil (le simulateur ne prend pas en charge App Attest : à vérifier).

## Format de sortie
Code Swift 6 (acteur `AttestationService`) + schéma d'échange client/serveur + gestion des échecs.

## Règles de qualité
- **Le serveur décide** : le client ne prend aucune décision de confiance ; aucune règle de vérification côté client.
- Ne bloque pas la lecture de données en cache ; applique l'attestation aux actions sensibles seulement.
- **Aucun secret en dur** ; l'attestation n'est pas un secret mais la vérification et ses clés restent côté serveur.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Non supporté :** repli documenté, jamais un contournement silencieux côté client seul.
- **`serverUnavailable` :** réessayer avec la même clé. **Clé invalide :** régénérer et réattester.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import DeviceCheck
import CryptoKit

actor AttestationService {
    func attest(challenge: Data) async throws -> (keyId: String, attestation: Data) {
        let service = DCAppAttestService.shared
        guard service.isSupported else { throw CocoaError(.featureUnsupported) }
        let keyId: String = try await withCheckedThrowingContinuation { cont in
            service.generateKey { keyId, error in
                if let keyId { cont.resume(returning: keyId) }
                else { cont.resume(throwing: error ?? CocoaError(.coderInvalidValue)) }
            }
        }
        let hash = Data(SHA256.hash(data: challenge))
        let attestation: Data = try await withCheckedThrowingContinuation { cont in
            service.attestKey(keyId, clientDataHash: hash) { data, error in
                if let data { cont.resume(returning: data) }
                else { cont.resume(throwing: error ?? CocoaError(.coderInvalidValue)) }
            }
        }
        return (keyId, attestation)
    }
}
```
Sendabilité de `DCAppAttestService.shared` et de la capture : à valider à la compilation (Swift 6).

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/devicecheck (+ `/dcappattestservice`, `/dcappattestservice/issupported`, `/dcappattestservice/generatekey(completionhandler:)`, `/dcappattestservice/attestkey(_:clientdatahash:completionhandler:)`, `/dcappattestservice/generateassertion(_:clientdatahash:completionhandler:)`, `/dcdevice`, `/dcdevice/generatetoken(completionhandler:)`)
- https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity (lu) ; pages `/preparing-to-use-the-app-attest-service`, `/validating-apps-that-connect-to-your-server`, `/accessing-and-modifying-per-device-data` (non lues)
- https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.devicecheck.appattest-environment
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
