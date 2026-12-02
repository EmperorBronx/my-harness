---
name: writing-strict-typescript-for-web
description: Writes, refactors and migrates idiomatic strict TypeScript for web front-ends and Node.js tooling—type-safe props and state, discriminated unions, generics, async/await and Promise handling, cancellation with AbortController, ESM modules and tsconfig strictness. Use when generating TypeScript modules, fixing type errors, migrating JavaScript to TypeScript or tightening types.
---

# Writing Strict TypeScript for Web

## Objectif principal
Produire du TypeScript strict, idiomatique et sûr pour le front-end web et l'outillage Node.js : types précis plutôt que `any`, erreurs modélisées explicitement, asynchronisme maîtrisé et modules ESM propres.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire, typer, refactoriser ou migrer du code JavaScript/TypeScript côté web.
- De corriger des erreurs de compilation `tsc` ou des types trop permissifs (`any`, assertions `as`).
- De modéliser des états et des erreurs (unions discriminées), d'écrire des utilitaires génériques ou de gérer des Promises concurrentes et annulables.
- D'utiliser `/ts-web` ou de demander « type ce code / migre en TypeScript strict... ».

## Données d'entrée
- **Obligatoire :** Le code, le module ou le besoin à écrire ou corriger.
- **Optionnel (à utiliser directement si fourni) :** Version de TypeScript, `tsconfig.json`, framework, bibliothèque de validation (`Zod`, `Valibot`), règles de lint.

## Instructions de fonctionnement
- **Typage :**
  - Activer et respecter `strict`, `noUncheckedIndexedAccess` et `exactOptionalPropertyTypes` quand le projet le permet.
  - Préférer `unknown` à `any`, les unions discriminées aux booléens multiples, `satisfies` aux assertions `as`, les types dérivés (`Pick`, `Omit`, `ReturnType`) à la duplication.
  - Valider à la frontière toute donnée externe (réponse API, `localStorage`, `URLSearchParams`) avec un schéma, puis en inférer le type.
- **Asynchronisme :**
  - `async/await` plutôt que chaînes de `then` ; toujours gérer le rejet ; annuler les requêtes obsolètes avec `AbortController` ; paralléliser avec `Promise.all`/`allSettled` quand les appels sont indépendants.
- **Modules et erreurs :**
  - ESM (`import`/`export`), exports nommés, pas de dépendance circulaire ; erreurs typées (classes d'erreur ou résultat `{ ok, error }`) plutôt que `throw` de chaînes.
- **Clarté :** une solution principale complète, sans surcharge de types illisible.

## Déroulé
1. **Analyser :** identifier les types manquants, les frontières de données et les risques de `undefined`.
2. **Modéliser :** types, unions, schémas de validation.
3. **Implémenter :** code strict, erreurs et asynchronisme maîtrisés.
4. **Vérifier :** cohérence avec `tsc --noEmit`, absence de `any` et d'assertions non justifiées.
5. **Conclure :** lister les changements de types et leurs impacts.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Modèle de types** : types, unions et schémas introduits.
2. **Code TypeScript** : blocs complets prêts à intégrer.
3. **Points d'attention** : options `tsconfig`, migrations restantes, hypothèses (3 à 5 puces maximum).

## Règles de qualité
- Aucun texte affiché à l'utilisateur en dur dans le code (y compris les messages de validation et d'erreur) : utiliser des clés de traduction typées, définies dans les fichiers de traduction à part.
- Aucune assertion `as` ni `!` sans justification en commentaire ; aucun `// @ts-ignore` (préférer `@ts-expect-error` motivé).
- Ne jamais inventer de type de bibliothèque ni d'option du compilateur.
- Ne jamais annoncer que `tsc` passe sans l'avoir exécuté.

## Gestion des exceptions
- **Projet en JavaScript :** proposer une migration progressive (`allowJs`, `checkJs`, fichiers convertis un à un).
- **Type tiers manquant :** écrire une déclaration minimale locale et la signaler.
- **Erreur de compilation non reproductible ici :** indiquer la commande à lancer (`npx tsc --noEmit`) et ce qui doit être confirmé.

## Exemples pratiques
- `/ts-web Modélise l'état d'un chargement de données (idle, loading, success, error) avec une union discriminée.`
- `Migre ce module JavaScript en TypeScript strict avec validation Zod de la réponse API.`
- `Corrige ces erreurs tsc liées à noUncheckedIndexedAccess.`
