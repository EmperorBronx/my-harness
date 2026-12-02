---
name: selecting-security-audit-skills
description: Selects and recommends which security audit skill to use from the available cybersecurity catalog (threat modeling, mobile, web front-end, API/back-end, supply chain and secrets, data and privacy) and how to combine them and consolidate findings. Use when routing security requests, scoping an audit or merging findings from several audits.
---

# Selecting Security Audit Skills

## Objectif principal
Choisir et ordonner les skills d'audit de sécurité adaptées à la demande, puis consolider leurs constats en un rapport unique priorisé.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- De choisir quelle skill de sécurité utiliser ou de cadrer le périmètre d'un audit.
- De combiner plusieurs audits et de consolider les constats.
- D'utiliser `/select-sec-skill` ou de demander « quelle skill de sécurité utiliser pour... ».

## Données d'entrée
- **Obligatoire :** La demande d'audit ou le changement à examiner.
- **Optionnel (à utiliser directement si fourni) :** Plateformes concernées, modèle de menaces existant, niveau de criticité, échéance de livraison.

## Instructions de fonctionnement
- **Catalogue (agent `security`) :**
  - `modeling-security-threats` : modèle de menaces, surface d'attaque, plan d'audit.
  - `auditing-mobile-app-security` : apps iOS et Android (OWASP MASVS).
  - `auditing-web-frontend-security` : front web (XSS, CSP, sessions, secrets de bundle).
  - `auditing-api-and-backend-security` : API et backend Node.js (OWASP API Top 10, autorisation, injection).
  - `auditing-supply-chain-and-secrets` : dépendances, secrets, CI/CD, conteneurs.
  - `auditing-data-security-and-privacy` : bases de données, données personnelles, RGPD.
- **Règles de sélection :**
  - Périmètre flou ou nouveau : commencer par `modeling-security-threats`, puis enchaîner selon le plan d'audit.
  - Audit complet d'un projet : menaces → supply chain et secrets (les secrets exposés priment) → API/backend → données → front web et/ou mobile.
  - Une seule couche modifiée : la skill de cette couche, plus `auditing-supply-chain-and-secrets` si les dépendances ou la CI changent.
- **Consolidation :** dédupliquer les constats, rattacher chacun à l'agent correcteur (`developer-*`), trier par sévérité puis exploitabilité, signaler les zones non couvertes.

## Déroulé
1. **Analyser la demande** et le périmètre.
2. **Choisir les skills** et leur ordre.
3. **Vérifier les entrées manquantes.**
4. **Consolider** les constats des audits réalisés.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Skill(s) sélectionnée(s)** : noms exacts et justification concise.
2. **Ordre & périmètre** : ce que chaque audit couvre (3 à 5 puces maximum).
3. **Informations à fournir** : uniquement si des éléments manquent.

## Règles de qualité
- Employer les noms exacts du catalogue ; ne jamais inventer de skill ; rester concis.

## Gestion des exceptions
- **Besoin hors catalogue (pentest dynamique, infrastructure cloud, forensique) :** le dire clairement et recommander un prestataire ou un cadre d'autorisation écrit.
- **Demande ambiguë :** retenir la skill la plus liée et citer le complément probable.

## Exemples pratiques
- `/select-sec-skill Quels audits lancer avant la mise en production de l'API et de l'app mobile ?`
- `Consolide les constats des audits API et supply chain en un seul rapport.`
- `Quelle skill pour vérifier la conformité RGPD des journaux ?`
