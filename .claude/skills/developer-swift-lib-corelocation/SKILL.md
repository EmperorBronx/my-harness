---
name: using-corelocation-in-swift
description: Guides the use of the native CoreLocation framework in Swift 6 and SwiftUI—authorization (When In Use, Always, reduced accuracy), CLLocationUpdate.liveUpdates, CLLocationManager, CLServiceSession, CLMonitor region monitoring, background location and geocoding, with Info.plist keys. Use when a feature needs the user's position, geofencing, distance computation or background location on iOS 17+.
---

# Utiliser CoreLocation en Swift 6

## Objectif principal
Fournir à `developer-swift` les API CoreLocation confirmées par la documentation Apple pour demander l'autorisation, obtenir la position (premier plan ou arrière-plan), surveiller des zones, en Swift 6 strict et avec un minimum de données collectées. Pour l'affichage de carte, voir `developer-swift-lib-mapkit` (qui couvre déjà la position pour la carte) ; cette skill approfondit CoreLocation seul.

## Déclencheurs
- Position actuelle, suivi en direct, distance entre deux points, géorepérage (`CLMonitor`).
- Demande d'autorisation, texte d'usage, précision réduite, refus ou restriction.
- Position en arrière-plan, indicateur de localisation, conversion adresse/coordonnées.

## Données d'entrée
- **Obligatoire :** fonctionnalité visée et niveau d'accès nécessaire (When In Use par défaut).
- **Optionnel :** iOS minimal (défaut : 17), besoin d'arrière-plan, précision requise, destination des données (serveur).

## Disponibilité
- `import CoreLocation` (framework iOS 2.0). `CLLocationUpdate.liveUpdates(_:)`, `CLMonitor` (actor), `CLBackgroundActivitySession` : **iOS 17.0** (confirmé). `CLServiceSession` et les diagnostics `CLLocationUpdate` (`authorizationDenied`, `accuracyLimited`, `serviceSessionRequired`, `locationUnavailable`…) : **iOS 18.0** (confirmé) : écart par rapport à l'hypothèse iOS 17, protéger avec `#available(iOS 18, *)`.
- `CLLocationManager.requestWhenInUseAuthorization()` / `requestAlwaysAuthorization()` : iOS 8.0 ; `accuracyAuthorization` : iOS 14.0 ; `allowsBackgroundLocationUpdates` : iOS 9.0 ; `showsBackgroundLocationIndicator` : iOS 11.0.
- **Clés `Info.plist` (confirmées dans la doc) :** `NSLocationWhenInUseUsageDescription` (obligatoire pour la demande), `NSLocationAlwaysAndWhenInUseUsageDescription` (accès permanent), `NSLocationDefaultAccuracyReduced`. `NSLocationAlwaysUsageDescription` est cité par la doc de `requestAlwaysAuthorization()` (clé historique, usage actuel : à vérifier). `NSLocationRequireExplicitServiceSession` : cité par la doc (effet : à vérifier). Textes d'usage localisés (`InfoPlist.xcstrings`, format à vérifier dans le projet).
- **Capacité :** arrière-plan = *Signing & Capabilities* > *Background Modes* > « Location updates » (ajoute `UIBackgroundModes` `location`) (confirmé). Aucune capacité pour le premier plan.

## Instructions de fonctionnement
- **Principe :** demander l'autorisation seulement quand la fonctionnalité est utilisée, au niveau minimal (When In Use préféré). Pour obtenir Always, demander d'abord When In Use puis Always ; « Allow Once » ignore la demande Always (confirmé).
- **Position moderne (iOS 17) :** `for try await update in CLLocationUpdate.liveUpdates() { update.location }` (`location: CLLocation?`, `isStationary`). Configuration via `CLLocationUpdate.LiveConfiguration`. Le système peut présenter l'invite d'autorisation à la première itération. Annuler la `Task` à la disparition de la vue (`.task`).
- **Diagnostics (iOS 18) :** tester `update.authorizationDenied`, `accuracyLimited`, `locationUnavailable`… pour expliquer l'absence de position ; `CLServiceSession(authorization: .whenInUse)` exprime le besoin d'autorisation d'un parcours (garder la référence pendant le parcours, `invalidate()` à la fin) ; `diagnostics` observable.
- **Gestionnaire classique :** `CLLocationManager` + `CLLocationManagerDelegate` ; assigner le délégué immédiatement ; réagir à `locationManagerDidChangeAuthorization(_:)` ; `authorizationStatus` (`notDetermined`, `restricted`, `denied`, `authorizedWhenInUse`, `authorizedAlways`) ; régler `desiredAccuracy` et `distanceFilter` au besoin réel ; `requestLocation()` pour une position ponctuelle ; `locationServicesEnabled()` avant usage.
- **Précision réduite :** si `accuracyAuthorization == .reducedAccuracy`, `desiredAccuracy` n'a plus d'effet et la surveillance de régions/balises est indisponible (confirmé). Temporaire pleine précision : `requestTemporaryFullAccuracyAuthorization(withPurposeKey:)` (clé `NSLocationTemporaryUsageDescriptionDictionary` : à vérifier).
- **Surveillance de zones :** `CLMonitor(_:)` (actor) ; `add(_:identifier:assuming:)` avec `CLMonitor.CircularGeographicCondition` ; observer `events` (async). Non disponible pour une app iPhone/iPad compatible tournant sur visionOS.
- **Arrière-plan :** activer *Location updates*, créer `CLBackgroundActivitySession` (iOS 17) et/ou `CLServiceSession` au premier plan ; recréer au lancement en arrière-plan. `allowsBackgroundLocationUpdates = true` pour le gestionnaire classique ; `showsBackgroundLocationIndicator` pour la transparence. Une app SwiftUI doit gérer le cycle de vie (`UIApplicationDelegateAdaptor`) : voir l'article « Supporting live updates in SwiftUI and Mac Catalyst apps ». L'arrière-plan reste une exception à justifier.
- **Géocodage :** `CLGeocoder` est **déprécié en iOS 26** (confirmé, remplaçant : API MapKit, à vérifier) ; limité en débit : une requête par action utilisateur, réutiliser les résultats, pas en arrière-plan.
- **Calculs :** `CLLocation.distance(from:)` ; `CLLocationCoordinate2D` pour les coordonnées.
- **Swift 6 :** `CLLocationManager` et son délégué sur `@MainActor` (réception sur le thread de création : à vérifier) ; `CLLocation` n'est pas confirmé `Sendable` : convertir en struct `Sendable` (latitude, longitude, précision, horodatage) avant de franchir un acteur ; les vues sur `@MainActor`.
- **Accessibilité :** ne jamais rendre la position obligatoire ; alternative de saisie manuelle ; message clair et Dynamic Type pour l'état « permission refusée » avec bouton vers les Réglages.
- **Confidentialité :** minimiser (précision réduite suffisante ? premier plan suffisant ?), ne pas journaliser ni envoyer la position sans nécessité, durée de conservation côté serveur ; la position est une donnée personnelle sensible (voir `security-data-privacy`).

## Déroulé
1. Choisir niveau d'accès, précision, besoin d'arrière-plan.
2. Déclarer les clés `Info.plist` (et *Background Modes* si besoin) ; textes localisés.
3. Isoler la position derrière un protocole injectable (`Sendable`) ; implémenter `liveUpdates` ou le gestionnaire.
4. Gérer tous les états : non déterminé, refusé, restreint, précision réduite, indisponible.
5. Tester la logique d'état via le protocole ; valider sur appareil (Debug > Simulate Location dans le simulateur).

## Format de sortie
Code Swift 6 (service de localisation + vue) + clés `Info.plist`/capacités à ajouter + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** pour toute donnée serveur dépendant de la position (dernier résultat affiché pendant l'attente) ; voir `developer-front-cache`.
- Tous les textes (invites, erreurs) dans `Localizable.xcstrings`.
- Aucune règle métier dupliquée côté client (zone de livraison, tarification par distance, éligibilité : serveur) ; le client envoie la position et affiche.
- Aucun secret en clair ; Swift 6 strict ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Refus / restriction :** fonctionnalité dégradée, proposer d'ouvrir les Réglages ; ne pas redemander en boucle (une demande Always n'a d'effet qu'une fois).
- **Services désactivés / mode avion / matériel absent :** vérifier la disponibilité avant usage plutôt que traiter l'erreur après.
- **Simulateur vs appareil :** précision, arrière-plan et régions à valider sur appareil.
- **Erreurs :** `CLError` (codes précis : à vérifier).
- **Dépréciations :** `CLGeocoder` (iOS 26). Alternatives : MapKit (`developer-swift-lib-mapkit`) pour recherche/itinéraire.

## Exemples pratiques (non compilés)
```swift
import CoreLocation

struct UserPosition: Sendable {
    let latitude: Double
    let longitude: Double
    let accuracy: Double
    let timestamp: Date
}

@MainActor
@Observable
final class LocationModel {
    private(set) var position: UserPosition?
    private(set) var isDenied = false

    func start() async {
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if update.authorizationDenied { isDenied = true } // iOS 18 : #available à ajouter si cible iOS 17
                if let l = update.location {
                    position = UserPosition(latitude: l.coordinate.latitude, longitude: l.coordinate.longitude,
                                            accuracy: l.horizontalAccuracy, timestamp: l.timestamp)
                }
            }
        } catch { /* état d'erreur localisé */ }
    }
}
// Vue : .task { await model.start() } : la Task est annulée à la disparition de la vue.
```

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/corelocation (et `/cllocationupdate`, `/cllocationupdate/liveupdates(_:)`, `/cllocationmanager`, `/clauthorizationstatus`, `/cllocation`, `/clgeocoder`, `/clservicesession-pt7n`, `/clmonitor-2r51v`, `/clbackgroundactivitysession-3mzv3`)
- https://developer.apple.com/documentation/corelocation/requesting-authorization-to-use-location-services, `/configuring-your-app-to-use-location-services`, `/handling-location-updates-in-the-background`, `/supporting-live-updates-in-swiftui-and-mac-catalyst-apps`, `/adopting-live-updates-in-core-location`
- Pages des clés `NSLocation*` : non consultées individuellement (404 sur l'API JSON), noms relevés dans les pages ci-dessus.
- Pages HTML rendues en JavaScript : non exploitables ; sessions WWDC non consultées ; Xcode non vérifié. Référence : iOS 17 (cible), doc avec API iOS 26.
