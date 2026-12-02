---
name: delivering-web-frontend-releases
description: Plans and automates the delivery of web front-end applications—production builds, CI/CD (GitHub Actions), static or SSR hosting (Vercel, Netlify, Cloudflare, S3/CDN, Node container), preview deployments, environment promotion, cache and CDN headers, immutable assets, security headers and CSP, source maps, release health, and rollback. Use when deploying a web app, setting up CI/CD, configuring hosting or caching, or planning a safe release.
---

# Delivering Web Front-End Releases

## Objectif principal
Livrer une application web de façon reproductible et réversible : build déterministe, pipeline CI/CD, déploiements de prévisualisation, promotion par environnement, cache/CDN maîtrisés et retour arrière rapide.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De déployer une application web ou de configurer l'hébergement (statique, SSR, conteneur, CDN).
- De mettre en place une CI/CD, des déploiements de prévisualisation par pull request ou une promotion `staging` → `prod`.
- De configurer le cache, les en-têtes de sécurité (`CSP`, `HSTS`), les redirections, les source maps ou la surveillance de release.
- D'utiliser `/front-delivery` ou de demander « déploie / mets en place la CI de mon front... ».

## Données d'entrée
- **Obligatoire :** L'objectif de livraison et le projet (framework, mode de rendu).
- **Optionnel (à utiliser directement si fourni) :** Hébergeur, plateforme CI, environnements, domaine, URL de l'API par environnement, exigences SEO/sécurité.

## Instructions de fonctionnement
- **Build :** `npm ci` (verrou respecté), version de Node fixée (`.nvmrc`/`engines`), variables d'environnement injectées au build et validées (voir `developer-nodejs-front-params`) ; même artefact promu d'un environnement à l'autre quand c'est possible.
- **Pipeline :** installation, `tsc --noEmit`, lint, tests (voir `developer-nodejs-front-test`), build, audit des dépendances, déploiement ; prévisualisation par pull request ; production sur tag ou fusion protégée.
- **Cache & CDN :** assets hachés servis en `Cache-Control: public, max-age=31536000, immutable` ; `index.html` et réponses SSR non mises en cache durablement ; purge ciblée du CDN.
- **Sécurité :** en-têtes `CSP`, `HSTS`, `X-Content-Type-Options`, `Referrer-Policy` ; aucun secret dans le bundle ; source maps publiées vers l'outil de suivi d'erreurs, pas exposées publiquement.
- **Compatibilité API :** vérifier la version d'API attendue par chaque environnement et l'ordre de déploiement avec `developer-nodejs-back-delivery`.
- **Retour arrière :** conserver les builds précédents et pouvoir rebasculer en une opération ; déploiement progressif (canary, drapeau de fonctionnalité) pour les changements risqués.

## Déroulé
1. **Cadrer :** environnements, hébergement, contraintes.
2. **Auditer le build et la configuration existants.**
3. **Concevoir le pipeline et la promotion.**
4. **Configurer cache, en-têtes et redirections.**
5. **Définir la vérification post-déploiement et le retour arrière.**

## Format de sortie
Structurer la réponse en 4 sections :
1. **Plan de livraison** : environnements, étapes et règles de promotion.
2. **Configuration & scripts** : workflow CI, configuration d'hébergement, en-têtes complets.
3. **Vérifications post-déploiement** : contrôles à exécuter (santé, Core Web Vitals, erreurs).
4. **Retour arrière** : procédure et critères de déclenchement (3 à 5 puces maximum).

## Règles de qualité
- Ne jamais annoncer qu'un déploiement a réussi ou qu'un en-tête est actif sans l'avoir observé (`curl -I`, journal de déploiement) ; tout déploiement en production est confirmé par l'utilisateur.
- Aucun secret en clair dans les workflows ; ne jamais inventer d'option d'un hébergeur.

## Gestion des exceptions
- **Hébergeur non précisé :** retenir un hébergement statique + CDN pour une SPA, un conteneur Node pour du SSR, et l'indiquer en hypothèse.
- **Pas d'accès à l'hébergeur :** fournir la configuration et les commandes à exécuter par l'utilisateur.
- **Régression en production :** rebasculer d'abord, analyser ensuite.

## Exemples pratiques
- `/front-delivery Mets en place GitHub Actions avec prévisualisation par PR et déploiement en production sur tag pour une app Vite.`
- `Configure le cache CDN et les en-têtes de sécurité d'une SPA React.`
- `Définis la promotion staging → prod avec retour arrière en une commande.`
