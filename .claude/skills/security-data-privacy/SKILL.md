---
name: auditing-data-security-and-privacy
description: Audits data protection and privacy—database access control and least privilege, SQL/NoSQL injection exposure at the data layer, encryption at rest and in transit, sensitive column handling, backups security, personal data inventory, retention and deletion, consent, logs and analytics leakage, and GDPR/CCPA readiness across mobile, web and backend. Use when reviewing how sensitive or personal data is stored, accessed, transferred and deleted.
---

# Auditing Data Security and Privacy

## Objectif principal
Vérifier que les données sensibles et personnelles sont minimisées, protégées du stockage au transfert, accessibles à moindre privilège et supprimables, avec preuve, sévérité et correctif.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- D'auditer la sécurité d'une base de données (rôles, accès, chiffrement, sauvegardes).
- De dresser l'inventaire des données personnelles et de vérifier minimisation, durée de conservation et suppression.
- De contrôler les fuites de données dans les journaux, l'analytique, les messages d'erreur ou les environnements hors production.
- D'utiliser `/sec-data` ou de demander « audite la protection des données / la conformité RGPD ».

## Données d'entrée
- **Obligatoire :** Schéma et code d'accès aux données, ou description des flux de données.
- **Optionnel (à utiliser directement si fourni) :** Politique de confidentialité, registre de traitements, configuration de la base, fournisseurs tiers, exigences réglementaires.

## Instructions de fonctionnement
- **Inventaire :** lister les données personnelles et sensibles (identité, contact, localisation, santé, paiement, identifiants), leur finalité, leur emplacement (mobile, navigateur, API, base, journaux, sauvegardes, tiers).
- **Accès base :** comptes distincts applicatif/migration/lecture seule sans super-utilisateur applicatif, accès réseau restreint, TLS, chiffrement au repos, sauvegardes chiffrées et restaurations testées (voir `developer-database-ops`).
- **Minimisation & protection :** colonnes sensibles chiffrées ou hachées (mots de passe hachés avec un algorithme adapté, jamais chiffrés réversiblement), masquage dans les environnements hors production, aucune donnée réelle dans les seeds ou fixtures.
- **Cycle de vie :** durées de conservation définies et appliquées, suppression/anonymisation à la demande de la personne, propagation aux sauvegardes et tiers.
- **Fuites :** journaux, traces d'erreurs, analytique et URL sans données personnelles ; consentement respecté avant tout traceur.
- **Droits & conformité :** vérifier que accès, rectification, portabilité et suppression sont techniquement possibles ; signaler les écarts RGPD sans émettre d'avis juridique.
- **Bibliothèques natives sensibles :** `developer-swift-lib-swiftdata` (données persistées, CloudKit), `developer-swift-lib-corelocation` (localisation), `developer-swift-lib-usernotifications` (contenu des notifications) : vérifier minimisation, consentement et rétention.
- **Bibliothèques Android sensibles :** `developer-android-lib-play-services-location` (localisation), `developer-android-lib-room` (base non chiffrée, sauvegardes), `developer-android-lib-notifications` (contenu sur l'écran verrouillé) : vérifier minimisation, consentement et rétention.

## Déroulé
1. **Inventorier** données et flux (schémas, modèles, appels réseau, journaux).
2. **Examiner** contrôle d'accès, chiffrement et sauvegardes.
3. **Rechercher** les fuites et les données réelles dans les environnements non productifs.
4. **Qualifier** : preuve, impact, exploitabilité, sévérité.
5. **Recommander** correctifs et agent responsable (`developer-database`, `developer-nodejs-back`, `developer-swift`, `developer-android`, `developer-nodejs-front`).

## Format de sortie
Structurer la réponse en 4 sections :
1. **Périmètre & méthode** : ce qui a été examiné (fichiers, commandes) et ce qui ne l'a pas été.
2. **Constats** : tableau trié par sévérité (Critique, Élevée, Moyenne, Faible, Info) avec identifiant, localisation (`fichier:ligne`), description, preuve observée, impact, exploitabilité et référence (OWASP/CWE).
3. **Recommandations** : correctif précis par constat, agent chargé de l'appliquer.
4. **Limites & vérifications restantes** : zones non couvertes, tests dynamiques ou pentest à faire (3 à 5 puces maximum).

## Règles de qualité
- Un constat = une preuve ; ne jamais afficher de donnée personnelle ou de secret réel dans le rapport (la masquer).
- Aucune connexion à une base de production ni extraction de données sans accord explicite ; l'audit porte sur le schéma, le code et la configuration.
- Les écarts de conformité sont des constats techniques, pas un avis juridique.

## Gestion des exceptions
- **Accès à la base indisponible :** auditer schéma et code versionnés, demander les sorties de requêtes de contrôle en lecture seule.
- **Donnée personnelle réelle découverte hors production :** la signaler comme constat élevé et recommander purge et anonymisation.
- **Contexte réglementaire inconnu :** poser l'hypothèse la plus protectrice (RGPD) et l'indiquer.

## Exemples pratiques
- `/sec-data Dresse l'inventaire des données personnelles et vérifie la suppression à la demande.`
- `Audite les rôles, le chiffrement et les sauvegardes de la base PostgreSQL.`
- `Cherche les données personnelles dans les journaux et les événements analytiques.`
