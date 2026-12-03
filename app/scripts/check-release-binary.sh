#!/bin/bash
# Controle d'un build Release : echoue si le mode demo, de fausses cles, un helper factice (MockProjectHelper, DemoProjectHelper), des
# entitlements autres que ceux attendus, ou un helper mal configure y figurent.
#
# Usage : scripts/check-release-binary.sh [--distribution] [chemin/Luina Harness.app]
#   Sans chemin : compile Luina Harness en Release dans un dossier temporaire puis controle le resultat. Ce build est signe avec
#                l'equipe de Config/Local.xcconfig s'il existe (en session SSH : trousseau dedie, scripts/signing-keychain.sh) ; les
#                controles eux-memes ne signent rien et ne deverrouillent rien.
#   --distribution : controles supplementaires de livraison (Developer ID, horodatage, notarisation) ; NON executes par le lot 4a-3
#                    (aucun certificat Developer ID, aucune soumission).
#
# Objets signes controles (architecture §10.3, F-20, F-09, F-28) :
#   - Luina Harness.app : EXACTEMENT app-sandbox, network.client, files.user-selected.read-only ; aucun code de helper ; aucun
#     catalogue de composants (types `HubComponentCatalog*`, reserves a DEBUG) ;
#   - Contents/XPCServices/*.xpc : AUCUN entitlement (en particulier pas app-sandbox), Hardened Runtime, Info.plist avec
#     XPCService.ServiceType = Application et AUCUN JoinExistingSession (F-35, decision §10.1.1 revisee), identifiant attendu ;
#     ni code ni ressources de la charte graphique (HubDesign) ;
#   - equipe : HubTeamIdentifier (Info.plist) = TeamIdentifier de la signature, sur l'app et sur le service ;
#   - exigences de signature XPC : `csreq -t` (syntaxe : une exigence mal formee provoque un abort au runtime) ET le binaire reel les
#     satisfait ; aucun `cdhash`, aucun appel de NSXPCListener.setConnectionCodeSigningRequirement (plante, spike S6).
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=signing-keychain.sh
. scripts/signing-keychain.sh
DONE=0
on_exit() {
  local rc=$?
  hubsk_cleanup || rc=1
  # /bin/bash 3.2 : une variable non definie (`set -u`) arrive ici avec $? = 0. Sans fin normale, jamais de code de succes.
  if [ "$DONE" != 1 ] && [ "$rc" -eq 0 ]; then rc=1; fi
  exit "$rc"
}
trap on_exit EXIT
hubsk_traps

DISTRIBUTION=0
APP=""
for arg in "$@"; do
  case "$arg" in
    --distribution) DISTRIBUTION=1 ;;
    *) APP="$arg" ;;
  esac
done

if [ -z "$APP" ]; then
  DD="$(mktemp -d)"
  hubsk_xcodebuild -scheme Hub -configuration Release -destination 'platform=macOS' -derivedDataPath "$DD" build > "$DD/build.log" 2>&1 \
    || { tail -20 "$DD/build.log"; echo "ECHEC : build Release"; exit 1; }
  grep '^Signature : ' "$DD/build.log" || true
  APP="$DD/Build/Products/Release/Luina Harness.app"
fi
BIN="$APP/Contents/MacOS/Luina Harness"
HELPER_ID="com.bricecourault.luinaharness.helper"
APP_ID="com.bricecourault.luinaharness"
fail=0
ko() { echo "ECHEC : $*"; fail=1; }

# Sortie des outils capturee avant grep (`grep -q` + pipefail donnerait de faux negatifs par SIGPIPE).
entitlement_keys() {   # $1 = chemin signe ; une cle par ligne, triee
  local json
  json="$(codesign -d --entitlements :- "$1" 2>/dev/null | plutil -convert json -o - - 2>/dev/null || true)"
  grep -oE '"[A-Za-z0-9._-]+":' <<<"$json" | tr -d '":' | sort || true
}
plist_value() {        # $1 = plist, $2 = chemin de cle (ex. XPCService.JoinExistingSession) ; vide si absent
  plutil -extract "$2" raw -o - "$1" 2>/dev/null || true
}
# Binaires de l'APP : MacOS/ et Frameworks/ de l'app, SANS les services embarques (le helper a ses propres controles, §4).
all_strings() {        # $1 = dossier
  find "$1" -type f \( -path "*/MacOS/*" -o -path "*/Frameworks/*" \) -not -path "*/XPCServices/*" -exec strings -a {} + 2>/dev/null || true
}
all_symbols() {
  find "$1" -type f \( -path "*/MacOS/*" -o -path "*/Frameworks/*" \) -not -path "*/XPCServices/*" -exec nm -a {} + 2>/dev/null || true
}

APP_STRINGS="$(all_strings "$APP/Contents")"
APP_SYMBOLS="$(all_symbols "$APP/Contents")"

# 1. Aucune trace du mode demo ni de fausses cles dans le binaire de l'app.
for pattern in 'HubDemo' 'sk-demo' 'sk-ant-demo' 'AIzaDemo' 'demo-claude' 'demo-gemini' 'demo-gpt' 'DemoScenario' 'seedDemo' 'dev\.hub\.demo' \
               'DemoProjectHelper' 'DemoGitHubTransport' 'DemoLaunch' 'seedProjects' 'simulateServiceDown' 'MockProjectHelper' 'ScriptedHelper' 'fake-claude' 'HUB_TEST_'; do
  if grep -qE "$pattern" <<<"$APP_STRINGS"; then ko "« $pattern » present dans le binaire Release"; fi
done
# 1b. Aucun symbole du helper factice ni du mode demo dans la table des symboles.
if grep -qE 'MockProjectHelper|DemoProjectHelper|DemoGitHubTransport' <<<"$APP_SYMBOLS"; then ko "symbole du helper factice / du mode demo present dans le binaire Release (nm)"; fi

# 2. Entitlements de l'APP : EXACTEMENT app-sandbox, network.client et files.user-selected.read-only (spike S2). Toute autre cle echoue.
ENT="$(codesign -d --entitlements - "$APP" 2>&1 || true)"
if echo "$ENT" | grep -q 'get-task-allow'; then ko "get-task-allow present (app)"; fi
if echo "$ENT" | grep -q 'temporary-exception'; then ko "temporary-exception present (app)"; fi
ENT_KEYS="$(entitlement_keys "$APP")"
EXPECTED_KEYS="$(printf '%s\n' com.apple.security.app-sandbox com.apple.security.files.user-selected.read-only com.apple.security.network.client | sort)"
if [ -z "$ENT_KEYS" ]; then
  ko "entitlements de l'app illisibles ou absents"
elif [ "$ENT_KEYS" != "$EXPECTED_KEYS" ]; then
  ko "entitlements de l'app differents des trois attendus (app-sandbox, network.client, files.user-selected.read-only)."
  echo "  presents :"; sed 's/^/    /' <<<"$ENT_KEYS"
  extra="$(comm -23 <(echo "$ENT_KEYS") <(echo "$EXPECTED_KEYS") || true)"
  [ -n "$extra" ] && { echo "  en trop :"; sed 's/^/    /' <<<"$extra"; }
  missing="$(comm -13 <(echo "$ENT_KEYS") <(echo "$EXPECTED_KEYS") || true)"
  [ -n "$missing" ] && { echo "  manquants :"; sed 's/^/    /' <<<"$missing"; }
fi
echo "$ENT" | grep -q 'com.apple.security.app-sandbox' || ko "App Sandbox absent (app)"

# 3. Hardened Runtime actif (app).
INFO="$(codesign -dvv "$APP" 2>&1 || true)"
grep -q 'flags=.*runtime' <<<"$INFO" || ko "drapeau runtime absent (app)"
APP_TEAM="$(sed -n 's/^TeamIdentifier=//p' <<<"$INFO" | head -1)"
[ "$APP_TEAM" = "not set" ] && APP_TEAM=""

# 4. Service(s) XPC embarque(s) : Contents/XPCServices/*.xpc (au moins un ; le helper attendu y figure).
shopt -s nullglob
SERVICES=("$APP"/Contents/XPCServices/*.xpc)
shopt -u nullglob
if [ ${#SERVICES[@]} -eq 0 ]; then
  ko "aucun service XPC dans Contents/XPCServices (HubHelper.xpc attendu)"
fi
FOUND_HELPER=0
for SERVICE in "${SERVICES[@]}"; do
  NAME="$(basename "$SERVICE")"
  SINFO="$(codesign -dvv "$SERVICE" 2>&1 || true)"
  PLIST="$SERVICE/Contents/Info.plist"
  ID="$(plist_value "$PLIST" CFBundleIdentifier)"
  [ "$ID" = "$HELPER_ID" ] && FOUND_HELPER=1
  codesign --verify --strict "$SERVICE" > /dev/null 2>&1 || ko "$NAME : signature invalide (codesign --verify --strict)"
  grep -q 'flags=.*runtime' <<<"$SINFO" || ko "$NAME : drapeau runtime absent"
  # 4a. Non sandboxe PAR CONCEPTION : aucun entitlement du tout, en particulier pas app-sandbox ni get-task-allow.
  SKEYS="$(entitlement_keys "$SERVICE")"
  if [ -n "$SKEYS" ]; then
    ko "$NAME : le helper ne doit porter AUCUN entitlement (non sandboxe par conception, ARCHITECTURE-PROJETS §10.1). Presents :"
    sed 's/^/    /' <<<"$SKEYS"
  fi
  if grep -q 'com.apple.security.app-sandbox' <<<"$(codesign -d --entitlements - "$SERVICE" 2>&1 || true)"; then ko "$NAME : App Sandbox present (le helper doit etre non sandboxe)"; fi
  # 4b. Info.plist : service d'application, SANS JoinExistingSession (F-35), identifiant attendu.
  [ "$ID" = "$HELPER_ID" ] || ko "$NAME : CFBundleIdentifier = « $ID » au lieu de $HELPER_ID"
  [ "$(plist_value "$PLIST" CFBundlePackageType)" = "XPC!" ] || ko "$NAME : CFBundlePackageType != XPC!"
  [ "$(plist_value "$PLIST" XPCService.ServiceType)" = "Application" ] || ko "$NAME : XPCService.ServiceType != Application"
  # F-35 : JoinExistingSession n'est PLUS demande (git n'a pas besoin du trousseau) ; il ne reviendra que si le spike S4 le prouve.
  [ -z "$(plist_value "$PLIST" XPCService.JoinExistingSession)" ] \
    || ko "$NAME : XPCService.JoinExistingSession present (F-35 : retire tant que le spike S4 n'a pas prouve qu'il est necessaire)"
  # 4c. Equipe : HubTeamIdentifier = TeamIdentifier de la signature (sinon le service refuse toute connexion : echec ferme).
  STEAM="$(sed -n 's/^TeamIdentifier=//p' <<<"$SINFO" | head -1)"
  [ "$STEAM" = "not set" ] && STEAM=""
  PLIST_TEAM="$(plist_value "$PLIST" HubTeamIdentifier)"
  [ "$PLIST_TEAM" = "$STEAM" ] || ko "$NAME : HubTeamIdentifier (« $PLIST_TEAM ») different de TeamIdentifier (« $STEAM »)"
  [ "$STEAM" = "$APP_TEAM" ] || ko "$NAME : equipe (« $STEAM ») differente de celle de l'app (« $APP_TEAM »)"
  # 4d. Contenu du binaire du service : protections de clonage presentes ; rien de l'app, des fournisseurs d'IA, du Trousseau, des mocks.
  SBIN_STRINGS="$(find "$SERVICE/Contents/MacOS" -type f -exec strings -a {} + 2>/dev/null || true)"
  SBIN_SYMBOLS="$(find "$SERVICE/Contents/MacOS" -type f -exec nm -a {} + 2>/dev/null || true)"
  # (les chaines de 15 octets ou moins sont stockees en ligne par Swift et ne figurent pas dans `strings` : on ne controle que les plus longues)
  for needed in 'protocol.allow=never' 'http.followRedirects=false' 'core.hooksPath=/dev/null' 'credential.helper=' '--no-recurse-submodules' 'transfer.fsckObjects=true' 'GIT_TERMINAL_PROMPT' \
                  'transfer.bundleURI=false' 'core.protectHFS=true' 'core.protectNTFS=true' 'http.sslVerify=true'; do
    grep -qF -- "$needed" <<<"$SBIN_STRINGS" || ko "$NAME : « $needed » absent du binaire du service (protection de clonage manquante)"
  done
  for forbidden in 'MockProjectHelper' 'DemoProjectHelper' 'HUB_TEST_' 'HubHelperKitDriver' 'fake-claude' 'SwiftData' 'api\.anthropic\.com' 'generativelanguage' 'file://' 'GitPolicy\.testing' 'HubCore' 'journalForTesting'; do
    grep -qE "$forbidden" <<<"$SBIN_STRINGS" && ko "$NAME : « $forbidden » present dans le binaire du service"
  done
  # F-44 : l'acces de test au journal (`journalForTesting`) n'existe pas dans le binaire livre (ni chaine, ni symbole).
  grep -q 'journalForTesting' <<<"$SBIN_SYMBOLS" && ko "$NAME : symbole journalForTesting present (acces de test au journal : DEBUG seulement, F-44)"
  grep -qE '_SecItem(Add|CopyMatching|Update|Delete)' <<<"$SBIN_SYMBOLS" && ko "$NAME : le helper ne doit pas acceder au Trousseau (SecItem*)"
  grep -q 'setConnectionCodeSigningRequirement' <<<"$SBIN_STRINGS$SBIN_SYMBOLS" && ko "$NAME : NSXPCListener.setConnectionCodeSigningRequirement est appele (plante : spike S6) ; utiliser NSXPCConnection.setCodeSigningRequirement"
  grep -q 'setCodeSigningRequirement' <<<"$SBIN_STRINGS$SBIN_SYMBOLS" || ko "$NAME : aucun appel a NSXPCConnection.setCodeSigningRequirement (le service accepterait n'importe quel appelant)"
  grep -qiE 'cdhash|adhoc|ad hoc' <<<"$(grep -E 'anchor apple generic|leaf\[subject' <<<"$SBIN_STRINGS" || true)" && ko "$NAME : exigence de signature avec cdhash / ad hoc"
  # 4e. La charte graphique (HubDesign : jetons, polices, composants) est reservee a l'app : ni code ni ressources dans le service.
  if grep -q 'HubDesign' <<<"$SBIN_STRINGS$SBIN_SYMBOLS"; then ko "$NAME : « HubDesign » present dans le binaire du service (charte graphique reservee a l'app)"; fi
  if [ -n "$(find "$SERVICE" -name '*HubDesign*' -print)" ]; then ko "$NAME : ressources HubDesign embarquees dans le service (charte graphique reservee a l'app)"; fi
done
[ "$FOUND_HELPER" -eq 1 ] || ko "service $HELPER_ID absent de Contents/XPCServices"

# 5. L'APP ne contient AUCUN code de helper (separation des privileges) et utilise la bonne API de verification.
for forbidden in 'HubHelperKit' 'GitEngine' 'AskpassSession' 'PathPolicy' 'protocol\.allow=never' 'core\.hooksPath=/dev/null' 'http\.followRedirects' 'CloneJournal' 'Reaper'; do
  if grep -qE "$forbidden" <<<"$APP_STRINGS"; then ko "« $forbidden » (code du helper) present dans le binaire de l'app"; fi
done
grep -q 'setConnectionCodeSigningRequirement' <<<"$APP_STRINGS$APP_SYMBOLS" && ko "app : setConnectionCodeSigningRequirement present (plante : spike S6)"
grep -q 'setCodeSigningRequirement' <<<"$APP_STRINGS$APP_SYMBOLS" || ko "app : aucun appel a NSXPCConnection.setCodeSigningRequirement (l'app ne verifierait pas le service)"
# 5b. Le catalogue des composants est un outil de developpement (`#if DEBUG`) : ses types et fichiers sont nommes `HubComponentCatalog*`
#     et ne doivent jamais figurer dans l'app livree (ni chaine, ni symbole, ni ressource).
if grep -q 'HubComponentCatalog' <<<"$APP_STRINGS$APP_SYMBOLS" || [ -n "$(find "$APP" -name '*HubComponentCatalog*' -print)" ]; then
  ko "app : catalogue des composants (HubComponentCatalog, DEBUG seulement) present dans la build Release"
fi

# 6. Exigences de signature XPC (F-09) : syntaxe (`csreq -t`) ET satisfaites par les binaires reels. L'equipe vient de la configuration de
#    build (HubTeamIdentifier), jamais d'une constante. Une build sans equipe (ad hoc) n'a pas d'exigence : le service refuse alors toute
#    connexion (echec ferme) ; le controle est signale mais n'echoue pas hors `--distribution`.
APP_PLIST="$APP/Contents/Info.plist"
TEAM="$(plist_value "$APP_PLIST" HubTeamIdentifier)"
if [ -z "$TEAM" ]; then
  if [ "$DISTRIBUTION" -eq 1 ]; then ko "HubTeamIdentifier vide : une livraison exige une equipe"; else echo "NOTE : build sans equipe (ad hoc) : exigence XPC non evaluable ; le service refusera toute connexion (echec ferme)."; fi
else
  [ "$TEAM" = "$APP_TEAM" ] || ko "app : HubTeamIdentifier (« $TEAM ») different de TeamIdentifier (« $APP_TEAM »)"
  [[ "$TEAM" =~ ^[A-Z0-9]{10}$ ]] || ko "HubTeamIdentifier mal forme (« $TEAM »)"
  check_requirement() {   # $1 = identifiant, $2 = chemin signe qui doit la satisfaire
    local req="identifier \"$1\" and anchor apple generic and certificate leaf[subject.OU] = \"$TEAM\""
    csreq -r="$req" -t > /dev/null 2>&1 || { ko "exigence mal formee (csreq -t) : $req"; return; }
    if grep -qiE 'cdhash|adhoc' <<<"$req"; then ko "exigence avec cdhash / ad hoc : $req"; fi
    codesign --verify -R="$req" "$2" > /dev/null 2>&1 || ko "« $2 » ne satisfait pas l'exigence : $req"
  }
  check_requirement "$APP_ID" "$APP"                       # exigence que le SERVICE pose sur l'app
  for SERVICE in "${SERVICES[@]}"; do
    [ "$(plist_value "$SERVICE/Contents/Info.plist" CFBundleIdentifier)" = "$HELPER_ID" ] && check_requirement "$HELPER_ID" "$SERVICE"   # exigence que l'APP pose sur le service
  done
fi

# 7. Livraison (--distribution) : chaine Developer ID, horodatage, notarisation. Non execute au lot 4a-3.
if [ "$DISTRIBUTION" -eq 1 ]; then
  for OBJ in "$APP" "${SERVICES[@]}"; do
    D="$(codesign -dvv "$OBJ" 2>&1 || true)"
    grep -q 'Authority=Developer ID Application' <<<"$D" || ko "$(basename "$OBJ") : pas signe Developer ID Application"
    grep -q '^Timestamp=' <<<"$D" || ko "$(basename "$OBJ") : pas d'horodatage securise"
  done
  spctl --assess --type execute "$APP" > /dev/null 2>&1 || ko "spctl --assess refuse l'app"
  xcrun stapler validate "$APP" > /dev/null 2>&1 || ko "stapler validate echoue (non notarise ou ticket non agrafe)"
  SU_KEY="$(plist_value "$APP_PLIST" SUPublicEDKey)"; [ -n "$SU_KEY" ] || ko "SUPublicEDKey vide"
  case "$(plist_value "$APP_PLIST" SUFeedURL)" in https://*) ;; *) ko "SUFeedURL absent ou non https" ;; esac
fi

[ "$fail" -eq 0 ] && echo "OK : $APP (pas de mode demo, pas de helper factice ; app = les trois entitlements attendus, sans catalogue de composants ; ${#SERVICES[@]} service(s) XPC sans entitlement, non sandbox, sans JoinExistingSession, sans HubDesign, exigences de signature valides)"
DONE=1
exit "$fail"
