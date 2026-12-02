---
name: using-localauthentication-in-swift
description: Guides the use of the native LocalAuthentication framework in Swift 6 and SwiftUI—LAContext, LAPolicy (biometrics or passcode), canEvaluatePolicy, evaluatePolicy async, LAError handling, NSFaceIDUsageDescription, and biometric-protected Keychain items. Use when a feature gates a screen or action behind Face ID, Touch ID or the device passcode on iOS 17+.
---

# Utiliser LocalAuthentication en Swift 6

## Objectif principal
Fournir à `developer-swift` les API LocalAuthentication confirmées pour demander une confirmation biométrique ou par code de l'appareil, en Swift 6 strict. La biométrie locale est un **confort de déverrouillage**, pas une autorisation : la **décision d'accès aux données reste côté serveur**.

## Déclencheurs
- Verrouillage d'écran ou d'action sensible par Face ID/Touch ID/code.
- Test de disponibilité biométrique, texte du bouton, gestion des échecs.
- Élément du Keychain protégé par authentification utilisateur.

## Données d'entrée
- **Obligatoire :** action à protéger.
- **Optionnel :** iOS minimal (défaut : 17), repli par code autorisé ou non, durée de réutilisation.

## Disponibilité
- `import LocalAuthentication` ; framework iOS 8.0. `LAContext` iOS 8.0 ; `LAPolicy.deviceOwnerAuthenticationWithBiometrics` iOS 8.0 ; `.deviceOwnerAuthentication` iOS 9.0 ; `biometryType` iOS 11.0 ; `localizedReason` iOS 11.0 ; `localizedCancelTitle` iOS 10.0 ; `domainState` iOS 18.0.
- **Info.plist :** Face ID exige un texte d'usage ; la doc Apple renvoie à une clé référencée par un ancien identifiant (`TP40009251-SW75`) qui correspond à `NSFaceIDUsageDescription` (nom de la clé : à vérifier dans Xcode, « Privacy - Face ID Usage Description »). Sans elle le système interdit Face ID (confirmé). Touch ID n'exige pas de description (confirmé). Texte à localiser (`InfoPlist.xcstrings`).
- Aucune capacité Xcode.

## Instructions de fonctionnement
- **Disponibilité :** `var error: NSError?` puis `context.canEvaluatePolicy(_:error:) -> Bool` ; `biometryType` (`LABiometryType`) n'est renseigné qu'**après** cet appel ; adapter les libellés (ne pas citer Touch ID si Face ID).
- **Évaluation :** `try await context.evaluatePolicy(_ policy: LAPolicy, localizedReason: String) -> Bool` (confirmé, variante `async` de `evaluatePolicy(_:localizedReason:reply:)`). Raison : courte, localisée, décrit l'action, **sans nom d'app** (affiché par le système).
- **Politiques :** `.deviceOwnerAuthenticationWithBiometrics` (biométrie seule ; échoue si non disponible/non enrôlée/verrouillée) ; `.deviceOwnerAuthentication` (biométrie puis **code** de l'appareil ; échoue avec `passcodeNotSet` si aucun code).
- **Personnalisation :** `localizedCancelTitle`, `localizedFallbackTitle` (`userFallback` si l'utilisateur appuie dessus : fournir un mécanisme alternatif), `touchIDAuthenticationAllowableReuseDuration` (défaut 0), `interactionNotAllowed`, `invalidate()`.
- **Erreurs (`LAError.Code`, confirmés) :** `userCancel`, `systemCancel`, `appCancel`, `authenticationFailed`, `biometryNotAvailable`, `biometryNotEnrolled`, `biometryLockout`, `passcodeNotSet`, `userFallback`, `notInteractive`, `invalidContext`, `biometryDisconnected`, `biometryNotPaired`, `watchNotAvailable`. Ne pas supposer qu'un succès précédent garantit le suivant (doc).
- **Keychain :** `SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .userPresence, nil)` impose l'authentification à la lecture ; le Keychain utilise un `LAContext` (confirmé dans l'exemple Apple). Préférer cette protection à un simple booléen « déverrouillé » pour les secrets locaux.
- **Swift 6 :** `LAContext` n'est pas confirmé `Sendable` : l'utiliser depuis `@MainActor` (ou un acteur dédié) et créer un contexte par tentative ; la closure `reply` est `@Sendable`, préférer `async`. Exposer au reste de l'app un résultat `Sendable` (enum `AuthOutcome`).
- **Accessibilité :** ne pas dépendre de la biométrie seule (VoiceOver/Switch Control passent par le code) ; toujours proposer le repli ; messages d'erreur localisés et non techniques.
- **Confidentialité :** l'app n'accède jamais aux données biométriques (confirmé) ; ne pas journaliser le résultat avec des données personnelles.

## Déroulé
1. Définir ce qui est protégé et le repli (code, mot de passe serveur).
2. Ajouter `NSFaceIDUsageDescription` localisée.
3. Créer un `LAContext` par tentative ; `canEvaluate` puis `evaluate`.
4. Traduire `LAError` en états d'interface (annulé, indisponible, verrouillé).
5. Tester sur appareil (le simulateur propose Features > Face ID, à vérifier).

## Format de sortie
Code Swift 6 + clé `Info.plist` + tableau des erreurs gérées + points à valider sur appareil.

## Règles de qualité
- **Autorisation côté serveur :** un résultat `true` local ne remplace jamais l'authentification serveur ; il ne fait que déverrouiller l'accès local (session déjà valide ou secret Keychain). Aucune règle d'accès dupliquée côté client.
- Aucun secret en clair ; secret protégé par Keychain + contrôle d'accès, pas par un indicateur en mémoire ou `UserDefaults`.
- Les données distantes déjà en cache restent masquées derrière le verrou ; serveur = source de vérité.
- Textes (raison, boutons, erreurs) dans `Localizable.xcstrings`. Swift 6 strict.

## Gestion des exceptions
- **Verrouillage biométrique / non enrôlé / indisponible :** basculer vers `.deviceOwnerAuthentication` ou connexion serveur.
- **`passcodeNotSet` :** informer, ne pas contourner.
- **App en arrière-plan pendant l'évaluation :** `systemCancel`/`appCancel` : relancer à la demande de l'utilisateur.
- **Changement de biométrie :** `domainState` (iOS 18) ; usage précis : à vérifier ; `evaluatedPolicyDomainState` existe aussi (non lu).
- **Dépréciations :** codes `touchID*` remplacés par `biometry*` (confirmé par la liste ; statut officiel de dépréciation : à vérifier).

## Exemples pratiques (non compilés)
```swift
import LocalAuthentication

enum AuthOutcome: Sendable { case success, cancelled, unavailable, lockedOut, failed }

@MainActor
func unlock(reason: String) async -> AuthOutcome {
    let context = LAContext()
    var nsError: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &nsError) else { return .unavailable }
    do {
        let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        return ok ? .success : .failed
    } catch let error as LAError {
        switch error.code {
        case .userCancel, .appCancel, .systemCancel: return .cancelled
        case .biometryLockout: return .lockedOut
        case .biometryNotAvailable, .biometryNotEnrolled, .passcodeNotSet: return .unavailable
        default: return .failed
        }
    } catch { return .failed }
}
```
`reason` doit provenir de `Localizable.xcstrings`. Non compilé.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/localauthentication (+ `/lacontext`, `/lapolicy`, `/lacontext/evaluatepolicy(_:localizedreason:reply:)`, `/lacontext/canevaluatepolicy(_:error:)`, `/lacontext/biometrytype`, `/laerror-swift.struct/code`)
- https://developer.apple.com/documentation/localauthentication/logging-a-user-into-your-app-with-face-id-or-touch-id ; `/accessing-keychain-items-with-face-id-or-touch-id`
- Non consultés : `LARight`/`LAPersistedRight` (iOS récent), WWDC. Référence : iOS 17 cible, doc avec API récentes ; Xcode non vérifié.
