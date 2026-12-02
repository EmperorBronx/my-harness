---
name: using-authenticationservices-in-swift
description: Guides the use of the native AuthenticationServices framework in Swift 6 and SwiftUI—Sign in with Apple (SignInWithAppleButton, ASAuthorizationAppleIDProvider, credential state), passkeys (ASAuthorizationPlatformPublicKeyCredentialProvider, associated domains) and ASWebAuthenticationSession / SwiftUI WebAuthenticationSession for OAuth-style web sign-in. Use when a feature signs users in with Apple, passkeys or a third-party web login on iOS 17+.
---

# Utiliser AuthenticationServices en Swift 6

## Objectif principal
Fournir à `developer-swift` les API AuthenticationServices confirmées par la documentation Apple pour la connexion (Sign in with Apple, passkeys, session web), en Swift 6 strict. Le client **obtient des preuves** (jeton d'identité, code, assertion) ; la **vérification et la décision d'autorisation restent côté serveur**.

## Déclencheurs
- Bouton « Se connecter avec Apple », vérification de l'état d'un compte Apple, déconnexion après révocation.
- Création / connexion par passkey (clé d'accès iCloud Keychain).
- Connexion via un fournisseur web (OAuth/OIDC) dans une feuille système.

## Données d'entrée
- **Obligatoire :** méthode de connexion visée (Apple, passkey, web).
- **Optionnel :** iOS minimal (défaut : 17), identifiant de partie de confiance (domaine), schéma ou URL de rappel, portées demandées.

## Disponibilité
- `import AuthenticationServices` ; framework iOS 12.0. Tous les types ci-dessous sont dans iOS 17 :
  - `ASAuthorizationAppleIDProvider`, `ASAuthorizationController`, `ASAuthorizationAppleIDCredential` : iOS 13.0. `SignInWithAppleButton` (SwiftUI) : iOS 14.0.
  - Passkeys : `ASAuthorizationPlatformPublicKeyCredentialProvider` et requêtes d'enregistrement/assertion : iOS 15.0 ; l'exemple Apple « connexion avec passkeys » cible iOS 16.0.
  - `ASWebAuthenticationSession` : iOS 12.0 ; `prefersEphemeralWebBrowserSession` : iOS 13.0 ; `ASWebAuthenticationSession.Callback` (`customScheme(_:)`, `https(host:path:)`) : **iOS 17.4** (donc protéger par `#available` si le minimum est 17.0) ; SwiftUI `@Environment(\.webAuthenticationSession)` : iOS 16.4.
- **Capacités Xcode :** *Sign in with Apple* (nom exact de la capacité : à vérifier dans Xcode) ; *Associated Domains* avec `webcredentials:<domaine>` pour les passkeys, plus un fichier `apple-app-site-association` sur le domaine contenant l'App ID pour le service `webcredentials` (confirmé). Sans domaine associé, la requête retourne une erreur (confirmé).
- `Info.plist` : aucune clé de permission confirmée pour ces flux. Schéma d'URL personnalisé : seulement si la session web utilise `customScheme` (déclaration à vérifier).

## Instructions de fonctionnement
- **Sign in with Apple (SwiftUI) :** `SignInWithAppleButton(_ label: = .signIn, onRequest: (ASAuthorizationAppleIDRequest) -> Void, onCompletion: (Result<ASAuthorization, any Error>) -> Void)` (`@MainActor`, confirmé). Dans `onRequest`, définir `request.requestedScopes` (`[ASAuthorization.Scope]?`) et `request.nonce` (`String?`, à vérifier côté serveur contre le jeton d'identité). Générer le nonce avec un aléa de CryptoKit (voir `developer-swift-lib-cryptokit`) et ne transmettre au serveur que le nonce attendu.
- **Credential :** `ASAuthorizationAppleIDCredential` expose `user`, `identityToken` (JWT), `authorizationCode`, `fullName`, `email`, `realUserStatus`. Nom et e-mail ne sont fournis qu'à la première autorisation (comportement courant, à vérifier dans la doc). Envoyer `identityToken` / `authorizationCode` au serveur, qui les valide et ouvre la session.
- **État du compte :** `ASAuthorizationAppleIDProvider().credentialState(forUserID:) async throws -> CredentialState` (`authorized`, `notFound`, `revoked`, `transferred`) ; notification `credentialRevokedNotification` : déconnecter l'utilisateur à la révocation.
- **Controller (UIKit/hybride) :** `ASAuthorizationController(authorizationRequests:)`, `delegate`, `presentationContextProvider`, `performRequests()`, `performAutoFillAssistedRequests()`. Pour l'AutoFill, définir le type de contenu `username` / `password` des champs.
- **Passkeys :** `ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier:)` ; `createCredentialRegistrationRequest(challenge:name:userID:)` et `createCredentialAssertionRequest(challenge:)` ; le **challenge vient du serveur**, le résultat arrive dans `authorizationController(controller:didCompleteWithAuthorization:)` (types `ASAuthorizationPlatformPublicKeyCredentialRegistration` / `...Assertion`). Le serveur vérifie attestation/assertion. Une assertion sans credential local retourne une erreur : proposer l'inscription.
- **Session web :** `ASWebAuthenticationSession(url:callback:completionHandler:)` (iOS 17.4 pour `callback:`) ; ancien `init(url:callbackURLScheme:completionHandler:)` marqué déprécié. `presentationContextProvider` (`ASWebAuthenticationPresentationContextProviding`), `start()`, `cancel()`, `prefersEphemeralWebBrowserSession = true` avant `start()` pour ne pas partager les cookies. En SwiftUI : `try await webAuthenticationSession.authenticate(using:callbackURLScheme:)` (confirmé dans la doc SwiftUI, iOS 16.4). Utiliser PKCE/`state` côté flux OAuth (à vérifier avec le fournisseur) ; ne jamais embarquer de secret client dans l'app.
- **Swift 6 :** `SignInWithAppleButton` est `@MainActor` ; les closures `getCredentialState`/`completion` sont `@Sendable` : préférer les variantes `async`. `ASAuthorization`, `ASAuthorizationController`, `ASWebAuthenticationSession` ne sont pas confirmés `Sendable` : les garder sur `@MainActor` et ne transférer que des structs `Sendable` (identifiant, `Data` du jeton) vers un acteur de session. Délégués : classe `@MainActor`.
- **Accessibilité :** utiliser le bouton système (libellé VoiceOver fourni) ; taille/style conformes aux HIG (boutons Sign in with Apple : à vérifier) ; alternative non biométrique/accessible pour chaque méthode ; messages d'erreur localisés.
- **Confidentialité :** demander seulement les portées nécessaires ; ne pas journaliser jetons, codes ni e-mail ; stocker la session (jeton serveur) dans le Keychain, jamais dans `UserDefaults`.

## Déroulé
1. Choisir la méthode (Apple, passkey, web) et confirmer iOS minimal (17.4 requis pour `Callback`).
2. Configurer capacités (Sign in with Apple, Associated Domains) et fichier AASA ; textes dans `Localizable.xcstrings`.
3. Implémenter la demande, envoyer les preuves au serveur, attendre sa réponse (session, rôles).
4. Gérer annulation, révocation, absence de credential, réseau absent.
5. Tester sur appareil réel (simulateur : passkeys et Sign in with Apple dépendent d'un compte iCloud, à vérifier).

## Format de sortie
Code SwiftUI/Swift 6, liste des capacités/clés à ajouter, contrat attendu côté serveur (champs envoyés), points à valider dans Xcode.

## Règles de qualité
- **Autorisation côté serveur :** le client ne décide jamais d'un accès, d'un rôle ni d'une expiration ; il relaie les preuves et affiche l'état renvoyé.
- Aucun secret en clair (clé privée, secret client, jeton) dans le code, les logs ou `UserDefaults` ; jeton de session dans le Keychain.
- Après connexion, charger d'abord le cache local du profil puis rafraîchir depuis le serveur (source de vérité) ; effacer le cache à la déconnexion/révocation.
- Tous les textes (libellés, erreurs) dans `Localizable.xcstrings`.
- Aucune règle métier dupliquée côté client ; Swift 6 strict ; pas de SDK d'authentification tiers sans décision de l'utilisateur.

## Gestion des exceptions
- **Annulation par l'utilisateur :** ne pas afficher d'erreur bloquante ; codes `ASAuthorizationError` et `ASWebAuthenticationSessionError.Code` : à vérifier (pages non lues).
- **Compte révoqué / `notFound` :** déconnecter, purger le cache et les jetons.
- **Passkey sans credential :** orienter vers l'inscription ; sans domaine associé : erreur de configuration.
- **Simulateur vs appareil :** valider les passkeys et Sign in with Apple sur appareil.
- **Dépréciations :** `ASWebAuthenticationSession.init(url:callbackURLScheme:completionHandler:)` ; remplaçant `init(url:callback:completionHandler:)` (iOS 17.4).

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import AuthenticationServices

struct AppleCredentialProof: Sendable {
    let userID: String
    let identityToken: Data?
    let authorizationCode: Data?
}

struct AppleSignInView: View {
    let nonce: String   // généré, envoyé/attendu par le serveur
    let onProof: @MainActor (AppleCredentialProof) -> Void

    var body: some View {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = [.email]
            request.nonce = nonce
        } onCompletion: { result in
            if case .success(let auth) = result,
               let c = auth.credential as? ASAuthorizationAppleIDCredential {
                let proof = AppleCredentialProof(userID: c.user, identityToken: c.identityToken, authorizationCode: c.authorizationCode)
                Task { @MainActor in onProof(proof) }   // le serveur valide
            }
        }
        .frame(height: 44)
    }
}
```
Isolation exacte des closures du bouton et valeurs de `ASAuthorization.Scope` : à vérifier à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/authenticationservices (+ `/signinwithapplebutton`, `/asauthorizationappleidprovider`, `/asauthorizationappleidcredential`, `/asauthorizationcontroller`, `/asauthorizationopenidrequest/requestedscopes`, `/nonce`)
- https://developer.apple.com/documentation/authenticationservices/supporting-passkeys ; `/connecting-to-a-service-with-passkeys` ; `/asauthorizationplatformpublickeycredentialprovider`
- https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession (+ `/callback`, `/prefersephemeralwebbrowsersession`, `/authenticating-a-user-through-a-web-service`) ; https://developer.apple.com/documentation/swiftui/environmentvalues/webauthenticationsession
- Non consultés : `ASAuthorizationError`, nom exact de la capacité Sign in with Apple, WWDC. Référence : iOS 17 cible, doc consultée avec API récentes ; Xcode non vérifié.
