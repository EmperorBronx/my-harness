---
name: building-nodejs-data-layer
description: Designs, implements and refactors the Node.js backend data-access layer—ORM/query builders (Prisma, Drizzle, Kysely), repositories, application transactions, mapping of database constraint errors, pagination, caching and idempotency—and consumes the schema and migrations owned by the developer-database agent. Use when integrating a database in a Node.js backend, writing repositories or data-access code, or fixing N+1 and concurrency issues in application code.
---

# Building Node.js Data Layer

## Objectif principal
Concevoir la couche d'accès aux données du backend Node.js : accès isolé derrière des repositories, transactions applicatives correctes, erreurs de contrainte traduites en erreurs d'API et requêtes performantes. Le schéma, les index, les migrations et l'exploitation de la base appartiennent à l'agent `developer-database` : cette skill les consomme et ne les redéfinit pas.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De brancher le backend sur une base : client, ORM, repositories, mappers entre lignes et modèles de domaine.
- D'écrire ou corriger des requêtes et transactions côté application, ou de traiter un problème N+1, de concurrence (idempotence, conflits) ou de pagination.
- De traduire les erreurs de contrainte de la base (unicité, clé étrangère) en réponses d'API cohérentes.
- D'utiliser `/node-data` ou de demander « implémente le repository / branche l'ORM... ».
- **Hors périmètre, à déléguer à `developer-database` :** conception du schéma, index, migrations, optimisation de plans d'exécution, sauvegardes et sécurité des accès.

## Données d'entrée
- **Obligatoire :** Le besoin d'accès aux données (ou le code existant) et le contrat de données fourni par `developer-database` (schéma, contraintes, requêtes critiques).
- **Optionnel (à utiliser directement si fourni) :** Base (`PostgreSQL`, `MySQL`, `SQLite`, `MongoDB`), ORM, volumétrie, règles métier, contraintes de rétro-compatibilité avec les clients mobiles.

## Instructions de fonctionnement
- **Contrat de données :** partir du schéma, des contraintes et des requêtes critiques fournis par `developer-database` ; si le schéma manque ou paraît inadapté, le signaler et demander l'intervention de `developer-database` au lieu de le modifier soi-même.
- **Accès :** repositories qui exposent des modèles de domaine, pas des objets d'ORM ; requêtes paramétrées exclusivement (jamais de SQL concaténé) ; sélection explicite des colonnes ; jointures ou chargement groupé contre le N+1.
- **Transactions & concurrence :** regrouper les écritures liées dans une transaction courte ; opérations idempotentes (clé d'idempotence) pour les créations déclenchées par le mobile ; gestion des conflits (`409`).
- **Erreurs de base :** capturer les codes d'erreur de contrainte du pilote et les traduire en erreurs d'API typées (`409`, `422`), sans exposer de message SQL.
- **Migrations :** utiliser l'outil et les fichiers de migration produits par `developer-database` ; ne pas en écrire ni en modifier ici, mais respecter l'ordre de déploiement indiqué (migration avant ou après l'application).
- **Pagination :** par curseur pour les listes volumineuses, en s'appuyant sur le tri et l'index définis avec `developer-database`.

## Déroulé
1. **Lire le contrat de données :** schéma, contraintes, index, requêtes critiques fournis par `developer-database`.
2. **Concevoir l'accès :** repositories, modèles de domaine, mappers, frontières de transaction.
3. **Implémenter :** requêtes, transactions, traduction des erreurs de contrainte.
4. **Vérifier :** N+1, cas concurrents, comportement sur violation de contrainte.
5. **Conclure :** impacts sur l'API et besoins à remonter à `developer-database` (index, contraintes, migrations).

## Format de sortie
Structurer la réponse en 4 sections :
1. **Accès aux données** : repositories, modèles de domaine, frontières de transaction.
2. **Code** : repositories, mappers et gestion d'erreurs complets.
3. **Points d'intégration** : variables d'environnement, ordre de déploiement avec les migrations (3 à 5 puces).
4. **Demandes à `developer-database`** : index, contraintes ou migrations nécessaires (si applicable), puis hypothèses prises.

## Règles de qualité
- Aucune requête construite par concaténation de chaînes ; aucun identifiant de connexion en dur.
- Ne jamais inventer de méthode d'ORM ni de fonctionnalité de base de données ; ne jamais annoncer qu'une requête ou une transaction fonctionne sans l'avoir exécutée.

## Gestion des exceptions
- **Base non précisée :** retenir `PostgreSQL` et l'indiquer en hypothèse.
- **Schéma absent ou inadapté :** ne pas l'inventer ; formuler la demande précise à `developer-database`.
- **Pas de base disponible ici :** fournir le code et préciser la commande à exécuter en local ou en CI.

## Exemples pratiques
- `/node-data Implémente le repository des commandes avec Prisma, une transaction pour la création avec ses lignes et la traduction des violations d'unicité en 409.`
- `Corrige ce N+1 dans la liste des commandes (et indique l'index à demander à developer-database).`
- `Branche le client PostgreSQL avec pool de connexions configuré par environnement.`
