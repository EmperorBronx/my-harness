---
name: using-backup-and-blockstore-in-android
description: Guides app data backup and restore on Android in Kotlin—Auto Backup (allowBackup, fullBackupContent, dataExtractionRules, cloud-backup/device-transfer/cross-platform sections), 25 MB limit, exclusions, and the Block Store API (play-services-auth-blockstore) for credentials. States that CloudKit has no exact official Google equivalent; synchronization stays server-side. Use when a feature must survive reinstall or device change, or when deciding what to back up or exclude.
---

# Sauvegarde et restauration Android (Auto Backup, Block Store)

## Objectif principal
Décider quoi sauvegarder/exclure et restaurer les identifiants, **sans** prétendre remplacer une synchronisation. Équivalent Swift partiel : iCloud/CloudKit. **Il n'existe pas d'équivalent Google officiel exact de CloudKit** : la synchro multi-appareils/multi-utilisateurs reste **côté serveur** de l'app (API, base) ; Auto Backup et Block Store ne servent qu'à la restauration sur le même compte Google.

## Déclencheurs
- Réinstallation ou nouvel appareil : l'utilisateur doit retrouver ses préférences et rester connecté.
- Exclusion de jetons, caches, identifiants d'appareil de la sauvegarde.
- Transfert Android → iOS (Android 16 QPR2) via `cross-platform-transfer`.

## Données d'entrée
- **Obligatoire :** inventaire des données locales (préférences, bases, fichiers, jetons) et leur sensibilité.
- **Optionnel :** `targetSdk`, taille des données, besoin de transfert iOS.

## Disponibilité
- Auto Backup : plateforme, apps ciblant Android 6.0+ ; 25 Mo par app et par utilisateur, stocké dans le Drive de l'utilisateur (hors quota), chiffré de bout en bout dès Android 9 avec le verrouillage d'écran ; sauvegarde si activée, ≥ 24 h, appareil inactif, Wi-Fi.
- Manifeste : `android:allowBackup` (explicite), `android:fullBackupContent="@xml/backup_rules"` (≤ Android 11), `android:dataExtractionRules="@xml/data_extraction_rules"` (cible 31+ ; fournir **aussi** les règles ≤ 11).
- Block Store : `com.google.android.gms:play-services-auth-blockstore` (**16.4.0** cité par la doc, éventuellement obsolète : **à vérifier**), jusqu'à 16 tableaux d'octets (blob max annoncé 1024 : **à vérifier**), `storeBytes` (`StoreBytesData`), `retrieveBytes(RetrieveBytesRequest)` (la version sans argument est dépréciée), clé par défaut `BlockstoreClient.DEFAULT_BYTES_DATA_KEY`. Chiffrement de bout en bout si possible (méthode de vérification du chiffrement : nom exact **à vérifier**).
- Aucune clé d'API.

## Instructions de fonctionnement
- **Inclus par défaut :** préférences partagées, `filesDir`, bases (`getDatabasePath`), `getExternalFilesDir`. **Exclus :** `cacheDir`, `codeCacheDir`, `noBackupFilesDir`.
- **Règles :** `<include>`/`<exclude>` (`domain` : `root`, `file`, `database`, `sharedpref`, `external`, `device_*` ; `path` sans joker ; `exclude` prioritaire ; un `include` désactive l'inclusion par défaut). Android 12+ : `<data-extraction-rules>` avec `<cloud-backup disableIfNoEncryptionCapabilities="…">`, `<device-transfer>`, `<cross-platform-transfer platform="ios">` (+ `platform-specific-params` `bundleId`, `teamId`, `contentVersion`) ; Android ≤ 11 : `<full-backup-content>` avec `requireFlags` (`clientSideEncryption`, `deviceToDeviceTransfer`).
- **À exclure :** jetons d'enregistrement push (FCM), identifiants d'appareil, fichiers de debug, gros fichiers dépassant 25 Mo, **clés Keystore (non restaurées : à confirmer, voir `developer-android-lib-keystore`)**.
- **Identifiants :** ne pas les stocker en préférences/fichiers sauvegardés ; la doc recommande Block Store pour jetons/identifiants (chiffrés, restaurables) ; l'authentification se rejoue de toute façon via le serveur (`developer-android-lib-credentials`).
- **BackupAgent personnalisé :** `onQuotaExceeded`, `onRestoreFinished`, `onFullBackup` ; mode restreint (pas d'`Application` personnalisée ni de providers) ; `android:fullBackupOnly="true"` pour Auto Backup fichier.
- **Test :** `bmgr` / guide « Test backup and restore » (non consulté : commandes à vérifier).
- **Compose :** aucun composant ; après restauration, écran de bienvenue détectant l'état restauré et rechargeant depuis le serveur.

## Déroulé
1. Inventaire des données ; classer sauvegarde/exclusion ; définir règles XML (≤ 11 et 12+).
2. Stocker les jetons via Block Store (si adopté) ; vérifier la reconnexion silencieuse.
3. Tester sauvegarde/restauration et transfert appareil.
4. Documenter ce qui est restauré et ce qui est re-téléchargé.

## Format de sortie
Manifeste, deux fichiers de règles XML, éventuel wrapper Block Store (`suspend`), tableau « donnée → sauvegardée ? ».

## Règles de qualité
- **Cache local d'abord :** le cache local (Room) n'est pas une source de vérité : exclure ou accepter sa reconstruction depuis le serveur ; les données métier vivent **côté serveur**.
- Textes dans `strings.xml` ; aucune règle métier dans les données restaurées (revalider côté serveur) ; **aucun secret en clair** dans les fichiers sauvegardés ; `security-mobile-audit` (rubrique sauvegardes).

## Gestion des exceptions
- **Quota dépassé :** pas de sauvegarde cloud (callback `onQuotaExceeded`).
- **`allowBackup="false"` :** sur Android 12+ certains constructeurs coupent le cloud mais pas le transfert appareil à appareil ; utiliser `data-extraction-rules`.
- **Émulateur vs appareil :** Play Services/Drive nécessaires ; valider sur appareils.
- **Dépréciations :** `fullBackupContent` pour cible 31+ → `dataExtractionRules` ; `retrieveBytes()` sans argument.
- **Alternatives :** compte serveur + synchronisation API ; Credential Manager pour la reconnexion.

## Exemples pratiques (non compilés)
```xml
<?xml version="1.0" encoding="utf-8"?>
<data-extraction-rules>
    <cloud-backup disableIfNoEncryptionCapabilities="true">
        <include domain="sharedpref" path="."/>
        <exclude domain="sharedpref" path="device.xml"/>
        <exclude domain="database" path="cache.db"/>
    </cloud-backup>
    <device-transfer>
        <include domain="sharedpref" path="."/>
    </device-transfer>
</data-extraction-rules>
```
Vérification (restauration réelle) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/identity/data/autobackup (règles, limites, planning, cross-platform)
- https://developer.android.com/identity/block-store et https://developers.google.com/android/reference/com/google/android/gms/auth/blockstore/BlockstoreClient (via résultats de recherche)
- Référence : Android 12+ pour `dataExtractionRules`, Android 16 QPR2 pour le transfert iOS.
