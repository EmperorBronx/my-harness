---
name: auditing-mobile-app-security
description: Audits the security of iOS and Android apps against OWASP MASVS and MASTG—secure storage (Keychain, Keystore, EncryptedSharedPreferences), network security (ATS, cleartext, TLS, certificate pinning), authentication and biometrics, platform interaction (deep links, URL schemes, intents, exported components, WebViews), code and binary hardening, logging and backups, and privacy permissions. Use when reviewing an iOS or Android codebase, manifest or build configuration for vulnerabilities.
---

# Auditing Mobile App Security

## Objectif principal
Identifier de façon statique et factuelle les vulnérabilités d'une application iOS ou Android à partir du code, des manifestes et de la configuration de build, selon OWASP MASVS, avec preuve, sévérité et correctif.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- D'auditer la sécurité d'une application iOS/Swift ou Android/Kotlin.
- De vérifier le stockage des secrets et données, le réseau, l'authentification, les liens profonds, les WebViews ou les permissions.
- D'utiliser `/sec-mobile` ou de demander « audite la sécurité de l'app mobile ».

## Données d'entrée
- **Obligatoire :** Le code source et la configuration de l'application (Xcode/Gradle, `Info.plist`, `AndroidManifest.xml`, entitlements).
- **Optionnel (à utiliser directement si fourni) :** Modèle de menaces, niveau MASVS visé (L1/L2), API consommées, exigences réglementaires.

## Instructions de fonctionnement
- **Stockage :** secrets, jetons et données sensibles dans le Keychain (attributs d'accessibilité adaptés) ou Android Keystore/`EncryptedSharedPreferences` ; rien en `UserDefaults`, `SharedPreferences` en clair, fichiers, logs ou presse-papiers ; exclusion des sauvegardes (`allowBackup`, attributs de fichiers).
- **Réseau :** TLS partout (ATS non désactivé globalement ; `usesCleartextTraffic` et `networkSecurityConfig` contrôlés), validation des certificats non contournée, épinglage envisagé pour les cas sensibles ; aucun secret ni jeton dans les URL.
- **Authentification :** jetons de courte durée et rafraîchissement sécurisé ; biométrie liée à une clé du Keychain/Keystore (pas un simple booléen) ; déconnexion qui purge les données.
- **Interaction avec la plateforme :** liens universels/App Links vérifiés plutôt que schémas personnalisés non validés ; composants Android `exported` justifiés et protégés par permission ; `WebView` sans `JavaScript` inutile, sans accès fichier, URL en liste d'autorisation ; validation de toute entrée externe (liens, intents, presse-papiers).
- **Code & binaire :** pas de secret ni de clé d'API en dur (à rechercher par Grep) ; mode débogable/journaux verbeux absents de la release ; `R8`/obfuscation et signature de release configurées ; dépendances à jour.
- **Vie privée :** permissions minimales et justifiées (localisation : « en cours d'utilisation » plutôt que permanente, texte d'usage `NSLocation*UsageDescription` explicite) ; manifeste de confidentialité/*Data safety* cohérent avec le code.
- **Bibliothèques natives à auditer :** `developer-swift-lib-swiftdata`, `-corelocation`, `-storekit`, `-usernotifications`, `-authenticationservices`, `-localauthentication`, `-cryptokit`, `-backgroundtasks`, `-widgetkit`, `-photosui`, `-appintents`, `-keychain`, `-webkit` (pont JS, navigation), `-safariservices`, `-devicecheck` (vérification serveur), `-passkit` (jeton de paiement vers le serveur), `-healthkit`, `-contacts`, `-eventkit`, `-corebluetooth`, `-cloudkit`, `-activitykit`, `-avfoundation`, `-speech`, `-multipeerconnectivity`, `-network` (préfixe `developer-swift-lib-`) : s'appuyer sur leurs sections permissions et pièges (validation des reçus côté serveur, biométrie liée au Keychain, données exposées aux widgets et intents).
- **Bibliothèques Android à auditer :** `developer-android-lib-keystore`, `-biometric`, `-credentials`, `-play-billing`, `-notifications`, `-maps-compose` (clé d'API restreinte, hors dépôt), `-shortcuts`, `-play-services-location`, `-webview` (pont JS, navigation), `-custom-tabs`, `-backup-blockstore` (sauvegardes), `-play-integrity` (vérification serveur), `-health-connect`, `-device-providers`, `-bluetooth-le`, `-nearby`, `-sharing` (`FileProvider`), `-google-wallet` (JWT signé côté serveur) (préfixe `developer-android-lib-`) : s'appuyer sur leurs sections permissions et pièges (vérification des achats côté serveur, biométrie liée au Keystore, `PendingIntent` immuables, localisation minimale).

## Déroulé
1. **Lire** manifestes, configuration de build et points d'entrée (Read/Glob).
2. **Rechercher** les motifs à risque (Grep) : secrets, `http://`, stockage en clair, `exported`, `WebView`, journaux.
3. **Analyser** chaque zone selon les catégories MASVS.
4. **Qualifier** : preuve, impact, exploitabilité, sévérité.
5. **Recommander** les correctifs et l'agent chargé de les appliquer (`developer-swift`, `developer-android`).

## Format de sortie
Structurer la réponse en 4 sections :
1. **Périmètre & méthode** : ce qui a été examiné (fichiers, commandes) et ce qui ne l'a pas été.
2. **Constats** : tableau trié par sévérité (Critique, Élevée, Moyenne, Faible, Info) avec identifiant, localisation (`fichier:ligne`), description, preuve observée, impact, exploitabilité et référence (OWASP/CWE).
3. **Recommandations** : correctif précis par constat, agent chargé de l'appliquer.
4. **Limites & vérifications restantes** : zones non couvertes, tests dynamiques ou pentest à faire (3 à 5 puces maximum).

## Règles de qualité
- Un constat = une preuve (fichier et ligne) ; sans preuve, c'est une hypothèse à signaler comme telle.
- Aucune analyse dynamique, désassemblage de binaires tiers ni attaque sur un service réel sans accord explicite ; ne jamais afficher un secret trouvé en clair : le masquer dans le rapport.

## Gestion des exceptions
- **Code partiel :** auditer ce qui est disponible et lister les parties manquantes dans **Limites**.
- **Secret réel découvert :** le signaler comme critique, recommander sa révocation et sa rotation avant tout autre correctif.
- **Vérification nécessitant un appareil ou un proxy :** décrire le test à faire (MASTG) sans inventer son résultat.

## Exemples pratiques
- `/sec-mobile Audite le stockage des jetons et la configuration réseau de l'app iOS.`
- `Vérifie les composants exportés, les liens profonds et les WebViews de l'app Android.`
- `Cherche les secrets en dur et les journaux sensibles dans les deux apps mobiles.`
