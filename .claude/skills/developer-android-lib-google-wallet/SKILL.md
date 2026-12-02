---
name: using-google-wallet-in-android
description: Guides adding passes to Google Wallet from Android in Kotlin and Jetpack Compose with play-services-pay—PayClient availability check, savePasses / savePassesJwt, the Add to Google Wallet button, result handling and server-side JWT signing. Use when a feature saves a ticket, loyalty card, boarding pass or generic pass to Google Wallet; payments (Google Pay) are out of scope.
---

# Utiliser Google Wallet (ajout de cartes/billets) en Kotlin

## Objectif principal
Proposer « Ajouter à Google Wallet » avec un JWT signé **côté serveur**. Équivalent Swift : PassKit (`PKAddPassesViewController`, Wallet).

## Déclencheurs
- Billet, carte de fidélité, carte d'embarquement, pass générique à ajouter au Wallet.
- Paiements : hors périmètre (Google Pay, non traité ici).

## Données d'entrée
- **Obligatoire :** type de pass (classe + objet), compte émetteur Google Wallet, serveur qui signe.
- **Optionnel :** repli (lien JWT web), `minSdk`.

## Disponibilité
- Gradle : `com.google.android.gms:play-services-pay` (version 16.5.0 dans le guide consulté ; **à vérifier** la plus récente).
- Prérequis : onboarding Google Wallet (compte émetteur), au moins une **classe** et un **objet** de pass, encodés en JWT. Mode démo : titres marqués « [TEST ONLY] » jusqu'à l'accès en production.
- Google Play Services requis ; indisponibilité possible (version Android/Play Services, région).
- Aucune permission manifeste connue pour ce flux (non mentionnée). Clés : la clé du compte de service sert à **signer** et **ne doit jamais** être dans l'app ni le dépôt.

## Instructions de fonctionnement
- **Client :** `Pay.getClient(activity)` (type `PayClient`).
- **Disponibilité :** `getPayApiAvailabilityStatus(PayClient.RequestType.SAVE_PASSES)` ; si `AVAILABLE`, afficher le bouton ; sinon (ou en cas d'échec) masquer et proposer un repli (lien JWT web).
- **Bouton :** ressource vectorielle officielle (charte de marque), `ImageButton` de 48 dp de haut et ≥ 200 dp de large ; en Compose : `Image` clickable respectant ces dimensions et un `contentDescription` (« Ajouter à Google Wallet »).
- **Sauvegarde :** `savePasses(jwt, activity, requestCode)` avec le JWT (le guide montre un JWT non signé en démo) ou `savePassesJwt(jwtSigné, activity, requestCode)` avec un JWT déjà signé par le serveur. En production : **le serveur construit et signe le JWT** (compte de service), l'app le récupère par l'API de l'app (authentifiée). Détails de signature : **à vérifier** dans la doc Wallet serveur.
- **Résultat :** le guide utilise `onActivityResult` (`RESULT_OK`, `RESULT_CANCELED`, `SAVE_ERROR` avec `EXTRA_API_ERROR_MESSAGE`). Équivalent Activity Result API/Compose (`rememberLauncherForActivityResult`) : **à vérifier**.
- **Compose :** état « disponible / en cours / erreur » hissé dans le `ViewModel` ; appel depuis l'`Activity` (`LocalContext` → `Activity`), jamais stockée dans le `ViewModel`.
- **Accessibilité :** libellé explicite, cible tactile ≥ 48 dp, message d'erreur textuel.

## Déroulé
1. Vérifier le compte émetteur ; définir classe/objet côté serveur.
2. Endpoint serveur qui renvoie le JWT signé pour l'utilisateur authentifié.
3. App : disponibilité → bouton → `savePassesJwt` → traitement du résultat.
4. Tester en mode démo (comptes de test) puis en production.

## Format de sortie
Dépendance, `ViewModel` + composable du bouton, contrat d'API du JWT (sans clé), cas de repli.

## Règles de qualité
- **Cache local d'abord :** afficher les billets/commandes depuis le cache (Room) ; le JWT est demandé à la demande, non stocké.
- Textes dans `strings.xml` ; contenu du pass, droits et validité décidés par le serveur ; **aucune clé de compte de service, aucun JWT signé durable en dur** ; aucune API non listée.

## Gestion des exceptions
- **API indisponible :** repli lien JWT web / message.
- **Émulateur vs appareil :** Play Services Wallet requis, tester sur appareil.
- **Dépréciations :** non relevées (à vérifier).
- **Alternatives :** lien « Ajouter à Google Wallet » web.

## Exemples pratiques (non compilés)
```kotlin
class WalletViewModel(private val api: PassApi) : ViewModel() {
    suspend fun fetchSignedJwt(orderId: String): String = api.signedWalletJwt(orderId) // signé côté serveur
}

fun savePass(activity: Activity, jwt: String) {
    Pay.getClient(activity).savePassesJwt(jwt, activity, ADD_TO_WALLET_REQUEST_CODE)
}
```
Vérification (signature exacte, résultat d'activité) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developers.google.com/wallet/generic/android (SDK, disponibilité, bouton, `savePasses`/`savePassesJwt`, résultats)
- Non consultées (à vérifier) : signature serveur du JWT, guides par type de pass, charte du bouton.
- Référence : play-services-pay 16.5.0.
