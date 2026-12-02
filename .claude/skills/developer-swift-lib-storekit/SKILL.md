---
name: using-storekit-in-swift
description: Guides the use of the native StoreKit 2 framework in Swift 6 and SwiftUI—Product, purchase, Transaction.updates and currentEntitlements, VerificationResult, StoreView/ProductView/SubscriptionStoreView, restore, manage subscriptions, request review and refunds. Use when a feature sells in-app purchases or subscriptions, unlocks entitlements, or asks for an App Store review on iOS 17+.
---

# Utiliser StoreKit 2 en Swift 6

## Objectif principal
Fournir à `developer-swift` les API StoreKit 2 confirmées par la documentation Apple pour afficher des produits, acheter, écouter les transactions, déterminer les droits (entitlements) et gérer abonnements et avis, en Swift 6 strict, avec le serveur comme source de vérité des droits.

## Déclencheurs
- Achat intégré, abonnement auto-renouvelable, déblocage de contenu payant.
- Vues de boutique prêtes à l'emploi (`StoreView`, `ProductView`, `SubscriptionStoreView`).
- Restauration, gestion/résiliation d'abonnement, codes d'offre, remboursement, demande d'avis.

## Données d'entrée
- **Obligatoire :** types de produits (consommable, non consommable, abonnement) et identifiants App Store Connect.
- **Optionnel :** iOS minimal (défaut : 17), Family Sharing, offres d'introduction, validation serveur.

## Disponibilité
- `import StoreKit`. `Product`, `Transaction`, `AppStore.sync()`, `AppStore.canMakePayments`, `VerificationResult`, `Product.purchase(options:)` : **iOS 15.0** ; `AppTransaction` : iOS 16.0 ; `RequestReviewAction` : iOS 16.0 ; `StoreView`, `ProductView`, `SubscriptionStoreView`, `PurchaseAction` : **iOS 17.0** (confirmé). Hypothèse iOS 17 : toutes les API listées sont disponibles.
- Capacités Xcode : *In-App Purchase* (à vérifier : le nom exact dans *Signing & Capabilities*). Aucune clé `Info.plist` ni permission utilisateur propre aux achats (confirmé par l'absence dans la doc consultée). Produits à configurer dans App Store Connect ; fichier de configuration StoreKit pour les tests locaux dans Xcode (détails : à vérifier).
- Les entitlements d'achats externes (`external-purchase`) existent mais sont hors périmètre (à vérifier si besoin).

## Instructions de fonctionnement
- **Charger :** `try await Product.products(for: ids)` (les identifiants invalides sont omis ; peut lever `StoreKitError`). Afficher `displayName`, `description`, `displayPrice` (jamais un prix codé en dur ; prix = valeur App Store).
- **Acheter :** en SwiftUI, `@Environment(\.purchase) var purchase` puis `try await purchase(product, options:)` (`PurchaseAction`, `@MainActor`) ; UIKit : `purchase(confirmIn:options:)` ; `product.purchase(options:)` pour watchOS/macOS. Options : `.appAccountToken(_)`, `.quantity(_)`, `.promotionalOffer(...)`, `.simulatesAskToBuyInSandbox(_)`. Résultat `Product.PurchaseResult` : `.success(VerificationResult<Transaction>)`, `.userCancelled`, `.pending`. Erreurs : `Product.PurchaseError`, `StoreKitError` (`userCancelled`, `networkError`, `notAvailableInStorefront`…).
- **Vérifier :** `VerificationResult` : `.verified(let t)` ou `.unverified(_, error)` ; ne livrer le contenu que pour `.verified`. Validation serveur possible via `jwsRepresentation` et l'App Store Server Library (confirmé dans la doc) : à privilégier quand le serveur décide des droits.
- **Terminer :** `await transaction.finish()` après livraison du contenu (confirmé).
- **Écouter :** démarrer **au lancement** une `Task` qui itère `Transaction.updates` (achats hors app, Ask to Buy, codes d'offre, autre appareil) et l'annuler dans `deinit`. `Transaction.unfinished` pour les transactions non terminées.
- **Droits :** `Transaction.currentEntitlements` (non consommables, abonnements `subscribed`/`inGracePeriod`, non renouvelables ; exclut remboursés/révoqués et consommables). `product.subscription?.status` et `renewalInfo` pour les abonnements ; `Transaction.latest(for:)`.
- **Vues prêtes :** `StoreView(ids:)`, `ProductView(id:)`, `SubscriptionStoreView(groupID:)` (`@MainActor`) ; styles `productViewStyle(_:)` ; bouton de restauration via `storeButton(_:for:)` (`.restorePurchases`, appelle `sync()`).
- **Restaurer :** inutile en fonctionnement normal ; proposer un bouton « Restaurer » qui appelle `try await AppStore.sync()` (confirmé).
- **Abonnements :** `AppStore.showManageSubscriptions(in:)` ; codes d'offre : `offerCodeRedemption(options:isPresented:onCompletion:)` (API `presentOfferCodeRedeemSheet(in:)` dépréciée). Remboursement : `Transaction.beginRefundRequest(in:)`.
- **Avis :** `@Environment(\.requestReview)` (`RequestReviewAction`) ; le système limite l'affichage (3 fois par 365 jours), sans effet sous TestFlight ; l'appeler à un moment pertinent, jamais en réaction forcée.
- **Disponibilité d'achat :** tester `AppStore.canMakePayments` (restrictions Temps d'écran/MDM) et masquer l'offre sinon.
- **Swift 6 :** vues et `PurchaseAction` sur `@MainActor` ; isoler la logique dans un `@MainActor @Observable` store ou un acteur ; l'écoute des `updates` dans une `Task` détachée du cycle de vie de la vue (par ex. propriétaire de longue durée) ; `Product`/`Transaction` sont des structs mais leur `Sendable` n'est pas confirmé ici (à vérifier) : exposer à l'UI des structs `Sendable` (identifiant, nom, prix affiché, état).
- **Accessibilité :** libellés VoiceOver pour prix et périodes (utiliser `displayPrice` et `subscriptionPeriodFormatStyle`), Dynamic Type, ne pas coder l'état « abonné » uniquement par la couleur.
- **Confidentialité / conformité :** pas de secret dans l'app ; `appAccountToken` = UUID non personnel associé au compte ; les règles App Review (restauration, résiliation, prix affiché) restent à vérifier avec `developer-swift-delivery`.

## Déroulé
1. Lister les produits et définir qui décide des droits (serveur recommandé, app = affichage).
2. Configurer App Store Connect et le fichier de test StoreKit.
3. Lancer l'écoute `Transaction.updates` au démarrage ; implémenter chargement, achat, `finish()`.
4. Calculer l'état de droits via `currentEntitlements` (et/ou serveur) ; afficher cache d'abord.
5. Tester sandbox/TestFlight et cas : annulation, en attente (Ask to Buy), non vérifié, hors ligne, remboursement.

## Format de sortie
Code Swift 6/SwiftUI (store, vue, écouteur) + liste des capacités/produits à configurer + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** : afficher le dernier état de droits connu (StoreKit le met à disposition hors ligne) puis réconcilier avec le serveur, source de vérité ; voir `developer-front-cache`.
- Tous les textes dans `Localizable.xcstrings` (les noms/prix de produits viennent de l'App Store, déjà localisés).
- Aucune règle métier dupliquée côté client : droits, tarifs et éligibilité aux offres décidés côté serveur/App Store ; le client n'invente pas un prix.
- Aucun secret en clair (clés d'API App Store Connect uniquement côté serveur) ; Swift 6 strict ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **`.pending` :** informer l'utilisateur, la transaction arrivera via `Transaction.updates`.
- **`.unverified` :** ne pas débloquer ; journaliser sans données personnelles.
- **Produit introuvable / boutique indisponible :** état d'erreur localisé, bouton de réessai.
- **Simulateur vs appareil :** tests locaux avec fichier de configuration StoreKit ; validations finales en sandbox/TestFlight sur appareil.
- **Dépréciations :** `Transaction.currentEntitlement(for:)`, `currentEntitlements(for:)` ; `presentOfferCodeRedeemSheet(in:)`, `offerCodeRedemption(isPresented:onCompletion:)` ; API StoreKit 1 (`SKPaymentQueue`, `SKStoreReviewController`) : préférer StoreKit 2.
- **Alternatives :** RevenueCat et autres SDK (tiers : décision de l'utilisateur, à signaler au manager).

## Exemples pratiques (non compilés)
```swift
import StoreKit
import SwiftUI

@MainActor
@Observable
final class Store {
    private(set) var products: [Product] = []
    private(set) var entitledIDs: Set<String> = []
    private var listener: Task<Void, Never>?

    init() {
        listener = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result {
                    await self?.refreshEntitlements()
                    await t.finish()
                }
            }
        }
    }
    deinit { listener?.cancel() } // accès à une propriété isolée depuis deinit : à vérifier en Swift 6

    func load(ids: [String]) async {
        products = (try? await Product.products(for: ids)) ?? []
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var ids: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result { ids.insert(t.productID) }
        }
        entitledIDs = ids
    }
}

struct BuyButton: View {
    @Environment(\.purchase) private var purchase
    let product: Product
    var body: some View {
        Button(product.displayPrice) {
            Task {
                if case .success(.verified(let t)) = try? await purchase(product) { await t.finish() }
            }
        }
    }
}
```

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/storekit (et `/product`, `/product/products(for:)`, `/product/purchase(options:)`, `/product/purchaseresult`, `/transaction`, `/transaction/updates`, `/transaction/currententitlements`, `/transaction/finish()`, `/verificationresult`, `/appstore`, `/appstore/sync()`, `/appstore/canmakepayments`, `/purchaseaction`, `/storeview`, `/productview`, `/subscriptionstoreview`, `/storekiterror`, `/apptransaction`, `/requestreviewaction`)
- Non consultées (à vérifier) : pages de configuration App Store Connect, tests StoreKit dans Xcode, `manageSubscriptionsSheet`, `Transaction.PurchaseResult` détaillé, `Product.SubscriptionInfo.Status`.
- Pages HTML rendues en JavaScript : non exploitables ; sessions WWDC non consultées ; Xcode non vérifié. Référence : iOS 17 (cible), doc avec API iOS 26.
