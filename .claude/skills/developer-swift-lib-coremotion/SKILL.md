---
name: using-coremotion-in-swift
description: Guides the use of the native Core Motion framework in Swift 6—CMMotionManager (accelerometer, gyroscope, device motion), CMPedometer step counting, CMMotionActivityManager activity recognition, CMAltimeter, CMHeadphoneMotionManager, motion permission and a single shared manager pattern. Use when a feature reads motion sensors, steps or user activity on iOS 17+.
---

# Utiliser Core Motion en Swift 6

## Objectif principal
Fournir à `developer-swift` l'accès aux capteurs de mouvement, au podomètre et à la reconnaissance d'activité avec Core Motion, en Swift 6 strict, en maîtrisant batterie et confidentialité. Pour les pas/entraînements agrégés et partagés avec Santé, voir `developer-swift-lib-healthkit`.

## Déclencheurs
- Accéléromètre/gyroscope/attitude (jeux, mesures, détection de secousse).
- Compteur de pas et distance (`CMPedometer`), activité (marche, course, véhicule).
- Altitude relative (`CMAltimeter`), mouvement des écouteurs (`CMHeadphoneMotionManager`).

## Données d'entrée
- **Obligatoire :** capteur(s) et fréquence d'échantillonnage nécessaires.
- **Optionnel :** besoin d'historique, d'arrière-plan, iOS minimal (défaut : 17).

## Disponibilité
- `import CoreMotion` ; `CMMotionManager` iOS 4.0 ; `CMMotionActivityManager` iOS 7.0 ; `CMPedometer` iOS 8.0 (`authorizationStatus()` iOS 11.0) ; `CMAltimeter` iOS 8.0 ; `CMHeadphoneMotionManager` iOS 14.0 (confirmés).
- **Info.plist :** `NSMotionUsageDescription` (confirmé) pour l'activité/pas ; texte localisé.
- Aucune capacité Xcode. **Simulateur : pas de capteurs** ; appareil réel requis.

## Instructions de fonctionnement
- **Une seule `CMMotionManager` par app** (recommandation Apple classique, à vérifier dans la page) ; tester `isDeviceMotionAvailable`, `isGyroAvailable` (confirmés) avant usage.
- **Mouvement de l'appareil :** régler `deviceMotionUpdateInterval` (confirmé) au plus lent acceptable, puis `startDeviceMotionUpdates(to:withHandler:)` (confirmé) avec une `OperationQueue` ; `stopDeviceMotionUpdates()` (confirmé) dès que l'écran disparaît. Accéléromètre : `accelerometerUpdateInterval`.
- **Podomètre :** `CMPedometer.isStepCountingAvailable()` (confirmé) ; `queryPedometerData(from:to:withHandler:)` pour l'historique, `startUpdates(from:withHandler:)` pour le direct (confirmés) ; `CMPedometer.authorizationStatus()` pour l'état.
- **Activité :** `CMMotionActivityManager.isActivityAvailable()` (confirmé) + `startActivityUpdates(to:withHandler:)` (confirmé).
- **Altitude :** `CMAltimeter.startRelativeAltitudeUpdates(to:withHandler:)` (confirmé, vérifier `isRelativeAltitudeAvailable`).
- **Swift 6 :** les rappels s'exécutent sur l'`OperationQueue` fournie : copier les mesures dans des `struct` `Sendable` puis publier. Encapsuler en `AsyncStream<MotionSample>` (`onTermination` → arrêt des capteurs). Les types `CMDeviceMotion`/`CMPedometerData` ne sont pas confirmés `Sendable` : ne pas les passer entre isolations. État d'UI en `@Observable @MainActor`.
- **Accessibilité :** offrir une alternative à l'interaction par mouvement (geste/bouton), respecter *Réduire les animations* si l'UI réagit à l'inclinaison (effets parallaxe).
- **Confidentialité :** données de mouvement/activité = données personnelles ; ne les envoyer au serveur qu'avec consentement et agrégées ; ne pas journaliser les séries brutes.

## Déroulé
1. Choisir le capteur le plus économe ; déclarer `NSMotionUsageDescription` si activité/pas.
2. Vérifier la disponibilité et l'autorisation.
3. Démarrer avec l'intervalle minimal utile, arrêter à la disparition de la vue.
4. Tester sur appareil réel (batterie, rotation, arrière-plan).

## Format de sortie
Code Swift 6 (flux `AsyncStream` + modèle `Sendable`) + capteurs/fréquences choisis.

## Règles de qualité
- Règles métier (objectifs de pas, seuils) côté serveur ; le client affiche et remonte des mesures.
- Dernier cumul affiché depuis le cache local pendant la lecture ; hors ligne OK.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Capteur indisponible (iPad, simulateur) :** désactiver la fonctionnalité avec message.
- **Autorisation refusée :** résultat vide/erreur ; guider vers Réglages.
- **Arrière-plan :** les mises à jour en direct s'interrompent ; utiliser les requêtes d'historique au retour.
- **Dépréciations :** aucune confirmée ; `CMBatchedSensorManager` (page présente, détails non lus : à vérifier).

## Exemples pratiques (non compilés)
```swift
import CoreMotion

struct TiltSample: Sendable { let pitch: Double; let roll: Double }

func tiltStream(manager: CMMotionManager) -> AsyncStream<TiltSample> {
    AsyncStream { continuation in
        guard manager.isDeviceMotionAvailable else { continuation.finish(); return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: OperationQueue()) { motion, _ in
            guard let attitude = motion?.attitude else { return }
            continuation.yield(TiltSample(pitch: attitude.pitch, roll: attitude.roll))
        }
        continuation.onTermination = { _ in manager.stopDeviceMotionUpdates() }
    }
}
```
Capture de `manager` dans une closure `@Sendable` : à valider à la compilation (Swift 6).

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/coremotion (+ `/cmmotionmanager`, `/cmpedometer`, `/cmmotionactivitymanager`, `/cmaltimeter`, `/cmheadphonemotionmanager`, `/cmmotionmanager/startdevicemotionupdates(to:withhandler:)`, `/cmpedometer/querypedometerdata(from:to:withhandler:)`, `/cmbatchedsensormanager`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nsmotionusagedescription
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
