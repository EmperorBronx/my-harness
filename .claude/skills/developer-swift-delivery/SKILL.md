---
name: delivering-ios-apps-to-testflight-and-app-store
description: Plans and automates the delivery of iOS and Apple platform apps—versioning and build numbers, code signing and provisioning, archive and export, CI pipelines (Xcode Cloud, GitHub Actions, Fastlane), TestFlight internal and external testing, App Store Connect metadata, privacy manifest and review readiness, phased release and rollback strategy. Use when preparing a release, setting up CI/CD, signing, distributing a beta or submitting to the App Store.
---

# Delivering iOS Apps to TestFlight and App Store

## Objectif principal
Livrer une application Apple de façon reproductible et sûre : build signé et versionné, pipeline CI/CD, distribution bêta via TestFlight, soumission App Store conforme et déploiement progressif avec plan de retour.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De préparer une release (version, numéro de build, notes de version, `Release` configuration).
- De mettre en place la signature (certificats, profils, signature automatique ou `match`) ou une CI/CD (`Xcode Cloud`, `GitHub Actions`, `Fastlane`).
- De distribuer une bêta (TestFlight interne/externe) ou de soumettre à l'App Store (métadonnées, captures, confidentialité, revue).
- D'utiliser `/swift-delivery` ou de demander « livre / publie / mets en place la CI de mon app iOS... ».

## Données d'entrée
- **Obligatoire :** L'objectif de livraison (bêta, production, mise en place du pipeline) et le projet concerné.
- **Optionnel (à utiliser directement si fourni) :** Schémas et configurations Xcode, plateforme CI, gestion des certificats, `bundle identifier`, groupes de testeurs, politique de version, exigences de conformité.

## Instructions de fonctionnement
- **Version & build :** version marketing sémantique ; numéro de build strictement croissant, généré par la CI, jamais saisi à la main ; tag git par release.
- **Signature :** signature automatique en local, signature gérée par la CI (`match` ou clés d'API App Store Connect) ; certificats et clés `.p8` dans un coffre de secrets, jamais dans le dépôt.
- **Pipeline :** étapes ordonnées — résolution des dépendances, lint, tests (voir `developer-swift-test`), archive `Release`, export, validation, upload ; échec bloquant à chaque étape ; artefacts conservés.
- **TestFlight :** bêta interne d'abord, puis externe après revue bêta ; notes « Quoi tester » ; suivi des crashs et retours avant promotion.
- **Conformité App Store :** manifeste de confidentialité et déclarations d'usage de données cohérents avec le code, descriptions d'autorisations explicites, métadonnées et captures aux bonnes tailles, compte de démonstration si nécessaire.
- **Déploiement :** publication progressive (*phased release*) pour les mises à jour, critères de blocage explicites, plan de retour (correctif rapide ou retrait de la version).
- **Bibliothèques natives liées à la livraison :** `developer-swift-lib-storekit` (produits, sandbox, soumission), `developer-swift-lib-usernotifications` (entitlement APNs), `developer-swift-lib-cryptokit` (conformité export/chiffrement à déclarer à App Store Connect : à vérifier).

## Déroulé
1. **Cadrer la livraison :** cible, audience, échéance.
2. **Vérifier l'existant :** schémas, signature, versions, CI.
3. **Concevoir ou corriger le pipeline** et la signature.
4. **Préparer la distribution :** TestFlight puis soumission, check-list de conformité.
5. **Définir le plan de déploiement et de retour.**

## Format de sortie
Structurer la réponse en 4 sections :
1. **Plan de livraison** : étapes ordonnées jusqu'à la publication.
2. **Configuration & scripts** : `Fastfile`, workflow CI, réglages Xcode complets.
3. **Check-list de conformité** : points à valider avant soumission.
4. **Plan de déploiement & retour arrière** : critères de passage, procédure de retrait (3 à 5 puces maximum).

## Règles de qualité
- Aucun certificat, clé privée ni jeton dans le dépôt ou les journaux.
- Ne jamais annoncer qu'un build est signé, uploadé ou accepté par la revue sans l'avoir observé ; toute soumission ou publication réelle est confirmée par l'utilisateur.
- Ne jamais inventer d'option Xcode, de commande `Fastlane` ou de règle de revue.

## Gestion des exceptions
- **Compte Apple Developer ou accès App Store Connect indisponible :** fournir la configuration et préciser les étapes à effectuer par l'utilisateur.
- **Rejet de revue :** analyser le motif, proposer le correctif et la réponse, sans promettre l'issue.
- **Environnement sans Xcode :** fournir les scripts et la commande à exécuter sur un Mac ou en CI.

## Exemples pratiques
- `/swift-delivery Mets en place un pipeline GitHub Actions + Fastlane qui teste, signe et envoie chaque tag vers TestFlight.`
- `Prépare la soumission App Store de la version 2.0 : check-list, métadonnées et plan de déploiement progressif.`
- `Mon build est rejeté pour numéro de build déjà utilisé : corrige le versionnement.`
