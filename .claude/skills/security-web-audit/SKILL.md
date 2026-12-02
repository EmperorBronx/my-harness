---
name: auditing-web-frontend-security
description: Audits the security of web front-end applications against OWASP Top 10 and ASVS—XSS and DOM injection, CSP and security headers, CSRF and cookie flags, token storage, open redirects, clickjacking, CORS usage, secrets in bundles, third-party scripts and subresource integrity, source map exposure and client-side authorization flaws. Use when reviewing a React, Next.js, Vue or plain web codebase and its hosting configuration for vulnerabilities.
---

# Auditing Web Front-End Security

## Objectif principal
Identifier de façon statique et factuelle les vulnérabilités d'une application web côté navigateur et de sa configuration de livraison, avec preuve, sévérité et correctif.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- D'auditer la sécurité d'un front web (injection, XSS, cookies, en-têtes, secrets, scripts tiers).
- De vérifier la configuration `CSP`, `CORS` côté client, le stockage des jetons ou les redirections.
- D'utiliser `/sec-web` ou de demander « audite la sécurité du front ».

## Données d'entrée
- **Obligatoire :** Le code source du front et sa configuration de build/hébergement.
- **Optionnel (à utiliser directement si fourni) :** Modèle de menaces, en-têtes réellement servis, framework, mode de rendu, liste des scripts tiers.

## Instructions de fonctionnement
- **Injection :** rechercher `dangerouslySetInnerHTML`, `innerHTML`, `v-html`, `eval`, `new Function`, `document.write`, construction d'URL ou de `href`/`src` à partir de données non fiables ; `javascript:` dans les liens ; assainissement (`DOMPurify`) quand le HTML est inévitable.
- **Sessions & jetons :** cookies `HttpOnly`, `Secure`, `SameSite` ; jetons d'accès hors `localStorage` quand c'est évitable ; protection CSRF pour les cookies de session ; déconnexion qui invalide.
- **En-têtes & politique de contenu :** `CSP` sans `unsafe-inline`/`unsafe-eval` injustifiés, `HSTS`, `X-Content-Type-Options`, `Referrer-Policy`, `frame-ancestors` contre le clickjacking.
- **Secrets & bundle :** aucune clé privée ni secret dans les variables exposées (`VITE_`, `NEXT_PUBLIC_`) ni dans le bundle ; source maps non exposées publiquement ; `.env` non versionné.
- **Tiers :** scripts externes minimisés, `integrity` (SRI) pour les ressources statiques, politique de dépendances ; `postMessage` avec vérification d'origine ; redirections validées par liste d'autorisation.
- **Autorisation :** le front n'est jamais une barrière de sécurité ; signaler toute règle d'accès uniquement appliquée côté client et la reporter à `security-api-audit`.

## Déroulé
1. **Lire** configuration de build, hébergement, points d'entrée et gestion de session.
2. **Rechercher** les motifs à risque (Grep).
3. **Analyser** par catégorie (injection, session, en-têtes, secrets, tiers, autorisation).
4. **Qualifier** : preuve, impact, exploitabilité, sévérité.
5. **Recommander** les correctifs et l'agent chargé de les appliquer (`developer-nodejs-front`).

## Format de sortie
Structurer la réponse en 4 sections :
1. **Périmètre & méthode** : ce qui a été examiné (fichiers, commandes) et ce qui ne l'a pas été.
2. **Constats** : tableau trié par sévérité (Critique, Élevée, Moyenne, Faible, Info) avec identifiant, localisation (`fichier:ligne`), description, preuve observée, impact, exploitabilité et référence (OWASP/CWE).
3. **Recommandations** : correctif précis par constat, agent chargé de l'appliquer.
4. **Limites & vérifications restantes** : zones non couvertes, tests dynamiques ou pentest à faire (3 à 5 puces maximum).

## Règles de qualité
- Un constat = une preuve (fichier et ligne ou en-tête observé) ; sans preuve, c'est une hypothèse.
- Aucune requête active contre un système en production sans accord explicite ; ne jamais afficher un secret trouvé en clair.

## Gestion des exceptions
- **En-têtes réels inconnus :** auditer la configuration versionnée et demander l'observation (`curl -I`) pour confirmer.
- **Secret exposé dans le bundle :** le signaler comme critique, recommander révocation et rotation.
- **Faille côté serveur détectée :** la transmettre à `security-api-audit` plutôt que de l'analyser ici.

## Exemples pratiques
- `/sec-web Audite les risques XSS et la politique CSP de cette application React.`
- `Vérifie le stockage des jetons, les cookies et la protection CSRF.`
- `Cherche les secrets exposés dans les variables VITE_ et le bundle de production.`
