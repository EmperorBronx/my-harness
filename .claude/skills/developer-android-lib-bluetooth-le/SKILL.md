---
name: using-bluetooth-le-in-android
description: Guides Bluetooth Low Energy and CompanionDeviceManager on Android in Kotlin and Jetpack Compose—permissions per Android version (BLUETOOTH_SCAN, BLUETOOTH_CONNECT, neverForLocation), BLE roles, GATT, companion device pairing without location permission, androidx.bluetooth alpha. Use when a feature scans, pairs or exchanges data with BLE peripherals such as sensors, trackers or wearables.
---

# Utiliser Bluetooth LE et le Companion Device Manager

## Objectif principal
Découvrir, appairer et dialoguer avec des périphériques BLE en respectant les permissions par version d'Android. Équivalent Swift : CoreBluetooth.

## Déclencheurs
- Capteurs, trackers, montres, accessoires BLE.
- Appairage simplifié sans permission de localisation (CDM).
- Proximité entre appareils sans périphérique dédié : `developer-android-lib-nearby`.

## Données d'entrée
- **Obligatoire :** rôle (central/périphérique), services/caractéristiques GATT (UUID), filtres d'appareil.
- **Optionnel :** `minSdk`/`targetSdk`, besoin d'arrière-plan, appairage unique.

## Disponibilité
- API plateforme (`android.bluetooth`, `android.bluetooth.le`, `android.companion`). Jetpack `androidx.bluetooth:bluetooth` : **1.0.0-alpha02** (2023-11-29), API Kotlin (scan, advertise, GATT client/serveur en `Flow`), `minSdk` 21 ; statut alpha ancien : ne pas l'adopter sans décision de l'utilisateur.
- Cible Android 12+ (API 31) : `BLUETOOTH_SCAN` (recherche), `BLUETOOTH_CONNECT` (appareils appairés), `BLUETOOTH_ADVERTISE` (rendre détectable) — **permissions d'exécution** (« Appareils à proximité ») ; `BLUETOOTH` et `BLUETOOTH_ADMIN` avec `android:maxSdkVersion="30"`. Si le scan ne sert pas à déduire la position : `android:usesPermissionFlags="neverForLocation"` sur `BLUETOOTH_SCAN` (certaines balises sont alors filtrées) et `ACCESS_FINE_LOCATION` avec `maxSdkVersion="30"`.
- Cible Android 11 et moins : `BLUETOOTH` + `ACCESS_FINE_LOCATION` (scan) ; `BLUETOOTH_ADMIN` pour la découverte ; `ACCESS_BACKGROUND_LOCATION` pour un service sur Android 10/11.
- Fonctionnalité : `<uses-feature android:name="android.hardware.bluetooth_le" android:required="true|false"/>` ; `false` + `PackageManager.hasSystemFeature(FEATURE_BLUETOOTH_LE)`.
- CDM : `<uses-feature android:name="android.software.companion_device_setup"/>`, API 26+, Services de localisation activés ; permissions optionnelles `REQUEST_COMPANION_RUN_IN_BACKGROUND`, `REQUEST_COMPANION_USE_DATA_IN_BACKGROUND`, `REQUEST_COMPANION_START_FOREGROUND_SERVICES_FROM_BACKGROUND`.

## Instructions de fonctionnement
- **Rôles :** central scanne, périphérique annonce ; client GATT demande, serveur répond ; deux centraux/deux périphériques ne communiquent pas. Données de l'appairage accessibles à **toutes** les apps : chiffrer au niveau applicatif si sensible.
- **Flux :** `BluetoothAdapter` → disponibilité → scan (`BluetoothLeScanner`, filtres) → connexion GATT (`BluetoothGatt`) → services/caractéristiques → lecture/écriture/notifications (détails : pages BLE « find », « connect », « transfer » **non consultées**, à vérifier).
- **CDM :** `BluetoothDeviceFilter`/`BluetoothLeDeviceFilter`/`WifiDeviceFilter` → `AssociationRequest.Builder().addDeviceFilter(...).setSingleDevice(true)` → `CompanionDeviceManager.associate(request, executor, Callback)` (Android 13+ ; `onAssociationPending(IntentSender)`, `onAssociationCreated(AssociationInfo)`, `onFailure`) ; Android 12L- : variante dépréciée `onDeviceFound`. Android 14+ : `associationInfo.associatedDevice?.bluetoothDevice`. `MacAddress` en **majuscules** pour `BluetoothAdapter.getRemoteDevice`. `disassociate()` à la déconnexion du compte.
- **Android 16 :** `startObservingDevicePresence(String)` et `onDeviceAppeared()` dépréciés → `startObservingDevicePresence(ObservingDevicePresenceRequest)` et `CompanionDeviceService.onDevicePresenceEvent`.
- **Kotlin :** envelopper scan/callbacks GATT dans `callbackFlow`/`suspendCancellableCoroutine` ; une seule opération GATT à la fois (file) ; annuler le scan à la sortie (batterie).
- **Compose :** permissions « Appareils à proximité » demandées en contexte avec `rememberLauncherForActivityResult(RequestMultiplePermissions())` ; état de scan et appareils trouvés hissés dans le `ViewModel` ; arrêt du scan lié au cycle de vie.
- **Accessibilité :** noms d'appareils lisibles, états (recherche, connecté, erreur) annoncés en texte.

## Déroulé
1. Choisir CDM (appairage guidé) ou scan direct ; déclarer permissions par version.
2. Demander les permissions en contexte ; vérifier Bluetooth activé.
3. Scanner/appairer → connecter → échanger ; gérer déconnexions et reprise.
4. Tester sur plusieurs versions (11, 12+, 13+, 14+).

## Format de sortie
Manifeste par version, couche d'accès BLE en `Flow`, écran Compose de scan, matrice de permissions.

## Règles de qualité
- **Cache local d'abord :** afficher les derniers relevés/appareils connus depuis le cache (Room) ; rafraîchir à la reconnexion ; envoi au serveur via file persistante (`developer-android-lib-workmanager`).
- Textes dans `strings.xml` ; interprétation métier des mesures côté serveur ; pas de secret/clé de périphérique en dur (Keystore : `developer-android-lib-keystore`).

## Gestion des exceptions
- **Permission refusée :** fonction dégradée, lien vers les réglages ; Bluetooth/Localisation éteints : invite.
- **Émulateur vs appareil :** BLE non supporté sur l'émulateur standard ; valider sur appareil réel, plusieurs constructeurs.
- **Dépréciations :** CDM `associate` sans exécuteur (≤ 12L), API de présence (Android 16) ; `BLUETOOTH`/`BLUETOOTH_ADMIN` limités à API 30.
- **Alternatives :** `androidx.bluetooth` (alpha), `developer-android-lib-nearby`.

## Exemples pratiques (non compilés)
```xml
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
<uses-feature android:name="android.hardware.bluetooth_le" android:required="false"/>
```
Vérification (compilation, test appareil) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/connectivity/bluetooth/ble/ble-overview (concepts, rôles)
- https://developer.android.com/develop/connectivity/bluetooth/bt-permissions (permissions par version, `neverForLocation`, features)
- https://developer.android.com/develop/connectivity/bluetooth/companion-device-pairing (CDM, Android 13/14/16)
- https://developer.android.com/jetpack/androidx/releases/bluetooth (1.0.0-alpha02)
- Référence : Android 12 (API 31) pour le modèle de permissions.
