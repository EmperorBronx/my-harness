---
name: using-play-integrity-in-android
description: Guides the Google Play Integrity API on Android in Kotlin—standard request flow (prepare the token provider, request a token with a requestHash), server-side verdict decryption and verification, and how the client must never decide on its own. Use when a feature must attest that a request comes from a genuine app on a genuine device, for anti-abuse or fraud-sensitive actions.
---

# Utiliser Play Integrity (attestation d'app et d'appareil)

## Objectif principal
Obtenir un jeton d'intégrité signé et le faire **vérifier par le serveur**, qui seul décide. Équivalent Swift : DeviceCheck / App Attest.

## Déclencheurs
- Actions sensibles (connexion, paiement, création de compte, promotions) à protéger contre bots, apps modifiées, appareils compromis.
- Pas un contrôle d'accès : l'authentification reste `developer-android-lib-credentials` + serveur.

## Données d'entrée
- **Obligatoire :** action à protéger, serveur capable de vérifier le jeton, numéro de projet Google Cloud.
- **Optionnel :** `minSdk`, fréquence des demandes.

## Disponibilité
- Bibliothèque Play (`com.google.android.play:integrity`) : **coordonnée et version à vérifier** (non confirmées par les pages consultées). Nécessite Google Play Services/Play Store sur l'appareil, un projet Google Cloud lié à l'app dans la Play Console.
- Aucune permission manifeste connue. Le **numéro de projet Cloud** n'est pas un secret mais ne se range pas en dur dans le code : le lire d'une config du build (`BuildConfig`, `local.properties` non versionné) ; **la clé de déchiffrement/compte de service reste côté serveur**.

## Instructions de fonctionnement
- **Requête standard (deux étapes) :** (1) **préparer** le fournisseur de jetons (« warm-up ») longtemps avant le besoin, rappelable périodiquement : `IntegrityManagerFactory.createStandard(applicationContext)` puis `prepareIntegrityToken(PrepareIntegrityTokenRequest…)` avec le numéro de projet Cloud ; (2) **demander** le verdict pour une action, en passant un `requestHash` (condensé de la requête, renvoyé dans la réponse signée pour lier l'action). Noms exacts des classes Kotlin de la 2ᵉ étape : **à vérifier**. Une référence Unity signale `StandardIntegrityManager` déprécié au profit de `StandardIntegrityManagerV2` : équivalent Android **à vérifier**.
- **Serveur :** le jeton est transmis à l'API de l'app ; le serveur le décode/vérifie (doc « decrypt and verify », non consultée) et décide d'accepter, refuser ou demander une étape supplémentaire. Ne jamais vérifier ni déchiffrer le verdict dans l'app.
- **Verdicts :** nouveaux verdicts Android 13+ généralisés (annonce de décembre 2024, transition prévue en mai 2025) ; contenu précis du verdict : à vérifier.
- **Kotlin :** convertir les `Task` en coroutines (`await()` : à valider) ; échec = jeton absent, pas un refus ; retries bornés avec attente.
- **Compose :** aucun composant ; l'UI affiche un état « vérification… » puis le résultat serveur (succès/échec/défi).
- **Accessibilité :** messages d'échec clairs et non accusateurs (« appareil non pris en charge ») ; alternative de support.

## Déroulé
1. Lier le projet Cloud ; implémenter la vérification serveur.
2. Préparer le fournisseur au démarrage ; demander un jeton avec `requestHash` pour l'action.
3. Envoyer au serveur ; appliquer la décision serveur.
4. Tester : appareil standard, émulateur, app sideloadée.

## Format de sortie
Wrapper `suspend`, contrat d'API du jeton, schéma de décision serveur (sans clé).

## Règles de qualité
- **Cache local d'abord :** ne pas bloquer l'UI : afficher les données en cache ; le jeton ne protège que les écritures/actions sensibles.
- Textes dans `strings.xml` ; **toute décision (accepter/refuser) est côté serveur** ; aucun secret (clé de déchiffrement, compte de service) dans le dépôt ou l'app ; `security-mobile-audit` / `security-api-audit`.

## Gestion des exceptions
- **Play Services absents / erreur d'API :** repli défini par le serveur (défi, limitation) ; pas d'accès « grâce » silencieux.
- **Émulateur vs appareil :** verdicts différents sur émulateur/appareil racinés.
- **Dépréciations :** voir `StandardIntegrityManager` (à vérifier) ; l'ancienne requête « classique » n'a pas été consultée.
- **Alternatives :** aucune alternative officielle hors Play ; App Check Firebase (tiers/Firebase : décision utilisateur).

## Exemples pratiques
Aucun code : signatures Kotlin non confirmées. Flux : `createStandard` → `prepareIntegrityToken` → demande de jeton avec `requestHash = sha256(corps de la requête)` → envoi au serveur. À implémenter par `developer-android` d'après https://developer.android.com/google/play/integrity/standard.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/google/play/integrity/standard (via résultats de recherche : flux en deux étapes, `requestHash`, préparation)
- https://android-developers.googleblog.com/2024/12/making-play-integrity-api-faster-resilient-private.html (verdicts)
- Non consultées (à vérifier) : coordonnée Gradle, vérification serveur, API classique.
- Référence : Play Integrity API, Android 13+ pour les nouveaux verdicts.
