---
name: using-credential-manager-in-android
description: Guides the use of Credential Manager (androidx.credentials) in Kotlin and Jetpack Compose—passkey creation and sign-in, saved passwords, Sign in with Google (GetGoogleIdOption, GetSignInWithGoogleOption), Digital Asset Links, sign-out with clearCredentialState and exception handling. Use when a feature signs users in or up on Android with passkeys, passwords or a Google account, or replaces legacy Smart Lock, One Tap or Google Sign-In APIs.
---

# Utiliser Credential Manager (passkeys, mots de passe, Sign in with Google) sur Android

## Objectif principal
Fournir à `developer-android` les API Credential Manager confirmées par la documentation officielle pour créer et utiliser des passkeys, récupérer des mots de passe et connecter via Google, en Kotlin (coroutines) et Compose, sans jamais dupliquer la vérification d'identité côté client : le serveur valide. Équivalent Android de `developer-swift-lib-authenticationservices`.

## Déclencheurs
- Inscription / connexion par passkey, mot de passe enregistré ou compte Google.
- Migration depuis Google Sign-In, One Tap, Smart Lock for Passwords ou FIDO2 (Credential Manager les remplace).
- Déconnexion, restauration de session sur un nouvel appareil (Restore Credentials), complétion automatique.

## Données d'entrée
- **Obligatoire :** méthodes d'authentification voulues (passkey, mot de passe, Google) et domaine du serveur d'authentification (relying party).
- **Optionnel :** `minSdk`, ID client Web OAuth (Sign in with Google), contrats JSON du serveur, besoin de WebView.

## Disponibilité
- **Gradle :** `androidx.credentials:credentials` et `androidx.credentials:credentials-play-services-auth` **1.6.0** (stable, 2026-04-08 ; 1.7.0-alpha03 du 2026-07-29 existe, c'est une alpha que les extraits de la doc utilisent : ne pas la retenir en production). Sign in with Google : `com.google.android.libraries.identity.googleid:googleid` **1.2.1** (dernière version listée, 2026-09-16 ; qualificatif « stable » non confirmé). `credentials-play-services-auth` fournit le fournisseur Google Password Manager nécessaire aux appareils **API ≤ 33** (confirmé) ; sans lui : `GetCredentialProviderConfigurationException` / `CreateCredentialProviderConfigurationException`.
- **`minSdk` :** défaut de la bibliothèque passé de 21 à **23** depuis 1.6.0-alpha05 (confirmé). Passkeys : appareils **Android 9 (API 28)+** (confirmé) : avec un `minSdk` projet de 26, prévoir un repli (mot de passe, Google) sur API 26-27. Sign in with Google via Credential Manager : Android 4.4 (API 19)+ (confirmé, mais borné par le `minSdk` de la bibliothèque). Versions antérieures à 1.2 : `UnsupportedOperationException` sur Android 14.
- **Prérequis passkeys (obligatoire) – Digital Asset Links :** fichier `https://<domaine>/.well-known/assetlinks.json` (réponse 200, `Content-Type: application/json`, **sans redirection 301/302**), relations `delegate_permission/common.handle_all_urls` et `delegate_permission/common.get_login_creds`, cible `android_app` avec `package_name` et `sha256_cert_fingerprints` (une entrée par variante debug/release). Manifeste, dans `<application>` : `<meta-data android:name="asset_statements" android:resource="@string/asset_statements" />` et ressource `asset_statements` (`translatable="false"`) avec `[{"include": "https://<domaine>/.well-known/assetlinks.json"}]` (guillemets échappés) — obligatoire pour les mots de passe, recommandé en général.
- **Catalogue `libs.versions.toml` (exemple, non compilé) :** `credentials = "1.6.0"` ; `androidx-credentials` et `androidx-credentials-play-services-auth` (`module = "androidx.credentials:…"`, `version.ref = "credentials"`) ; `googleid` (`com.google.android.libraries.identity.googleid:googleid`, version à confirmer sur Google Maven). `credentials-e2ee` déprécié (1.0.0-alpha03) : ne pas l'utiliser.
- **Permissions :** aucune permission d'exécution ni dans le manifeste pour l'usage client. (`CREDENTIAL_MANAGER_SET_ORIGIN` ne concerne que les applications privilégiées : navigateurs.)
- **Google Cloud (Sign in with Google) :** projet Google Auth Platform, **ID client Web** (`setServerClientId`) et vérification de marque. L'ID client n'est pas un secret mais le **secret client OAuth ne doit jamais figurer dans l'app ni le dépôt** ; fournir l'ID via la configuration de build (`local.properties`/`BuildConfig`, voir `developer-android-params`).

## Instructions de fonctionnement
- **Instance :** `val credentialManager = CredentialManager.create(context)`.
- **Contexte :** utiliser un contexte **basé Activity** (UI système) ; pour éviter une fuite lors des changements de configuration, passer un `MutableContextWrapper(activityContext)` à `getCredential` (Credential Manager remplace le contexte à la recréation). Ne jamais stocker ce contexte dans un `ViewModel` : le passer en paramètre de l'événement UI.
- **Créer un passkey :** (1) demander au serveur les options de création (JSON WebAuthn : `challenge`, `rp`, `user`, `pubKeyCredParams`, `authenticatorSelection`, `excludeCredentials`…) ; `user.id` aléatoire sans donnée personnelle ; (2) `CreatePublicKeyCredentialRequest(requestJson = …)` (champs : `preferImmediatelyAvailableCredentials`, `isConditional`, `origin` automatique) ; (3) `credentialManager.createCredential(context, request)` → `PublicKeyCredential` (`registrationResponseJson`, **nom exact à vérifier**) à envoyer au serveur qui vérifie l'origine (`android:apk-key-hash:<SHA-256 base64url>`) puis stocke la clé publique et l'AAGUID. `isConditional = true` crée un passkey silencieux après une connexion par mot de passe réussie (le fournisseur notifie l'utilisateur) ; notifier l'utilisateur (dialogue, snackbar, e-mail).
- **Mot de passe :** `CreatePasswordRequest` (nom de classe non détaillé dans les pages consultées : **à vérifier**).
- **Se connecter :** `GetPasswordOption()` + `GetPublicKeyCredentialOption(requestJson = …)` (JSON du serveur : `challenge`, `allowCredentials`, `rpId`) dans un `GetCredentialRequest` (`GetCredentialRequest(listOf(…))` ou `GetCredentialRequest.Builder().addCredentialOption(…).build()`), puis `val result = credentialManager.getCredential(context, request)`. `preferImmediatelyAvailableCredentials = true` permet un appel opportuniste au démarrage (échoue sans UI si rien n'est disponible). Récupérer les options serveur **en début de session** pour réduire l'attente. Android 14+ : `prepareGetCredential(request)` (renvoie `PrepareGetCredentialResponse` mis en cache) réduit la latence d'affichage du sélecteur.
- **Traiter `result.credential` :** `PublicKeyCredential` → `authenticationResponseJson` à envoyer au serveur ; `PasswordCredential` → `id` et `password` à envoyer au serveur en TLS, ne pas journaliser ; `CustomCredential` → si `type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL`, `GoogleIdTokenCredential.createFrom(credential.data)` (`GoogleIdTokenParsingException` : mettre à jour `googleid`) puis `getIdToken()` envoyé au serveur ; sinon type inconnu. Depuis 1.7.0-alpha03 `GetCredentialResponse.credentials` (liste) existe (alpha : ne pas utiliser en production).
- **Sign in with Google :** deux interfaces à proposer ensemble. (1) *Bottom sheet* : `GetGoogleIdOption.Builder().setFilterByAuthorizedAccounts(true).setServerClientId(WEB_CLIENT_ID).setAutoSelectEnabled(true).setNonce(nonce).build()` ; si `NoCredentialException`, relancer avec `setFilterByAuthorizedAccounts(false)` (inscription). (2) *Bouton* « Sign in with Google » (charte graphique officielle) : `GetSignInWithGoogleOption.Builder(serverClientId = WEB_CLIENT_ID).setNonce(nonce).build()`. **Nonce** cryptographique (32 octets `SecureRandom`, Base64 URL sans padding), vérifié par le serveur ; **le jeton d'ID doit être validé côté serveur** avant toute confiance. Connexion automatique seulement si un seul compte autorisé, pas de déconnexion explicite, option Google activée.
- **Autorisations Google (Drive, etc.) :** `AuthorizationClient`, hors de cette skill.
- **Déconnexion :** appeler `clearCredentialState` (`ClearCredentialStateRequest`, signature androidx : **à vérifier**) pour informer tous les fournisseurs ; cela ne révoque pas les autorisations déjà accordées.
- **Exceptions (`GetCredentialException` / `CreateCredentialException`) :** `…CancellationException` (refus utilisateur : ne pas relancer automatiquement ; un volume élevé peut indiquer une mauvaise configuration), `NoCredentialException` (aucun identifiant ou comptes à réauthentifier, ou « sign-in prompts » désactivés : proposer le bouton/une autre méthode), `…InterruptedException` (réessayer), `…ProviderConfigurationException` (dépendance `credentials-play-services-auth` manquante), `…UnsupportedException` (mettre à jour ≥ 1.2.1), `CreateCredentialNoCreateOptionException` (aucun gestionnaire configuré), `…PublicKeyCredentialDomException` (erreur WebAuthn : souvent Digital Asset Links, package ou SHA incorrect ; écran de verrouillage fermé), `…CustomException` (SDK tiers). `TransactionTooLargeException` connue avec `GetGoogleIdOption` et plusieurs comptes (corrigée dans Play services 24.40.XX et +).
- **Compose :** état d'écran hissé dans un `ViewModel` (`AuthUiState` : `Idle`, `Loading`, `Error(message)`, `SignedIn`) ; l'événement « Se connecter » appelle une fonction qui reçoit l'Activity depuis `LocalContext`/`LocalActivity` ; l'appel `getCredential` se lance dans `rememberCoroutineScope()` ou un effet piloté par événement, jamais dans la composition ; dans les blocs `catch`, relancer `CancellationException` (coroutines) et ordonner les `catch` de la sous-classe (`GetCredentialCancellationException`) avant `GetCredentialException`. Le champ identifiant/mot de passe : `android:isCredential="true"` (Android 14+) évite le chevauchement avec les dialogues d'autofill. Autofill/clavier : `PendingGetCredentialRequest` (1.5.0) pour lier une requête à un champ.
- **Autres fonctions (à vérifier avant usage) :** identifiants numériques (`DigitalCredential`), saisie assistée liée à une vue.
- **Restore Credentials (1.5.0) :** `CreateRestoreCredentialRequest`, `GetRestoreCredentialOption`, `RestoreCredential` pour reprendre la session sur un nouvel appareil (avec `BackupAgent`) : détails **à vérifier** avant usage.
- **Accessibilité :** la feuille système est accessible (TalkBack) ; fournir une alternative visible si elle est refusée (bouton, saisie classique), messages d'erreur localisés et annoncés (`liveRegion`), cibles tactiles ≥ 48 dp, bouton Google conforme à la charte.
- **Confidentialité / sécurité :** aucun mot de passe ou jeton en clair dans les logs ni dans `SharedPreferences` ; la session (jeton d'accès/rafraîchissement) se stocke avec Keystore (voir `developer-android-lib-keystore` si présente et `security-mobile-audit`). Credential Manager n'est pas un coffre de session. Passkeys : défi serveur à usage unique.

## Déroulé
1. Choisir les méthodes ; configurer serveur (WebAuthn, validation des jetons Google) et Digital Asset Links.
2. Ajouter les dépendances, le `meta-data` `asset_statements` et l'ID client via la configuration de build.
3. Isoler Credential Manager derrière un `CredentialAuthenticator` (interface injectable) ; le `ViewModel` ne touche pas au contexte.
4. Implémenter création, connexion, déconnexion et mapper toutes les exceptions en états d'UI localisés.
5. Tester sur un appareil réel avec compte Google, écran de verrouillage et gestionnaire de mots de passe (émulateur : mêmes exceptions, mais Play services à jour requis).

## Format de sortie
Code Kotlin (authentificateur + `ViewModel` + écran Compose) + `assetlinks.json` à fournir au serveur + extrait de manifeste/`strings.xml` + checklist serveur (validation défi, origine, jeton Google, nonce) + points à valider sur appareil.

## Règles de qualité
- **La vérification de l'identité et l'autorisation restent côté serveur** (défi, signature, jeton d'ID, droits) : aucune règle métier dupliquée côté client.
- **Cache local d'abord** pour les données utilisateur affichées après connexion (profil en cache, rafraîchi en arrière-plan) ; voir `developer-front-cache`.
- Tous les textes (boutons, erreurs, explications) dans `strings.xml`.
- Aucun secret (secret client OAuth, clés de signature, mot de passe) en clair dans le dépôt ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Pas de Play services / appareil sans fournisseur :** `…UnsupportedException` / `…ProviderConfigurationException` / `NoCreateOptionException` → repli sur connexion classique par serveur ; documenter l'alternative AOSP : le fournisseur de la plateforme existe sur Android 14+ (non détaillé : **à vérifier**).
- **Émulateur vs appareil :** mêmes exceptions, mais le comportement de l'écran de verrouillage et des comptes est à valider sur appareil.
- **Dépréciations :** Google Sign-In, One Tap, Smart Lock for Passwords et FIDO2 locaux sont remplacés par Credential Manager (guides de migration officiels). `credentials-e2ee` est déprécié (1.0.0-alpha03). `IdentityCredential` est déprécié (1.5.0-rc01).
- **Annulation :** ne pas relancer automatiquement après `…CancellationException`.

## Exemples pratiques (non compilés)
```kotlin
class CredentialAuthenticator(appContext: Context, private val webClientId: String) {
    private val credentialManager = CredentialManager.create(appContext)

    suspend fun signIn(activityContext: Context, passkeyRequestJson: String): AuthResult {
        val nonce = generateSecureRandomNonce()
        val request = GetCredentialRequest.Builder()
            .addCredentialOption(GetPasswordOption())
            .addCredentialOption(GetPublicKeyCredentialOption(requestJson = passkeyRequestJson))
            .addCredentialOption(
                GetGoogleIdOption.Builder()
                    .setFilterByAuthorizedAccounts(true)
                    .setServerClientId(webClientId)
                    .setNonce(nonce)
                    .build()
            )
            .build()
        return try {
            val result = credentialManager.getCredential(MutableContextWrapper(activityContext), request)
            when (val c = result.credential) {
                is PublicKeyCredential -> AuthResult.Passkey(c.authenticationResponseJson)
                is PasswordCredential -> AuthResult.Password(c.id, c.password)
                is CustomCredential ->
                    if (c.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL)
                        AuthResult.Google(GoogleIdTokenCredential.createFrom(c.data).idToken, nonce)
                    else AuthResult.Failure(AuthError.Unknown)
                else -> AuthResult.Failure(AuthError.Unknown)
            }
        } catch (e: GetCredentialCancellationException) {
            AuthResult.Failure(AuthError.Cancelled)
        } catch (e: NoCredentialException) {
            AuthResult.Failure(AuthError.NoCredential) // proposer le bouton Google / inscription
        } catch (e: GetCredentialException) {
            AuthResult.Failure(AuthError.Other)
        }
    }

    private fun generateSecureRandomNonce(byteLength: Int = 32): String {
        val bytes = ByteArray(byteLength).also { SecureRandom().nextBytes(it) }
        return Base64.encodeToString(bytes, Base64.NO_WRAP or Base64.URL_SAFE or Base64.NO_PADDING)
    }
}
// Compose : onClick = { scope.launch { viewModel.onResult(authenticator.signIn(activity, json)) } }
// AuthResult / AuthError : types du projet ; la vérification des réponses se fait sur le serveur.
```

## Sources (consultées le 2026-11-28)
- https://developer.android.com/identity/sign-in/credential-manager ; https://developer.android.com/identity/credential-manager/prerequisites
- https://developer.android.com/identity/passkeys/create-passkeys ; https://developer.android.com/identity/passkeys/sign-in-with-passkeys
- https://developer.android.com/identity/sign-in/credential-manager-siwg ; https://developer.android.com/identity/sign-in/credential-manager-siwg-implementation
- https://developer.android.com/identity/sign-in/credential-manager-troubleshooting-guide
- https://developer.android.com/jetpack/androidx/releases/credentials ; https://developers.google.com/identity/android-credential-manager/releases ; https://dl.google.com/android/maven2/com/google/android/libraries/identity/googleid/googleid/maven-metadata.xml
- https://developer.android.com/build/releases/about-agp ; https://developer.android.com/about/versions/17 (niveaux d'API, `compileSdk` : à vérifier)
- Non consultés : référence de classes `androidx.credentials` (noms exacts de `registrationResponseJson`, `CreatePasswordRequest`, `ClearCredentialStateRequest`), pages Restore Credentials, WebView, autofill et fournisseur de plateforme. Référence : androidx.credentials 1.6.0 (alpha 1.7.0-alpha03 ignorée), doc de novembre 2026. Exemple non compilé : à faire valider par `developer-android` avec un serveur de test.
