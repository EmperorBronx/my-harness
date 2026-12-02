---
name: using-play-billing-in-android
description: Guides the use of the Google Play Billing Library (BillingClient) in Kotlin and Jetpack Compose—connection and automatic reconnection, ProductDetails, launchBillingFlow, PurchasesUpdatedListener, queryPurchasesAsync, acknowledge and consume, pending purchases and server-side purchase verification. Use when a feature sells in-app products or subscriptions on Android, unlocks entitlements or must react to purchase state changes.
---

# Utiliser Google Play Billing Library en Kotlin

## Objectif principal
Fournir à `developer-android` les API Play Billing confirmées par la documentation officielle pour afficher des produits, lancer un achat, traiter les achats (vérification, livraison, acknowledge/consume) et exposer l'état en `Flow`, le **serveur restant la source de vérité des droits**.

## Déclencheurs
- Achat intégré (consommable, non consommable) ou abonnement.
- Déblocage d'un contenu payant, restauration des achats sur un autre appareil.
- Achats en attente (pending), remboursement, abonnement suspendu ou en période de grâce.

## Données d'entrée
- **Obligatoire :** types de produits (one-time consommable / non consommable, abonnement) et identifiants configurés dans la Play Console.
- **Optionnel :** `minSdk`/`compileSdk`, offres d'abonnement, backend disponible (fortement recommandé), notifications temps réel (RTDN).

## Disponibilité
- Gradle : `com.android.billingclient:billing` et, pour Kotlin, `com.android.billingclient:billing-ktx` (extensions coroutines). Version stable consultée : **9.1.0** (publiée le 2026-06-18 ; 9.0.0 le 2026-05-19). Catalogue `libs.versions.toml` : déclarer `billing = "9.1.0"` puis les deux bibliothèques avec `version.ref`.
- La 9.0.0 cible `targetSdkVersion` 35 et exige AndroidX Core 1.9+ pour la nouvelle gestion « Play Store bloqué » (`BILLING_UNAVAILABLE`). `minSdk` de la bibliothèque : **à vérifier** (non indiqué dans les pages consultées).
- Manifeste : aucune permission à déclarer dans la documentation consultée (la bibliothèque fusionne ses propres entrées ; à vérifier dans le manifeste fusionné). Configuration requise côté Play Console (produits, testeurs de licence, piste de test) : voir la page « Getting ready » (non lue en détail : à vérifier).
- Aucune clé d'API dans l'application : les appels à la Google Play Developer API se font **côté serveur** avec un compte de service.

## Instructions de fonctionnement
- **Cycle d'un achat (doc) :** afficher les produits, lancer le flux d'achat, **vérifier l'achat sur le serveur**, donner le contenu, puis acknowledge (non consommable/abonnement) ou consume (consommable).
- **Client :** `BillingClient.newBuilder(context).setListener(listener).enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build()).enableAutoServiceReconnection().build()`. Avec la reconnexion automatique (recommandée), `onBillingServiceDisconnected()` peut rester vide ; ne pas rappeler `startConnection()` dedans. **Une seule connexion active** (singleton injecté). Appeler `startConnection(BillingClientStateListener)` et attendre `onBillingSetupFinished` avec `BillingResponseCode.OK`.
- **Produits :** `QueryProductDetailsParams.newBuilder().setProductList(listOf(Product.newBuilder().setProductId(id).setProductType(ProductType.SUBS | INAPP).build()))` ; `queryProductDetailsAsync` renvoie un `QueryProductDetailsResult` (`productDetailsList`, `unfetchedProductList`). Extension coroutines : `billingClient.queryProductDetails(params)` (suspend). Afficher les prix/noms **fournis par Play** (localisés), jamais un prix codé en dur. **Ne pas mettre en cache les `ProductDetails`** (objets périmés → échec de `launchBillingFlow`) ; on peut cacher les libellés affichables, pas l'objet.
- **Acheter :** `BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(ProductDetailsParams.newBuilder().setProductDetails(pd).setOfferToken(token).build())).build()` puis `billingClient.launchBillingFlow(activity, params)` (nécessite une `Activity`, pas un `Context` quelconque). `setObfuscatedAccountId` / `setObfuscatedProfileId` : identifiants **non personnels** (jamais d'e-mail ni de PII, 64 caractères max) pour relier l'achat à un compte.
- **Détecter les achats :** `PurchasesUpdatedListener.onPurchasesUpdated` (tant que l'app tourne avec une connexion active) **et** `queryPurchasesAsync(QueryPurchasesParams…)` à chaque connexion réussie / retour au premier plan (réseau coupé après achat, multi-appareils, achats hors app, pending terminé). Abonnements suspendus : `includeSuspendedSubscriptions` sur `QueryPurchasesParams.Builder`. Extension suspend de `queryPurchasesAsync` : **à vérifier**.
- **Sous-codes (8.0+) :** `launchBillingFlow` peut renvoyer par exemple `PAYMENT_DECLINED_DUE_TO_INSUFFICIENT_FUNDS` ou `USER_INELIGIBLE`.
- **Achat refusé par le serveur :** rembourser et révoquer depuis le serveur (`orders.refund` avec `revoke`) ; ne jamais consommer/acquitter un achat rejeté (doc).
- **Hors périmètre :** multi-quantité, configuration de facturation, Billing Choice (9.1.0), programmes externes (à lire dans la doc).
- **Pending :** un achat `PENDING` ne donne aucun droit ; ne livrer qu'à l'état `PURCHASED`.
- **Vérifier (serveur) :** envoyer le `purchaseToken` à votre backend, qui interroge la Google Play Developer API (`purchases.products:get` confirmé ; l'API abonnements à vérifier) et décide des droits. Les notifications temps réel (RTDN) synchronisent le serveur hors application.
- **Acknowledge / consume :** à faire **dans les 3 jours**, sinon remboursement automatique. Avec backend : `purchases.products:acknowledge` / `:consume` côté serveur (vérifier `acknowledgementState` / `consumptionState` avant). Sans backend : `acknowledgePurchase(AcknowledgePurchaseParams…)` après `Purchase.isAcknowledged == false`, ou `consumePurchase(ConsumeParams…)` (extensions suspend ; exécuter hors thread principal comme dans la doc : `withContext(Dispatchers.IO)`). Une consommation peut échouer : le serveur vérifie qu'un jeton n'a pas déjà été utilisé.
- **État en `Flow` :** un `BillingRepository` (singleton) expose `StateFlow<BillingUiState>` (chargement, produits affichables, droits, erreur) ; `callbackFlow` pour adapter les callbacks ; les droits proviennent du **serveur**, réconciliés avec `queryPurchasesAsync`.
- **Compose :** `collectAsStateWithLifecycle()` dans l'écran ; le clic appelle le ViewModel, qui émet un événement « lancer l'achat » consommé avec l'`Activity` courante (récupérée via `LocalContext` ; ne jamais la stocker dans le ViewModel).
- **Accessibilité :** prix et période lus par TalkBack via le texte fourni par Play (pas d'icône seule), états abonné/non abonné non codés par la couleur seule, cibles tactiles ≥ 48 dp ; voir `designer-mobile-accessibility`.
- **Confidentialité / conformité :** ne pas journaliser les jetons d'achat ; pas de PII dans les identifiants obfusqués ; affichage des abonnements conforme aux règles Play (voir `developer-android-delivery`) ; offres personnalisées : divulgation via `setIsOfferPersonalized()` (UE, à vérifier avec `security-mobile-audit` / juridique).

## Déroulé
1. Lister les produits et définir le contrat serveur (vérification, droits, RTDN).
2. Configurer la Play Console et les testeurs de licence.
3. Implémenter le dépôt : connexion, requête produits, flux d'achat, `queryPurchasesAsync`.
4. Envoyer le jeton au serveur, attendre sa décision, puis acknowledge/consume.
5. Tester : annulation, pending, hors ligne, jeton déjà utilisé, remboursement, abonnement suspendu.

## Format de sortie
Code Kotlin (dépôt, ViewModel, écran Compose) + liste des produits et du contrat serveur + points à valider sur appareil avec la piste de test.

## Règles de qualité
- **Cache local d'abord :** afficher le dernier état de droits connu (stocké localement, voir `developer-front-cache` / `developer-android-lib-room`) puis réconcilier avec le serveur, source de vérité ; ne jamais débloquer sur le seul cache sans règle d'expiration serveur.
- Tous les textes dans `strings.xml` (noms et prix des produits viennent de Play).
- Aucune règle métier dupliquée côté client : droits, tarifs, éligibilité aux offres décidés côté serveur/Play.
- Aucun secret en clair (compte de service et clés uniquement côté serveur) ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Codes de réponse :** traiter au minimum `OK`, `USER_CANCELED`, `BILLING_UNAVAILABLE` (Play Store absent/bloqué), `ITEM_ALREADY_OWNED` ; liste complète : page des codes de réponse (non lue : à vérifier).
- **Play Store/Play Services absents (émulateur sans Google APIs, appareil sans Play) :** masquer l'offre et afficher un état localisé.
- **Jeton déjà traité :** idempotence côté serveur.
- **Appareil sans support de `ProductDetails` :** `queryProductDetailsAsync` peut échouer (doc) ; message localisé.
- **Émulateur vs appareil :** les achats se valident sur appareil avec compte testeur sur une piste de test.
- **API retirées (8.0.0) :** `querySkuDetailsAsync()`, `queryPurchaseHistory()`, `enablePendingPurchases()` sans paramètre et `queryPurchasesAsync(skuType, …)` ; plus anciennement `queryPurchases`/`launchPriceConfirmationFlow` (6.0) et `BillingFlowParams.ProrationMode` (7.0) → utiliser `queryProductDetailsAsync`, `PendingPurchasesParams` et `queryPurchasesAsync(QueryPurchasesParams, …)` (page « Query Purchase History » pour le remplaçant de l'historique). 8.2.0 : API d'offres externes dépréciées (`enableExternalOffer`, `isExternalOfferAvailableAsync`, `createExternalOfferReportingDetailsAsync`, `showExternalOfferInformationDialog`). Google Play n'accepte plus les anciennes versions passé une échéance : voir les notes de version (échéance précise : à vérifier).
- **Alternatives :** RevenueCat et autres SDK (tiers : décision de l'utilisateur, à signaler au manager).

## Exemples pratiques (non compilés)
```kotlin
class BillingRepository(context: Context) : PurchasesUpdatedListener {
    private val _state = MutableStateFlow<BillingState>(BillingState.Loading)
    val state: StateFlow<BillingState> = _state.asStateFlow()

    private val client = BillingClient.newBuilder(context)
        .setListener(this)
        .enablePendingPurchases(
            PendingPurchasesParams.newBuilder().enableOneTimeProducts().build()
        )
        .enableAutoServiceReconnection()
        .build()

    fun connect() = client.startConnection(object : BillingClientStateListener {
        override fun onBillingSetupFinished(result: BillingResult) { /* OK -> query */ }
        override fun onBillingServiceDisconnected() { /* no-op : reconnexion auto */ }
    })

    suspend fun loadProducts(ids: List<String>) {
        val products = ids.map {
            QueryProductDetailsParams.Product.newBuilder()
                .setProductId(it).setProductType(BillingClient.ProductType.SUBS).build()
        }
        val result = client.queryProductDetails(
            QueryProductDetailsParams.newBuilder().setProductList(products).build()
        )
        // result.productDetailsList -> modèle d'affichage (nom, prix fournis par Play)
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: List<Purchase>?) {
        // PURCHASED -> envoyer purchaseToken au serveur ; acknowledge/consume selon sa réponse
    }
}
```
Vérification d'un exemple à confier à `developer-android` (compilation, piste de test Play).

## Sources (consultées le 2026-11-28)
- https://developer.android.com/google/play/billing/integrate (dépendances 9.1.0, connexion, reconnexion auto, produits, flux d'achat, vérification, acknowledge/consume, délai de 3 jours)
- https://developer.android.com/google/play/billing/release-notes (9.1.0 du 2026-06-18, 9.0.0, 8.x, API retirées/dépréciées)
- Non consultées (à vérifier) : https://developer.android.com/google/play/billing/getting-ready, https://developer.android.com/google/play/billing/migrate-pbl-latest, https://developer.android.com/google/play/billing/lifecycle/subscriptions, codes de réponse, migration PBL 9, cycle de vie des abonnements, API Developer côté serveur, `minSdk`.
- Référence : Play Billing Library 9.1.0 ; doc rendue en Markdown ; Android API 35 (cible 9.0.0).
