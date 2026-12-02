---
name: using-corebluetooth-in-swift
description: Guides the use of the native Core Bluetooth framework in Swift 6—CBCentralManager scanning and connecting, CBPeripheral services and characteristics, CBPeripheralManager, authorization (CBManagerAuthorization), state restoration, background modes and Info.plist keys. Use when a feature talks to Bluetooth Low Energy peripherals (sensors, trackers, wearables) on iOS 17+.
---

# Utiliser Core Bluetooth en Swift 6

## Objectif principal
Fournir à `developer-swift` l'accès aux périphériques Bluetooth Low Energy (et BR/EDR « Classic » selon la doc) avec Core Bluetooth, en Swift 6 strict. L'API est à délégués et rappels : l'enjeu est de la ramener à un acteur ou une classe isolée sans course de données.

## Déclencheurs
- Scanner, se connecter et échanger avec un périphérique BLE (capteur, objet connecté, accessoire).
- Agir comme périphérique (`CBPeripheralManager`).
- Reconnexion en arrière-plan et restauration d'état.

## Données d'entrée
- **Obligatoire :** UUID de services/caractéristiques du périphérique, rôle (central ou périphérique).
- **Optionnel :** besoin d'arrière-plan, iOS minimal (défaut : 17).

## Disponibilité
- `import CoreBluetooth` ; framework **iOS 5.0** ; `CBManagerAuthorization` iOS 13.0 ; `CBManagerState` iOS 10.0 (confirmés).
- **Info.plist :** `NSBluetoothAlwaysUsageDescription` (iOS 13, confirmé) obligatoire ; `NSBluetoothPeripheralUsageDescription` **déprécié depuis iOS 13** (confirmé). Modes d'arrière-plan : `UIBackgroundModes` (clé confirmée) avec les valeurs Bluetooth central/périphérique (noms exacts : à vérifier).
- Pas d'entitlement spécifique pour le BLE standard. **Pas de Bluetooth sur le simulateur** : appareil réel obligatoire.

## Instructions de fonctionnement
- **Central :** `CBCentralManager(delegate:queue:options:)` (confirmé) ; options `CBCentralManagerOptionShowPowerAlertKey`, `CBCentralManagerOptionRestoreIdentifierKey` (confirmées). Attendre `centralManagerDidUpdateState` avec l'état `.poweredOn` avant de scanner.
- **Autorisation :** `CBManager.authorization` (propriété de type, iOS 13.1, confirmé) → `CBManagerAuthorization` ; l'invite système apparaît à la première utilisation du central.
- **Scan :** `scanForPeripherals(withServices:options:)` (confirmé) avec **filtre sur UUID de services** (obligatoire en arrière-plan, économise la batterie) ; `stopScan()` dès que trouvé.
- **Connexion :** conserver une **référence forte** au `CBPeripheral` ; `connect(_:options:)` (confirmé), assigner son `CBPeripheralDelegate` ; `discoverServices(_:)` (confirmé), puis découverte des caractéristiques, lecture/écriture, `setNotifyValue(_:for:)` (confirmé) pour les notifications.
- **Restauration :** fournir un identifiant de restauration et implémenter `centralManager(_:willRestoreState:)` (confirmé) pour relancer l'app et reprendre les connexions.
- **Swift 6 :** les délégués sont appelés sur la `DispatchQueue` fournie (par défaut le thread principal). Option simple : `@MainActor final class BluetoothManager: NSObject, CBCentralManagerDelegate` créé avec `queue: nil` (file principale), méthodes de délégué `nonisolated` + `MainActor.assumeIsolated` (à vérifier) ; ou file série dédiée avec classe `@unchecked Sendable` documentée. Les types `CBPeripheral`/`CBCharacteristic` ne sont pas confirmés `Sendable` : ne publier vers l'UI que des **valeurs** (`struct` avec nom, RSSI, `UUID`, `Data`). Convertir en `AsyncStream` pour les notifications de caractéristique.
- **Accessibilité :** liste des appareils avec nom/état en texte, indicateur de scan annoncé, actions alternatives, pas de couleur seule.
- **Confidentialité :** le scan expose la présence d'appareils : ne scanner que sur action utilisateur ; ne pas journaliser identifiants d'appareils/RSSI ; chiffrer/authentifier les échanges applicatifs sensibles (jetons côté serveur).

## Déroulé
1. Déclarer la clé d'usage et, si besoin, le mode d'arrière-plan.
2. Créer le gestionnaire isolé, attendre `.poweredOn`, vérifier l'autorisation.
3. Scanner avec filtre, connecter, découvrir, souscrire aux notifications.
4. Gérer déconnexion/reconnexion et restauration ; tester sur appareil avec le vrai périphérique.

## Format de sortie
Code Swift 6 (gestionnaire isolé + `AsyncStream`) + UUID/protocole documentés + clés `Info.plist`.

## Règles de qualité
- Règles métier et décisions (appairage autorisé, quotas) côté serveur ; le client ne dérive pas de règle depuis les données brutes.
- Dernières mesures en cache local affichées d'abord ; l'app reste utile hors connexion Bluetooth.
- **Aucun secret en dur** (clés d'appairage, jetons) dans le firmware/le code ; Keychain (`developer-swift-lib-keychain`) pour les secrets reçus.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Bluetooth éteint / non autorisé / non supporté :** états `CBManagerState` (valeurs : à vérifier) → message + lien Réglages.
- **Déconnexion inattendue :** reconnecter avec temporisation ; limiter les tentatives.
- **Simulateur :** inutilisable pour BLE.
- **Dépréciations :** `NSBluetoothPeripheralUsageDescription` (iOS 13) → `NSBluetoothAlwaysUsageDescription`.

## Exemples pratiques (non compilés)
```swift
import CoreBluetooth

@MainActor
final class BluetoothManager: NSObject, CBCentralManagerDelegate {
    private var central: CBCentralManager!
    private(set) var isReady = false
    private let serviceUUID = CBUUID(string: "180D")   // exemple : service standard de fréquence cardiaque

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let ready = central.state == .poweredOn
        Task { @MainActor in
            self.isReady = ready
            if ready { self.central.scanForPeripherals(withServices: [self.serviceUUID]) }
        }
    }
}
```
Isolation du délégué sous Swift 6 : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/corebluetooth (+ `/cbcentralmanager`, `/cbperipheral`, `/cbperipheralmanager`, `/cbcentralmanagerdelegate`, `/cbperipheraldelegate`, `/cbmanagerauthorization`, `/cbmanagerstate`, `/cbmanager/authorization-swift.type.property`, `/cbcentralmanageroptionrestoreidentifierkey`, `/cbcentralmanagerdelegate/centralmanager(_:willrestorestate:)`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nsbluetoothalwaysusagedescription
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
