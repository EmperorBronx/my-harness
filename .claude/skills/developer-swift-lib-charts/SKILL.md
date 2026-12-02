---
name: using-swift-charts-in-swift
description: Guides the use of the native Swift Charts framework in Swift 6 and SwiftUI—Chart, BarMark, LineMark, AreaMark, PointMark, RuleMark, SectorMark, axes, scales, selection, scrolling and accessibility (chart descriptors, VoiceOver, Dynamic Type). Use when a feature displays bar, line, area or pie/donut charts or statistics on iOS 17+.
---

# Utiliser Swift Charts en Swift 6

## Objectif principal
Fournir à `developer-swift` les API Swift Charts confirmées par la documentation Apple pour afficher des graphiques accessibles en SwiftUI, en Swift 6 strict.

## Déclencheurs
- Histogramme, courbe, aire, nuage de points, ligne de référence, secteurs (camembert/anneau).
- Sélection d'un point, défilement horizontal, personnalisation des axes, légende, couleurs par série.
- Accessibilité d'un graphique (VoiceOver, descripteur audio).

## Données d'entrée
- **Obligatoire :** données à représenter (modèle, dimensions x/y), type de graphique.
- **Optionnel :** iOS minimal (défaut : 17), interaction (sélection, défilement), volume de données.

## Disponibilité
- `import Charts` (+ `import SwiftUI`). Aucune capacité, aucune clé `Info.plist`, aucune permission.
- `Chart`, `BarMark`, `LineMark`, `ChartContentBuilder`, `ChartProxy` : **iOS 16.0** (confirmé). `SectorMark`, `chartXSelection(value:)`, `chartScrollableAxes(_:)` : **iOS 17.0** (confirmé). `accessibilityChartDescriptor(_:)` / `AXChartDescriptorRepresentable` : iOS 15.0. Aucun écart par rapport à l'hypothèse iOS 17 ; les API de sélection et de défilement exigent iOS 17.
- `AreaMark`, `PointMark`, `RuleMark`, `RectangleMark` : pages consultées, plateformes iOS 16.0 (même famille).

## Instructions de fonctionnement
- **Vue :** `Chart { ... }` (`@MainActor`), `Chart(data) { item in BarMark(x: .value("Jour", item.day), y: .value("Total", item.total)) }` (variantes `init(_:content:)`, `init(_:id:content:)` ; forme exacte du `Chart(data)` : à vérifier). Les marques prennent des `PlottableValue` : `.value("Libellé", valeur)`.
- **Marques :** `BarMark` (x/y, `width`, `stacking`), `LineMark(x:y:)` ou `series:`, `SectorMark(angle:innerRadius:outerRadius:angularInset:)` (donut via `innerRadius`).
- **Style :** `.foregroundStyle(by: .value(...))` pour une dimension couleur ; `.chartForegroundStyleScale([...])` pour fixer les couleurs ; axes : `.chartXAxis { ... }` (iOS 16, contenu : à vérifier) ; `ChartProxy` pour convertir positions et valeurs (`position(forX:)`, `selectXValue(at:)`, `angle(at:)`).
- **Interaction (iOS 17) :** `.chartXSelection(value: $selection)` avec `@State var selection: Date?` (type `Plottable`) ; `.chartScrollableAxes(.horizontal)` ; fenêtre visible et position : `chartXVisibleDomain`, `chartScrollPosition` (non lus : à vérifier).
- **Swift 6 :** les marques et `Chart` sont `@MainActor` ; les données passées sont des structs `Sendable` (`Identifiable`) ; faire les agrégations (tri, regroupement) hors de `body`, dans un modèle/acteur, puis passer le résultat prêt à tracer. Ne pas recalculer dans `body` pour de gros volumes ; échantillonner/agréger.
- **Accessibilité :** les marques exposent par défaut un contenu pour VoiceOver à partir des `.value("Libellé", …)` : donner des libellés localisés explicites. Ajouter `accessibilityLabel`/`accessibilityValue` aux marques si besoin et un descripteur : `.accessibilityChartDescriptor(_:)` avec un type `AXChartDescriptorRepresentable` (`makeChartDescriptor()`, `updateChartDescriptor(_:)`) pour la représentation audio/graphes. Ne pas transmettre l'information par la couleur seule (formes `symbol(by:)`, motifs, libellés directs : à vérifier) ; contraste ; texte des axes et légendes qui suit Dynamic Type ; prévoir une alternative tabulaire (`List`/`Table`) pour les grands jeux de données ; Reduce Motion pour les animations.
- **Confidentialité :** aucune donnée envoyée à Apple ; attention aux libellés affichés/capturés pour des données sensibles.

## Déroulé
1. Choisir la marque adaptée (comparer : barres ; tendance : ligne/aire ; part d'un tout : `SectorMark`, peu de catégories).
2. Modéliser en structs `Sendable` ; **afficher le cache local d'abord** (données serveur), puis rafraîchir.
3. Composer le `Chart`, axes, couleurs, libellés localisés.
4. Ajouter sélection/défilement (iOS 17) ; accessibilité ; états chargement/vide/erreur.
5. Tester la logique d'agrégation (unitaires) ; contrôler VoiceOver et Dynamic Type sur appareil.

## Format de sortie
Code SwiftUI/Swift 6 + modèle de données du graphique + points à valider dans Xcode (rendu, accessibilité).

## Règles de qualité
- **Cache local d'abord** pour les séries issues du serveur (voir `developer-front-cache`) ; le serveur reste la source de vérité.
- Tous les textes (titres, libellés d'axes, légendes, unités) dans `Localizable.xcstrings` ; formats nombres/dates via `FormatStyle` localisés.
- Aucune règle métier dupliquée côté client (calculs de totaux officiels, seuils, KPI : serveur) ; le client trace les valeurs reçues.
- Swift 6 strict ; pas de dépendance tierce de graphiques.

## Gestion des exceptions
- **Jeu de données vide :** état vide explicite, pas de graphique vide.
- **Très gros volumes :** agréger/échantillonner ; mesurer les performances (Instruments).
- **iOS < 17 :** `SectorMark`, sélection et défilement indisponibles ; protéger par `#available` ou proposer une alternative.
- **Simulateur vs appareil :** VoiceOver et audio graphs à valider sur appareil.
- **Dépréciations :** aucune relevée dans les pages consultées.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import Charts

struct DailyTotal: Identifiable, Sendable {
    let id: Date
    var day: Date { id }
    let total: Double
}

struct TotalsChart: View {
    let data: [DailyTotal]
    @State private var selected: Date?

    var body: some View {
        Chart(data) { item in
            BarMark(
                x: .value("Jour", item.day, unit: .day),
                y: .value("Total", item.total)
            )
        }
        .chartXSelection(value: $selected)
        .chartScrollableAxes(.horizontal)
        .accessibilityLabel("Totaux par jour")
    }
}
```
Non compilé ; `unit:` de `.value`, `Chart(data)` et la combinaison sélection + défilement : à vérifier dans Xcode.

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/charts/chart ; `/barmark` ; `/linemark` ; `/sectormark` ; `/areamark` ; `/pointmark` ; `/rulemark` ; `/chartcontentbuilder` ; `/chartproxy` ; `/creating-a-chart-using-swift-charts`
- https://developer.apple.com/documentation/swiftui/view/chartxselection(value:) ; `/view/chartscrollableaxes(_:)` ; `/view/chartxaxis(content:)` ; `/view/accessibilitychartdescriptor(_:)` ; `/axchartdescriptorrepresentable`
- Pages HTML (JavaScript) et sessions WWDC non consultées. Référence : doc à jour fin 2026 ; Xcode non vérifié.
