---
name: using-weatherkit-in-swift
description: Guides the use of the native WeatherKit framework in Swift 6—WeatherService, weather(for:) and typed queries (current, hourly, daily, alerts), mandatory Apple Weather attribution, WeatherKit capability and entitlement, quotas and caching. Use when a feature shows weather conditions or forecasts for a location on iOS 17+.
---

# Utiliser WeatherKit en Swift 6

## Objectif principal
Fournir à `developer-swift` la récupération de météo (conditions actuelles, prévisions horaires/quotidiennes, alertes) avec WeatherKit, en Swift 6 strict, en respectant l'attribution Apple obligatoire. Les appels sont facturés/limités par quota du compte développeur : mettre en cache.

## Déclencheurs
- Afficher la météo d'un lieu, prévisions sur plusieurs jours, alertes météo sévères.
- Statistiques historiques (`dailyStatistics`, `hourlyStatistics`).

## Données d'entrée
- **Obligatoire :** lieu (`CLLocation`), données voulues (actuelles, horaires, quotidiennes).
- **Optionnel :** langue/unités, iOS minimal (défaut : 17).

## Disponibilité
- `import WeatherKit` ; framework **iOS 16.0** ; `WeatherService`, `WeatherAttribution`, `WeatherQuery`, `CurrentWeather`, `DayWeather` : iOS 16.0 (confirmés).
- **Entitlement :** `com.apple.developer.weatherkit` (iOS 16, confirmé) ; capacité *WeatherKit* à activer à la fois dans Xcode et dans l'identifiant d'app du compte développeur (à vérifier). Accès réseau requis.
- Aucune clé `Info.plist` propre ; la localisation de l'utilisateur relève de CoreLocation (`developer-swift-lib-corelocation`).

## Instructions de fonctionnement
- **Service :** `WeatherService.shared` (confirmé) ou `WeatherService()` ; `try await service.weather(for: location)` retourne `Weather` (confirmé) ; variantes `weather(for:including:_:)` avec `WeatherQuery` (ex. `.current`, `.daily`, `.hourly`, `.alerts` : noms à vérifier) pour ne charger que le nécessaire.
- **Statistiques :** `dailyStatistics(for:forDaysIn:including:)`, `hourlyStatistics(for:forHoursIn:including:)` (confirmés).
- **Attribution obligatoire :** `try await service.attribution` (confirmé : « inclut une page légale et la marque Apple Weather ») ; afficher la marque (logo, URL `squareMarkURL`/variantes : noms à vérifier) et le lien `legalPageURL` (confirmé) à chaque affichage de données WeatherKit.
- **Mise en cache :** les résultats portent des dates de validité ; ne pas redemander à chaque rendu (quotas) ; conserver la dernière réponse localement et la marquer « mise à jour il y a… ».
- **Swift 6 :** `Weather` et sous-types sont des valeurs (sendabilité à vérifier) ; isoler les appels dans un acteur `WeatherRepository` et publier des `struct` d'affichage `Sendable` (température formatée via `Measurement` + `.formatted()`).
- **Accessibilité :** ne pas décrire la météo uniquement par icône/couleur : texte (« Pluie, 12 °C ») pour VoiceOver ; unités localisées.
- **Confidentialité :** le lieu est envoyé à Apple ; utiliser une précision réduite si suffisante ; ne pas journaliser les coordonnées.

## Déroulé
1. Activer WeatherKit (capacité + App ID) ; obtenir la position (skill corelocation).
2. Charger via requêtes ciblées, mettre en cache.
3. Afficher données + attribution ; gérer l'état hors ligne avec le cache.

## Format de sortie
Acteur Swift 6 + modèles d'affichage `Sendable` + vue SwiftUI avec attribution.

## Règles de qualité
- Règles métier (alertes propres au produit, seuils) côté serveur ; le client affiche les données Apple + règle serveur.
- **Dernière météo en cache affichée d'abord** pendant la requête ; hors ligne OK.
- Aucun secret en dur : WeatherKit utilise l'identité de l'app (pas de clé API client). Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Capacité absente/refus d'authentification :** erreur de service ; vérifier App ID et entitlement.
- **Quota/limite/réseau :** afficher le cache, réessayer plus tard.
- **Simulateur :** requiert la connexion et l'identité d'app valide ; à vérifier.
- **Dépréciations :** aucune confirmée.

## Exemples pratiques (non compilés)
```swift
import WeatherKit
import CoreLocation

struct WeatherSummary: Sendable { let temperature: String; let condition: String }

actor WeatherRepository {
    func current(at location: CLLocation) async throws -> WeatherSummary {
        let weather = try await WeatherService.shared.weather(for: location)
        let current = weather.currentWeather
        return WeatherSummary(temperature: current.temperature.formatted(),
                              condition: current.condition.description)
    }
}
```
`currentWeather`, `condition.description` : à valider à la compilation ; afficher l'attribution (`WeatherService.shared.attribution`).

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/weatherkit (+ `/weatherservice`, `/weatherservice/weather(for:)`, `/weatherservice/attribution`, `/weatherservice/shared`, `/weatherattribution`, `/weatherattribution/legalpageurl`, `/weatherquery`, `/currentweather`, `/dayweather`)
- https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.weatherkit
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
