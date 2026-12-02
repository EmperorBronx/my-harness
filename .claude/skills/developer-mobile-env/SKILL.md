---
name: managing-mobile-and-server-environments
description: Designs, configures, and audits multi-environment setups (local, dev, staging, production) across mobile apps and backend servers, including build schemes/flavors, typed runtime config, secret boundaries, API endpoint parity, and CI/CD environment isolation. Use when setting up, refactoring, or troubleshooting server and mobile app environments.
---

# Managing Mobile and Server Environments

## Objectif principal
Structurer et sécuriser la gestion des environnements (ex. `local`, `dev`, `staging`, `prod`) de bout en bout entre une application mobile et son serveur backend, en garantissant la parité des configurations, l'isolation des données/secrets et une intégration reproductible.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De mettre en place ou structurer plusieurs environnements (`local`, `dev`, `staging`, `prod`) pour un projet mobile et son backend.
- De configurer le ciblage d'environnements côté mobile (schemes Xcode / `.xcconfig`, `buildTypes`/`flavors` Android, `.env` React Native / Flutter, sélecteur d'environnement interne).
- De structurer la configuration serveur multi-environnements (variables d'environnement, validation au démarrage, isolation DB/storage/clés API, CORS/logs par environnement).
- De diagnostiquer ou corriger une fuite de configuration, une désynchronisation mobile ↔ serveur ou un mélange entre environnements de test et de production.
- D'utiliser `/mobile-envs` ou de demander « gérer les environnements serveur et application mobile / config dev staging prod mobile... ».

## Données d'entrée
- **Obligatoire :** Le besoin ou le problème de gestion d'environnements (nouvelle mise en place, ajout d'un environnement, audit/refactoring) et les environnements ciblés (par défaut : `local`, `dev`, `staging`, `prod`).
- **Optionnel (à utiliser directement si fourni) :** Stack mobile (iOS Swift/Xcode, Android Kotlin/Gradle, Flutter, React Native), stack serveur (Node.js, Docker, etc.), front web (Vite, Next.js ; agent `developer-nodejs-front`), services externes utilisés (auth, push, analytics, paiement, stockage), contraintes CI/CD ou sécurité.

## Instructions de fonctionnement
- **Isolation & sécurité des secrets (règle absolue) :**
  - Ne jamais coder en dur de secrets, clés privées, tokens ou identifiants de base de données dans le code mobile ou serveur, ni dans les fichiers versionnés.
  - Rappel critique mobile : toute valeur embarquée dans le binaire mobile (`.xcconfig`, `BuildConfig`, `.env` bundlé) est extractible par rétro-ingénierie ; n'y placer que des paramètres publics/client (URL d'API, clés publiques) et conserver les vrais secrets côté serveur.
  - Garantir une étanchéité totale entre `prod` et les environnements inférieurs (bases de données, buckets fichiers, certificats push APNs/FCM, clés de paiement, analytics distincts).
- **Parité mobile ↔ serveur & contrat clair :**
  - Alignement explicite entre chaque environnement mobile et son backend cible (URL de base, version d'API, comportement d'authentification, niveau de logs, feature flags).
  - Côté serveur : charger et valider strictement toutes les variables requises au démarrage (*fail-fast* avec schéma typé) et fournir un `.env.example` complet sans valeurs sensibles.
  - Côté mobile : distinguer clairement l'identité visuelle/technique des builds non-prod (nom d'app suffixé, badge ou écran debug désactivé en `Release`/`prod`, bundle ID / applicationId distincts si installation côte à côte souhaitée).
- **Sobriété & praticité :**
  - Livrer une architecture complète et prête à intégrer par défaut, sans multiplier les variantes d'outils non demandées.

## Déroulé
1. **Cartographier les environnements :** Définir la matrice des environnements (`local`, `dev`, `staging`, `prod`) avec leurs rôles, URLs cibles, identifiants applicatifs et services associés.
2. **Structurer la configuration serveur :** Définir les variables d'environnement, le schéma de validation au démarrage et les règles d'isolation (DB, logs, sécurité).
3. **Structurer la configuration mobile :** Définir le mécanisme natif/framework de sélection d'environnement (schemes/xcconfig, flavors, fichiers de config typés) et les garde-fous de build.
4. **Vérifier les points critiques :** Contrôler l'absence de secrets côté mobile ou dans Git, la séparation stricte des environnements de production et la cohérence des endpoints mobile ↔ serveur.
5. **Conclure brièvement :** Résumer les étapes de mise en place, les fichiers à exclure de Git (`.gitignore`) et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Matrice des environnements** : tableau synthétique alignant chaque environnement (`local`, `dev`, `staging`, `prod`) entre l'application mobile et le serveur (URL API, identifiant app, base/services, niveau de debug).
2. **Configuration Serveur** : structure des fichiers (`.env.example`, module de config/validation au démarrage) et règles d'isolation.
3. **Configuration Application Mobile** : fichiers/schémas de configuration typés et mécanisme de sélection par build/scheme.
4. **Sécurité, Git & Hypothèses** : règles `.gitignore`/secrets, garde-fous anti-fuite en production et hypothèses prises si la stack n'était pas précisée (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie précise et cohérente (environnement, variable d'environnement, secret, scheme/flavor, bundle ID/applicationId, endpoint, validation fail-fast, parité).
- Fournir des fichiers de configuration et extraits de code propres, typés et directement exploitables, sans valeurs secrètes réelles.
- Ne jamais inventer d'URLs internes d'entreprise, d'identifiants cloud ou de commandes spécifiques à une infrastructure non confirmée.

## Gestion des exceptions
- **Intervention sur un serveur distant :** pour exécuter ou vérifier quelque chose sur l'hôte d'un environnement, s'appuyer sur `developer-remote-ssh` (alias SSH par environnement, `prod` en lecture seule par défaut).
- **Stack mobile ou serveur non précisée :** Retenir une configuration standard claire (ex. matrice complète + configuration serveur Node.js/TypeScript validée et configuration mobile iOS Xcode/Swift typée, adaptable à Android/cross-platform), l'indiquer dans **Sécurité, Git & Hypothèses**, et livrer une solution complète.
- **Configuration existante avec mélange d'environnements ou secrets exposés :** Signaler immédiatement le risque critique (ex. clé secrète dans l'app mobile, pointage accidentel du `dev` vers la base `prod`), corriger l'architecture en priorité et indiquer la rotation des clés compromises.
- **Déploiement CI/CD ou infrastructure cloud spécifique :** Préciser ce qui doit être configuré dans les variables/secrets du pipeline ou de l'hébergeur sans inventer de résultat d'exécution.

## Exemples pratiques
- `/mobile-envs Mets en place une gestion complète des environnements local, dev, staging et prod pour une app iOS SwiftUI et un backend API Node.js.`
- `Structure les build types/flavors Android (Kotlin) et les environnements serveur correspondants avec séparation des notifications push et bases de données.`
- `Audite notre configuration actuelle où l'app mobile utilise des #if DEBUG pour changer d'URL API et où le serveur lit process.env un peu partout.`
