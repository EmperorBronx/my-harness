---
name: using-corehaptics-in-swift
description: Guides the use of the native Core Haptics framework in Swift 6 and SwiftUI—CHHapticEngine lifecycle, hardware capability checks, CHHapticEvent and CHHapticPattern playback, engine reset and stop handlers, and when to prefer SwiftUI sensoryFeedback. Use when a feature needs custom tactile feedback beyond standard system haptics on iOS 17+.
---

# Utiliser Core Haptics en Swift 6

## Objectif principal
Fournir à `developer-swift` le retour haptique personnalisé (motifs, intensité, netteté) avec Core Haptics, et rappeler que le cas courant se règle avec `sensoryFeedback` de SwiftUI. Les haptiques complètent l'interface, ne la remplacent jamais.

## Déclencheurs
- Motif haptique sur mesure (jeu, minuteur, confirmation spéciale).
- Haptique synchronisée à l'audio.
- Choix entre `sensoryFeedback(_:trigger:)` (SwiftUI), `UIImpactFeedbackGenerator` (UIKit) et Core Haptics.

## Données d'entrée
- **Obligatoire :** sensation voulue (court, continu, séquence) et déclencheur.
- **Optionnel :** iOS minimal (défaut : 17).

## Disponibilité
- `import CoreHaptics` ; framework **iOS 13.0** ; `CHHapticEngine`, `CHHapticPattern`, `CHHapticEvent`, `CHHapticEventParameter`, `CHHapticPatternPlayer`, `CHHapticDeviceCapability` : iOS 13.0 (confirmés).
- SwiftUI `sensoryFeedback(_:trigger:)` et `SensoryFeedback` : **iOS 17.0** (confirmé) ; `UIImpactFeedbackGenerator` : iOS 10.0 (confirmé).
- Aucune permission ni capacité Xcode. **Pas de haptique sur le simulateur** ; matériel requis (tous les iPad n'en ont pas : tester `capabilitiesForHardware()`).

## Instructions de fonctionnement
- **Choix :** pour une confirmation simple (succès, erreur, sélection) → `.sensoryFeedback(.success, trigger: valeur)` ; Core Haptics seulement pour un motif propre.
- **Capacités :** `CHHapticEngine.capabilitiesForHardware()` (confirmé) → `CHHapticDeviceCapability` (`supportsHaptics` : nom à vérifier). Si non supporté, ne rien faire.
- **Moteur :** `try CHHapticEngine()` ; `try await engine.start()` (`start()` confirmé iOS 13) ; configurer `resetHandler` (redémarrer le moteur après réinitialisation système) et `stoppedHandler` (confirmés) ; `playsHapticsOnly` (confirmé) si pas d'audio.
- **Motif :** `CHHapticEvent(eventType:parameters:relativeTime:)` (confirmé) avec types transitoire/continu (`.hapticTransient`, `.hapticContinuous` : à vérifier), paramètres `CHHapticEventParameter` (intensité, netteté). `CHHapticPattern(events:parameters:)` puis `engine.makePlayer(with:)` (confirmé) et `try player.start(atTime:)`.
- **Swift 6 :** le moteur n'est pas `Sendable` (non confirmé) : le placer dans une classe `@MainActor` ou un acteur `HapticsService` ; les handlers sont `@Sendable`, y revenir via `Task`. Méthodes publiques simples : `play(_ kind: HapticKind)`.
- **Accessibilité :** ne jamais être l'unique signal (doublon visuel/sonore) ; respecter le réglage système de désactivation des retours haptiques (le système l'applique pour les API standard ; comportement Core Haptics à vérifier) ; offrir une option dans les réglages de l'app.
- **Confidentialité :** aucun enjeu.

## Déroulé
1. Essayer `sensoryFeedback` ; sinon définir le motif.
2. Vérifier la capacité matérielle, créer/démarrer le moteur, brancher reset/stop.
3. Jouer sur action utilisateur ; arrêter le moteur en arrière-plan.
4. Tester sur appareil.

## Format de sortie
Code Swift 6 (service haptique ou modificateur SwiftUI) + justification du choix d'API.

## Règles de qualité
- Aucune règle métier ni donnée distante ; ne pas déclencher d'haptique sur un résultat non confirmé par le serveur (attendre la réponse).
- Aucun secret en dur. Textes d'options dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Matériel non compatible/simulateur :** no-op silencieux.
- **Moteur arrêté (interruption, arrière-plan) :** redémarrer dans `resetHandler`/au premier plan.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import SwiftUI

struct FavoriteButton: View {
    @State private var isFavorite = false
    var body: some View {
        Button(isFavorite ? "Retirer des favoris" : "Ajouter aux favoris") { isFavorite.toggle() }
            .sensoryFeedback(.success, trigger: isFavorite)
    }
}
```
```swift
import CoreHaptics

@MainActor
final class HapticsService {
    private var engine: CHHapticEngine?
    func prepare() throws {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try CHHapticEngine()
        try engine?.start()
    }
}
```
`supportsHaptics`, handlers et `start()` synchrone/asynchrone : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/corehaptics (+ `/chhapticengine`, `/chhapticengine/capabilitiesforhardware()`, `/chhapticengine/resethandler-swift.property`, `/chhapticengine/stoppedhandler-swift.property`, `/chhapticengine/start()`, `/chhapticengine/makeplayer(with:)`, `/chhapticevent`, `/chhapticevent/init(eventtype:parameters:relativetime:)`, `/chhapticpattern`, `/chhapticdevicecapability`)
- https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:) ; https://developer.apple.com/documentation/uikit/uiimpactfeedbackgenerator
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
