---
name: delivering-android-apps-to-google-play
description: Plans and automates the delivery of Android apps—versionCode and versionName strategy, release signing and Play App Signing, App Bundle (AAB) builds, R8 and mapping files, CI pipelines (GitHub Actions, Fastlane, Gradle Play Publisher), Google Play Console tracks (internal, closed, open, production), staged rollout, data safety and policy readiness, and rollback. Use when preparing a release, setting up CI/CD, signing, distributing a beta or publishing to Google Play.
---

# Delivering Android Apps to Google Play

## Objectif principal
Livrer une application Android de façon reproductible et sûre : App Bundle signé et versionné, pipeline CI/CD, distribution progressive par pistes Google Play et plan de retour.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De préparer une release (`versionCode`, `versionName`, notes de version, `buildTypes` `release`).
- De mettre en place la signature (keystore, *Play App Signing*) ou une CI/CD (`GitHub Actions`, `Fastlane`, `Gradle Play Publisher`).
- De distribuer une bêta (piste interne ou fermée) ou de publier en production (déploiement par étapes, fiche, sécurité des données).
- D'utiliser `/android-delivery` ou de demander « livre / publie / mets en place la CI de mon app Android... ».

## Données d'entrée
- **Obligatoire :** L'objectif de livraison (bêta, production, mise en place du pipeline) et le projet concerné.
- **Optionnel (à utiliser directement si fourni) :** Flavors et `buildTypes`, plateforme CI, gestion du keystore, `applicationId`, pistes et groupes de testeurs, politique de version, exigences de conformité.

## Instructions de fonctionnement
- **Version :** `versionCode` strictement croissant et généré par la CI ; `versionName` sémantique ; tag git par release.
- **Signature :** *Play App Signing* activé ; clé d'upload hors du dépôt, injectée par la CI via secrets ; jamais de mot de passe dans `build.gradle`.
- **Build :** livrer un **Android App Bundle** (`bundleRelease`) ; `R8` activé avec règles `proguard` testées ; fichier de mapping conservé et envoyé pour la désobfuscation des crashs.
- **Pipeline :** résolution des dépendances, lint, tests (voir `developer-android-test`), `bundleRelease`, signature, upload vers la piste ; échec bloquant à chaque étape ; artefacts conservés.
- **Pistes & déploiement :** piste interne d'abord, puis fermée/ouverte, puis production avec **déploiement par étapes** (par exemple 1 % → 10 % → 50 % → 100 %) ; critères de blocage (taux de crash/ANR) explicites.
- **Conformité :** formulaire *Data safety* cohérent avec le code, permissions justifiées, `targetSdk` à jour exigé par Google Play, fiche et captures renseignées.
- **Retour arrière :** arrêt du déploiement, correctif avec un `versionCode` supérieur ; une version publiée ne se « dépublie » pas par retour de numéro.
- **Bibliothèques Android liées à la livraison :** `developer-android-lib-play-billing` (produits Play Console, testeurs de licence, pistes de test) et `developer-android-lib-play-services-location` (déclaration Play Console pour la localisation en arrière-plan : à vérifier).

## Déroulé
1. **Cadrer la livraison :** cible, audience, échéance.
2. **Vérifier l'existant :** signature, versions, `R8`, CI.
3. **Concevoir ou corriger le pipeline.**
4. **Préparer la distribution :** piste, notes, conformité.
5. **Définir le plan de déploiement et de retour.**

## Format de sortie
Structurer la réponse en 4 sections :
1. **Plan de livraison** : étapes ordonnées jusqu'à la production.
2. **Configuration & scripts** : `build.gradle.kts`, workflow CI, `Fastfile` complets.
3. **Check-list de conformité** : points à valider avant publication.
4. **Plan de déploiement & retour arrière** : seuils de passage, procédure d'arrêt (3 à 5 puces maximum).

## Règles de qualité
- Aucun keystore, mot de passe ni clé de service dans le dépôt ou les journaux.
- Ne jamais annoncer qu'un bundle est signé, envoyé ou publié sans l'avoir observé ; toute publication réelle est confirmée par l'utilisateur.
- Ne jamais inventer de propriété Gradle, d'option du plugin ni de règle de politique Google Play.

## Gestion des exceptions
- **Accès Play Console indisponible :** fournir la configuration et préciser les étapes manuelles.
- **Rejet ou avertissement de politique :** analyser le motif, proposer le correctif.
- **Environnement sans SDK :** fournir les scripts et la commande Gradle à exécuter en local ou en CI.

## Exemples pratiques
- `/android-delivery Mets en place GitHub Actions qui teste, construit l'AAB signé et l'envoie sur la piste interne à chaque tag.`
- `Prépare la publication en production avec déploiement par étapes et critères d'arrêt.`
- `Le build release plante à cause de R8 : corrige les règles et conserve le mapping.`
