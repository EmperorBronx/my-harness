---
name: using-naturallanguage-in-swift
description: Guides the use of the native Natural Language framework in Swift 6—NLLanguageRecognizer, NLTokenizer, NLTagger (parts of speech, entities, sentiment), NLEmbedding and NLContextualEmbedding, NLModel with Core ML and NLGazetteer. Use when a feature detects language, tokenizes, tags or compares meaning of text on device on iOS 17+.
---

# Utiliser Natural Language en Swift 6

## Objectif principal
Fournir à `developer-swift` l'analyse linguistique locale (langue, mots, entités, similarité sémantique) avec Natural Language, en Swift 6 strict. Le texte analysé est souvent personnel : traitement local, sans journalisation.

## Déclencheurs
- Détecter la langue d'un texte, découper en mots/phrases, extraire noms/lieux/personnes.
- Similarité sémantique (embeddings), classification avec un modèle Core ML (`NLModel`).

## Données d'entrée
- **Obligatoire :** tâche (langue, tokenisation, étiquetage, similarité) et langues visées.
- **Optionnel :** modèle personnalisé, iOS minimal (défaut : 17).

## Disponibilité
- `import NaturalLanguage` ; framework **iOS 12.0** ; `NLLanguageRecognizer`, `NLTagger`, `NLTokenizer`, `NLModel`, `NLTagScheme` iOS 12.0 ; `NLEmbedding`, `NLGazetteer` iOS 13.0 ; **`NLContextualEmbedding` iOS 17.0** (confirmés).
- Aucune permission ni clé `Info.plist` ; certains modèles/ressources de langue peuvent être téléchargés par le système (à vérifier).

## Instructions de fonctionnement
- **Langue :** `NLLanguageRecognizer.dominantLanguage(for:)` (confirmé) ou instance + `processString(_:)`/`languageHypotheses(withMaximum:)` (noms à vérifier).
- **Tokenisation :** `NLTokenizer(unit: .word)` puis `string`, `enumerateTokens(in:)` ; unités mot/phrase/paragraphe (à vérifier).
- **Étiquetage :** `NLTagger(tagSchemes: [.nameType, .lexicalClass, .sentimentScore])` ; `enumerateTags(in:unit:scheme:options:using:)` (à vérifier) ; **définir la langue** si connue (`setLanguage(_:range:)`).
- **Embeddings :** `NLEmbedding.wordEmbedding(for:)`/`sentenceEmbedding(for:)` (noms à vérifier) pour distance/voisins ; `NLContextualEmbedding` (iOS 17) : modèle contextuel dont les assets doivent être disponibles (`hasAvailableAssets`/`requestAssets`, à vérifier).
- **Modèles :** `NLModel(mlModel:)` avec un modèle Create ML (classification de texte) (à vérifier) ; `NLGazetteer` pour listes de termes.
- **Swift 6 :** les objets d'analyse sont mutables et non `Sendable` : créer l'instance dans la fonction ou dans un acteur `TextAnalyzer`, retourner des `struct` `Sendable`. Traiter les longs textes hors `@MainActor`.
- **Accessibilité :** utile pour l'accessibilité (langue de lecture via `accessibilityLanguage`, à vérifier) ; ne pas déduire l'état de l'utilisateur d'un score de sentiment sans prudence.
- **Confidentialité :** analyse locale ; ne pas journaliser le texte ; ne pas envoyer sans consentement.

## Déroulé
1. Choisir la fonction la plus simple (langue, tokens, tags).
2. Spécifier la langue quand connue ; traiter hors principal.
3. Retourner des valeurs simples ; tester multilingue (français, cas limites, texte court).

## Format de sortie
Service Swift 6 (acteur) + types résultat `Sendable` + langues testées.

## Règles de qualité
- Aucune décision métier fondée uniquement sur une analyse linguistique locale ; règles et validations côté serveur.
- Résultats mis en cache si coûteux ; l'UI affiche le texte brut d'abord.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Langue non reconnue/texte trop court :** valeur `nil`/`undetermined` → repli.
- **Assets absents (embeddings) :** désactiver ou demander le téléchargement.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import NaturalLanguage

func detectedLanguage(of text: String) -> String? {
    NLLanguageRecognizer.dominantLanguage(for: text)?.rawValue
}

func words(in text: String) -> [String] {
    let tokenizer = NLTokenizer(unit: .word)
    tokenizer.string = text
    return tokenizer.tokens(for: text.startIndex..<text.endIndex).map { String(text[$0]) }
}
```
`tokens(for:)` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/naturallanguage (+ `/nllanguagerecognizer`, `/nllanguagerecognizer/dominantlanguage(for:)`, `/nltokenizer`, `/nltagger`, `/nltagscheme`, `/nlembedding`, `/nlcontextualembedding`, `/nlmodel`, `/nlgazetteer`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
