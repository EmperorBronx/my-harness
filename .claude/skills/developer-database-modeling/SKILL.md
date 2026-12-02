---
name: modeling-database-schemas
description: Designs and reviews database data models—requirements to conceptual and logical models, normalization, relational vs document vs key-value choice, keys, constraints, relationships, multi-tenancy, time and money types, soft delete and audit patterns, and the physical schema for PostgreSQL, MySQL, SQLite or MongoDB. Use when modeling entities, choosing a database engine, reviewing a schema or evolving a data model.
---

# Modeling Database Schemas

## Objectif principal
Concevoir un modèle de données correct, intègre et évolutif : choix argumenté du type de base, schéma logique puis physique avec contraintes d'intégrité, prêt à être implémenté par migrations et consommé par le backend.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De modéliser des entités, relations, cardinalités et règles métier en base de données.
- De choisir entre base relationnelle, document ou clé-valeur, ou entre `PostgreSQL`, `MySQL`, `SQLite`, `MongoDB`.
- De relire, normaliser, dénormaliser ou faire évoluer un schéma existant.
- D'utiliser `/db-model` ou de demander « modélise la base / revois ce schéma... ».

## Données d'entrée
- **Obligatoire :** Le besoin fonctionnel (entités, règles métier, volumétrie attendue) ou le schéma existant à relire.
- **Optionnel (à utiliser directement si fourni) :** SGBD et version, profil de charge (lectures/écritures), contraintes de conformité (RGPD), multi-tenant, contraintes de compatibilité avec les clients mobiles.

## Instructions de fonctionnement
- **Choix du moteur :** relationnel par défaut (`PostgreSQL`) dès qu'il y a des relations, des transactions ou des contraintes d'intégrité ; document seulement pour des données hétérogènes lues en bloc ; justifier en une phrase.
- **Modélisation :**
  - Partir des règles métier, produire un modèle logique (entités, attributs, cardinalités) puis le schéma physique ; normaliser en 3NF et ne dénormaliser que pour un besoin de lecture mesuré.
  - Intégrité dans la base : clés primaires stables (`uuid`/`ulid` ou identité), clés étrangères avec comportement `ON DELETE` explicite, `UNIQUE`, `NOT NULL`, `CHECK`.
- **Types :** montants en décimal exact (jamais en flottant), dates en UTC (`timestamptz`), énumérations par table de référence ou type contraint, texte avec longueur ou collation réfléchies.
- **Patterns :** multi-tenancy (colonne `tenant_id` + contraintes, ou schémas séparés), suppression logique seulement si exigée, historisation/audit, verrouillage optimiste (colonne de version).
- **Données personnelles :** repérer les colonnes sensibles, prévoir minimisation, chiffrement et suppression.

## Déroulé
1. **Recueillir les règles métier** et les volumes.
2. **Choisir le moteur** et le justifier.
3. **Produire le modèle logique** (entités, relations, cardinalités).
4. **Dériver le schéma physique** : tables, types, contraintes, index de départ.
5. **Relire** : intégrité, évolutivité, données sensibles, impact sur l'API.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Choix & hypothèses** : moteur retenu et raisons, hypothèses de volumétrie.
2. **Modèle logique** : entités, relations et cardinalités (diagramme Mermaid `erDiagram` si utile).
3. **Schéma physique** : DDL complet ou définition de collections, contraintes et index.
4. **Points de vigilance** : données sensibles, évolutions futures, impacts sur le backend (3 à 5 puces).

## Règles de qualité
- Chaque règle d'intégrité exprimable en base y est exprimée ; aucun montant en flottant ; aucun champ « fourre-tout » JSON pour contourner la modélisation.
- Ne jamais inventer de fonctionnalité d'un SGBD ; ne jamais annoncer qu'un schéma est validé sans l'avoir exécuté.

## Gestion des exceptions
- **Besoin flou :** poser des hypothèses explicites et livrer un modèle complet plutôt que de bloquer.
- **Schéma existant incohérent :** distinguer les corrections sûres de celles qui exigent une migration en plusieurs étapes (voir `developer-database-migrations`).
- **Moteur imposé inadapté au besoin :** le signaler, proposer l'alternative, puis modéliser quand même sur le moteur imposé.

## Exemples pratiques
- `/db-model Modélise commandes, lignes, clients et paiements avec PostgreSQL, multi-tenant.`
- `Relis ce schéma : clés, contraintes, types monétaires et risques d'anomalies.`
- `Faut-il PostgreSQL ou MongoDB pour un journal d'événements et des profils utilisateurs ?`
