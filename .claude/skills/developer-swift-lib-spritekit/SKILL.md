---
name: using-spritekit-in-swift
description: Guides the use of the native SpriteKit framework in Swift 6 and SwiftUI—SpriteView, SKScene, SKNode and SKSpriteNode, actions, physics bodies, update loop and isolation. Use when a feature needs a 2D game scene, particle effect or lightweight 2D animation on iOS 17+.
---

# Utiliser SpriteKit en Swift 6

## Objectif principal
Fournir à `developer-swift` l'intégration de scènes 2D (jeu, animation de particules, mini-jeu) avec SpriteKit, en SwiftUI et Swift 6 strict. Pour une simple animation d'interface, préférer SwiftUI (`developer-swift-ui-animations`).

## Déclencheurs
- Mini-jeu 2D, scène physique, effets de particules, animations sprite.
- Intégrer une scène dans une vue SwiftUI.

## Données d'entrée
- **Obligatoire :** type de scène (jeu, effet), assets (atlas, sons), taux d'images visé.
- **Optionnel :** physique, iOS minimal (défaut : 17).

## Disponibilité
- `import SpriteKit` ; framework **iOS 7.0** ; `SpriteView` (SwiftUI) **iOS 14.0** (confirmés) ; `SKView`, `SKScene`, `SKNode`, `SKSpriteNode`, `SKPhysicsBody` (versions iOS : non renvoyées par la doc consultée, à vérifier).
- Aucune permission ni clé `Info.plist`.

## Instructions de fonctionnement
- **SwiftUI :** `SpriteView(scene: scene)` (options : `isPaused`, `preferredFramesPerSecond`, `debugOptions` : à vérifier) ; créer la `SKScene` **une fois** (`@State`/`StateObject`-équivalent), jamais dans `body`.
- **Scène :** sous-classe de `SKScene` avec `size`, `scaleMode` ; surcharger `didMove(to:)`, `update(_:)` (boucle), `touchesBegan`. Nœuds : `SKSpriteNode`, `SKLabelNode`, `SKEmitterNode` ; actions `SKAction` ; physique `SKPhysicsBody` (catégories/masques).
- **Cycle de vie :** mettre en pause à l'arrière-plan (`isPaused`), libérer les ressources en quittant.
- **Swift 6 :** `SKScene` et `SKNode` sont `@MainActor` en pratique (annotations SDK à vérifier) : garder toute la logique de jeu sur le principal, état de jeu en `@MainActor`/`@Observable`. Données lourdes (génération de niveaux) en acteur, retour par valeurs.
- **Accessibilité :** SpriteKit n'expose pas automatiquement les nœuds à VoiceOver : ajouter des éléments d'accessibilité SwiftUI autour (`accessibilityLabel`/`accessibilityElement` sur la vue), alternative sans timing serré, contrôles alternatifs, Réduire les animations/effets clignotants.
- **Confidentialité :** aucun enjeu propre ; scores/progressions sensibles à la triche : validation serveur.

## Déroulé
1. Créer la scène et ses assets (atlas) ; l'intégrer dans `SpriteView`.
2. Implémenter la boucle `update` et les collisions.
3. Gérer pause/reprise ; mesurer FPS sur appareil.

## Format de sortie
Scène Swift 6 + vue SwiftUI + assets requis.

## Règles de qualité
- **Scores, récompenses, achats dans le jeu : validés côté serveur** (aucune règle dupliquée côté client, triche possible).
- Progression en cache local d'abord ; synchronisation ensuite.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Chute de FPS :** réduire nœuds/particules, atlas, `preferredFramesPerSecond`.
- **Simulateur :** performances non représentatives.
- **Dépréciations :** aucune confirmée pour SpriteKit.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import SpriteKit

final class GameScene: SKScene {
    override func didMove(to view: SKView) {
        backgroundColor = .black
        let ball = SKShapeNode(circleOfRadius: 20)
        ball.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(ball)
    }
}

struct GameView: View {
    @State private var scene: GameScene = {
        let scene = GameScene(size: CGSize(width: 390, height: 600))
        scene.scaleMode = .aspectFill
        return scene
    }()
    var body: some View { SpriteView(scene: scene).ignoresSafeArea() }
}
```
Isolation de `GameScene` sous Swift 6 : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/spritekit (+ `/spriteview`, `/skview`, `/skscene`, `/sknode`, `/skspritenode`, `/skphysicsbody`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
