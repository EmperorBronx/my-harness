---
name: selecting-database-development-skills
description: Selects and recommends which database development skill to use from the available database skills catalog (modeling, SQL, migrations, operations) and when to hand off to the Node.js back-end skills, based on the user's task and goals. Use when routing database requests, choosing between database skills or combining them.
---

# Selecting Database Development Skills

## Objectif principal
Identifier la ou les skills base de données les plus pertinentes pour une tâche, en justifiant le choix, l'ordre d'intervention, la frontière avec le backend et les données d'entrée nécessaires.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou déterminer quelle skill utiliser pour une tâche de base de données.
- De router une demande entre `developer-database` (schéma, SQL, migrations, exploitation) et `developer-nodejs-back` (code d'accès aux données, API).
- D'utiliser `/select-db-skill` ou de demander « quelle skill base de données utiliser pour... ».

## Données d'entrée
- **Obligatoire :** La tâche ou le besoin lié aux données.
- **Optionnel (à utiliser directement si fourni) :** SGBD, ORM, schéma existant, volumétrie, environnement (local, production).

## Instructions de fonctionnement
- **Catalogue base de données (agent `developer-database`) :**
  - `modeling-database-schemas` : modèle conceptuel/logique/physique, choix du moteur, contraintes.
  - `writing-and-optimizing-sql` : requêtes, plans d'exécution, index, transactions, concurrence.
  - `managing-database-migrations` : migrations sans interruption, backfill, seeds, outillage.
  - `operating-and-securing-databases` : sauvegardes, restauration, accès, réplication, supervision.
  - `delivering-database-changes` : exécution des migrations en CI/CD, promotion par environnement, répétition, retour arrière.
- **Frontière avec le backend (agent `developer-nodejs-back`) :**
  - `building-nodejs-data-layer` : intégration côté code (ORM, repositories, transactions applicatives, fichiers de migration de l'outil du projet).
  - `building-nodejs-mobile-api` : contrats d'API qui exposent les données.
- **Règles de sélection :**
  - Une skill principale quand la demande est claire ; sinon l'ordre modélisation → migrations → SQL/index → code backend → exploitation.
  - Le schéma est conçu par `developer-database`, puis implémenté dans le code par `developer-nodejs-back` ; les deux s'échangent le contrat de données (schéma, contraintes, requêtes critiques).
  - Ne jamais inventer de skill absente du catalogue.

## Déroulé
1. **Analyser l'intention :** conception, requête, évolution, exploitation ou intégration applicative.
2. **Faire correspondre le catalogue.**
3. **Déterminer l'ordre et la frontière** avec le backend.
4. **Vérifier les entrées manquantes.**
5. **Conclure brièvement.**

## Format de sortie
Structurer la réponse en 3 sections :
1. **Skill(s) sélectionnée(s)** : nom exact, agent concerné, justification concise.
2. **Ordre & périmètre d'intervention** : ce que chaque skill couvre (3 à 5 puces maximum).
3. **Informations à fournir** : uniquement si des éléments manquent.

## Règles de qualité
- Employer les noms exacts du catalogue ; rester concis ; ne jamais inventer de skill ni d'outil.

## Gestion des exceptions
- **Demande ambiguë :** retenir la skill la plus liée au cœur de la demande et citer le complément probable.
- **Hors catalogue (entrepôt de données, ETL, BI) :** le dire clairement et proposer la skill la plus proche.
- **Entrées incomplètes :** ne pas bloquer ; indiquer les informations à préciser.

## Exemples pratiques
- `/select-db-skill Je dois renommer une colonne en production sans coupure.`
- `Quelle skill pour une requête de reporting qui prend 30 secondes ?`
- `Quelles skills pour ajouter un module de facturation, du schéma à l'API ?`
