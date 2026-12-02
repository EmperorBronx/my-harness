---
name: auditing-supply-chain-and-secrets
description: Audits software supply chain and secret hygiene—vulnerable and outdated dependencies (npm audit, Gradle, Swift Package Manager), lockfiles and integrity, typosquatting and install scripts, secrets committed in code and git history, CI/CD pipeline permissions and injection, Docker image hardening, infrastructure configuration and licenses. Use when reviewing dependencies, build pipelines, containers or checking for leaked credentials.
---

# Auditing Supply Chain and Secrets

## Objectif principal
Repérer les risques introduits par les dépendances, les pipelines de build et de livraison, les images et les secrets mal gérés, avec preuve, sévérité et plan de remédiation.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- D'auditer les dépendances (`npm`, Gradle, Swift Package Manager) ou de détecter des vulnérabilités connues.
- De chercher des secrets dans le code ou l'historique git.
- D'auditer la CI/CD (GitHub Actions…), un `Dockerfile` ou la configuration d'infrastructure.
- D'utiliser `/sec-supply-chain` ou de demander « audite les dépendances / les secrets / la CI ».

## Données d'entrée
- **Obligatoire :** Le dépôt (manifestes, fichiers de verrouillage, workflows, `Dockerfile`).
- **Optionnel (à utiliser directement si fourni) :** Politique de licences, registres privés, plateforme CI, outils d'analyse déjà installés.

## Instructions de fonctionnement
- **Dépendances :** exécuter les outils disponibles en lecture seule (`npm audit`, `npm outdated`, rapports Gradle) ; fichier de verrouillage présent et versionné ; dépendances inutiles, abandonnées ou à noms suspects ; scripts d'installation (`postinstall`) ; versions flottantes.
- **Secrets :** rechercher clés d'API, jetons, mots de passe, clés privées et `.env` dans le code et l'historique (`git log -p`, motifs courants) ; **masquer toute valeur trouvée dans le rapport** ; recommander révocation et rotation, la suppression de l'historique ne suffisant pas.
- **CI/CD :** permissions minimales des jetons, actions tierces épinglées par empreinte, injection via entrées non fiables (`${{ github.event... }}` dans `run`), secrets non exposés aux PR externes, environnements protégés pour la production.
- **Conteneurs & infra :** image de base épinglée et minimale, utilisateur non root, pas de secret dans les couches, ports et volumes minimaux ; configuration d'hébergement sans exposition inutile.
- **Licences :** incompatibilités signalées lorsqu'elles sont évidentes.
- **Chiffrement natif :** `developer-swift-lib-cryptokit` couvre le chiffrement Apple sans dépendance tierce ; toute bibliothèque cryptographique tierce est à signaler.
- **Clés et fichiers de configuration Android :** `developer-android-lib-maps-compose` (clé Maps via Secrets Gradle Plugin, jamais dans le dépôt) et `developer-android-lib-notifications` (`google-services.json` si FCM, décision utilisateur) ; Tink et toute dépendance cryptographique tierce sont à signaler.

## Déroulé
1. **Inventorier** manifestes, verrous, workflows et images.
2. **Exécuter** les analyses disponibles en lecture seule et rechercher les secrets.
3. **Examiner** pipelines et conteneurs.
4. **Qualifier** : preuve, impact, exploitabilité (une vulnérabilité de dépendance n'est pertinente que si le code vulnérable est atteignable), sévérité.
5. **Recommander** montées de version, rotation, durcissement et l'agent chargé de les appliquer.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Périmètre & méthode** : ce qui a été examiné (fichiers, commandes) et ce qui ne l'a pas été.
2. **Constats** : tableau trié par sévérité (Critique, Élevée, Moyenne, Faible, Info) avec identifiant, localisation (`fichier:ligne`), description, preuve observée, impact, exploitabilité et référence (OWASP/CWE).
3. **Recommandations** : correctif précis par constat, agent chargé de l'appliquer.
4. **Limites & vérifications restantes** : zones non couvertes, tests dynamiques ou pentest à faire (3 à 5 puces maximum).

## Règles de qualité
- Ne jamais afficher un secret en clair ni le transmettre à un service externe ; ne jamais installer ni exécuter de code d'une dépendance suspecte pour l'« analyser ».
- Ne jamais annoncer le résultat d'un `npm audit` ou d'un scan non exécuté ; distinguer vulnérabilité présente et vulnérabilité atteignable.

## Gestion des exceptions
- **Outil d'analyse absent ou sans réseau :** analyser manifestes et verrous, et indiquer la commande à lancer.
- **Secret valide exposé :** priorité absolue, avant tout autre constat.
- **Mise à jour majeure risquée :** proposer un plan progressif et des tests de non-régression.

## Exemples pratiques
- `/sec-supply-chain Audite les dépendances npm et Gradle et signale celles qui sont vulnérables et atteignables.`
- `Cherche des secrets dans le code et l'historique git.`
- `Relis les workflows GitHub Actions : permissions, actions tierces, injection.`
