---
name: selecting-swift-development-skills
description: Selects and recommends which Swift development skill to use from the available Swift skills catalog based on the user's task, stack, and goals. Use when routing Swift development requests, choosing between Swift skills, or combining specialized Swift skills.
---

# Selecting Swift Development Skills

## Objectif principal
Identifier et sélectionner la ou les skills les plus pertinentes pour développer en Swift à partir des skills Swift disponibles dans les sources, en justifiant le choix, l'ordre d'intervention et les données d'entrée nécessaires.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou déterminer quelle skill utiliser pour une tâche de développement Swift / SwiftUI / iOS.
- De router une demande Swift vers la bonne compétence spécialisée (architecture, vues SwiftUI, code et concurrence Swift 6, modèles, réseau, paramètres/schémas, animations SwiftUI, conversion HTML → SwiftUI, qualité/performance/distribution Apple, environnements).
- D'utiliser `/select-swift-skill` ou de demander « quelle skill Swift utiliser pour... / choisis la bonne skill Swift... ».

## Données d'entrée
- **Obligatoire :** La tâche ou le besoin de développement Swift à accomplir (création, refonte, migration, correction ou choix d'architecture).
- **Optionnel (à utiliser directement si fourni) :** Version Swift / iOS cible (ex. Swift 6, iOS 17+/18+), framework UI (`SwiftUI` / `UIKit`), stack (`SwiftData`, `URLSession`, Swift Testing), code existant ou contraintes particulières.

## Instructions de fonctionnement
- **Référentiel des skills Swift disponibles dans les sources :**
  - `choosing-swift-architecture` : choisir, comparer ou combiner des architectures d'application Swift (`MVC`, `MVP`, `MVVM`, `MVVM-C`, `MVI`, `VIPER`, `Clean Swift`, `Redux-like`, `TCA`, `MVU/Elm-like`, `Clean Architecture`, `Hexagonal`, `Onion`, `Layered`, `DDD`, `MV` SwiftUI, `MVVM @Observable`, modularisation `SPM` / `Micro-features` / `Modular Monolith`, `Coordinator/Router`, `Repository`, `DI`, `Service Locator`).
  - `swiftui-ios-developer` : créer, structurer, refactoriser, corriger ou auditer des vues et écrans SwiftUI (`View`, listes, formulaires, sheets, navigation, état `@State`/`@Binding`/`@Observable`, `#Preview`, accessibilité).
  - `writing-swift-6-code` : écrire, refactoriser ou migrer du code Swift 6 idiomatique avec sécurité stricte de la concurrence (`Sendable`, `actor`, `@MainActor`, `sending`, `TaskGroup`, `typed throws`).
  - `building-swift6-ios-models` : concevoir, faire évoluer ou corriger la couche modèle iOS (entités, types valeur `Sendable`, `DTO` `Codable`, persistance `SwiftData` `@Model`, invariants/validation, mappers).
  - `building-swift6-network-layer` : concevoir, implémenter ou corriger la couche réseau API en Swift 6 (`URLRequest`, `URLSession` `async/await`, codes HTTP, erreurs typées, authentification/pagination, protocoles injectables).
  - `managing-local-cache-database` : mettre en place une base locale persistante servant de cache (`SwiftData` / `Core Data`, affichage du cache puis rafraîchissement réseau, migrations, purge), commune à iOS, Android et web.
  - `managing-swift-app-settings-and-schemas` : gérer les paramètres d'application (`UserDefaults`, `@AppStorage`, feature flags), la configuration d'environnement/build (`xcconfig`, JSON/plist, validation, secrets via `Keychain`) et les schémas/migrations.
  - `building-swiftui-animations` : développer des animations SwiftUI conformes aux guidelines mobiles (`withAnimation`, `.animation(_:value:)`, `.transition()`, `matchedGeometryEffect`, `KeyframeAnimator`, `PhaseAnimator`, `ButtonStyle`, `accessibilityReduceMotion`).
  - `converting-html-design-to-swiftui` : convertir un design/fichier HTML (et son CSS/styles si fourni) en vue SwiftUI (`VStack`/`HStack`/`ZStack`, `SF Symbols`, `#Preview`, accessibilité iOS).
  - `ensuring-swift-quality-performance-and-apple-ecosystem` : tests `SwiftTesting`/`XCTest`, diagnostic de défauts et de performance (*Instruments*), *Human Interface Guidelines* et accessibilité (*VoiceOver*, *Dynamic Type*, *Reduce Motion*), workflow Xcode, signature et distribution *TestFlight* / *App Store*.
  - `delivering-ios-apps-to-testflight-and-app-store` : signature, CI/CD (Xcode Cloud, Fastlane), TestFlight, soumission App Store, déploiement progressif.
  - `using-mapkit-in-swift` : cartes SwiftUI, annotations, recherche de lieux, itinéraires et permission de localisation avec MapKit/CoreLocation (skill `developer-swift-lib-mapkit`).
  - `using-swiftdata-in-swift` : Persistance locale SwiftData en Swift 6 : `@Model`, `ModelContainer`, `@Query`, `#Predicate`, `ModelActor`, migrations, CloudKit. (skill `developer-swift-lib-swiftdata`).
  - `using-corelocation-in-swift` : CoreLocation en Swift 6 : autorisations, `CLLocationUpdate.liveUpdates`, surveillance de régions, précision réduite. (skill `developer-swift-lib-corelocation`).
  - `using-storekit-in-swift` : StoreKit 2 en Swift 6 : produits, achats, `Transaction.updates`, abonnements, restauration, vues StoreKit SwiftUI. (skill `developer-swift-lib-storekit`).
  - `using-usernotifications-in-swift` : UserNotifications en Swift 6 : autorisation, notifications locales, présentation au premier plan, catégories, push. (skill `developer-swift-lib-usernotifications`).
  - `using-authenticationservices-in-swift` : AuthenticationServices en Swift 6 : Sign in with Apple, passkeys, sessions web d'authentification. (skill `developer-swift-lib-authenticationservices`).
  - `using-localauthentication-in-swift` : LocalAuthentication en Swift 6 : `LAContext`, Face ID/Touch ID, gestion de `LAError`. (skill `developer-swift-lib-localauthentication`).
  - `using-cryptokit-in-swift` : CryptoKit en Swift 6 : hachage, HMAC, chiffrement AES-GCM/ChaChaPoly, signatures, Secure Enclave. (skill `developer-swift-lib-cryptokit`).
  - `using-backgroundtasks-in-swift` : BackgroundTasks en Swift 6 : `BGTaskScheduler`, rafraîchissement et traitement en arrière-plan, expiration. (skill `developer-swift-lib-backgroundtasks`).
  - `using-widgetkit-in-swift` : WidgetKit (et ActivityKit) en Swift 6 : widgets, timelines, budget de rechargement, Live Activities. (skill `developer-swift-lib-widgetkit`).
  - `using-swift-charts-in-swift` : Swift Charts en Swift 6 : `Chart`, marques, axes, sélection, défilement, accessibilité. (skill `developer-swift-lib-charts`).
  - `using-photosui-in-swift` : PhotosUI en Swift 6 : `PhotosPicker`, filtres, chargement via `Transferable`. (skill `developer-swift-lib-photosui`).
  - `using-appintents-in-swift` : App Intents en Swift 6 : intents, entités, raccourcis, Siri/Spotlight, intents de configuration de widget. (skill `developer-swift-lib-appintents`).
  - `using-avfoundation-in-swift` : AVFoundation en Swift 6 : capture caméra/micro, `AVCaptureSession`, permissions, `AVAudioSession`, lecture et export. (skill `developer-swift-lib-avfoundation`).
  - `using-activitykit-in-swift` : ActivityKit en Swift 6 : cycle de vie des Live Activities, `ActivityContent`, jetons et notifications push ActivityKit. (skill `developer-swift-lib-activitykit`).
  - `using-keychain-in-swift` : Keychain (Security) en Swift 6 : `SecItem*`, accessibilité `ThisDeviceOnly`, groupes d'accès, wrapper `Sendable`. (skill `developer-swift-lib-keychain`).
  - `using-cloudkit-in-swift` : CloudKit en Swift 6 : conteneurs, `CKRecord`, `CKSyncEngine`, abonnements, partage, `CKError`. (skill `developer-swift-lib-cloudkit`).
  - `using-network-in-swift` : Network en Swift 6 : `NWPathMonitor`, état hors ligne, réseau payant/limité, `NWConnection`, `NetworkConnection` (iOS 26). (skill `developer-swift-lib-network`).
  - `using-webkit-in-swift` : WebKit en Swift 6 : `WebView`/`WebPage` SwiftUI (iOS 26), `WKWebView`, navigation, pont JavaScript, sécurité. (skill `developer-swift-lib-webkit`).
  - `using-healthkit-in-swift` : HealthKit en Swift 6 : autorisations, requêtes `async`, écriture, livraison en arrière-plan, confidentialité. (skill `developer-swift-lib-healthkit`).
  - `using-passkit-in-swift` : PassKit en Swift 6 : Apple Pay (`PKPaymentRequest`, `PayWithApplePayButton`), jeton envoyé au serveur, ajout au Wallet. (skill `developer-swift-lib-passkit`).
  - `using-corebluetooth-in-swift` : Core Bluetooth en Swift 6 : central/périphérique, scan, connexion, restauration d'état, permissions. (skill `developer-swift-lib-corebluetooth`).
  - `using-coremotion-in-swift` : Core Motion en Swift 6 : `CMMotionManager`, `CMPedometer`, activité, flux `AsyncStream`. (skill `developer-swift-lib-coremotion`).
  - `using-corehaptics-in-swift` : Core Haptics en Swift 6 : `CHHapticEngine`, motifs, capacités, `sensoryFeedback` SwiftUI. (skill `developer-swift-lib-corehaptics`).
  - `using-tipkit-in-swift` : TipKit en Swift 6 : `Tip`, `Tips.configure`, `TipView`/`popoverTip`, règles, tests. (skill `developer-swift-lib-tipkit`).
  - `using-eventkit-in-swift` : EventKit en Swift 6 : accès complet ou écriture seule (iOS 17), événements, rappels, UI système. (skill `developer-swift-lib-eventkit`).
  - `using-contacts-in-swift` : Contacts en Swift 6 : `CNContactStore`, accès limité iOS 18, `keysToFetch`, sélecteur sans permission. (skill `developer-swift-lib-contacts`).
  - `using-pdfkit-in-swift` : PDFKit en Swift 6 : `PDFView` dans SwiftUI, `PDFDocument`, recherche, annotations, déverrouillage. (skill `developer-swift-lib-pdfkit`).
  - `using-avkit-in-swift` : AVKit en Swift 6 : `VideoPlayer`, `AVPlayerViewController`, Picture in Picture, AirPlay. (skill `developer-swift-lib-avkit`).
  - `using-safariservices-in-swift` : SafariServices en Swift 6 : `SFSafariViewController` dans SwiftUI, pré-chargement, alternatives. (skill `developer-swift-lib-safariservices`).
  - `using-coreml-in-swift` : Core ML en Swift 6 : chargement `async`, `MLModelConfiguration`, prédictions, intégration Vision. (skill `developer-swift-lib-coreml`).
  - `using-vision-in-swift` : Vision en Swift 6 : `RecognizeTextRequest`/`VNRecognizeTextRequest`, codes-barres, documents, Core ML. (skill `developer-swift-lib-vision`).
  - `using-naturallanguage-in-swift` : Natural Language en Swift 6 : `NLLanguageRecognizer`, `NLTokenizer`, `NLTagger`, embeddings. (skill `developer-swift-lib-naturallanguage`).
  - `using-speech-in-swift` : Speech en Swift 6 : `SFSpeechRecognizer`, `SpeechAnalyzer`/`SpeechTranscriber` (iOS 26), permissions. (skill `developer-swift-lib-speech`).
  - `using-foundationmodels-in-swift` : Foundation Models en Swift 6 : `SystemLanguageModel`, `LanguageModelSession`, `@Generable`, outils, disponibilité. (skill `developer-swift-lib-foundationmodels`).
  - `using-weatherkit-in-swift` : WeatherKit en Swift 6 : `WeatherService`, requêtes typées, attribution obligatoire, entitlement. (skill `developer-swift-lib-weatherkit`).
  - `using-arkit-realitykit-in-swift` : ARKit et RealityKit en Swift 6 : `RealityView` (iOS 18), `ARView`, entités ; SceneKit déprécié iOS 26. (skill `developer-swift-lib-arkit-realitykit`).
  - `using-spritekit-in-swift` : SpriteKit en Swift 6 : `SpriteView`, `SKScene`, actions, physique. (skill `developer-swift-lib-spritekit`).
  - `using-coreimage-in-swift` : Core Image en Swift 6 : `CIImage`, `CIContext` partagé, filtres intégrés, rendu. (skill `developer-swift-lib-coreimage`).
  - `using-devicecheck-in-swift` : DeviceCheck en Swift 6 : App Attest (clé, attestation, assertion), `DCDevice`, vérification côté serveur. (skill `developer-swift-lib-devicecheck`).
  - `using-messageui-in-swift` : MessageUI en Swift 6 : `MFMailComposeViewController`, `MFMessageComposeViewController`, repli `ShareLink`. (skill `developer-swift-lib-messageui`).
  - `using-translation-in-swift` : Translation en Swift 6 : `translationPresentation`, `translationTask`, `LanguageAvailability`. (skill `developer-swift-lib-translation`).
  - `using-multipeerconnectivity-in-swift` : Multipeer Connectivity en Swift 6 : `MCSession`, annonce/découverte, chiffrement, permission réseau local. (skill `developer-swift-lib-multipeerconnectivity`).
  - `using-coredata-in-swift` : Core Data en Swift 6 : `NSPersistentContainer`, contextes, `NSManagedObjectID`, migrations ; SwiftData pour le neuf. (skill `developer-swift-lib-coredata`).
  - `developer-swift-lib-*` (une skill par framework natif Apple, ex. `developer-swift-lib-mapkit`) : utiliser un framework natif précis (API, disponibilité, permissions, Swift 6). Lister `.claude/skills/developer-swift-lib-*` pour connaître les bibliothèques couvertes ; si le framework n'est pas couvert, recommander l'agent de type responsable (table de routage ci-dessous ; skill `building-swift-library-skills`) pour créer la skill avant l'implémentation. Table de routage lib → agent :
    - `developer-swift-libs-security` : authenticationservices, localauthentication, cryptokit, keychain, devicecheck (préfixe `developer-swift-lib-`).
    - `developer-swift-libs-data` : coredata, swiftdata, cloudkit, backgroundtasks (préfixe `developer-swift-lib-`).
    - `developer-swift-libs-media` : avfoundation, avkit, photosui, pdfkit, coreimage, spritekit, charts (préfixe `developer-swift-lib-`).
    - `developer-swift-libs-intelligence` : coreml, vision, naturallanguage, speech, translation, foundationmodels (préfixe `developer-swift-lib-`).
    - `developer-swift-libs-device` : corelocation, mapkit, coremotion, corehaptics, corebluetooth, multipeerconnectivity, network, weatherkit, arkit-realitykit (préfixe `developer-swift-lib-`).
    - `developer-swift-libs-system` : widgetkit, activitykit, appintents, usernotifications, tipkit, contacts, eventkit, messageui, safariservices, webkit (préfixe `developer-swift-lib-`).
    - `developer-swift-libs-commerce-health` : storekit, passkit, healthkit (préfixe `developer-swift-lib-`).
    - Framework ne relevant d'aucun type : le signaler au manager.
  - **macOS :** pour toute particularité Mac (fenêtres, menus, AppKit, sandbox, notarisation), recommander l'agent `developer-macos` et la skill `selecting-macos-development-skills` (`developer-macos-manager`).
  - `managing-mobile-and-server-environments` : organiser les environnements local/dev/staging/production côté application iOS (schémas, configurations, configuration typée, secrets) et côté serveur.
- **Règles de sélection et de combinaison :**
  - Sélectionner une skill principale unique dès que la demande correspond clairement à un domaine précis.
  - Si la demande couvre plusieurs axes (ex. modèle `Sendable` + appel API `URLSession`, ou vue SwiftUI + animations), désigner la skill principale et lister les skills complémentaires utiles dans l'ordre d'intervention (architecture → modèles → réseau → UI → animations → tests).
  - Pour une fonctionnalité reposant sur un framework natif, combiner la skill `developer-swift-lib-<nom>` avec les skills d'architecture, UI, réseau ou tests utiles.
  - Chevauchements entre bibliothèques : `developer-swift-lib-corelocation` ↔ `developer-swift-lib-mapkit` (carte et position), `developer-swift-lib-usernotifications` → `developer-swift-lib-backgroundtasks` (notification déclenchée en arrière-plan), `developer-swift-lib-widgetkit` ↔ `developer-swift-lib-appintents` (widgets configurables et intents); `developer-swift-lib-widgetkit` ↔ `developer-swift-lib-activitykit` (interface et pilotage des Live Activities), `developer-swift-lib-avfoundation` ↔ `developer-swift-lib-avkit` (capture/lecture et lecteur à contrôles système), `developer-swift-lib-vision` ↔ `developer-swift-lib-coreml` (analyse d'images et modèles), `developer-swift-lib-safariservices` ↔ `developer-swift-lib-webkit` (page externe ou contenu intégré), `developer-swift-lib-swiftdata` ↔ `developer-swift-lib-coredata` ↔ `developer-swift-lib-cloudkit` (persistance et synchronisation), `developer-swift-lib-keychain` ↔ `developer-swift-lib-cryptokit` (secrets et clés), `developer-swift-lib-devicecheck` (intégrité de l'app, vérification serveur).
  - Ne jamais inventer de skill absente des sources.

## Déroulé
1. **Analyser l'intention et la stack :** Repérer l'objectif (architecture, UI/SwiftUI, conversion HTML, modèle, réseau, paramètres/schémas, animation, concurrence/code Swift 6, qualité/distribution ou environnements) et les indices techniques (Swift 6, `Sendable`, `URLSession`, `SwiftData`, `@AppStorage`, HTML, `#Preview`, `Reduce Motion`, `XCTest`, `TestFlight`, etc.).
2. **Faire correspondre le catalogue :** Associer la demande aux skills pertinentes parmi celles listées dans les sources.
3. **Déterminer l'ordre d'utilisation :** Identifier la skill prioritaire et, si besoin, les skills complémentaires.
4. **Vérifier les entrées manquantes :** Signaler brièvement les informations obligatoires ou optionnelles utiles pour lancer la skill retenue.
5. **Conclure brièvement :** Livrer une recommandation directe et actionnable, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Skill(s) Swift sélectionnée(s)** : nom exact de la skill principale (et éventuelles skills complémentaires) avec justification concise.
2. **Ordre & périmètre d'intervention** : ce que chaque skill couvre pour la demande (3 à 5 puces maximum).
3. **Informations à fournir** : uniquement si des éléments d'entrée sont manquants ou à préciser pour démarrer.

## Règles de qualité
- Employer les noms exacts des skills présentes dans les sources (`choosing-swift-architecture`, `swiftui-ios-developer`, `writing-swift-6-code`, `building-swift6-ios-models`, `building-swift6-network-layer`, `managing-swift-app-settings-and-schemas`, `building-swiftui-animations`, `converting-html-design-to-swiftui`, `ensuring-swift-quality-performance-and-apple-ecosystem`, `delivering-ios-apps-to-testflight-and-app-store`, `managing-mobile-and-server-environments`, `using-mapkit-in-swift`, ainsi que le champ `name` de chaque skill `developer-swift-lib-*` listée ci-dessus).
- Rester concis, objectif et directement exploitable.
- Ne jamais inventer de compétences ou d'outils non présents dans les sources.

## Gestion des exceptions
- **Demande ambiguë ou transversale :** Choisir la skill la plus directement liée au cœur de la demande, mentionner l'alternative ou la skill complémentaire la plus probable, et indiquer comment affiner.
- **Demande hors du périmètre des skills Swift des sources :** Indiquer clairement qu'aucune skill Swift des sources ne couvre ce besoin exact et proposer la skill la plus proche si pertinente (par exemple `choosing-swift-architecture` pour la structure globale).
- **Entrées incomplètes :** Ne pas bloquer la sélection ; indiquer quelle skill utiliser et quelles informations préciser dans **Informations à fournir**.

## Exemples pratiques
- `/select-swift-skill Je veux créer un client URLSession en Swift 6 avec modèles Sendable et gestion des erreurs HTTP.`
- `Quelle skill utiliser pour transformer une maquette HTML en écran SwiftUI avec animation au clic sur un bouton ?`
- `J'ai des erreurs de data race et Sendable dans un service concurrent en Swift 6, quelle skill activer ?`
