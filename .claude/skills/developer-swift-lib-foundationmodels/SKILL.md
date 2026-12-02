---
name: using-foundationmodels-in-swift
description: Guides the use of the native Foundation Models framework in Swift 6—SystemLanguageModel availability checks, LanguageModelSession, respond(to:) and structured output with @Generable/@Guide, tools, GenerationOptions, GenerationError (guardrails) and fallback when Apple Intelligence is unavailable. Use when a feature runs on-device text generation or extraction on iOS 26+.
---

# Utiliser Foundation Models en Swift 6

## Objectif principal
Fournir à `developer-swift` l'appel du modèle de langage **sur l'appareil** d'Apple (Apple Intelligence) avec le framework Foundation Models, en Swift 6 strict. Le modèle est un assistant local non déterministe : il ne remplace ni la logique métier ni la décision serveur ; toute sortie est une **suggestion** à valider.

## Déclencheurs
- Résumer, reformuler, extraire des champs, classer du texte localement et hors ligne.
- Sortie structurée typée (`@Generable`), appel d'outils (`Tool`).
- Choix entre IA locale (ce framework) et LLM serveur (hors périmètre natif).

## Données d'entrée
- **Obligatoire :** tâche, texte d'entrée, format de sortie.
- **Optionnel :** instructions système, outils, repli si indisponible.

## Disponibilité
- `import FoundationModels` ; **iOS 26.0** (également iPadOS/macOS/visionOS 26 ; `LanguageModelSession` annoncé aussi sur tvOS/watchOS 27 dans la doc consultée) : `SystemLanguageModel`, `LanguageModelSession`, `Generable`, `Tool`, `GenerationOptions`, `Prompt` (confirmés).
- **Appareil et réglages :** nécessite Apple Intelligence activée et un appareil éligible ; le framework ne fonctionne qu'en local.
- Aucune permission, aucune clé `Info.plist`, aucune capacité Xcode (à vérifier dans la doc d'introduction, non lue en détail).
- **Cible du projet iOS 17 :** tout appel doit être derrière `if #available(iOS 26, *)` avec repli fonctionnel complet.

## Instructions de fonctionnement
- **Disponibilité :** `SystemLanguageModel.default.availability` (confirmé) → `.available` ou `.unavailable(reason)` ; raisons `.deviceNotEligible`, `.appleIntelligenceNotEnabled`, `.modelNotReady` (confirmées) ; `isAvailable` (confirmé). Adapter l'UI par raison (activer dans Réglages, attendre le téléchargement, masquer la fonction).
- **Session :** `LanguageModelSession(model:tools:instructions:)` (confirmé) ; une session conserve le transcript (contexte) ; `prewarm(promptPrefix:)` (confirmé) pour réduire la latence ; `isResponding` (confirmé) pour empêcher les appels concurrents sur la même session.
- **Réponse texte :** `try await session.respond(to: prompt, options:)` (confirmé) → `Response` avec le contenu généré (`content`, nom à vérifier).
- **Sortie structurée :** types annotés `@Generable` (propriétés guidées par `@Guide`, noms de macros confirmés par la présence de `Generable` ; `@Guide` : à vérifier) ; `respond(to:generating:includeSchemaInPrompt:options:)` (confirmé) retourne une instance typée. Diffusion progressive : `streamResponse` (à vérifier).
- **Outils :** types conformes à `Tool` passés à la session pour autoriser le modèle à appeler du code natif (les outils doivent respecter permissions et confidentialité).
- **Options :** `GenerationOptions` (température, limite : champs à vérifier).
- **Erreurs :** `LanguageModelSession.GenerationError` (confirmé), dont `.guardrailViolation(_:)` (confirmé) → message neutre localisé, ne pas réessayer en boucle ; autres cas (contexte dépassé, langue non prise en charge : à vérifier).
- **Swift 6 :** `LanguageModelSession` : sendabilité non confirmée → l'isoler dans un acteur `AssistantService` ou `@MainActor` ; renvoyer des `struct` `Sendable`. Appels en `Task` annulable (annuler à la disparition de la vue).
- **Accessibilité :** indiquer clairement que le texte est généré par une IA, laisser éditer/refuser ; annoncer la fin de génération aux lecteurs d'écran ; indicateur de progression.
- **Confidentialité :** traitement local (pas d'envoi à Apple documenté ici : à vérifier) ; ne pas envoyer la sortie au serveur sans consentement ; ne pas journaliser prompts ni contenus personnels.

## Déroulé
1. Vérifier l'OS (`#available`) et `availability` ; prévoir le repli sans IA.
2. Définir instructions et, si besoin, un type `@Generable`.
3. Appeler `respond`, gérer erreurs et annulation, valider la sortie (formats, bornes).
4. Faire valider par l'utilisateur ; toute action métier passe par l'API serveur.

## Format de sortie
Service Swift 6 + types `@Generable` + gestion des indisponibilités + repli.

## Règles de qualité
- **Aucune règle métier ni décision d'autorisation confiée au modèle** ; règles et vérité côté serveur ; valider/borner toute sortie.
- Résultats déjà générés mis en cache et affichés d'abord ; fonctionne hors ligne.
- Aucun secret ni donnée sensible injectés dans les prompts sans nécessité. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Indisponible (appareil/Apple Intelligence/modèle) :** masquer ou proposer une alternative.
- **Guardrail déclenché :** message neutre, reformulation proposée.
- **Simulateur :** disponibilité dépend du Mac hôte ; tester sur appareil éligible (à vérifier).
- **Dépréciations :** aucune ; la doc mentionne des profils dynamiques récents (`LanguageModelSession.DynamicProfile`) : API non évaluées, à vérifier avant usage.

## Exemples pratiques (non compilés)
```swift
import FoundationModels

@available(iOS 26, *)
actor AssistantService {
    func summarize(_ text: String) async throws -> String {
        guard case .available = SystemLanguageModel.default.availability else {
            throw CocoaError(.featureUnsupported)
        }
        let session = LanguageModelSession(instructions: "Résume en deux phrases, en français.")
        let response = try await session.respond(to: text)
        return response.content
    }
}
```
Initialiseur `init(instructions:)` et propriété `content` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/foundationmodels (+ `/systemlanguagemodel`, `/systemlanguagemodel/availability-swift.property`, `/systemlanguagemodel/availability-swift.enum/unavailablereason`, `/languagemodelsession`, `/languagemodelsession/respond(to:options:)`, `/languagemodelsession/respond(to:generating:includeschemainprompt:options:)`, `/languagemodelsession/isresponding`, `/languagemodelsession/generationerror`, `/generable`, `/tool`, `/generationoptions`)
- Non lus : article d'introduction « Generating content and performing tasks with Foundation Models », guides de sécurité. Référence : doc iOS 26 ; Xcode non vérifié.
