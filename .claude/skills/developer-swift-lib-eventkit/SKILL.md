---
name: using-eventkit-in-swift
description: Guides the use of the native EventKit and EventKit UI frameworks in Swift 6—EKEventStore, iOS 17 access levels (full, write-only), calendar events and reminders, EKEventEditViewController, store-changed handling and Info.plist keys. Use when a feature reads or adds calendar events or reminders on iOS 17+.
---

# Utiliser EventKit en Swift 6

## Objectif principal
Fournir à `developer-swift` l'accès au calendrier et aux rappels avec les niveaux d'accès d'iOS 17 (accès complet ou écriture seule), en Swift 6 strict. Principe : demander le **minimum** (écriture seule pour « ajouter au calendrier »).

## Déclencheurs
- « Ajouter au calendrier » un événement de l'app ; lecture des événements pour affichage.
- Création/lecture de rappels.
- Éditeur d'événement système (`EKEventEditViewController`).

## Données d'entrée
- **Obligatoire :** lecture ou simple ajout ; événements ou rappels.
- **Optionnel :** calendrier cible, alarmes, récurrence, iOS minimal (défaut : 17).

## Disponibilité
- `import EventKit` (+ `import EventKitUI`) ; `EKEventStore` iOS 4.0 ; `requestFullAccessToEvents(completion:)`, `requestWriteOnlyAccessToEvents(completion:)`, `requestFullAccessToReminders(completion:)`, `EKAuthorizationStatus.fullAccess`, `.writeOnly` : **iOS 17.0** (confirmés).
- **Déprécié iOS 17.0 :** `requestAccess(to:completion:)` (confirmé) → les méthodes `requestFullAccess…`/`requestWriteOnlyAccess…`.
- **Info.plist (iOS 17) :** `NSCalendarsFullAccessUsageDescription`, `NSCalendarsWriteOnlyAccessUsageDescription`, `NSRemindersFullAccessUsageDescription` (confirmés) ; textes localisés.
- Pas de capacité Xcode.

## Instructions de fonctionnement
- **Une `EKEventStore`** de longue durée (créer coûte cher ; à vérifier).
- **Écriture seule :** `try await store.requestWriteOnlyAccessToEvents()` (forme `async` générée depuis `completion`, à vérifier) puis créer un `EKEvent(eventStore:)` (titre, `startDate`, `endDate`, `calendar = store.defaultCalendarForNewEvents`) et `try store.save(event, span: .thisEvent)` (`save(_:span:)` confirmé).
- **Lecture :** accès complet ; `predicateForEvents(withStart:end:calendars:)` puis `events(matching:)` (confirmés) — appels **synchrones et potentiellement lents** : exécuter hors `@MainActor`.
- **Rappels :** `EKReminder` (iOS 6) ; accès complet requis.
- **État :** `EKEventStore.authorizationStatus(for: .event)` (confirmé) ; `.writeOnly`, `.fullAccess`, `.denied`, `.restricted`, `.notDetermined`.
- **UI système :** `EKEventEditViewController` (EventKit UI, iOS 4) via `UIViewControllerRepresentable` ; permet d'ajouter un événement avec l'interface Apple (nécessité d'une permission pour ce flux : à vérifier).
- **Changements :** observer la notification de modification du store (`EKEventStoreChanged` : nom exact à vérifier) puis recharger.
- **Swift 6 :** `EKEventStore` et `EKEvent` : sendabilité non confirmée ; encapsuler dans un acteur `CalendarService` et exposer des `struct` (`id`, titre, dates) à l'UI `@MainActor`.
- **Accessibilité :** libellés de dates localisés (`Date.FormatStyle`), confirmation textuelle d'ajout, VoiceOver sur les listes d'événements.
- **Confidentialité :** lire le moins possible ; ne pas envoyer le contenu du calendrier à un serveur sans consentement ; ne pas journaliser titres/participants.

## Déroulé
1. Choisir le niveau d'accès minimal et déclarer la clé correspondante.
2. Demander l'accès au moment de l'action ; traiter le refus.
3. Lire/écrire hors thread principal ; publier des valeurs `Sendable`.
4. Observer les changements ; tester sur appareil avec plusieurs comptes de calendrier.

## Format de sortie
Code Swift 6 (acteur + modèles) + clé(s) `Info.plist` justifiée(s).

## Règles de qualité
- Règles métier (horaires, disponibilité) côté serveur ; le calendrier reçoit un événement déjà validé.
- Cache local des événements de l'app affiché d'abord ; ajout au calendrier non bloquant.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Accès refusé/restreint :** proposer l'export `.ics` ou le lien vers Réglages (alternative : à définir).
- **Aucun calendrier modifiable :** message explicite.
- **Simulateur :** calendriers de test ; tester l'iCloud sur appareil.
- **Dépréciations :** `requestAccess(to:completion:)` (iOS 17).

## Exemples pratiques (non compilés)
```swift
import EventKit

actor CalendarService {
    private let store = EKEventStore()

    func addEvent(title: String, start: Date, end: Date) async throws {
        guard try await store.requestWriteOnlyAccessToEvents() else { return }
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = end
        event.calendar = store.defaultCalendarForNewEvents
        try store.save(event, span: .thisEvent)
    }
}
```
Forme `async` de `requestWriteOnlyAccessToEvents()` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/eventkit (+ `/ekeventstore`, `/ekeventstore/requestfullaccesstoevents(completion:)`, `/ekeventstore/requestwriteonlyaccesstoevents(completion:)`, `/ekeventstore/requestfullaccesstoreminders(completion:)`, `/ekeventstore/requestaccess(to:completion:)`, `/ekeventstore/save(_:span:)`, `/ekeventstore/predicateforevents(withstart:end:calendars:)`, `/ekauthorizationstatus/fullaccess`, `/ekevent`, `/ekreminder`)
- https://developer.apple.com/documentation/eventkitui (+ `/ekeventeditviewcontroller`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nscalendarsfullaccessusagedescription (+ `writeonly`, `nsremindersfullaccessusagedescription`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
