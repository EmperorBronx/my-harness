---
name: using-tipkit-in-swift
description: Guides the use of the native TipKit framework in Swift 6 and SwiftUI—Tip protocol, Tips.configure, TipView and popoverTip, rules with parameters and events, display frequency, invalidation, datastore location and testing helpers. Use when a feature shows contextual feature-discovery tips on iOS 17+.
---

# Utiliser TipKit en Swift 6

## Objectif principal
Fournir à `developer-swift` l'affichage d'astuces contextuelles (découverte de fonctionnalités) avec TipKit, en SwiftUI et Swift 6 strict. Les astuces sont de l'aide à l'usage, pas un canal marketing ni un mécanisme de règle métier.

## Déclencheurs
- Mettre en avant une nouvelle fonctionnalité, un geste caché, un raccourci.
- Afficher une astuce seulement après N événements, ou une seule fois.

## Données d'entrée
- **Obligatoire :** fonctionnalité visée, condition d'affichage, texte.
- **Optionnel :** fréquence maximale, actions (boutons), iOS minimal (défaut : 17).

## Disponibilité
- `import TipKit` ; **iOS 17.0** : `Tip`, `Tips`, `Tips.configure(_:)`, `TipView`, `Rule`, `Event`, `Tip.invalidate(reason:)`, `popoverTip(_:arrowEdge:action:)` (SwiftUI), helpers de test (confirmés).
- Aucune permission, aucune clé `Info.plist`, aucune capacité Xcode.

## Instructions de fonctionnement
- **Définir :** un type conforme à `Tip` avec `title` (obligatoire), `message`, `image`, `actions`, `rules`, `options` (propriétés confirmées : `actions`, `options`, `rules`).
- **Configurer au lancement :** `try Tips.configure([...])` **une seule fois** et avant l'affichage ; options `.displayFrequency(_:)` et `.datastoreLocation(_:)` (confirmées). Appeler dans `App.init` ou `.task`.
- **Afficher :** `TipView(tip)` en ligne ou `.popoverTip(tip)` ancré à un contrôle ; `tip.invalidate(reason:)` (confirmé) après l'action visée pour ne plus l'afficher.
- **Règles :** `Rule` (confirmé) avec paramètres `@Parameter` (état booléen) et `Tips.Event` (compteur d'événements : `donate()` pour enregistrer un événement, noms à vérifier) ; `shouldDisplay` (confirmé) reflète l'éligibilité.
- **Tests :** `Tips.showAllTipsForTesting()`, `Tips.hideAllTipsForTesting()`, `Tips.resetDatastore()` (confirmés) — limiter à `DEBUG` ou aux schémas de test (`developer-swift-test`).
- **Swift 6 :** les `@Parameter static var` génèrent des propriétés statiques mutables : sous concurrence stricte, valider leur isolation (`nonisolated(unsafe)` ou `@MainActor`, à vérifier à la compilation). Les `Tip` sont des `struct` ; appeler `configure` et `invalidate` depuis le `@MainActor`.
- **Accessibilité :** textes concis, compatibles Dynamic Type et VoiceOver (titre + message lus) ; l'astuce ne doit pas masquer un contrôle ; toujours fermable.
- **Confidentialité :** TipKit stocke l'état localement ; aucune donnée personnelle dans les paramètres.

## Déroulé
1. Définir la `Tip`, sa règle et son action.
2. `Tips.configure` au démarrage, intégrer `TipView`/`popoverTip` près du contrôle.
3. Invalider après usage ; tester avec les helpers.

## Format de sortie
Code SwiftUI/Swift 6 (types `Tip`, configuration) + règles d'affichage.

## Règles de qualité
- Aucune règle métier (droits, prix) dans une astuce ; l'éligibilité fonctionnelle vient du serveur et de l'état local.
- Pas de réseau, pas de secret. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.
- Respecter la fréquence : peu d'astuces, jamais pendant une saisie ou un parcours critique.

## Gestion des exceptions
- **`configure` appelé deux fois / trop tard :** erreur ; centraliser l'appel.
- **Astuce jamais visible :** vérifier règles, `displayFrequency` et état du datastore (réinitialiser en test).
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import TipKit

struct FavoriteTip: Tip {
    var title: Text { Text("Ajoutez aux favoris") }
    var message: Text? { Text("Touchez le cœur pour retrouver cet élément plus tard.") }
    var image: Image? { Image(systemName: "heart") }
}

@main
struct DemoApp: App {
    init() { try? Tips.configure([.displayFrequency(.daily)]) }
    var body: some Scene {
        WindowGroup { Button("Favori") {}.popoverTip(FavoriteTip()) }
    }
}
```
Valeur `.daily` et type de `Tips.ConfigurationOption` : à valider à la compilation ; textes à passer par `Localizable.xcstrings`.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/tipkit (+ `/tip`, `/tips/configure(_:)`, `/tipview`, `/tip/rule`, `/tip/event`, `/tip/options`, `/tip/actions`, `/tip/invalidate(reason:)`, `/tips/configurationoption`, `/tips/showalltipsfortesting()`, `/tips/hidealltipsfortesting()`, `/tips/resetdatastore()`)
- https://developer.apple.com/documentation/swiftui/view/popovertip(_:arrowedge:action:)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
