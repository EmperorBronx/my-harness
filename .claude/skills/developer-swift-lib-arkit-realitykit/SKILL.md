---
name: using-arkit-realitykit-in-swift
description: Guides the use of the native ARKit and RealityKit frameworks in Swift 6 and SwiftUI on iPhone/iPad—ARSession and ARWorldTrackingConfiguration support checks, camera permission, RealityKit RealityView (iOS 18) and ARView, entities, anchors and collision components, plus the deprecation of SceneKit (iOS 26). Use when a feature places 3D content in the real world or renders 3D scenes on iOS 17+.
---

# Utiliser ARKit et RealityKit en Swift 6

## Objectif principal
Fournir à `developer-swift` l'intégration de réalité augmentée et de rendu 3D avec ARKit + RealityKit, en SwiftUI et Swift 6 strict. **Fusion décidée :** ARKit (suivi du monde, capteurs) et RealityKit (rendu, entités) sont d'usage indissociable sur iPhone/iPad. **SceneKit est déprécié en iOS 26** (confirmé) : pas de skill dédiée, utiliser RealityKit.

## Déclencheurs
- Placer un objet 3D dans le monde réel, détecter des plans, mesurer.
- Scène 3D dans l'app (visualiseur produit) avec `RealityView`.
- Migration depuis SceneKit (`SceneView`, `SCNScene`).

## Données d'entrée
- **Obligatoire :** type d'expérience (AR monde, visualiseur 3D), assets (`.usdz`, Reality Composer Pro).
- **Optionnel :** iOS minimal (défaut : 17 ; `RealityView` exige 18).

## Disponibilité
- `import ARKit`, `import RealityKit` ; ARKit iOS **11.0** (`ARSession`, `ARWorldTrackingConfiguration`, `ARConfiguration.isSupported`) ; RealityKit iOS **13.0** (`Entity`, `ModelEntity`, `AnchorEntity`, `ARView`, `CollisionComponent`) ; **`RealityView` iOS 18.0** (`init(make:update:)`, `init(make:update:placeholder:)`) (confirmés). `ARKitSession`/`WorldTrackingProvider` : **visionOS** seulement (« noiOS » dans la doc consultée).
- **Info.plist :** `NSCameraUsageDescription` (caméra pour l'AR, clé confirmée).
- Appareil compatible requis : tester `ARWorldTrackingConfiguration.isSupported` (via `ARConfiguration.isSupported`, confirmé). Le simulateur n'a pas de caméra AR.

## Instructions de fonctionnement
- **iOS 18+ SwiftUI :** `RealityView { content in … } update: { content in … }` ; ajouter des `Entity` au `content` ; chargement `try await Entity(named:in:)`/`Entity.load(named:in:)` (confirmé pour `load(named:in:)`, iOS 13). Les détails du contenu AR sur iPhone (`RealityViewCameraContent`, tap gestures `targetedToAnyEntity`) : à vérifier.
- **iOS 17 :** `ARView` (RealityKit, iOS 13) enveloppé dans `UIViewRepresentable` ; `session.run(ARWorldTrackingConfiguration())` ; `planeDetection`, ancres `AnchorEntity(.plane(...))` (à vérifier).
- **Entités :** `ModelEntity` (maillage + matériaux), `AnchorEntity`, composants (`CollisionComponent`, confirmé) ; géométrie et effets d'entrée : voir « RealityKit Reality Composer Pro » (non lu).
- **Cycle de vie :** démarrer la session à l'apparition, la mettre en pause à la disparition (`session.pause()`, à vérifier) ; interruptions (appel, caméra).
- **Swift 6 :** `Entity`/`ARSession` sont `@MainActor` dans les API SwiftUI récentes (à vérifier) : garder la logique de scène sur le principal ; charger les assets en `async`. Ne pas partager d'entités entre isolations ; états d'UI en `@Observable @MainActor`.
- **Accessibilité :** offrir une alternative non AR (galerie/visualiseur 2D), `accessibilityLabel` sur les contrôles, éviter mouvements brusques (Réduire les animations), indications textuelles de positionnement.
- **Confidentialité :** l'AR voit l'environnement de l'utilisateur ; ne pas enregistrer/transmettre les images caméra ou le maillage de la pièce sans consentement.

## Déroulé
1. Vérifier la prise en charge (`isSupported`) et déclarer `NSCameraUsageDescription`.
2. Charger les assets 3D (taille/poids maîtrisés) ; construire la scène.
3. Démarrer/arrêter la session avec la vue ; gérer perte de suivi.
4. Tester sur appareil dans plusieurs éclairages.

## Format de sortie
Vue SwiftUI (`RealityView` ou représentable) + assets et unités + clés `Info.plist`.

## Règles de qualité
- Catalogue, prix, disponibilité des modèles 3D côté serveur ; modèles téléchargés en cache local d'abord (`developer-front-cache`).
- Aucune règle métier dans la scène ; aucun secret en dur (URL d'assets signées par le serveur).
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Appareil non compatible/simulateur :** repli visualiseur 3D ou galerie.
- **Caméra refusée :** expliquer, proposer le mode sans AR.
- **Suivi limité (faible lumière) :** indication à l'utilisateur.
- **Dépréciations :** **SceneKit déprécié iOS 26** (`SCNView`, `SceneView`…) → RealityKit.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import RealityKit

@available(iOS 18, *)
struct ModelViewer: View {
    var body: some View {
        RealityView { content in
            let sphere = ModelEntity(mesh: .generateSphere(radius: 0.1))
            content.add(sphere)
        }
    }
}
```
`generateSphere(radius:)` et comportement de `content` sur iPhone : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/arkit (+ `/arsession`, `/arworldtrackingconfiguration`, `/arconfiguration/issupported`)
- https://developer.apple.com/documentation/realitykit (+ `/realityview`, `/realityview/init(make:update:)`, `/entity`, `/entity/load(named:in:)`, `/modelentity`, `/anchorentity`, `/arview`, `/collisioncomponent`)
- https://developer.apple.com/documentation/scenekit (déprécié iOS 26 : « SceneKit is deprecated, use RealityKit » ; `deprecatedAt` 26.0)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
