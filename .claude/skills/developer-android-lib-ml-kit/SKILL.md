---
name: using-ml-kit-in-android
description: Guides on-device ML Kit APIs on Android in Kotlin and Jetpack Compose—text recognition, barcode scanning, document scanner, translation with downloadable models, plus platform SpeechRecognizer for speech-to-text; unbundled Google Play services vs bundled artifacts, CameraX ImageAnalysis integration and permissions. Use when a feature reads text or codes from images, scans documents, translates text or transcribes speech.
---

# Utiliser ML Kit (vision, traduction) et SpeechRecognizer

## Objectif principal
Appliquer des modèles embarqués sans serveur ML. Équivalents Swift : Vision (texte, codes), NaturalLanguage (langue, traduction), Translation, Speech. Choix : **une seule skill** ML Kit + parole plateforme (familles proches, mêmes règles) ; l'IA générative et LiteRT sont dans `developer-android-lib-litert-genai`.

## Déclencheurs
- OCR, lecture de codes-barres/QR, numérisation de documents.
- Traduction hors ligne, identification de langue.
- Dictée/transcription (`SpeechRecognizer`).
- Flux caméra en direct : combiner avec `developer-android-lib-camerax` (`ImageAnalysis`, artefact `camera-mlkit-vision`).

## Données d'entrée
- **Obligatoire :** tâche (OCR, code, traduction, parole), langues/scripts.
- **Optionnel :** `minSdk`, mode embarqué ou via Play Services, volume de modèles.

## Disponibilité
- **Deux modes de distribution** : modèle *non embarqué* via Google Play Services (`com.google.android.gms:play-services-mlkit-*`, APK plus léger) ou *embarqué* (`com.google.mlkit:*`, APK plus lourd). Versions relevées (instantanés de notes de version, **à confirmer** sur https://developers.google.com/ml-kit/release-notes avant d'épingler) : `play-services-mlkit-barcode-scanning` 18.3.1, `play-services-mlkit-text-recognition` 19.0.1, `play-services-mlkit-document-scanner` 16.0.0, `com.google.mlkit:translate` 17.0.3, `com.google.mlkit:barcode-scanning` 17.3.0.
- `minSdk` par API : **à vérifier** (non relevé).
- Permissions : `CAMERA` si flux caméra (voir CameraX) ; `INTERNET` pour le téléchargement des modèles de traduction/Play Services ; **`RECORD_AUDIO`** pour `SpeechRecognizer`. Scanner de documents et scanner de codes via Play Services : sans permission caméra dans l'app selon la doc (**à vérifier**).
- Aucune clé d'API.

## Instructions de fonctionnement
- **Texte :** `TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)` (latin) ; autres scripts : options dédiées (à vérifier) ; entrée `InputImage` ; résultat via `Task` → à adapter en coroutine (`kotlinx-coroutines-play-services` `await()` — dépendance à valider, **à vérifier**).
- **Codes-barres :** client `BarcodeScanning` (+ options de formats) ou scanner Play Services ; filtrer les formats utiles.
- **Traduction :** `com.google.mlkit:translate` ; modèles par langue **téléchargés** à la demande (prévoir réseau/Wi-Fi, taille, suppression) ; identification de langue séparée (artefact **à vérifier**).
- **Parole (plateforme) :** `SpeechRecognizer.createSpeechRecognizer(context)` ou `createOnDeviceSpeechRecognizer(context)` (lève `UnsupportedOperationException` si `isOnDeviceRecognitionAvailable` est faux ; niveau d'API minimal **à vérifier**, 31 ou 33 selon les sources) ; appels sur le **thread principal** ; `RecognitionListener` ; permission `RECORD_AUDIO` demandée en contexte. `checkRecognitionSupport` (Android 13+ ?) : à vérifier.
- **Cycle de vie :** fermer les clients (`close()`) ; ne pas bloquer le thread principal ; limiter le débit d'analyse (`STRATEGY_KEEP_ONLY_LATEST`).
- **Compose :** état hissé (résultats, progression de téléchargement) dans le `ViewModel` ; surcouches (boîtes englobantes) avec transformation de coordonnées de l'aperçu (CameraX `coordinateTransformer`).
- **Accessibilité :** résultats OCR/traduction lisibles par TalkBack (texte, pas seulement des surcouches) ; alternative à la dictée (saisie clavier) ; ne pas lire à voix haute sans demande.

## Déroulé
1. Choisir modèle embarqué ou Play Services ; valider la taille d'APK.
2. Brancher l'entrée (image, caméra, micro) ; gérer permissions.
3. Exposer le résultat en `Flow`/`StateFlow` ; gérer erreurs et modèles manquants.
4. Tester langues, mauvaise lumière, hors ligne (modèles déjà téléchargés).

## Format de sortie
Dépendances du catalogue, wrapper `suspend`, `ViewModel`, composable de résultat, matrice de permissions.

## Règles de qualité
- **Cache local d'abord :** conserver le dernier résultat (texte reconnu, traduction) en local (Room) ; ne pas renvoyer l'image au serveur si le traitement local suffit.
- Textes dans `strings.xml` ; la validation métier d'un code/texte lu (prix, validité) se fait **côté serveur** ; aucune clé ni secret ; confidentialité : audio et images traités localement, consentement avant envoi.

## Gestion des exceptions
- **Modèle absent/non téléchargé :** message, téléchargement sur Wi-Fi, repli saisie manuelle.
- **Play Services absents :** utiliser la variante embarquée.
- **Émulateur vs appareil :** reconnaissance vocale et caméra limitées ; valider sur appareil.
- **Dépréciations :** ancienne API Firebase ML Kit (migration : https://developers.google.com/ml-kit/migration/android).
- **Alternatives :** LiteRT pour un modèle personnalisé ; aucune alternative officielle pour la traduction cloud sans dépendance (décision utilisateur).

## Exemples pratiques (non compilés)
```kotlin
suspend fun recognizeText(image: InputImage): String {
    val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    return try {
        recognizer.process(image).await().text // await() : kotlinx-coroutines-play-services (à valider)
    } finally {
        recognizer.close()
    }
}
```
Vérification (compilation, dépendance `await`) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developers.google.com/ml-kit/release-notes et https://developers.google.com/ml-kit/migration/android (versions, texte, via recherche)
- https://developer.android.com/reference/android/speech/SpeechRecognizer (via recherche ; niveau d'API à vérifier)
- Non consultées (à vérifier) : pages détaillées par API (barcode, document scanner, translate, language-id).
- Référence : ML Kit, Android 13+ pour certaines fonctions vocales.
