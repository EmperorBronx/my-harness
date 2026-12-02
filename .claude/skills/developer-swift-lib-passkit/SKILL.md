---
name: using-passkit-in-swift
description: Guides the use of the native PassKit framework in Swift 6 and SwiftUI—Apple Pay in-app payments (PKPaymentRequest, PKPaymentAuthorizationController, PayWithApplePayButton), merchant ID entitlement, payment token sent to the payment provider, and Wallet passes (PKPassLibrary, AddPassToWalletButton). Use when a feature charges physical goods or services with Apple Pay or adds a pass to Wallet on iOS 17+; digital goods use StoreKit.
---

# Utiliser PassKit (Apple Pay, Wallet) en Swift 6

## Objectif principal
Fournir à `developer-swift` l'intégration d'Apple Pay (paiement de biens/services physiques) et l'ajout de cartes au Wallet, en Swift 6 strict. Le client **ne traite jamais le paiement** : il obtient un jeton de paiement chiffré qu'il transmet au serveur/prestataire (PSP) ; montants, prix, taxes et validation sont calculés et vérifiés côté serveur.

## Déclencheurs
- Bouton Apple Pay et feuille de paiement pour une commande.
- Ajout d'un billet/carte de fidélité au Wallet (fichier `.pkpass` signé côté serveur).
- Biens numériques, abonnements, contenus : **StoreKit** (`developer-swift-lib-storekit`) ; règle App Review à vérifier avec `developer-swift-delivery`.

## Données d'entrée
- **Obligatoire :** type (paiement ou pass), prestataire de paiement, pays/devise.
- **Optionnel :** réseaux de cartes acceptés, champs de livraison/facturation, iOS minimal (défaut : 17).

## Disponibilité
- `import PassKit` (framework « PassKit (Apple Pay and Wallet) », iOS 6.0) ; `PKPaymentAuthorizationController` iOS 10 ; `PKPaymentAuthorizationViewController` iOS 8 ; `PKPaymentRequest` iOS 8 ; `PKPaymentButton` iOS 8.3 ; **`PayWithApplePayButton` et `AddPassToWalletButton` (SwiftUI) : iOS 16.0** ; `PKPassLibrary` iOS 6 ; `PKAddPassesViewController` iOS 6 (confirmés).
- **Capacité Xcode :** *Apple Pay* avec identifiant marchand (entitlement `com.apple.developer.in-app-payments`, confirmé) ; Wallet : Pass Type IDs (entitlement `com.apple.developer.pass-type-identifiers`, confirmé).
- **Info.plist :** aucune clé de permission pour Apple Pay. Certificat de traitement des paiements et identifiant marchand : à configurer dans le compte développeur (guides « Setting up Apple Pay », « Offering Apple Pay in Your App » : existants, non lus en détail).

## Instructions de fonctionnement
- **Disponibilité :** vérifier que l'appareil/l'utilisateur peut payer avant d'afficher le bouton (méthodes `canMakePayments…` de `PKPaymentAuthorizationController` : noms exacts à vérifier ; la page `canMakePayments()` n'a pas été trouvée). Sinon proposer un autre moyen de paiement ou « Configurer Apple Pay ».
- **Requête :** `PKPaymentRequest` avec `merchantIdentifier`, `countryCode`, `currencyCode`, `supportedNetworks`, `merchantCapabilities`, `paymentSummaryItems` (dernier élément = total avec le nom du marchand) — propriétés confirmées.
- **SwiftUI :** `PayWithApplePayButton(_:request:onPaymentAuthorizationChange:onMerchantSessionRequested:)` (confirmé) : gérer les changements d'autorisation ; `PKPaymentAuthorizationController` + délégué (`PKPaymentAuthorizationControllerDelegate`) pour un contrôle fin ; `present(completion:)` (confirmé).
- **Jeton :** `PKPayment.token` (confirmé) envoyé **tel quel au serveur**, qui le transmet au PSP ; le client attend le résultat et renvoie `PKPaymentAuthorizationResult` (status `.success`/`.failure` + erreurs ; valeurs exactes à vérifier).
- **Wallet :** `AddPassToWalletButton` (iOS 16) avec un `PKPass`/`PKAddPassesViewController` ; `PKPassLibrary.isPassLibraryAvailable()` et `containsPass(_:)` (confirmés). Le `.pkpass` est **signé côté serveur** (certificat privé jamais dans l'app).
- **Swift 6 :** les délégués PassKit sont appelés sur le thread principal en pratique (à vérifier) ; marquer le coordinateur `@MainActor`. Transférer le jeton sous forme de `Data` (`Sendable`) à un client réseau ; ne pas conserver le `PKPayment`.
- **Accessibilité :** utiliser le bouton système (libellés, contraste, tailles conformes aux consignes Apple) ; ne pas le redessiner ; fournir un chemin alternatif.
- **Confidentialité :** ne jamais journaliser le jeton ni les contacts de facturation ; ne demander que les champs nécessaires (`requiredShippingContactFields` : à vérifier).

## Déroulé
1. Vérifier le besoin (physique → Apple Pay ; numérique → StoreKit).
2. Configurer identifiant marchand et capacité ; choisir le PSP.
3. Le serveur calcule montant/taxes/frais et valide la commande ; le client construit la requête depuis la réponse serveur.
4. Présenter la feuille, envoyer le jeton au serveur, afficher le résultat.
5. Tester avec cartes de test du PSP et appareil réel.

## Format de sortie
Code Swift 6 (vue SwiftUI + service de paiement) + contrat serveur (montants, jeton) + liste capacités.

## Règles de qualité
- **Aucune règle métier côté client** : prix, remises, taxes, stock viennent du serveur ; le client n'affiche que le récapitulatif reçu.
- Panier/commande : afficher le cache local d'abord, valider côté serveur avant paiement ; idempotence côté serveur.
- **Aucun secret en dur** (clés PSP privées, certificat de traitement, clé de signature de pass) : serveur uniquement.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée. Audit `security-mobile-audit` pour les paiements.

## Gestion des exceptions
- **Apple Pay non configuré/refusé :** bouton de configuration ou autre moyen de paiement.
- **Échec serveur/PSP :** renvoyer `.failure` avec message ; ne pas débiter deux fois (idempotence).
- **Simulateur :** Apple Pay limité ; tester sur appareil.
- **Dépréciations :** `PKPaymentAuthorizationViewController` historique : préférer `PKPaymentAuthorizationController` ou le bouton SwiftUI (à vérifier).

## Exemples pratiques (non compilés)
```swift
import PassKit

func makeRequest(from order: ServerOrder) -> PKPaymentRequest {
    let request = PKPaymentRequest()
    request.merchantIdentifier = order.merchantIdentifier   // fourni par la configuration
    request.countryCode = order.countryCode
    request.currencyCode = order.currencyCode
    request.supportedNetworks = [.visa, .masterCard]
    request.merchantCapabilities = .threeDSecure
    request.paymentSummaryItems = order.lines.map {
        PKPaymentSummaryItem(label: $0.label, amount: $0.amount)   // montants issus du serveur
    }
    return request
}
```
`ServerOrder` est un type fictif du projet ; valeurs `.visa`/`.threeDSecure` et initialiseurs : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/passkit (+ `/pkpaymentrequest`, `/pkpaymentauthorizationcontroller`, `/pkpaymentauthorizationviewcontroller`, `/paywithapplepaybutton`, `/addpasstowalletbutton`, `/pkpasslibrary`, `/pkaddpassesviewcontroller`, `/pkpayment/token`, `/pkpaymentbutton`)
- Pages existantes non lues : `/setting-up-apple-pay`, `/offering-apple-pay-in-your-app`
- https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.in-app-payments (+ `pass-type-identifiers`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
