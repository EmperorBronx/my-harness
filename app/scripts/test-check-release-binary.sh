#!/bin/bash
# Contre-epreuves de `check-release-binary.sh` : le script doit REUSSIR sur le build sain et ECHOUER (avec le bon message) sur chaque
# cas simule. Usage : scripts/test-check-release-binary.sh "chemin/Luina Harness.app" (build Release signe avec equipe).
# Les cas re-signent l'app : en session SSH (ou si le trousseau dedie existe), avec la SEULE identite du trousseau dedie, deverrouille
# pour la duree de ce script puis reverrouille (scripts/signing-keychain.sh).
set -uo pipefail
cd "$(dirname "$0")/.."
SRC="${1:?usage : test-check-release-binary.sh <Luina Harness.app Release signe>}"
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/hub-check-tests.XXXXXX")"
# shellcheck source=signing-keychain.sh
. scripts/signing-keychain.sh
DONE=0
on_exit() {
  local rc=$?
  hubsk_cleanup || rc=1
  rm -rf "$SCRATCH"
  # /bin/bash 3.2 : une variable non definie (`set -u`) arrive ici avec $? = 0. Sans fin normale, jamais de code de succes.
  if [ "$DONE" != 1 ] && [ "$rc" -eq 0 ]; then rc=1; fi
  exit "$rc"
}
trap on_exit EXIT
hubsk_traps
hubsk_paths || exit 2
SIGNING="$(hubsk_mode)"
if [ "$SIGNING" = "dedicated" ]; then
  hubsk_begin || exit 2
  hubsk_trial_sign || exit 2
  IDENTITY="$HUBSK_IDENTITY"
else
  IDENTITY="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -1)"
fi
[ -n "$IDENTITY" ] || { echo "aucune identite Apple Development"; exit 2; }
# `codesign` avec l'identite $1 : limite au trousseau dedie quand c'est lui qui signe ; "-" = ad hoc.
sign_with() {
  local identity="$1"; shift
  if [ "$SIGNING" = "dedicated" ] && [ "$identity" != "-" ]; then
    codesign -f -s "$identity" --keychain "$HUBSK_KEYCHAIN" "$@"
  else
    codesign -f -s "$identity" "$@"
  fi
}
APP_ENT="$SCRATCH/app.ent"
cat > "$APP_ENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>com.apple.security.app-sandbox</key><true/><key>com.apple.security.files.user-selected.read-only</key><true/><key>com.apple.security.network.client</key><true/></dict></plist>
PLIST
EMPTY_ENT="$SCRATCH/empty.ent"
echo '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict/></plist>' > "$EMPTY_ENT"

total=0; good=0
H="Contents/XPCServices/HubHelper.xpc"
sign_helper() { sign_with "${2:-$IDENTITY}" ${3:--o runtime} --entitlements "${1:-$EMPTY_ENT}" "$WORK/$H" > /dev/null 2>&1; }
sign_app()    { sign_with "${2:-$IDENTITY}" -o runtime --entitlements "${1:-$APP_ENT}" "$WORK" > /dev/null 2>&1; }

# expect <nom> <motif attendu dans la sortie ; vide = succes attendu> <fonction de mutation>
expect() {
  local name="$1" pattern="$2" mutate="$3"
  WORK="$SCRATCH/case.app"; rm -rf "$WORK"; ditto "$SRC" "$WORK"
  "$mutate"
  local out code
  out="$(scripts/check-release-binary.sh "$WORK" 2>&1)"; code=$?
  total=$((total+1))
  if [ -z "$pattern" ]; then
    [ $code -eq 0 ] && { good=$((good+1)); echo "  OK   : $name -> reussit"; } || { echo "  ECHEC: $name devait reussir : $out" | head -5; }
  else
    if [ $code -ne 0 ] && grep -qF -- "$pattern" <<<"$out"; then good=$((good+1)); echo "  OK   : $name -> echoue (« $pattern »)"
    else echo "  ECHEC: $name : code=$code, motif « $pattern » absent. Sortie :"; head -6 <<<"$out" | sed 's/^/        /'; fi
  fi
}

m_none() { :; }
m_app_extra_ent() { sed -i '' 's|</dict></plist>|<key>com.apple.security.files.all</key><true/></dict></plist>|' "$APP_ENT"; sign_app "$APP_ENT"; sed -i '' 's|<key>com.apple.security.files.all</key><true/>||' "$APP_ENT"; }
m_app_no_sandbox() { sed 's|<key>com.apple.security.app-sandbox</key><true/>||' "$APP_ENT" > "$SCRATCH/ns.ent"; sign_app "$SCRATCH/ns.ent"; }
m_app_get_task_allow() { sed 's|</dict></plist>|<key>com.apple.security.get-task-allow</key><true/></dict></plist>|' "$APP_ENT" > "$SCRATCH/gta.ent"; sign_app "$SCRATCH/gta.ent"; }
m_helper_sandboxed() { sed 's|<dict/>|<dict><key>com.apple.security.app-sandbox</key><true/></dict>|' "$EMPTY_ENT" > "$SCRATCH/hs.ent"; sign_helper "$SCRATCH/hs.ent"; sign_app; }
m_helper_entitlement() { sed 's|<dict/>|<dict><key>com.apple.security.cs.allow-jit</key><true/></dict>|' "$EMPTY_ENT" > "$SCRATCH/hj.ent"; sign_helper "$SCRATCH/hj.ent"; sign_app; }
m_helper_with_join() { plutil -insert XPCService.JoinExistingSession -bool true "$WORK/$H/Contents/Info.plist"; sign_helper; sign_app; }
m_helper_bad_service_type() { plutil -replace XPCService.ServiceType -string Session "$WORK/$H/Contents/Info.plist"; sign_helper; sign_app; }
m_helper_wrong_team_plist() { plutil -replace HubTeamIdentifier -string ZZZZZZZZZZ "$WORK/$H/Contents/Info.plist"; sign_helper; sign_app; }
m_app_wrong_team_plist() { plutil -replace HubTeamIdentifier -string ZZZZZZZZZZ "$WORK/Contents/Info.plist"; sign_app; }
m_helper_no_runtime() { sign_helper "$EMPTY_ENT" "$IDENTITY" "--options=0"; sign_app; }
m_helper_adhoc() { sign_helper "$EMPTY_ENT" "-" "-o runtime"; sign_app; }
m_no_helper() { rm -rf "$WORK/$H"; sign_app; }
m_helper_wrong_id() { plutil -replace CFBundleIdentifier -string com.evil.helper "$WORK/$H/Contents/Info.plist"; sign_helper; sign_app; }
m_mock_in_app() { echo "MockProjectHelper" > "$WORK/Contents/MacOS/extra.txt"; sign_app; }
m_demo_in_app() { echo "DemoProjectHelper" > "$WORK/Contents/MacOS/extra.txt"; sign_app; }
m_helper_code_in_app() { echo "GitEngine AskpassSession" > "$WORK/Contents/MacOS/extra.txt"; sign_app; }
m_mock_in_helper() { echo "MockProjectHelper" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_testhook_in_helper() { echo "HUB_TEST_SOURCE" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_listener_api_in_helper() { echo "setConnectionCodeSigningRequirement" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_file_protocol_in_helper() { echo "file:///tmp/x" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_journal_hook_in_helper() { echo "journalForTesting" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_swiftdata_in_helper() { echo "SwiftData" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_empty_team() { plutil -replace HubTeamIdentifier -string "ABC" "$WORK/Contents/Info.plist"; sign_app; }
m_design_code_in_helper() { echo "HubDesign" > "$WORK/$H/Contents/MacOS/extra.txt"; sign_helper; sign_app; }
m_design_bundle_in_helper() { mkdir -p "$WORK/$H/Contents/Resources/HubDesign_HubDesign.bundle"; echo x > "$WORK/$H/Contents/Resources/HubDesign_HubDesign.bundle/x"; sign_helper; sign_app; }
m_catalog_in_app() { echo "HubComponentCatalogView" > "$WORK/Contents/MacOS/extra.txt"; sign_app; }

echo "== Contre-epreuves de check-release-binary.sh sur $(basename "$SRC")"
expect "build sain" "" m_none
expect "app : entitlement en trop (files.all)" "entitlements de l'app differents" m_app_extra_ent
expect "app : sandbox absent" "entitlements de l'app differents" m_app_no_sandbox
expect "app : get-task-allow" "get-task-allow present (app)" m_app_get_task_allow
expect "helper : sandboxe" "le helper doit etre non sandboxe" m_helper_sandboxed
expect "helper : entitlement quelconque" "AUCUN entitlement" m_helper_entitlement
expect "helper : JoinExistingSession present (F-35)" "JoinExistingSession present" m_helper_with_join
expect "helper : ServiceType != Application" "ServiceType != Application" m_helper_bad_service_type
expect "helper : HubTeamIdentifier != signature" "HubTeamIdentifier (« ZZZZZZZZZZ ») different de TeamIdentifier" m_helper_wrong_team_plist
expect "app : HubTeamIdentifier != signature" "app : HubTeamIdentifier" m_app_wrong_team_plist
expect "app : HubTeamIdentifier mal forme" "HubTeamIdentifier" m_empty_team
expect "helper : sans Hardened Runtime" "drapeau runtime absent" m_helper_no_runtime
expect "helper : signature ad hoc (equipe differente)" "equipe" m_helper_adhoc
expect "helper : absent du bundle" "aucun service XPC" m_no_helper
expect "helper : mauvais identifiant" "CFBundleIdentifier" m_helper_wrong_id
expect "app : MockProjectHelper" "MockProjectHelper" m_mock_in_app
expect "app : DemoProjectHelper" "DemoProjectHelper" m_demo_in_app
expect "app : code du helper (GitEngine)" "code du helper" m_helper_code_in_app
expect "helper : MockProjectHelper" "MockProjectHelper" m_mock_in_helper
expect "helper : crochet de test HUB_TEST_" "HUB_TEST_" m_testhook_in_helper
expect "helper : setConnectionCodeSigningRequirement (plante, S6)" "setConnectionCodeSigningRequirement" m_listener_api_in_helper
expect "helper : file://" "file://" m_file_protocol_in_helper
expect "helper : SwiftData" "SwiftData" m_swiftdata_in_helper
expect "helper : journalForTesting (F-44)" "journalForTesting" m_journal_hook_in_helper
expect "helper : code HubDesign" "« HubDesign » present dans le binaire du service" m_design_code_in_helper
expect "helper : ressources HubDesign" "ressources HubDesign embarquees dans le service" m_design_bundle_in_helper
expect "app : catalogue de composants" "catalogue des composants (HubComponentCatalog" m_catalog_in_app
echo
echo "$good/$total controles conformes"
hubsk_end || exit 1
DONE=1
[ "$good" -eq "$total" ]
