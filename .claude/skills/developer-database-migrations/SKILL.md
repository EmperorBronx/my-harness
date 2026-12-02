---
name: managing-database-migrations
description: Plans and writes safe, versioned database migrations—expand/contract (zero-downtime) changes, backfills, data transformations, reversible scripts, lock-aware DDL, seed and fixture data, migration tooling (Prisma Migrate, Drizzle Kit, Flyway, Liquibase, Knex) and ordering with application deployments. Use when changing a schema in production, renaming or dropping columns, backfilling data or setting up migration tooling.
---

# Managing Database Migrations

## Objectif principal
Faire évoluer un schéma sans interruption ni perte de données : migrations versionnées, rejouables, compatibles avec les versions d'application et de clients mobiles en circulation.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire, relire ou ordonner des migrations (ajout, renommage, suppression de colonnes ou de tables, changement de type).
- De migrer ou transformer des données existantes (backfill) ou de créer des jeux de données de départ (`seed`).
- De choisir ou configurer un outil de migration, ou de coordonner migration et déploiement.
- D'utiliser `/db-migrate` ou de demander « écris la migration / comment renommer cette colonne sans coupure... ».

## Données d'entrée
- **Obligatoire :** Le changement de schéma ou de données souhaité.
- **Optionnel (à utiliser directement si fourni) :** SGBD, outil de migration, taille des tables, fenêtre de maintenance, stratégie de déploiement, versions de clients mobiles à supporter.

## Instructions de fonctionnement
- **Principe expand/contract :** (1) ajouter la nouvelle structure (nullable ou avec défaut), (2) écrire dans les deux, (3) migrer les données par lots, (4) basculer la lecture, (5) supprimer l'ancienne structure dans une migration ultérieure. Jamais de renommage ou de suppression destructeurs en une seule étape.
- **Sécurité des DDL :** connaître les verrous pris par chaque opération ; index créés en mode concurrent quand le SGBD le permet ; contraintes ajoutées `NOT VALID` puis validées ; délais de verrou (`lock_timeout`) bornés.
- **Backfill :** par lots de taille bornée, idempotent, reprenable, hors transaction géante ; mesurer la durée sur un volume représentatif.
- **Réversibilité :** fournir le `down` quand il est possible, sinon documenter le plan de retour (restauration, migration corrective) ; sauvegarde vérifiée avant toute opération destructrice.
- **Compatibilité :** le schéma doit rester compatible avec la version précédente de l'application et des clients mobiles le temps du déploiement.
- **Seeds :** séparer les données de référence (versionnées, idempotentes) des données de développement ; aucune donnée réelle ni secret.

## Déroulé
1. **Qualifier le changement :** destructif ou non, taille des tables, compatibilité.
2. **Découper en étapes** expand/contract avec l'ordre de déploiement.
3. **Écrire les migrations** et le backfill.
4. **Prévoir contrôle et retour arrière :** requêtes de vérification, plan de rollback.
5. **Documenter l'ordre** migration ↔ déploiement applicatif.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Plan par étapes** : chaque étape, son déploiement associé, sa réversibilité.
2. **Scripts** : migrations, backfill, vérifications.
3. **Risques & verrous** : durée estimée, verrous, impact sur la production.
4. **Retour arrière** : procédure par étape (3 à 5 puces maximum).

## Règles de qualité
- Aucune migration destructrice sans sauvegarde et plan de retour ; jamais d'édition d'une migration déjà appliquée (en créer une nouvelle).
- Ne jamais annoncer qu'une migration passe, ni sa durée, sans l'avoir exécutée sur des données représentatives.

## Gestion des exceptions
- **Outil non précisé :** retenir celui du projet s'il existe, sinon proposer des fichiers SQL versionnés et l'indiquer en hypothèse.
- **Pas de base disponible :** fournir les scripts et la commande à lancer en local ou en préproduction.
- **Fenêtre de maintenance acceptée :** simplifier le plan, mais conserver la sauvegarde et la vérification.

## Exemples pratiques
- `/db-migrate Renomme users.fullname en display_name sans interruption, avec une app mobile en version N-1.`
- `Ajoute une colonne NOT NULL avec valeur par défaut sur une table de 50 M de lignes.`
- `Écris un backfill par lots reprenable pour recalculer le statut des commandes.`
