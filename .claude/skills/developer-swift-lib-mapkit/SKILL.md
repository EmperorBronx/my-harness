---
name: using-mapkit-in-swift
description: Guides the use of the native MapKit framework (with CoreLocation when inseparable) in Swift 6 and SwiftUI—Map view, camera, Marker/Annotation/MapPolyline, MKLocalSearch place search, MKDirections routes, and location authorization with Info.plist keys. Use when a feature displays a map, annotations, searches places, computes routes or needs the user's location on iOS 17+.
---

# Utiliser MapKit (et CoreLocation) en Swift 6

## Objectif principal
Fournir à `developer-swift` les API MapKit confirmées par la documentation Apple pour afficher une carte SwiftUI, placer des annotations, rechercher des lieux, calculer des itinéraires et gérer la permission de localisation, en Swift 6 strict.

## Déclencheurs
- Carte, pastilles/annotations, tracé, zone visible, suivi de la position de l'utilisateur.
- Recherche de lieux (`MKLocalSearch`), saisie assistée (`MKLocalSearchCompleter`), itinéraire (`MKDirections`).
- Demande d'autorisation de localisation, texte d'usage `Info.plist`, position en direct.

## Données d'entrée
- **Obligatoire :** fonctionnalité visée (affichage, recherche, itinéraire, position).
- **Optionnel :** iOS minimal (défaut : 17), besoin de position « en cours d'utilisation » ou en arrière-plan, source des lieux (serveur ou MapKit).

## Disponibilité
- Frameworks : `import MapKit` (+ `import CoreLocation` pour la position). SwiftUI : `Map` avec `MapContentBuilder`, `MapCameraPosition`, `Marker`, `MapPolyline`, `MapStyle`, `MapReader`, `MapUserLocationButton` : **iOS 17.0** (confirmé). `MapSelection` : iOS 18.0. `CLLocationUpdate.liveUpdates` : iOS 17.0. `CLServiceSession` : iOS 18.0.
- `MKLocalSearch` (iOS 6.1), `MKDirections` (iOS 7.0), `MKLocalSearchCompleter` (iOS 9.3), `MKMapItem` (iOS 6.0).
- Capacité Xcode : aucune capacité requise pour la localisation « en cours d'utilisation » (à vérifier pour l'arrière-plan : *Background Modes*, `UIBackgroundModes` `location`).
- Clés `Info.plist` (confirmées dans la doc CoreLocation) : `NSLocationWhenInUseUsageDescription` (texte affiché pour l'accès au premier plan), `NSLocationAlwaysAndWhenInUseUsageDescription` (seulement si accès permanent), `NSLocationDefaultAccuracyReduced`. Le texte d'usage doit être localisé (`InfoPlist.xcstrings`, à vérifier pour le format exact dans le projet) ; le demander au minimum nécessaire.

## Instructions de fonctionnement
- **Carte SwiftUI :** `Map(initialPosition:bounds:interactionModes:scope:content:)` (annoté `@MainActor`) ou version avec `position:` liée à un `@State var position: MapCameraPosition`. Positions : `.automatic`, `.region(MKCoordinateRegion)`, `.userLocation(followsHeading:fallback:)`.
- **Contenu :** `Marker`, `Annotation` (vue SwiftUI personnalisée, à vérifier pour la signature exacte), `MapPolyline(coordinates:)` ou depuis `MKRoute.polyline`, `MapCircle`/`MapPolygon` (à vérifier). Style : `.mapStyle(_:)`, contrôles : `.mapControls { MapUserLocationButton() ... }`.
- **Sélection :** `MapSelection` (iOS 18) ; sous iOS 17, utiliser le paramètre `selection:` avec un tag (à vérifier).
- **Recherche :** `MKLocalSearch.Request` (`naturalLanguageQuery`, `region`, `resultTypes`) ; `MKLocalSearch(request:).start() async throws -> MKLocalSearch.Response` (confirmé). Saisie assistée : `MKLocalSearchCompleter.queryFragment` (propriété modifiable) et délégué, à utiliser avec anti-rebond.
- **Itinéraire :** `MKDirections.Request` (`source`, `destination` en `MKMapItem?`, `transportType`) ; `MKDirections(request:).calculate() async throws -> MKDirections.Response` (confirmé) ; `MKRoute.polyline`, `expectedTravelTime`. Ouvrir Maps : `MKMapItem.openInMaps(launchOptions:)`.
- **MKMapItem :** `init(placemark:)` est **déprécié en iOS 26** au profit de `init(location:address:)` (iOS 26.0, `MKAddress?`). Si l'iOS minimal < 26, protéger avec `#available`.
- **Localisation :**
  - Autorisation : `CLLocationManager.requestWhenInUseAuthorization()` (iOS 8) ; réagir via `locationManagerDidChangeAuthorization(_:)` (iOS 14) ; `accuracyAuthorization` (iOS 14) ; statuts `CLAuthorizationStatus` (`notDetermined`, `restricted`, `denied`, `authorizedWhenInUse`, `authorizedAlways`).
  - Position moderne : `for try await update in CLLocationUpdate.liveUpdates()` → `update.location: CLLocation?` (confirmé). `CLServiceSession` (iOS 18) fournit des diagnostics d'autorisation (usage précis : à vérifier).
- **Swift 6 :** vues et `CLLocationManager`/délégué sur `@MainActor` ; `MKLocalSearch.start(completionHandler:)` est déclaré `@MainActor @Sendable`, préférer la variante `async`. Les résultats (`MKMapItem`, `CLLocation`) ne sont pas confirmés `Sendable` (à vérifier) : les convertir en structs `Sendable` (nom, latitude, longitude, identifiant) avant de franchir une frontière d'acteur. Boucle `liveUpdates` dans une `Task` annulée à la disparition de la vue (`.task`).
- **Accessibilité :** libellés localisés des `Marker`/`Annotation`, ne pas transmettre l'information uniquement par la couleur, alternative en liste des lieux (VoiceOver), Dynamic Type dans les annotations personnalisées.
- **Confidentialité :** demander la permission au moment où elle est utile, expliquer le refus, ne pas journaliser ni envoyer la position sans nécessité ; les itinéraires/recherches transmettent des requêtes aux serveurs Apple.

## Déroulé
1. Confirmer iOS minimal et besoin de position (premier plan seulement par défaut).
2. Déclarer les clés `Info.plist` ; textes dans les catalogues de chaînes.
3. Modéliser les lieux en structs `Sendable` ; afficher d'abord le cache local (lieux distants), puis rafraîchir.
4. Implémenter carte, recherche, itinéraire ; gérer états chargement/vide/erreur/permission refusée.
5. Tester (logique de mapping, états d'autorisation via protocole injectable) ; vérifier sur appareil.

## Format de sortie
Code SwiftUI/Swift 6 + liste des clés `Info.plist` à ajouter + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** pour les lieux issus du serveur (voir `developer-front-cache`) ; la recherche MapKit est une donnée distante : conserver les derniers résultats.
- Tous les textes (titres de marqueurs, erreurs, boutons, textes d'usage) dans `Localizable.xcstrings`.
- Aucune règle métier dupliquée côté client (zones de livraison, tarifs, éligibilité : serveur) ; le client affiche et saisit.
- Swift 6 strict ; aucune API non listée ici sans vérification dans la documentation.
- Pas de dépendance tierce de cartographie.
- Position, autorisations et surveillance de régions en détail : voir `developer-swift-lib-corelocation`.

## Gestion des exceptions
- **Permission refusée ou restreinte :** carte utilisable sans position ; proposer d'ouvrir les Réglages.
- **Précision réduite :** respecter `accuracyAuthorization` ; ne pas exiger la précision complète sans motif (`NSLocationTemporaryUsageDescriptionDictionary` : à vérifier).
- **Simulateur :** la position se simule (Debug > Simulate Location) ; comportement des recherches/itinéraires à valider sur appareil.
- **Erreurs `MKLocalSearch`/`MKDirections` :** aucun résultat, réseau absent, limitation de débit : afficher le dernier cache et un message localisé (codes `MKError` : à vérifier).
- **Dépréciations :** `MKMapItem(placemark:)` (iOS 26) ; l'ancienne `Map(coordinateRegion:)` n'est pas traitée ici (à vérifier) : préférer `MapCameraPosition`.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import MapKit

struct Place: Identifiable, Sendable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
}

struct PlacesMapView: View {
    let places: [Place]
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $position) {
            ForEach(places) { place in
                Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
            }
            UserAnnotation()
        }
        .mapControls { MapUserLocationButton() }
    }
}

@MainActor
func search(_ text: String, in region: MKCoordinateRegion) async throws -> [Place] {
    let request = MKLocalSearch.Request()
    request.naturalLanguageQuery = text
    request.region = region
    let response = try await MKLocalSearch(request: request).start()
    return response.mapItems.enumerated().map { index, item in
        // MKMapItem.location : iOS 26 ; sous iOS 17-25 utiliser placemark.coordinate (à vérifier)
        let c = item.placemark.coordinate
        return Place(id: "\(index)", name: item.name ?? "", latitude: c.latitude, longitude: c.longitude)
    }
}
```
`UserAnnotation` et `response.mapItems` : non vérifiés dans cette session (à vérifier).

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/mapkit/map, `/mapcameraposition`, `/marker`, `/mappolyline`, `/mapcontentbuilder`, `/mapreader`, `/mapuserlocationbutton`, `/mapselection`
- https://developer.apple.com/documentation/mapkit/mklocalsearch, `/mkdirections`, `/mklocalsearchcompleter`, `/mkmapitem`, `/mkroute`
- https://developer.apple.com/documentation/corelocation (et `cllocationupdate`, `cllocationmanager`, `clservicesession`, clés `NSLocation*`)
- Pages WebFetch HTML rendues en JavaScript : non exploitables ; contenu issu de l'API JSON uniquement. Sessions WWDC non consultées.
- Référence : iOS 17 (cible), doc consultée avec API iOS 26 ; Xcode non vérifié.
