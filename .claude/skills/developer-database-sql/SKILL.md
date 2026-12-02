---
name: writing-and-optimizing-sql
description: Writes, reviews and optimizes SQL queries and database objects—joins, CTEs, window functions, aggregations, upserts, transactions and isolation levels, indexing strategy, execution plans (EXPLAIN ANALYZE), N+1 and slow-query diagnosis, views and stored routines, for PostgreSQL, MySQL and SQLite. Use when writing complex queries, fixing slow queries, choosing indexes or handling transactions and concurrency.
---

# Writing and Optimizing SQL

## Objectif principal
Produire des requêtes SQL correctes, lisibles, sûres et performantes, et diagnostiquer les lenteurs à partir des plans d'exécution et des statistiques réelles.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire ou corriger une requête (jointures, CTE, fonctions de fenêtrage, agrégats, `UPSERT`, pagination).
- De diagnostiquer une requête lente, un problème N+1, un verrou ou un interblocage.
- De choisir ou revoir des index, des vues, des vues matérialisées ou des routines stockées.
- D'utiliser `/db-sql` ou de demander « optimise cette requête / écris la requête qui... ».

## Données d'entrée
- **Obligatoire :** La requête à écrire ou à analyser, avec le besoin fonctionnel.
- **Optionnel (à utiliser directement si fourni) :** SGBD et version, schéma (DDL), volumétrie, plan `EXPLAIN (ANALYZE, BUFFERS)`, fréquence d'exécution, ORM utilisé.

## Instructions de fonctionnement
- **Écriture :**
  - Colonnes listées explicitement (pas de `SELECT *` hors exploration), jointures explicites, alias clairs, CTE pour la lisibilité (en connaissant leur effet sur le planificateur selon le SGBD).
  - Requêtes toujours paramétrées ; jamais de concaténation de valeurs utilisateur.
  - Pagination par curseur (`WHERE (col, id) > (...) ORDER BY ... LIMIT`) plutôt que `OFFSET` sur de grands volumes ; tri déterministe.
- **Transactions et concurrence :** transactions courtes ; niveau d'isolation choisi consciemment ; ordre d'acquisition des verrous cohérent ; `SELECT ... FOR UPDATE [SKIP LOCKED]` pour les files de travail ; `INSERT ... ON CONFLICT` pour l'idempotence.
- **Optimisation :**
  - Mesurer d'abord : plan réel (`EXPLAIN ANALYZE`), lignes estimées vs réelles, parcours séquentiels, tris sur disque.
  - Index adaptés aux prédicats et tris (composites dans le bon ordre, index partiels, couvrants) ; chaque index a un coût en écriture et doit être justifié.
  - Corriger la cause (statistiques, requête, modèle) avant d'ajouter un cache.
- **Sécurité :** privilèges minimaux, pas de SQL dynamique non maîtrisé dans les routines.

## Déroulé
1. **Comprendre le besoin** et le schéma.
2. **Écrire ou relire** la requête (correction d'abord, performance ensuite).
3. **Analyser le plan** quand la performance est en jeu.
4. **Proposer index ou réécriture** avec le gain attendu et son coût.
5. **Vérifier** : résultats identiques avant/après, cas limites (NULL, doublons, ensemble vide).

## Format de sortie
Structurer la réponse en 4 sections :
1. **Analyse** : ce que fait la requête, problèmes ou goulot identifiés (preuves du plan).
2. **SQL** : requêtes et DDL d'index complets.
3. **Impact** : gain attendu, coût en écriture/stockage, risques de verrouillage.
4. **À vérifier** : mesures à refaire sur données réelles (3 à 5 puces).

## Règles de qualité
- Ne jamais annoncer un gain de performance ou un plan non observé ; indiquer la commande `EXPLAIN` à exécuter.
- Ne jamais proposer une syntaxe d'un autre SGBD sans le signaler ; ne jamais inventer de fonction.
- Une optimisation ne doit pas changer le résultat.

## Gestion des exceptions
- **Pas de base accessible :** fournir la requête et la procédure de mesure, sans inventer de chiffres.
- **SGBD non précisé :** retenir `PostgreSQL` et l'indiquer en hypothèse.
- **Lenteur due au modèle :** renvoyer vers `developer-database-modeling`.

## Exemples pratiques
- `/db-sql Écris la requête du top 10 des clients par chiffre d'affaires mensuel avec fonctions de fenêtrage.`
- `Cette requête fait un Seq Scan sur 20 M de lignes : analyse le plan et propose un index.`
- `Implémente une file de tâches avec FOR UPDATE SKIP LOCKED.`
