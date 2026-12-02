---
name: using-android-keystore-in-android
description: Guides secure local key storage and encryption on Android in Kotlin with the Android Keystore system (KeyGenParameterSpec, AES-GCM, StrongBox, user-authenticated keys) and explains the deprecated androidx.security:security-crypto library and its replacements. Use when a feature must encrypt local data, protect session tokens or sign data with hardware-backed keys, or migrate off EncryptedSharedPreferences.
---

# Utiliser Android Keystore et le chiffrement local en Kotlin

## Objectif principal
Fournir à `developer-android` les pratiques confirmées par la documentation pour générer des clés non exportables, chiffrer des données locales et lier l'usage d'une clé à l'authentification de l'utilisateur, en tenant compte de la **dépréciation de `androidx.security:security-crypto`**.

## Déclencheurs
- Chiffrer un fichier, un jeton de session ou une base locale ; stocker un secret côté appareil.
- Signer des données avec une clé matérielle ; attestation de clé.
- Migrer depuis `EncryptedSharedPreferences` / `EncryptedFile` / `MasterKey`.

## Données d'entrée
- **Obligatoire :** donnée à protéger et menace visée (appareil perdu, malware, sauvegarde).
- **Optionnel :** `minSdk` (défaut projet 26), `compileSdk` (hypothèse 36), besoin d'authentification utilisateur par usage, besoin StrongBox.

## Disponibilité
- **État de `androidx.security:security-crypto` (confirmé le 2026-11-28) :** **toutes les API sont dépréciées** depuis 1.1.0-alpha07 / beta01, et dans la **stable 1.1.0 (30/07/2025)** ; la doc de cryptographie précise qu'**il n'y aura plus de version**. Remplacement indiqué par les notes de version : « API de plateforme existantes et usage direct d'Android Keystore ». **Ne pas adopter** `security-crypto` ni `security-crypto-ktx` dans un nouveau code ; pour un code existant, planifier la migration (voir Exceptions).
- **Android Keystore :** API de plateforme (aucune dépendance Gradle). Fournisseur `AndroidKeyStore` (API 18+, doc) ; avec `minSdk 26` toutes les API ci-dessous du guide sont disponibles, sauf :
  - `setIsStrongBoxBacked(true)` : Android 9 (API 28)+ et appareil avec `PackageManager.FEATURE_STRONGBOX_KEYSTORE` ; **écart** sur API 26-27.
  - `KeyInfo.securityLevel` : si `targetSdk` ≥ 29 ; sinon `isInsideSecurityHardware()`.
  - `setInvalidatedByBiometricEnrollment` : API 24+. `setUserAuthenticationParameters(duration, authenticators)` : niveau d'API exact non confirmé par le texte consulté (**à vérifier**, vraisemblablement API 30+ ; prévoir une alternative pour API 26-29).
- **Tink :** la doc de sécurité cite « Tink Java » (https://github.com/tink-crypto/tink-java) pour chiffrer des clés stockées. Tink est un projet open source Google, mais il n'est **ni AndroidX ni SDK Android** : coordonnées Gradle, version et intégration `AndroidKeysetManager` **non vérifiées** (pages Tink consultées en 404). Pour l'ajouter : **le signaler au manager, décision de l'utilisateur** (dépendance externe).
- **Manifeste / permissions :** aucune. Sauvegardes : le Keystore n'est pas sauvegardé ; exclure les fichiers chiffrés de la sauvegarde automatique (`android:fullBackupContent` / règles d'extraction de données, à vérifier avec `developer-android-params`), sinon ils deviendront illisibles après restauration.
- Aucune clé d'API ni secret dans le dépôt : le Keystore sert à **protéger des secrets générés ou reçus à l'exécution**, pas à embarquer des secrets.

## Instructions de fonctionnement
- **Algorithmes recommandés (doc cryptographie) :** `AES/GCM/NoPadding` avec clés 256 bits (ou CBC), SHA-2, HMAC SHA-2, `SHA256withECDSA`. Ne spécifier un fournisseur que pour Keystore (`"AndroidKeyStore"`) ; ne pas demander `"BC"` (Bouncy Castle déprécié) ; fournisseur `Crypto` supprimé (API 28) ; toujours un IV explicite pour les chiffrements par mot de passe.
- **Génération :** `KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")` + `init(KeyGenParameterSpec.Builder(alias, PURPOSE_ENCRYPT or PURPOSE_DECRYPT)...build())` + `generateKey()`. Paires : `KeyPairGenerator` (`KEY_ALGORITHM_EC`, `PURPOSE_SIGN or PURPOSE_VERIFY`, `setDigests`). Les autorisations d'une clé ne peuvent plus être modifiées après création.
- **Lecture :** `KeyStore.getInstance("AndroidKeyStore").apply { load(null) }` puis `getKey(alias, null)` / `getEntry(alias, null)`.
- **Authentification requise :** `setUserAuthenticationRequired(true)` ; modes : durée de validité ou par opération (via `BiometricPrompt` + `CryptoObject`, voir `developer-android-lib-biometric`). Une clé biométrie seule est invalidée à l'ajout d'une empreinte sauf `setInvalidatedByBiometricEnrollment(false)`.
- **Matériel :** la clé peut résider dans le TEE ou StrongBox ; StrongBox est plus lent et limité (RSA 2048, AES 128/256, ECDSA P-256, HMAC-SHA256…) : à réserver aux menaces physiques ; attraper `StrongBoxUnavailableException` et régénérer sans StrongBox. Vérifier avec `KeyInfo` (`KeyFactory`/`SecretKeyFactory.getKeySpec`, à vérifier).
- **Threads :** les opérations Keystore peuvent être lentes : les exécuter hors du thread principal (`withContext(ioDispatcher)` avec dispatcher injecté) ; `StrictMode` aide à les repérer.
- **Format de stockage :** stocker `iv` (12 octets pour GCM, longueur à vérifier) concaténé au chiffré ; fichiers via `AtomicFile` ou `DataStore` avec sérialiseur chiffrant (DataStore : **à vérifier**, non couvert par les sources consultées).
- **Compose :** aucun composant ; exposer un `SecureStore` suspendu via le `ViewModel` ; ne jamais afficher de secret dans l'état UI ; `FLAG_SECURE` pour les écrans montrant des secrets (à vérifier selon cas).
- **Accessibilité :** sans interface propre ; les invites d'authentification sont celles de `BiometricPrompt` ; prévoir un message localisé quand une clé est invalidée (« Reconnectez-vous »).

## Déroulé
1. Qualifier la donnée : si le serveur peut la redonner, ne pas la stocker (cache local seulement pour la disponibilité hors ligne) ; ne stocker que ce qui est nécessaire.
2. Choisir : Keystore direct (AES-GCM) ; ajouter l'authentification utilisateur si l'enjeu le justifie.
3. Implémenter `SecureStore` (interface + implémentation), gestion de l'invalidation et de la restauration.
4. Exclure les fichiers de la sauvegarde ; tester (fonction pure autour du Keystore, faux `SecureStore`) ; valider sur appareil réel (TEE/StrongBox).

## Format de sortie
Code Kotlin (`SecureStore`, génération de clé, chiffrement/déchiffrement) + règles de sauvegarde à ajouter + points à valider sur appareil.

## Règles de qualité
- **Le chiffrement local ne remplace pas l'autorisation serveur** : un jeton déchiffré reste vérifié par le serveur (expiration, révocation) ; aucune décision d'accès fondée sur une donnée locale seule.
- Cache local d'abord pour les données distantes (serveur source de vérité) ; le cache sensible est chiffré (voir `developer-front-cache`).
- Aucune règle métier dupliquée ; textes d'erreur dans `strings.xml` ; aucun secret ni clé en clair dans le dépôt, les logs ou les ressources.
- Aucune API non confirmée ; exemples « non compilés ».

## Gestion des exceptions
- **`KeyPermanentlyInvalidatedException` / `InvalidKeyException` / `UserNotAuthenticatedException`** : régénérer la clé, supprimer les données chiffrées, relancer l'authentification (noms et conditions précis : à vérifier dans la référence).
- **Restauration sur un nouvel appareil :** les clés Keystore ne suivent pas ; traiter l'absence de clé comme un déconnexion et reconstruire depuis le serveur.
- **Migration depuis `security-crypto` :** lire les anciennes données avec l'ancienne bibliothèque, les rechiffrer avec une clé Keystore (AES-GCM) ou les supprimer et resynchroniser depuis le serveur, puis retirer la dépendance. Procédure officielle détaillée : non trouvée (à vérifier).
- **Émulateur :** pas de matériel sécurisé réel ; StrongBox et attestation à tester sur appareil.
- **Dépréciations :** `androidx.security:security-crypto` (toutes API), fournisseur `"BC"`, fournisseur `Crypto`, `KeyInfo.isInsideSecurityHardware()` pour `targetSdk` ≥ 29 (utiliser `getSecurityLevel()`).

## Exemples pratiques (non compilés)
```kotlin
class KeystoreAesGcm(private val alias: String) {

    private val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    private fun secretKey(): SecretKey {
        (keyStore.getKey(alias, null) as? SecretKey)?.let { return it }
        val spec = KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            .apply { init(spec) }
            .generateKey()
    }

    /** Retourne iv + chiffré ; à appeler hors du thread principal. */
    fun encrypt(plain: ByteArray): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey()) // IV généré par le Keystore
        return cipher.iv + cipher.doFinal(plain)
    }

    fun decrypt(payload: ByteArray, ivLength: Int = 12): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            Cipher.DECRYPT_MODE,
            secretKey(),
            GCMParameterSpec(128, payload, 0, ivLength),
        )
        return cipher.doFinal(payload, ivLength, payload.size - ivLength)
    }
}
```
Les constantes `BLOCK_MODE_GCM`, `ENCRYPTION_PADDING_NONE`, `setKeySize` et `GCMParameterSpec` sont des API de plateforme usuelles mais **non reprises textuellement dans les pages consultées** : à vérifier dans la référence `KeyGenParameterSpec`/`KeyProperties`. Faire vérifier la compilation par `developer-android`.

## Sources (consultées le 2026-11-28 ; rédigé sur Android 16 / API 36 et security-crypto 1.1.0)
- https://developer.android.com/privacy-and-security/keystore
- https://developer.android.com/privacy-and-security/cryptography
- https://developer.android.com/jetpack/androidx/releases/security
- https://developer.android.com/topic/security/data (mention de Tink Java pour chiffrer des clés stockées)
- https://developer.android.com/identity/sign-in/biometric-auth (clés liées à l'authentification)
- Non récupérés (404) : pages Tink sur developers.google.com/tink.
