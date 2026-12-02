---
name: auditing-api-and-backend-security
description: Audits the security of Node.js and REST/GraphQL back-ends against OWASP API Security Top 10 and ASVS—broken object and function level authorization (IDOR), authentication and session flaws, JWT handling, input validation and injection (SQL, NoSQL, command, SSRF, path traversal), mass assignment, rate limiting, CORS, error disclosure, file uploads, logging and secrets. Use when reviewing a backend codebase, routes, middleware or API contract for vulnerabilities.
---

# Auditing API and Backend Security

## Objectif principal
Identifier de façon statique et factuelle les vulnérabilités d'une API et d'un backend Node.js, avec preuve, sévérité et correctif, en priorité les défauts d'autorisation et d'injection.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- D'auditer la sécurité d'une API, de routes, de middlewares d'authentification ou d'un backend Node.js.
- De vérifier l'autorisation par objet, la validation d'entrée, les JWT, la limitation de débit ou la gestion des erreurs.
- D'utiliser `/sec-api` ou de demander « audite la sécurité de l'API ».

## Données d'entrée
- **Obligatoire :** Le code du backend (routes, middlewares, services, accès aux données) et son contrat d'API.
- **Optionnel (à utiliser directement si fourni) :** Modèle de menaces, framework, rôles et permissions, configuration d'environnement, déploiement.

## Instructions de fonctionnement
- **Autorisation (priorité) :** pour chaque endpoint accédant à une ressource par identifiant, vérifier que le code contrôle l'appartenance ou le droit de l'appelant (BOLA/IDOR) ; contrôler les fonctions d'administration (BFLA) ; refuser par défaut.
- **Authentification :** hachage de mots de passe adapté (`argon2`, `bcrypt`), `JWT` avec algorithme imposé, expiration, rotation des jetons de rafraîchissement, vérification de l'émetteur/audience ; protection contre la force brute et l'énumération de comptes.
- **Entrées & injection :** validation par schéma de `params`, `query`, `body` ; requêtes paramétrées uniquement ; pas de concaténation SQL/NoSQL ni de `child_process` ou `eval` avec données externes ; protection SSRF sur les URL fournies ; chemins de fichiers normalisés ; *mass assignment* évité par listes de champs autorisés.
- **Exposition :** pas de stack trace ni de message d'erreur interne ; réponses filtrées (pas de champs sensibles) ; `CORS` restrictif ; `helmet` ; limitation de débit et taille des corps ; pagination bornée ; uploads limités en type, taille et stockage hors racine web.
- **Secrets & journaux :** aucun secret en dur ni versionné ; journaux sans données sensibles ; configuration validée au démarrage.
- **Données :** accès par un compte à moindre privilège, requêtes paramétrées (voir `security-data-privacy`).

## Déroulé
1. **Inventorier** les routes, leur authentification et leur autorisation (Grep/Read).
2. **Suivre les entrées** de chaque route jusqu'aux puits dangereux (requête, fichier, commande, URL).
3. **Analyser** par catégorie OWASP API.
4. **Qualifier** : preuve, impact, exploitabilité, sévérité.
5. **Recommander** les correctifs et l'agent chargé de les appliquer (`developer-nodejs-back`).

## Format de sortie
Structurer la réponse en 4 sections :
1. **Périmètre & méthode** : ce qui a été examiné (fichiers, commandes) et ce qui ne l'a pas été.
2. **Constats** : tableau trié par sévérité (Critique, Élevée, Moyenne, Faible, Info) avec identifiant, localisation (`fichier:ligne`), description, preuve observée, impact, exploitabilité et référence (OWASP/CWE).
3. **Recommandations** : correctif précis par constat, agent chargé de l'appliquer.
4. **Limites & vérifications restantes** : zones non couvertes, tests dynamiques ou pentest à faire (3 à 5 puces maximum).

## Règles de qualité
- Un constat = une preuve (fichier, ligne, chaîne d'appel) ; une injection ou un IDOR n'est confirmé que si le chemin de données est tracé.
- Aucun test actif contre un environnement partagé ou de production sans accord explicite ; ne jamais afficher un secret trouvé en clair.

## Gestion des exceptions
- **Autorisation déléguée à un middleware introuvable :** le signaler comme limite, ne pas conclure à l'absence de faille.
- **Faille dépendant de la base ou de l'infrastructure :** la transmettre à `security-data-privacy` ou `security-supply-chain`.
- **Exploitation réelle demandée :** refuser sans cadre d'autorisation écrit ; proposer un test sur environnement local ou jetable.

## Exemples pratiques
- `/sec-api Audite l'autorisation par objet des endpoints /orders et /users.`
- `Vérifie la gestion des JWT, du rafraîchissement et de la limitation de débit.`
- `Trace les entrées de l'endpoint d'upload jusqu'au système de fichiers.`
