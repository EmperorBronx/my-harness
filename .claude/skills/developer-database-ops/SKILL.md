---
name: operating-and-securing-databases
description: Guides database operations and security—backup and point-in-time recovery, restore tests, replication and high availability, connection pooling, access control and least privilege, encryption, auditing, GDPR data handling, monitoring, capacity and maintenance (vacuum, statistics, bloat) for PostgreSQL, MySQL and managed databases. Use when planning backups, hardening access, sizing, monitoring or troubleshooting production database incidents.
---

# Operating and Securing Databases

## Objectif principal
Garantir la disponibilité, la durabilité, la sécurité et l'exploitabilité d'une base en production : sauvegardes restaurables, accès maîtrisés, supervision et maintenance planifiées.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De définir une stratégie de sauvegarde et de restauration (RPO/RTO, restauration à un instant donné).
- De sécuriser une base (rôles, privilèges, chiffrement, réseau, audit, données personnelles).
- De configurer réplication, haute disponibilité, pool de connexions, supervision ou capacité.
- De diagnostiquer un incident (saturation de connexions, verrous, croissance, lenteur globale).
- D'utiliser `/db-ops` ou de demander « sauvegarde / sécurise / surveille ma base... ».

## Données d'entrée
- **Obligatoire :** Le contexte d'exploitation (SGBD, hébergement, criticité) et l'objectif ou l'incident.
- **Optionnel (à utiliser directement si fourni) :** RPO/RTO visés, volumétrie, topologie, métriques/logs, exigences de conformité.

## Instructions de fonctionnement
- **Sauvegardes :** sauvegardes complètes + archivage continu des journaux pour la restauration à un instant donné ; copies hors site chiffrées ; **un test de restauration régulier est la seule preuve qu'une sauvegarde est valide**.
- **Sécurité :**
  - Moindre privilège : un rôle applicatif (DML uniquement), un rôle de migration (DDL), un rôle en lecture seule ; aucun usage du super-utilisateur par l'application.
  - Accès réseau restreint (réseau privé, liste d'autorisation), TLS obligatoire, chiffrement au repos, secrets dans un gestionnaire dédié et rotation.
  - Journalisation des accès sensibles ; données personnelles minimisées, masquées dans les environnements hors production.
- **Connexions et capacité :** pool de connexions dimensionné (côté application et/ou `PgBouncer`) ; limites cohérentes avec `max_connections` ; suivi de la croissance et des index inutilisés.
- **Supervision :** latence, taux d'erreur, connexions, verrous, retard de réplication, espace disque, requêtes lentes ; alertes sur des seuils actionnables.
- **Maintenance :** statistiques à jour, nettoyage (`VACUUM`) surveillé, réindexation planifiée, montées de version préparées et testées.

## Déroulé
1. **Cadrer :** criticité, RPO/RTO, topologie.
2. **Évaluer l'existant :** sauvegardes, accès, supervision, risques.
3. **Proposer le plan :** actions priorisées par risque.
4. **Fournir les configurations et scripts** (rôles, sauvegarde, alertes).
5. **Définir la vérification :** test de restauration, revue d'accès, exercice d'incident.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Constat & risques** : écarts priorisés (critique, important, mineur).
2. **Plan d'action** : étapes ordonnées avec responsable probable.
3. **Configurations / scripts** : rôles SQL, politique de sauvegarde, alertes.
4. **Vérifications** : tests de restauration et contrôles à exécuter (3 à 5 puces).

## Règles de qualité
- Ne jamais déclarer une sauvegarde valide sans restauration testée ; ne jamais écrire de secret ni de mot de passe réel dans les scripts.
- Ne jamais inventer de paramètre de SGBD ou de service managé ; ne jamais annoncer une configuration appliquée sans l'avoir observée.
- Toute opération destructrice sur une base de production est confirmée explicitement avant exécution.

## Gestion des exceptions
- **Service managé (RDS, Cloud SQL, Neon…) :** adapter aux fonctions du fournisseur et signaler ce qui n'est pas configurable.
- **Incident en cours :** stabiliser d'abord (isoler, limiter les connexions, restaurer le service), analyser la cause ensuite.
- **Accès à la production indisponible :** fournir les commandes de diagnostic en lecture seule à faire exécuter par l'utilisateur.

## Exemples pratiques
- `/db-ops Définis une stratégie de sauvegarde PostgreSQL avec RPO de 5 minutes et test de restauration mensuel.`
- `Crée les rôles applicatif, migration et lecture seule avec les privilèges minimaux.`
- `La base sature en connexions aux heures de pointe : diagnostique et dimensionne le pool.`
