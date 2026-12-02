---
name: managing-web-frontend-settings-and-config
description: Designs, implements and refactors web front-end configuration and persisted settings—build-time environment variables (Vite import.meta.env, Next.js NEXT_PUBLIC_), typed and validated runtime config, feature flags, user preferences in localStorage/cookies, URL state, and versioned storage migrations, with a strict public/secret boundary. Use when managing app configuration, environment variables, feature flags or client-side persisted settings.
---

# Managing Web Front-End Settings & Config

## Objectif principal
Gérer la configuration et les préférences d'une application web de façon typée, validée et sans fuite de secret : variables d'environnement de build, configuration d'exécution, feature flags, stockage local versionné.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'ajouter ou structurer des variables d'environnement (`.env`, `import.meta.env`, `NEXT_PUBLIC_*`) ou une configuration par environnement.
- De mettre en place des feature flags, des préférences utilisateur (thème, langue) ou un état persisté (`localStorage`, cookies, paramètres d'URL).
- De migrer ou invalider des données stockées dans le navigateur.
- D'utiliser `/front-settings` ou de demander « configure les environnements de mon front... ».

## Données d'entrée
- **Obligatoire :** Le paramètre, la configuration ou la donnée persistée à gérer.
- **Optionnel (à utiliser directement si fourni) :** Outil de build (`Vite`, `Next.js`), environnements (`local`, `dev`, `staging`, `prod`), bibliothèque de validation, besoin de persistance multi-onglets.

## Instructions de fonctionnement
- **Frontière public/secret :**
  - Tout ce qui est préfixé et injecté dans le bundle (`VITE_`, `NEXT_PUBLIC_`) est public : n'y mettre ni clé privée, ni jeton, ni mot de passe.
  - Les secrets restent côté serveur ; le front reçoit uniquement des valeurs publiques ou des jetons de courte durée.
- **Configuration typée :**
  - Lire l'environnement à un seul endroit, valider au démarrage (`Zod`) et exposer un objet `config` typé ; échouer vite si une variable est absente ou invalide.
  - Un fichier `.env.example` versionné, jamais de `.env` réel committé ; URL d'API et version d'API alignées avec le backend de chaque environnement.
- **Persistance navigateur :**
  - Envelopper `localStorage` dans un module avec `try/catch` (accès possiblement bloqué), clés préfixées, valeurs validées à la lecture et numéro de version pour migrer.
  - Préférer l'URL pour l'état partageable (filtres, pagination) et les cookies `HttpOnly` pour l'authentification.
- **Feature flags :** valeur par défaut sûre, lecture centralisée, suppression des flags obsolètes.

## Déroulé
1. **Inventorier :** paramètres, environnements, sensibilité (public/secret).
2. **Concevoir le schéma :** config typée, clés de stockage, versions.
3. **Implémenter :** module de config validé, wrappers de stockage, flags.
4. **Vérifier :** aucun secret dans le bundle, comportement si stockage indisponible, migrations.
5. **Conclure :** variables à renseigner par environnement.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Inventaire & schéma** : variables, valeurs par environnement, public/secret.
2. **Code** : module de configuration, wrappers de stockage, migrations.
3. **Points d'intégration** : `.env.example`, CI/CD, hébergement (3 à 5 puces).
4. **Hypothèses** : uniquement si des choix par défaut ont été pris.

## Règles de qualité
- Aucun secret en dur ni dans une variable exposée au navigateur.
- Ne jamais inventer de variable d'outil de build ; vérifier le préfixe attendu par l'outil du projet.
- Ne jamais annoncer qu'un secret n'est pas exposé sans avoir inspecté le bundle ou la configuration.

## Gestion des exceptions
- **Secret déjà exposé côté client :** le signaler comme incident, recommander sa révocation et son déplacement côté serveur.
- **Outil de build inconnu :** retenir `Vite` par défaut et l'indiquer en hypothèse.
- **Besoin d'alignement mobile + serveur :** s'appuyer sur `developer-mobile-env`.

## Exemples pratiques
- `/front-settings Mets en place une configuration typée et validée avec Zod pour local, staging et prod sur une app Vite.`
- `Persiste le thème et la langue avec une version de schéma et une migration.`
- `Ajoute des feature flags lus au démarrage avec valeurs par défaut sûres.`
