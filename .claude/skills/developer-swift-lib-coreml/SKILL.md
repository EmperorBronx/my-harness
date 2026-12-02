---
name: using-coreml-in-swift
description: Guides the use of the native Core ML framework in Swift 6—bundling and loading .mlmodel/.mlpackage models, MLModel.load(contentsOf:configuration:) async, MLModelConfiguration and MLComputeUnits, predictions, Vision integration and model update strategy. Use when a feature runs a trained machine-learning model on device on iOS 17+.
---

# Utiliser Core ML en Swift 6

## Objectif principal
Fournir à `developer-swift` l'exécution de modèles d'apprentissage automatique sur l'appareil avec Core ML, en Swift 6 strict. Les modèles sont des **artefacts versionnés** ; les décisions métier issues d'une prédiction sont validées côté serveur. Pour les images : `developer-swift-lib-vision` ; pour le texte : `developer-swift-lib-naturallanguage` ; pour l'IA générative système : `developer-swift-lib-foundationmodels`.

## Déclencheurs
- Classification/détection/régression avec un modèle personnalisé (Create ML, conversion).
- Choix de l'unité de calcul (CPU/GPU/Neural Engine), chargement asynchrone, mise à jour du modèle.

## Données d'entrée
- **Obligatoire :** modèle (`.mlmodel`/`.mlpackage`), entrées/sorties, latence cible.
- **Optionnel :** iOS minimal (défaut : 17), mise à jour distante du modèle.

## Disponibilité
- `import CoreML` ; framework **iOS 11.0** ; `MLModelConfiguration`, `MLComputeUnits` iOS 12.0 ; `MLModel.load(contentsOf:configuration:)` (`async`) **iOS 15.0** ; `MLModel.prediction(from:)` iOS 11, `predictions(from:options:)` (lot) iOS 12 (confirmés).
- Aucune permission ni clé `Info.plist` ; Xcode génère une classe Swift par modèle ajouté à la cible.

## Instructions de fonctionnement
- **Chargement :** `let model = try await MLModel.load(contentsOf: url, configuration: config)` (confirmé) hors thread principal ; charger **une fois** et réutiliser (coûteux). Avec la classe générée : `try await MonModele.load(configuration:)` (forme à vérifier).
- **Configuration :** `MLModelConfiguration().computeUnits` (`.all`, `.cpuOnly`, `.cpuAndGPU`, `.cpuAndNeuralEngine` : valeurs à vérifier) ; `.cpuOnly` utile aux tests déterministes.
- **Prédiction :** classe générée (entrées typées) ou `MLModel.prediction(from:)` avec un `MLFeatureProvider` ; lot : `predictions(from:options:)` (confirmé).
- **Vision :** `CoreMLRequest`/`VNCoreMLRequest` (confirmés) pour les modèles d'image avec prétraitement automatique.
- **Taille/distribution :** modèle volumineux = poids de l'app ; téléchargement à la demande + compilation `MLModel.compileModel(at:)` (à vérifier), stockage dans Application Support.
- **Swift 6 :** `MLModel` : sendabilité à vérifier → l'encapsuler dans un acteur `Predictor` qui reçoit/retourne des types `Sendable` ; fournisseurs de features (`MLFeatureProvider`) créés localement. Ne jamais prédire sur `@MainActor`.
- **Accessibilité :** ne pas présenter une prédiction comme certaine ; afficher confiance et alternative manuelle ; explications textuelles.
- **Confidentialité :** inférence locale ; pas d'envoi des entrées utilisateur au serveur sans consentement ; ne pas journaliser entrées/sorties personnelles.

## Déroulé
1. Intégrer le modèle (version et jeu d'évaluation documentés).
2. Charger en `async` une fois, choisir les unités de calcul.
3. Prédire hors principal, mesurer la latence sur appareil.
4. Valider, borner et faire confirmer ; remonter au serveur ce qui doit être autorisé.

## Format de sortie
Acteur `Predictor` Swift 6 + contrat entrée/sortie + indicateurs de performance.

## Règles de qualité
- Règles métier et seuils de décision côté serveur (ou configurables), pas codés en dur dans le client ; version du modèle tracée.
- Résultat précédent en cache affiché d'abord ; fonctionne hors ligne.
- Aucun secret en dur (pas de clé dans le modèle). Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Modèle absent/corrompu :** erreur de chargement → désactiver la fonction.
- **Entrées invalides :** valider forme/type avant prédiction.
- **Simulateur :** performances différentes (pas de Neural Engine) ; mesurer sur appareil.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import CoreML

actor Predictor {
    private var model: MLModel?

    func prepare(modelURL: URL) async throws {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        model = try await MLModel.load(contentsOf: modelURL, configuration: configuration)
    }
}
```
`modelURL` désigne un modèle compilé (`.mlmodelc`) : à vérifier.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/coreml (+ `/mlmodel`, `/mlmodel/load(contentsof:configuration:)`, `/mlmodel/prediction(from:)`, `/mlmodel/predictions(from:options:)`, `/mlmodelconfiguration`, `/mlcomputeunits`)
- https://developer.apple.com/documentation/vision/coremlrequest
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
