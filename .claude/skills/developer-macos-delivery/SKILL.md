---
name: delivering-macos-apps
description: Plans and automates the delivery of macOS apps—code signing with Developer ID or Apple Distribution, Hardened Runtime, notarization with notarytool and stapling, DMG/PKG packaging, Sparkle auto-updates, Mac App Store submission, universal binaries, CI/CD, and post-build verification with codesign and spctl. Use when shipping or distributing a Mac app outside or inside the Mac App Store.
---

# Livraison d'apps macOS

## Objectif principal
Produire un artefact Mac signé, notarisé et vérifiable, distribué via le Mac App Store ou hors store (Developer ID), avec mises à jour et retour arrière maîtrisés.

## Déclencheurs
Active cette skill lorsque l'utilisateur demande :
- Signature, notarisation, DMG/PKG, Gatekeeper, « l'app est endommagée / développeur non identifié ».
- Mises à jour automatiques (Sparkle), canaux bêta, publication Mac App Store / TestFlight pour Mac.
- Pipeline CI/CD pour une app macOS, binaire universel (arm64 + x86_64).

## Données d'entrée attendues
- **Obligatoire :** Canal de distribution (Mac App Store ou Developer ID) et état du projet Xcode.
- **Optionnel :** Équipe Apple Developer, système de CI, besoin de mise à jour automatique, version macOS minimale.

## Déroulé d'exécution
1. **Choisir le canal :** Mac App Store (sandbox obligatoire, certificat *Apple Distribution*, contrôle de la mise à jour par le store) ou Developer ID (certificat *Developer ID Application*, notarisation obligatoire, mises à jour à gérer).
2. **Préparer le build :** Hardened Runtime activé, entitlements minimaux, `ARCHS` universel si nécessaire, numéros de version/build incrémentés, `Info.plist` complet (catégorie, descriptions d'usage localisées).
3. **Archiver et signer :** `xcodebuild archive -scheme <S> -destination 'generic/platform=macOS'`, puis export (`-exportArchive` avec `ExportOptions.plist`, méthode `developer-id` ou `app-store-connect`). Signer les binaires imbriqués avant l'app (frameworks, helpers, XPC) ; éviter `--deep` comme moyen de signature.
4. **Notariser (Developer ID) :** emballer (`ditto -c -k --keepParent` ou DMG signé), `xcrun notarytool submit <fichier> --keychain-profile <profil> --wait`, lire le journal en cas d'échec (`notarytool log`), puis `xcrun stapler staple` (app ou DMG).
5. **Conditionner :** DMG (`hdiutil` ou outil dédié) signé et notarisé, ou PKG (`productbuild`) pour installeurs ; ne distribuer que l'artefact agrafé.
6. **Mises à jour :** Sparkle 2 (clé EdDSA, `appcast.xml` signé, HTTPS, canaux) pour Developer ID ; rien à ajouter pour le Mac App Store. Toujours tester la mise à jour N → N+1.
7. **Vérifier :** `codesign --verify --deep --strict --verbose=2 <app>`, `spctl --assess --type execute -vv <app>`, `xcrun stapler validate`, lancement sur un Mac propre (Gatekeeper, quarantaine).
8. **CI/CD :** certificats et profil `notarytool` en secrets de CI (jamais dans le dépôt) ; keychain temporaire ; artefacts archivés ; voir aussi `developer-swift-delivery` pour Xcode Cloud/Fastlane.

## Format de sortie standard
1. **Plan de livraison** : étapes ordonnées avec commandes exactes.
2. **Fichiers** : `ExportOptions.plist`, scripts, workflow CI.
3. **Contrôles** : liste de vérification avant publication, risques restants.

## Règles de qualité
- **Ne jamais publier, soumettre, téléverser ni envoyer en notarisation sans confirmation explicite de l'utilisateur** ; préparer et vérifier d'abord en local.
- Aucun certificat, mot de passe, clé privée Sparkle ou identifiant en clair dans le dépôt ou les journaux.
- Ne jamais annoncer qu'une notarisation ou une signature a réussi sans la sortie de commande observée.
- Plan de retour arrière : conserver les artefacts et l'appcast des versions précédentes.

## Gestion des exceptions
- **Rejet de notarisation :** lire le journal, corriger (signature manquante, Hardened Runtime, SDK ancien, binaire non signé), relancer.
- **Refus App Review (sandbox, entitlements) :** retourner à `developer-macos-system` pour réduire les privilèges ou changer de canal.
