---
name: analyzing-mobile-app-defects
description: Analyzes, triages, and diagnoses mobile application defects (iOS and Android)—including functional bugs, crashes, ANR/hangs, UI/state glitches, network/API errors, lifecycle and permission issues, storage/offline problems, and performance or memory regressions—with root-cause hypotheses, severity rating, and verification steps. Use when investigating mobile bugs, crash logs, unexpected device behavior, or QA defect tickets on iOS/Android apps.
---

# Analyzing Mobile App Defects

## Objectif principal
Analyser méthodiquement les défauts d'une application mobile iOS ou Android (bug fonctionnel, crash, blocage du thread principal / ANR, erreur API/réseau, incohérence d'état, problème de cycle de vie ou de permission, régression de performance ou de mémoire) afin de qualifier leur sévérité, identifier les causes racines probables et proposer un plan de correction et de vérification clair.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'analyser ou diagnostiquer un bug, un crash, un gel, une fuite mémoire, un dysfonctionnement ou une régression sur une application mobile (iOS, Android ou cross-platform).
- D'investiguer un crash log, une stacktrace, un échec de requête HTTP/API, un comportement incohérent d'état/navigation/cycle de vie ou un ralentissement mobile.
- De qualifier, prioriser ou structurer un ticket de défaut mobile à partir d'une description, de logs ou d'un extrait de code.
- D'utiliser `/mobile-defect` ou de demander « analyse ce bug mobile / pourquoi l'app plante / diagnostique ce crash... ».

## Données d'entrée
- **Obligatoire :** La description du défaut observé (comportement attendu vs comportement constaté) ou le code/log/contexte lié au problème.
- **Optionnel (à utiliser directement si fourni) :** Plateforme et stack (iOS/Swift/SwiftUI/UIKit, Android/Kotlin/Jetpack Compose, React Native, Flutter), versions d'OS et modèle d'appareil, environnement (`local`, `dev`, `staging`, `prod`), version/build de l'app, étapes de reproduction, crash log/stacktrace/Logcat/Console, statuts HTTP/payloads, conditions réseau/permissions/mode économie d'énergie, code concerné.

## Instructions de fonctionnement
- **Rigueur factuelle & séparation des preuves :**
  - Distinguer explicitement les faits observés/fournis, les hypothèses de cause racine et les points non vérifiables sans accès à l'appareil, au débogueur ou aux logs complets.
  - Ne jamais inventer de messages d'erreur, codes d'exception, lignes de stacktrace, codes HTTP ou résultats d'exécution absents des données fournies.
- **Couverture transversale du défaut mobile :**
  - Évaluer les axes pertinents selon le symptôme : crash et exceptions non gérées (force-unwrapping `nil`, `NullPointerException`, état invalide), cycle de vie (rotation, arrière-plan, kill du processus, restauration d'état), concurrence/thread principal (blocage, *data race*, coroutines/`async` annulées), contrat/erreurs HTTP et timeouts/réseau instable/mode hors ligne, permissions et capteurs, stockage local et migrations de schéma, mémoire (cycles de référence, fuites de `Context`/`Activity`), performance (rendu, défilement, démarrage) et configuration d'environnement/build.
  - Tenir compte des spécificités de plateforme : fragmentation Android (versions d'OS, constructeurs, tailles d'écran), contraintes iOS (suspension en arrière-plan, permissions, *Safe Areas*), mises à jour de l'app avec données existantes.
  - Qualifier la sévérité et l'impact utilisateur/métier de manière claire et proportionnée (crash au lancement ou perte de données > blocage d'un parcours > défaut contournable > cosmétique).
- **Actionnabilité & sobriété :**
  - Proposer d'abord l'hypothèse la plus probable et le chemin de résolution/vérification le plus direct, sans multiplier les pistes théoriques non pertinentes.

## Déroulé
1. **Qualifier le défaut :** Reformuler le symptôme, l'écart entre attendu et observé, la plateforme/version/appareil touchés, la fréquence (systématique, intermittent) et le niveau de sévérité.
2. **Analyser les causes probables :** Classer les hypothèses de cause racine (de la plus probable à la plus secondaire) en reliant chaque hypothèse aux indices disponibles (crash log, symboles, conditions de déclenchement).
3. **Identifier les impacts & cas limites :** Repérer les effets de bord (perte de saisie ou de données, blocage du parcours, crash en boucle au lancement, batterie/mémoire) et les conditions déclenchantes (rotation, réseau coupé, permission refusée, appareil ancien).
4. **Proposer le plan d'action & de vérification :** Indiquer les points à inspecter en priorité (crash log symbolisé, Logcat, Xcode Organizer / Console, *Instruments*, *Android Profiler*, état, code), les corrections ciblées si le code est fourni et les scénarios de test sur simulateur/émulateur et appareil réel.
5. **Conclure brièvement :** Résumer les hypothèses prises et les informations complémentaires qui permettraient d'affiner le diagnostic, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Qualification & Sévérité** : résumé du défaut, écart attendu/observé, plateforme/version concernées, sévérité et impact utilisateur/métier.
2. **Causes probables** : hypothèses classées par vraisemblance avec indices associés et vérifications prioritaires.
3. **Plan de correction & Vérification** : actions techniques ciblées (ou correctif si le code est fourni) et scénarios de test à exécuter (appareils, versions d'OS, conditions réseau/permissions).
4. **Hypothèses & Limites** : hypothèses retenues en l'absence de détails et vérifications nécessitant un accès réel à l'appareil/logs/environnement (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie mobile et QA cohérente (symptôme, cause racine, sévérité, reproduction, crash log, stacktrace, cycle de vie, thread principal, ANR, fuite mémoire, régression, environnement, build).
- Rester précis, concis et directement exploitable par les équipes produit, mobile ou back-end.
- Ne jamais inventer de fonctionnalités, API, logs ou comportements non confirmés.

## Gestion des exceptions
- **Description incomplète ou sans logs :** Formuler les hypothèses les plus plausibles à partir du symptôme décrit, l'indiquer dans **Hypothèses & Limites**, et livrer une analyse structurée plutôt que de bloquer.
- **Défaut potentiellement lié au back-end, au réseau ou à la config :** Identifier la frontière probable (application mobile vs API/réseau vs environnement `dev`/`staging`/`prod`) et préciser ce qu'il faut contrôler de chaque côté.
- **Crash non symbolisé ou non reproductible sans exécution réelle :** Préciser les points d'observation à activer (symbolisation du crash log, Logcat/Console, points d'arrêt, *Instruments* / *Android Profiler*, états limites, scénario de test sur appareil) sans inventer de résultat d'exécution.
- **Défaut spécifique à une plateforme ou à un appareil :** Indiquer sur quelles versions d'OS, tailles d'écran ou constructeurs le reproduire en priorité et ce qui distingue le comportement attendu entre iOS et Android.

## Exemples pratiques
- `/mobile-defect L'app iOS plante au lancement après la mise à jour 2.4 pour les utilisateurs qui avaient déjà des données locales : analyse le crash log et propose un plan d'investigation.`
- `Sur Android, la liste Jetpack Compose se vide après une rotation de l'écran : diagnostique les causes probables et les tests à faire.`
- `Voici un ViewModel et un écran de paiement qui déclenchent un double envoi quand l'app repasse au premier plan : analyse le défaut et indique comment le corriger.`
