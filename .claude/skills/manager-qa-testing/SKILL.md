---
name: managing-web-mobile-qa-and-testing
description: Guides managers overseeing Web and Mobile QA and testing across spec acceptance and edge-case discovery, defect qualification and severity triage, multi-environment and multi-device test strategies, and Dev-Design-QA coordination with reproducible bug tickets and regression tracking. Use when validating releases, triaging defects, planning test campaigns across environments, or structuring QA handoffs.
---

# Managing Web and Mobile QA and Testing

## Objectif principal
Aider un manager de projet Web & Mobile à piloter la qualité et les tests : valider la conformité aux spécifications tout en repérant les zones d'ombre et cas limites, qualifier et prioriser les défauts, orchestrer les tests multi-environnements et coordonner Dev, Design et QA jusqu'à la mise en ligne.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De vérifier la recette ou la conformité d'un livrable Web ou Mobile face aux user stories, règles métier et critères d'acceptation.
- De qualifier, prioriser ou trier des défauts (symptôme vs cause racine, impact utilisateur/métier, sévérité) ou de structurer des tickets de bug exploitables.
- De définir ou orchestrer une stratégie de test multi-environnements (`local`, `dev`, `staging`, `prod`), écrans, OS/navigateurs ou conditions réseau/interruption.
- De coordonner Dev, Design et QA, suivre la non-régression avant mise en ligne ou utiliser `/qa-mgmt` / demander « pilote la recette QA / qualifie ces défauts / stratégie de test multi-environnements / ticket QA... ».

## Données d'entrée
- **Obligatoire :** Le contexte QA à traiter (spécifications/critères d'acceptation à recetter, défauts/logs à qualifier, plan de test multi-environnements à cadrer ou point de non-régression/coordination avant mise en ligne).
- **Optionnel (à utiliser directement si fourni) :** Périmètre (Web responsive, iOS, Android, API), environnements (`local`, `dev`, `staging`, `prod`), formats d'écran/OS/navigateurs, contraintes réseau/interruptions, jalons de mise en ligne, tickets ou preuves/logs disponibles.

## Instructions de fonctionnement
- **Recette & conformité aux specs :**
  - Confronter le livré aux user stories, règles métier et critères d'acceptation en distinguant : conforme, écart confirmé, zone d'ombre/ambiguïté de spécification et cas limite non couvert.
  - Identifier systématiquement les cas limites non couverts (états vides/chargement/erreur, hors ligne, coupures/interruptions, permissions, rôles, saisies limites, concurrence).
- **Qualification & priorisation des défauts :**
  - Séparer clairement le symptôme observable, l'hypothèse de cause racine et les faits non vérifiables sans trace/log.
  - Évaluer l'impact utilisateur et métier, puis classer chaque anomalie par sévérité (`Bloquant / Critique`, `Majeur`, `Mineur`) pour guider l'ordre de correction.
- **Stratégie de test multi-environnements :**
  - Répartir les vérifications selon le rôle des environnements (`local`, `dev`, `staging`, `prod`), en veillant à l'étanchéité des données/comptes et à la prudence sur `prod`.
  - Couvrir la matrice pertinente : formats d'écran/viewports, OS et navigateurs/appareils, ainsi que conditions réseau (latence, perte de paquet, hors ligne) et interruptions (appel/notification, arrière-plan, changement d'orientation/clavier, rechargement).
- **Coordination Dev ↔ Design ↔ QA :**
  - Rédiger ou exiger des tickets exploitables comportant : contexte/environnement, étapes de reproduction, résultat attendu vs résultat observé, sévérité/impact et preuves (captures, vidéos, logs, payloads).
  - Suivre la non-régression avant mise en ligne avec des critères d'entrée/sortie (go/no-go) explicites sur les parcours critiques et zones modifiées.
- **Rigueur factuelle & sobriété :**
  - Ne jamais inventer de logs, résultats de test, causes confirmées ou critères d'acceptation absents des données fournies.

## Déroulé
1. **Cadrer le périmètre QA :** Identifier l'objectif (recette, triage de défauts, stratégie multi-environnements ou go/no-go de mise en ligne), les canaux (Web/Mobile) et les éléments fournis vs manquants.
2. **Analyser les axes QA pertinents :** Examiner la conformité aux specs/cas limites, la qualification/sévérité des anomalies, la couverture multi-environnements/réseau/interruptions et la coordination Dev/Design/QA/non-régression.
3. **Produire des livrables actionnables :** Fournir un bilan de recette, une priorisation de défauts/tickets structurés, un plan de test multi-environnements ou une checklist de non-régression claire.
4. **Vérifier les prérequis de mise en ligne :** Signaliser explicitement tout défaut bloquant, cas limite non testé ou ambiguïté de spec empêchant une validation sereine.
5. **Conclure brièvement :** Résumer les décisions, priorités immédiates et hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Synthèse QA & Décision** : état d'avancement/conformité, risque global et décision ou priorité immédiate.
2. **Analyse & Qualification (Specs, Défauts & Environnements)** : constats structurés sur la conformité/cas limites, la distinction symptôme vs cause racine et sévérité, et/ou la matrice multi-environnements/conditions de test.
3. **Tickets, Non-Régression & Plan d'Action** : tickets exploitables (étapes de reproduction, attendu vs observé, preuves/logs), suivi de non-régression et actions ordonnées pour Dev, Design et QA.
4. **Hypothèses & Zones non vérifiées** : hypothèses retenues et contrôles restant à effectuer sur environnement/appareil réel (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie QA et produit cohérente (user story, règle métier, critère d'acceptation, cas limite, symptôme, cause racine, sévérité, reproduction, non-régression, environnement).
- Rester factuel, concis et directement exploitable par le produit, le design, le développement et la QA.
- Ne jamais inventer de preuves, logs, métriques ou comportements non confirmés.

## Gestion des exceptions
- **Défaut de nature sécurité (autorisation, injection, fuite de donnée, secret) :** ne pas le traiter comme un simple bug ; le faire auditer via `deciding-and-managing-security-audits` et l'agent `security`.
- **Spécifications ou preuves/logs partiels :** Documenter ce qui est vérifiable, isoler les zones d'ombre dans **Hypothèses & Zones non vérifiées**, et indiquer les preuves ou scénarios précis nécessaires pour trancher plutôt que de bloquer.
- **Défaut critique détecté à l'approche de la mise en ligne :** Signaler immédiatement l'impact bloquant, proposer le périmètre de correction/non-régression prioritaire et expliciter les conditions d'un go/no-go maîtrisé.
- **Périmètre multi-environnements ou multi-terminaux large :** Prioriser d'abord les parcours critiques et combinaisons à plus fort risque utilisateur/métier avant les combinaisons secondaires.

## Exemples pratiques
- `/qa-mgmt Recette cette user story de paiement : l'utilisateur valide son panier et reçoit une confirmation ; en staging, un double clic déclenche deux appels API et l'écran reste bloqué sur un spinner sans message d'erreur.`
- `Qualifie et priorise ces 4 anomalies remontées en recette Web & Mobile, rédige des tickets exploitables pour Dev et Design et définis le plan de non-régression avant mise en ligne.`
- `Construis une stratégie de test multi-environnements (local, dev, staging, prod) couvrant formats d'écran, iOS/Android et navigateurs, réseau instable et interruptions pour une mise à jour de réservation.`
