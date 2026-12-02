---
name: using-translation-in-swift
description: Guides the use of the native Translation framework in Swift 6 and SwiftUI—translationPresentation (iOS 17.4), translationTask with TranslationSession.Configuration (iOS 18), LanguageAvailability, batch translation, language model downloads and the iOS 26 session initializer. Use when a feature translates text on device on iOS 17.4+.
---

# Utiliser Translation en Swift 6

## Objectif principal
Fournir à `developer-swift` la traduction de texte **sur l'appareil** avec le framework Translation, en SwiftUI et Swift 6 strict. Les modèles de langue sont téléchargés par le système avec le consentement de l'utilisateur.

## Déclencheurs
- Traduire un texte affiché (avis, message, description).
- Traduction par lot, vérification de disponibilité d'une paire de langues.

## Données d'entrée
- **Obligatoire :** langues source/cible (`Locale.Language`), textes.
- **Optionnel :** présentation système ou traduction silencieuse, iOS minimal (défaut : 17 → pour l'API de tâche : 18).

## Disponibilité
- `import Translation` ; framework **iOS 17.4** ; `translationPresentation(isPresented:text:attachmentAnchor:arrowEdge:replacementAction:)` **iOS 17.4** ; `TranslationSession`, `translationTask(_:action:)`, `TranslationSession.Configuration`, `LanguageAvailability`, `translations(from:)`, `translate(batch:)`, `prepareTranslation()` **iOS 18.0** ; `TranslationSession.init(installedSource:target:)` et `cancel()` **iOS 26.0** (tous confirmés).
- Aucune permission ni clé `Info.plist` ; téléchargement des langues avec invite système.
- **iOS 17.x < 17.4 non pris en charge** ; sous iOS 18, `#available` obligatoire pour la tâche.

## Instructions de fonctionnement
- **Interface système (iOS 17.4) :** `.translationPresentation(isPresented: $show, text: texte)` affiche la feuille de traduction système (avec remplacement optionnel via `replacementAction`).
- **Traduction programmatique (iOS 18) :** dans une vue, `@State var configuration: TranslationSession.Configuration?` puis `.translationTask(configuration) { session in … }` ; dans la fermeture, `session.translations(from: [TranslationSession.Request])` (confirmé) ou `translate(batch:)` (confirmé) ; une traduction unitaire (`translate(_:)` : à vérifier). Déclencher en mettant `configuration` à une valeur (ou `invalidate()` pour relancer : à vérifier).
- **Disponibilité :** `LanguageAvailability().status(from:to:)` (confirmé) → installé / téléchargeable / non supporté (valeurs à vérifier) ; `prepareTranslation()` (confirmé) pour déclencher le téléchargement avant usage.
- **iOS 26 :** `TranslationSession(installedSource:target:)` (confirmé) permet une session sans vue pour des langues déjà installées ; usage détaillé : à vérifier.
- **Swift 6 :** `TranslationSession` est fournie à la fermeture de la tâche SwiftUI ; **ne pas la conserver** hors de cette fermeture (à vérifier) ; retourner des `String` `Sendable`. Résultats en `@State`/`@Observable @MainActor`.
- **Accessibilité :** indiquer la langue du texte traduit (`accessibilityLanguage`), conserver l'original accessible, annoncer la fin de traduction.
- **Confidentialité :** traitement local ; ne pas envoyer les textes au serveur pour traduire sans consentement ; ne pas journaliser.

## Déroulé
1. Vérifier l'OS (`#available`) et la disponibilité de la paire de langues.
2. Choisir : feuille système (17.4) ou tâche programmatique (18).
3. Traduire, afficher, permettre de revenir à l'original.
4. Tester paires non installées, hors ligne, annulation.

## Format de sortie
Vue SwiftUI/Swift 6 + stratégie d'indisponibilité.

## Règles de qualité
- Contenus faisant foi (juridique, contractuel) : la traduction automatique est indicative ; la version officielle vient du serveur (localisée côté serveur si elle existe).
- Traductions déjà faites en cache local d'abord, ne pas retraduire inutilement.
- Aucun secret en dur. Textes de l'app dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Langue non supportée/non installée :** proposer le téléchargement ou masquer.
- **Annulation utilisateur du téléchargement :** conserver le texte original.
- **Simulateur :** disponibilité des modèles limitée ; valider sur appareil.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import Translation

@available(iOS 18, *)
struct TranslatableText: View {
    let source: String
    @State private var translated: String?
    @State private var configuration: TranslationSession.Configuration?

    var body: some View {
        VStack {
            Text(translated ?? source)
            Button("Traduire") {
                configuration = .init(source: Locale.Language(identifier: "en"),
                                      target: Locale.Language(identifier: "fr"))
            }
        }
        .translationTask(configuration) { session in
            if let response = try? await session.translate(source) { translated = response.targetText }
        }
    }
}
```
`translate(_:)`, `targetText` et l'initialiseur de `Configuration` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/translation (+ `/translationsession`, `/translationsession/translations(from:)`, `/translationsession/translate(batch:)`, `/translationsession/preparetranslation()`, `/translationsession/init(installedsource:target:)`, `/languageavailability`, `/languageavailability/status(from:to:)`)
- https://developer.apple.com/documentation/swiftui/view/translationtask(_:action:) ; `…/translationpresentation(ispresented:text:attachmentanchor:arrowedge:replacementaction:)`
- Référence : iOS 17.4/18 cibles, doc iOS 26 ; Xcode non vérifié.
