---
name: using-biometric-in-android
description: Guides the use of AndroidX Biometric (androidx.biometric) in Kotlin and Jetpack Compose—BiometricManager availability checks, BiometricPrompt, authenticators, CryptoObject bound to Android Keystore keys, and the new activity-result API. Use when a feature unlocks content or authorizes a sensitive action with fingerprint, face or device credentials on Android.
---

# Utiliser BiometricPrompt (androidx.biometric) en Kotlin

## Objectif principal
Fournir à `developer-android` les API de `androidx.biometric` confirmées par la documentation pour vérifier la disponibilité de la biométrie, afficher l'invite système et lier une opération cryptographique à l'authentification. **La biométrie confirme la présence de l'utilisateur sur l'appareil ; elle ne remplace pas l'autorisation serveur.**

## Déclencheurs
- Déverrouillage d'un écran, ré-authentification avant une action sensible (paiement, export).
- Clé Keystore à usage conditionné par l'authentification (voir `developer-android-lib-keystore`).
- Migration depuis `FingerprintManager` (déprécié) ou `setDeviceCredentialAllowed`.

## Données d'entrée
- **Obligatoire :** action protégée et niveau requis (biométrie forte seule, ou avec code de l'appareil).
- **Optionnel :** `minSdk` (défaut projet 26), `compileSdk` (hypothèse 36 ; 37 requis si l'on adopte 1.4.0-rc01 compilée en 37, à vérifier), besoin de `CryptoObject`.

## Disponibilité
- **Coordonnées Gradle** (page consultée le 2026-11-28) :
  - `androidx.biometric:biometric` : **stable 1.1.0** (27/01/2021) ; **1.4.0-rc01** (18/11/2026), 1.4.0-beta01 (04/11/2026).
  - `androidx.biometric:biometric-compose` : 1.4.0-beta01 (pas de stable) ; fournit `rememberAuthenticationLauncher`.
  - `androidx.biometric:biometric-ktx` : uniquement 1.2.0-alpha05 / 1.4.0-alpha02, **remplacé par `registerForAuthenticationResult()` en 1.4.0-alpha03** (ne pas l'adopter). Le bloc Gradle de la page est incohérent (`biometric-ktx` annoncé avec la version 1.4.0-alpha02) : se fier aux tableaux de versions.
  - Choix recommandé : stable **1.1.0** (API `BiometricPrompt` classique, ci-dessous) ; la 1.4 apporte l'API « activity-result », Compose, plusieurs options de repli (Android 36.1), mais n'est pas stable : décision à valider avec l'utilisateur.
- **minSdk :** la 1.0.0 offre un support complet jusqu'à Android 6.0 (API 23) ; le `minSdk` par défaut AndroidX est passé à 23 (1.4.0-alpha05) : compatible avec 26. **Écarts :** `DEVICE_CREDENTIAL` et `BIOMETRIC_STRONG or DEVICE_CREDENTIAL` ne sont pas pris en charge sur API 29 et moins (doc) : vu `minSdk 26`, tester ces combinaisons sur API 26-29 ; utiliser `KeyguardManager.isDeviceSecure()` pour détecter un verrouillage d'écran sur API 29 et moins.
- **Catalogue (exemple, non compilé) :** `androidx-biometric = { module = "androidx.biometric:biometric", version = "1.1.0" }`.
- **Manifeste / permissions :** aucune permission confirmée par la page consultée (les anciennes `USE_BIOMETRIC` / `USE_FINGERPRINT` ne sont pas mentionnées : **à vérifier** dans la référence ; la bibliothèque peut fusionner ses propres entrées). Aucun secret ni clé d'API.

## Instructions de fonctionnement
- **Authenticateurs** (`BiometricManager.Authenticators`) : `BIOMETRIC_STRONG` (classe 3), `BIOMETRIC_WEAK` (classe 2), `DEVICE_CREDENTIAL` (code, schéma, mot de passe). Se combinent avec `or`.
- **Disponibilité :** `BiometricManager.from(context).canAuthenticate(authenticators)` → `BIOMETRIC_SUCCESS`, `BIOMETRIC_ERROR_NO_HARDWARE`, `BIOMETRIC_ERROR_HW_UNAVAILABLE`, `BIOMETRIC_ERROR_NONE_ENROLLED` (proposer l'inscription avec `Settings.ACTION_BIOMETRIC_ENROLL` et `EXTRA_BIOMETRIC_AUTHENTICATORS_ALLOWED`). Autres statuts mentionnés dans les notes : `BIOMETRIC_STATUS_UNKNOWN`, `BIOMETRIC_ERROR_UNSUPPORTED`.
- **Invite :** `BiometricPrompt(activity, ContextCompat.getMainExecutor(context), AuthenticationCallback)` avec `onAuthenticationSucceeded(result)`, `onAuthenticationError(code, msg)`, `onAuthenticationFailed()` ; `PromptInfo.Builder().setTitle(...).setSubtitle(...).setAllowedAuthenticators(...)` puis `authenticate(promptInfo)`. Le constructeur est appelé tôt dans le cycle de vie (Activity/Fragment) dans l'API classique.
- **Règle bloquante :** `setNegativeButtonText()` et `DEVICE_CREDENTIAL` dans `setAllowedAuthenticators` sont **incompatibles** ; si `DEVICE_CREDENTIAL` est absent, le texte du bouton négatif est obligatoire. `setConfirmationRequired(false)` n'est qu'un indice (action à faible risque). `result.authenticationType` indique le mode utilisé.
- **Clé Keystore liée :** `KeyGenParameterSpec.Builder(...).setUserAuthenticationRequired(true)` ; `setInvalidatedByBiometricEnrollment(true)` (API 24+, vrai par défaut pour biométrie seule) ; `Cipher.init(...)` puis `authenticate(promptInfo, BiometricPrompt.CryptoObject(cipher))` et `result.cryptoObject?.cipher?.doFinal(...)` dans le succès (usage par opération). Clé « durée de validité » : `setUserAuthenticationParameters(duration, authenticators)` ; **dans ce mode ne pas passer de `CryptoObject`** et accepter `DEVICE_CREDENTIAL`. Auth par usage : durée 0. Capturer `UserNotAuthenticatedException` (relancer l'invite) et `KeyPermanentlyInvalidatedException` (à vérifier dans la référence : régénérer la clé et rétablir la session côté serveur).
- **Nouvelle API (1.4.0-alpha03 et plus, non stable) :** `registerForAuthenticationResult()` → `AuthenticationResultLauncher` ; entrées `AuthenticationRequest` (`BiometricRequest`, `CredentialRequest`), sorties `AuthenticationResult` ; Compose : `rememberAuthenticationLauncher` (module `biometric-compose`). Signatures exactes : **à vérifier** avant adoption.
- **Coroutines / Flow :** encapsuler dans une `suspend fun` via `suspendCancellableCoroutine` (callback → résultat typé `sealed interface BiometricOutcome`) ; ne pas bloquer le thread principal ; relancer `CancellationException` ; annuler avec `cancelAuthentication()` (à vérifier) si la coroutine est annulée.
- **Compose :** l'invite exige une `FragmentActivity` (API classique) : vérifier que l'activité hôte hérite de `FragmentActivity` ; état dans un `ViewModel` (`Idle`, `Prompting`, `Authenticated`, `Error(@StringRes)`) ; déclencher l'invite sur événement utilisateur, pas dans la composition.
- **Accessibilité (TalkBack) :** l'invite est un composant système déjà accessible ; fournir un point d'entrée avec libellé explicite (« Déverrouiller par empreinte ou visage », via `strings.xml`) et une alternative (code d'accès de l'app/serveur ou code de l'appareil) pour les utilisateurs ne pouvant ou ne voulant pas utiliser la biométrie.
- **Confidentialité :** aucune donnée biométrique n'est accessible à l'app ; ne rien conserver de plus qu'un état « authentifié » éphémère.

## Déroulé
1. Définir le niveau requis ; choisir les authenticateurs et traiter l'écart API ≤ 29.
2. Appeler `canAuthenticate` ; gérer chaque statut (inscription, indisponible, absent).
3. Afficher l'invite ; traiter succès / erreur / échec / annulation.
4. Si une clé est liée : générer la clé Keystore (voir `developer-android-lib-keystore`), `CryptoObject`.
5. Tester avec un faux `BiometricAuthenticator` ; valider sur appareil réel (empreinte et visage) et émulateur.

## Format de sortie
Code Kotlin (interface `BiometricAuthenticator`, implémentation, ViewModel, composable) + dépendance + liste des cas de test manuels.

## Règles de qualité
- **Décision d'autorisation côté serveur :** un succès biométrique local ne donne aucun droit ; l'action sensible est validée par le serveur (jeton de session, ré-authentification serveur). Les gardes biométriques locaux se contournent sur appareil compromis.
- Cache local d'abord pour les données distantes déverrouillées (serveur source de vérité) ; textes de l'invite (titre, sous-titre, bouton négatif) dans `strings.xml` ; aucune règle métier dupliquée ; aucun secret en clair.
- Aucune API non confirmée ; exemples « non compilés ».

## Gestion des exceptions
- **Verrouillage temporaire / définitif, `ERROR_HW_UNAVAILABLE` :** message localisé et repli.
- **Aucun verrouillage d'écran :** proposer d'en configurer un ; ne pas activer la fonction.
- **Appareil Android 10 : comportements particuliers** (annulation lors du repli PIN, notes 1.2.0-alpha04) ; certains appareils classe 2 signalés pour les clés cryptographiques (notes 1.0.0-rc02) : valider sur appareils réels.
- **Dépréciations :** `FingerprintManager` (déprécié), `setDeviceCredentialAllowed` (remplacé par `setAllowedAuthenticators`), `androidx.core.hardware.fingerprint.FingerprintManagerCompat` (devenu sans effet en 1.4.0-alpha05), `biometric-ktx` (remplacé).
- **Émulateur :** enregistrement d'une empreinte virtuelle nécessaire ; comportement non représentatif du matériel.

## Exemples pratiques (non compilés)
```kotlin
sealed interface BiometricOutcome {
    data object Success : BiometricOutcome
    data class Error(val code: Int) : BiometricOutcome
}

suspend fun FragmentActivity.authenticate(
    title: String,
    subtitle: String,
): BiometricOutcome = suspendCancellableCoroutine { cont ->
    val prompt = BiometricPrompt(
        this,
        ContextCompat.getMainExecutor(this),
        object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                if (cont.isActive) cont.resume(BiometricOutcome.Success)
            }
            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                if (cont.isActive) cont.resume(BiometricOutcome.Error(errorCode))
            }
        },
    )
    val info = BiometricPrompt.PromptInfo.Builder()
        .setTitle(title) // issu de strings.xml
        .setSubtitle(subtitle)
        .setAllowedAuthenticators(BIOMETRIC_STRONG or DEVICE_CREDENTIAL)
        .build()
    prompt.authenticate(info)
    cont.invokeOnCancellation { prompt.cancelAuthentication() }
}
```
(`onAuthenticationFailed` n'est pas surchargé : l'invite reste affichée après une tentative refusée.) Faire vérifier la compilation par `developer-android`.

## Sources (consultées le 2026-11-28 ; rédigé sur androidx.biometric 1.1.0 stable / 1.4.0-rc01)
- https://developer.android.com/jetpack/androidx/releases/biometric
- https://developer.android.com/identity/sign-in/biometric-auth
- https://developer.android.com/privacy-and-security/keystore
