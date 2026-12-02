---
name: using-litert-and-genai-in-android
description: Guides on-device machine learning and generative AI on Android in Kotlin—LiteRT (successor of TensorFlow Lite, CompiledModel and Interpreter APIs) for custom models, and ML Kit GenAI APIs backed by Gemini Nano through AICore (summarization, rewriting, proofreading, prompt). Use when a feature runs a custom model on device or needs on-device generative text; cloud LLM calls belong to the server.
---

# Utiliser LiteRT et ML Kit GenAI (Gemini Nano) en Kotlin

## Objectif principal
Choisir et intégrer l'inférence locale : modèle personnalisé (LiteRT) ou génération intégrée à l'appareil (ML Kit GenAI/AICore), avec dégradation sûre. Équivalents Swift : CoreML (→ LiteRT) et FoundationModels (→ ML Kit GenAI).

## Déclencheurs
- Classification, détection, recommandation avec un modèle `.tflite` embarqué.
- Résumé, réécriture, correction, prompt libre sur l'appareil (confidentialité, hors ligne).
- OCR/traduction prêts à l'emploi : `developer-android-lib-ml-kit`.
- LLM distant : appel via le serveur de l'app (clé jamais dans le client).

## Données d'entrée
- **Obligatoire :** tâche, modèle ou fonction GenAI, appareils cibles.
- **Optionnel :** `minSdk`, accélérateur (GPU/NPU), langues, volume d'entrée.

## Disponibilité
- **LiteRT :** `com.google.ai.edge.litert:litert` (exemples **2.1.0** ; le tableau Android cité indique **2.1.6**, 2026-07-07, `minSdk` 23 : **à confirmer**). Migration depuis `org.tensorflow:tensorflow-lite` : changer la dépendance (API `Interpreter` conservée) ; API recommandée pour GPU/NPU : `CompiledModel`. LiteRT dans le runtime Play Services : toujours `play-services-tflite` (**à vérifier**).
- **ML Kit GenAI :** `com.google.mlkit:genai-summarization:1.0.0-beta1` (confirmé pour la synthèse ; langues anglais, japonais, coréen ; entrée article > 400 caractères). Coordonnées des API proofreading, rewriting, prompt, image description : **à vérifier** (non trouvées). S'appuie sur l'application système **AICore** (Gemini Nano) ; appareils pris en charge limités (liste constructeurs/modèles variable, **à vérifier**).
- Aucune permission manifeste connue ; aucune clé d'API pour l'inférence locale.

## Instructions de fonctionnement
- **LiteRT :** charger le modèle depuis `assets` (taille APK/Play Asset Delivery : `developer-android-delivery`), inférence **hors thread principal**, réutiliser l'interpréteur, libérer (`close()`). Entrées/sorties typées, normalisation identique à l'entraînement.
- **GenAI (flux général) :** créer le client de la fonction (ex. `Summarizer`) → vérifier la disponibilité et **télécharger la fonction** si nécessaire → construire la requête → inférence en streaming ou non. Erreur « occupé » en cas d'abus : réessayer avec attente exponentielle ; inférence permise **uniquement quand l'app est au premier plan**.
- **Repli obligatoire :** si l'appareil ne supporte pas GenAI (ou refuse), proposer un chemin sans IA ou un appel serveur choisi par l'utilisateur ; ne jamais bloquer la fonction essentielle.
- **Compose :** état (disponibilité, téléchargement, flux de tokens) hissé dans le `ViewModel` ; afficher le texte en streaming avec `collectAsStateWithLifecycle` ; bouton d'annulation (coroutine annulée).
- **Contenu généré :** étiqueter comme généré par IA, permettre édition/rejet ; ne jamais exécuter ni envoyer sans validation utilisateur ; prudence sur contenus sensibles/santé/finance.
- **Accessibilité :** texte streamé annoncé de façon non intrusive (`liveRegion = Polite`) ; contrôles clairs.

## Déroulé
1. Choisir LiteRT (modèle perso) ou GenAI (fonction prête) ; vérifier appareils cibles.
2. Gérer disponibilité, téléchargement, repli.
3. Implémenter l'inférence hors thread principal, streaming si utile.
4. Tester sur appareils compatibles/non compatibles, mémoire, batterie.

## Format de sortie
Dépendances, wrapper `suspend`/`Flow`, `ViewModel`, composable, matrice « appareil → comportement ».

## Règles de qualité
- **Cache local d'abord :** conserver les résultats (résumé, classification) en local (Room) ; recalculer seulement si le contenu a changé ; synchroniser avec le serveur si utile.
- Textes dans `strings.xml` ; décisions métier (modération, droits, tarification) côté serveur — le modèle local assiste, ne décide pas ; **aucune clé d'API LLM en dur** (passer par le serveur) ; données personnelles traitées localement, consentement avant tout envoi.

## Gestion des exceptions
- **Fonction non disponible / AICore absent / appareil non supporté :** repli sans IA.
- **Quota/occupé :** attente + réessai ; **arrière-plan :** inférence refusée.
- **Émulateur vs appareil :** GenAI non attendu sur émulateur ; performances LiteRT (GPU/NPU) à valider sur appareil.
- **Dépréciations :** `org.tensorflow:tensorflow-lite` → LiteRT (l'API Task Library et Model Maker ne migrent pas selon la doc).
- **Alternatives :** Gemini via serveur (décision utilisateur) ; ML Kit pour les tâches classiques.

## Exemples pratiques (non compilés)
```kotlin
interface OnDeviceSummarizer {
    suspend fun isAvailable(): Boolean
    fun summarize(text: String): Flow<String> // flux de morceaux (streaming)
}
// Implémentation : client `Summarizer` de com.google.mlkit:genai-summarization ; noms exacts de classes
// (SummarizerOptions, SummarizationRequest…) à vérifier dans https://developers.google.com/ml-kit/genai/summarization/android
```
Interface seulement : l'implémentation exige la vérification des signatures (non confirmées ici) par `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/ai/gemini-nano/ml-kit-genai et https://developers.google.com/ml-kit/genai/summarization/android (via recherche : AICore, streaming, limites, `genai-summarization:1.0.0-beta1`)
- https://developers.google.com/edge/litert/migration et https://developers.google.com/edge/litert/android (via recherche : coordonnées, 2.1.x, migration)
- Non consultées (à vérifier) : coordonnées et classes des autres API GenAI, API Prompt, `CompiledModel`.
- Référence : LiteRT 2.1.x, ML Kit GenAI bêta.
