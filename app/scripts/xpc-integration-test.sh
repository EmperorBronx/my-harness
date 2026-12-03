#!/bin/bash
# Test d'integration app <-> helper XPC REEL, signe (lot 4a-3). Aucun reseau, aucun claude, aucune soumission.
# S'execute sur la machine ou il est lance. Usage normal : sur le Mac de build distant, par `scripts/remote-mac.sh integration`.
#
# Usage : scripts/xpc-integration-test.sh [dossier DerivedData]   (defaut : build-local/DerivedData-4a3)
#
# Prerequis, verifies AVANT tout build ; le premier qui manque arrete le test en echec avec l'action a faire (jamais de faux succes) :
#   - aucun Luina Harness ni HubHelper deja en cours (le test tue un service : rien de preexistant n'est tue, quitter d'abord) ;
#   - Config/Local.xcconfig avec HUB_TEAM_ID sur la machine d'execution (jamais synchronise) ;
#   - en session SSH (Mac de build) : le trousseau de signature dedie (scripts/setup-signing-keychain.sh, lance par l'utilisateur) ;
#     sur un poste en session graphique sans trousseau dedie : une identite « Apple Development » de l'equipe, utilisable.
# Le trousseau dedie n'est deverrouille que pour les etapes qui signent (0, 1 et 6), puis reverrouille ; le trousseau login n'est
# jamais deverrouille. Le test ECRIT dans le vrai dossier du helper (~/Library/Application Support/HubHelper : journal, run/).
# Etapes :
#   1. build signe dans un dossier DERIVE DEDIE (jamais app/build-local/*.app existants) ;
#   2. fixtures creees ICI (hors du conteneur sandbox de l'app) : depot, dossier simple, destination existante, lien symbolique ;
#   3. « plant-orphan » : un enfant orphelin + un dossier partiel journalises par une instance morte ; le Reaper de demarrage du VRAI
#      service doit les traiter ;
#   4. HubTests/HelperXPCIntegrationTests (l'app sandboxee parle au vrai helper) ;
#   5. controles apres coup : orphelin tue AVANT d'avoir pu mourir seul, dossier partiel supprime, `cloneReaped` pour CE clonage,
#      jeton absent ;
#   6. sonde : un appelant AD HOC avec le bon identifiant est REFUSE par le vrai service, un appelant signe par la bonne equipe est
#      ACCEPTE, un mauvais identifiant est refuse ; apres kill -9 du service, une connexion neuve le relance a la demande.
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
DD="${1:-$ROOT/build-local/DerivedData-4a3}"
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/hub-xpc-it.XXXXXX")"
# Dossier NON cache : la politique du helper refuse tout composant commencant par `.` sous le dossier personnel (F-34).
FIX_ROOT="$HOME/hub-xpc-fixtures"
FIX="$FIX_ROOT/$(uuidgen)"
SUPPORT="$HOME/Library/Application Support/HubHelper"
XPC_TESTS="HubTests/HelperXPCIntegrationTests.swift"
DRIVER_SOURCE="HubHelperKit/Sources/HubHelperKitDriver/main.swift"
fail=0
DONE=0
ok()  { echo "  OK   : $*"; }
ko()  { echo "  ECHEC: $*"; fail=1; }
# shellcheck source=signing-keychain.sh
. scripts/signing-keychain.sh
cleanup() {
  local rc=$?
  hubsk_cleanup || rc=1          # reverrouille AVANT tout le reste (echec, interruption ou fin normale)
  rm -rf "$FIX" "$SCRATCH"; rmdir "$FIX_ROOT" 2>/dev/null || true
  # /bin/bash 3.2 : une variable non definie (`set -u`) arrive ici avec $? = 0. Sans fin normale, jamais de code de succes.
  if [ "$DONE" != 1 ] && [ "$rc" -eq 0 ]; then rc=1; fi
  exit "$rc"
}
trap cleanup EXIT
hubsk_traps

echo "== 0. Prerequis"
refuse() { echo "ECHEC (prerequis) : $1"; echo "  Action : $2"; exit 1; }   # $1 = constat ; $2 = action a faire
RUNNING="$({ pgrep -x HubHelper; pgrep -x 'Luina Harness'; } | tr '\n' ' ')"
[ -z "$RUNNING" ] || refuse "Luina Harness ou HubHelper deja en cours (pid ${RUNNING% }) : rien n'est tue" "quitter Luina Harness sur cette machine, puis relancer"
TEAM="$(sed -n 's/^HUB_TEAM_ID *= *//p' Config/Local.xcconfig 2>/dev/null | tr -d ' ')"
[ -n "$TEAM" ] || refuse "Config/Local.xcconfig absent ou sans HUB_TEAM_ID (build non signe : le service refuserait toute connexion)" \
  "creer app/Config/Local.xcconfig sur cette machine a partir de Config/Local.xcconfig.example (il n'est jamais synchronise)"
hubsk_paths || refuse "configuration de signature invalide" "voir le message ci-dessus"
SIGNING="$(hubsk_mode)"
IDENTITY=""
if [ "$SIGNING" = "dedicated" ]; then
  # Identite du SEUL trousseau dedie (aucune ambiguite avec les identites de meme nom d'autres trousseaux).
  hubsk_begin || refuse "trousseau de signature dedie indisponible (constat ci-dessus)" "suivre l'action indiquee ci-dessus, puis relancer"
  hubsk_trial_sign "$TEAM" || refuse "signature d'essai refusee avec le trousseau dedie (constat ci-dessus)" "suivre l'action indiquee ci-dessus, puis relancer"
  IDENTITY="$HUBSK_IDENTITY"
  hubsk_end || refuse "reverrouillage impossible" "verrouiller le trousseau dedie a la main avant tout"
  ok "aucun processus preexistant, equipe configuree, signature possible (trousseau dedie, reverrouille)"
else
  # Poste de developpement (session graphique, sans trousseau dedie) : identite designee par son EMPREINTE (deux certificats de meme
  # nom rendent `codesign -s <nom>` ambigu) et choisie en signant reellement un binaire temporaire. Aucune operation de trousseau.
  IDENTITIES="$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\) "Apple Development: .*/\1/p')"
  [ -n "$IDENTITIES" ] || refuse "aucune identite « Apple Development » dans le trousseau" "ouvrir Xcode sur cette machine (Reglages > Comptes) pour obtenir un certificat de developpement"
  signed=0
  for candidate in $IDENTITIES; do
    cp /usr/bin/true "$SCRATCH/sign-check"
    codesign -f -s "$candidate" "$SCRATCH/sign-check" > "$SCRATCH/sign-check.log" 2>&1 || continue
    signed=1
    codesign --verify -R="certificate leaf[subject.OU] = \"$TEAM\"" "$SCRATCH/sign-check" > /dev/null 2>&1 && { IDENTITY="$candidate"; break; }
  done
  if [ -z "$IDENTITY" ]; then
    [ "$signed" -eq 0 ] || refuse "aucune identite « Apple Development » de l'equipe HUB_TEAM_ID" "corriger HUB_TEAM_ID dans Config/Local.xcconfig (voir Local.xcconfig.example)"
    sed 's/.*: /  codesign : /' "$SCRATCH/sign-check.log" | tail -1
    refuse "signature impossible : trousseau verrouille ou cle privee inaccessible depuis cette session" "lancer ce test depuis une session graphique de cette machine"
  fi
  ok "aucun processus preexistant, equipe configuree, signature possible"
fi
# `codesign` avec l'identite choisie ($1) : limite au trousseau dedie quand c'est lui qui signe.
sign_with() {
  local identity="$1"; shift
  if [ "$SIGNING" = "dedicated" ] && [ "$identity" != "-" ]; then
    codesign -f -s "$identity" --keychain "$HUBSK_KEYCHAIN" "$@"
  else
    codesign -f -s "$identity" "$@"
  fi
}

echo "== 1. Build signe (Debug) dans $DD"
hubsk_xcodebuild build-for-testing -scheme Hub -destination 'platform=macOS' -derivedDataPath "$DD" > "$SCRATCH/build.log" 2>&1 \
  || { tail -20 "$SCRATCH/build.log"; echo "ECHEC : build"; exit 1; }
APP="$DD/Build/Products/Debug/Luina Harness.app"
HELPER="$APP/Contents/XPCServices/HubHelper.xpc"
[ -d "$HELPER" ] && ok "service embarque : $HELPER" || { ko "service absent du bundle"; exit 1; }

echo "== 2. Fixtures (hors conteneur) : $FIX"
mkdir -p "$FIX/depot" "$FIX/simple" "$FIX/parent/existant"
git -C "$FIX/depot" init -q -b main
git -C "$FIX/depot" remote add origin https://github.com/octo/hello.git
ln -s "$FIX/simple" "$FIX/lien"
echo precieux > "$FIX/parent/existant/important.txt"

echo "== 3. Reaper sur le VRAI service : enfant orphelin + dossier partiel planifies"
PLANTED=""
ORPHAN_PID=""
CLONE=""
PARTIAL=""
# Duree de vie de l'orphelin, lue dans le pilote : au-dela, sa mort ne prouverait plus rien.
ORPHAN_LIFETIME="$(sed -n 's/.*executable: "\/bin\/sleep", arguments: \["\([0-9]*\)"\].*/\1/p' "$DRIVER_SOURCE" | head -1)"
PLANT_AT=$SECONDS
if pgrep -x HubHelper > /dev/null; then
  ko "un HubHelper est apparu pendant le build : controle du Reaper reel non execute (rien n'est tue)"
elif [ -z "$ORPHAN_LIFETIME" ]; then
  ko "duree de vie de l'orphelin introuvable dans $DRIVER_SOURCE : controle du Reaper non execute"
else
  (cd HubHelperKit && swift build > "$SCRATCH/kit.log" 2>&1) || { ko "build HubHelperKit"; exit 1; }
  PLANT_AT=$SECONDS        # pris AVANT le lancement de `sleep` : l'age calcule majore toujours l'age reel
  PLANTED="$(HubHelperKit/.build/debug/HubHelperKitDriver plant-orphan --support "$SUPPORT" --parent "$FIX/parent")" || PLANTED=""
  echo "  $PLANTED"
  ORPHAN_PID="$(sed -n 's/^PLANTED pid=\([1-9][0-9]*\) .*/\1/p' <<<"$PLANTED")"
  CLONE="$(sed -n 's/^PLANTED .* clone=\([0-9A-F-]\{36\}\) .*/\1/p' <<<"$PLANTED")"
  PARTIAL="$(sed -n 's/^PLANTED .* partial=//p' <<<"$PLANTED")"
  if [ -z "$ORPHAN_PID" ] || [ -z "$CLONE" ] || [ -z "$PARTIAL" ]; then
    ko "plantage de l'orphelin non confirme (sortie du pilote inattendue) : controle du Reaper non execute"
    PLANTED=""
  else
    kill -0 "$ORPHAN_PID" 2>/dev/null && ok "orphelin vivant avant le demarrage du service (pid $ORPHAN_PID)" || ko "orphelin absent"
    [ -d "$PARTIAL" ] && ok "dossier partiel present avant le demarrage du service" || ko "dossier partiel absent avant le demarrage du service"
  fi
fi

echo "== 4. Tests d'integration (app sandboxee -> helper reel)"
# Preuve POSITIVE : autant de tests XPC reussis que de `@Test` dans le fichier (lu dans le paquet de resultats, pas dans le journal).
EXPECTED="$(grep -cE '^[[:space:]]*@Test([^A-Za-z0-9_]|$)' "$XPC_TESTS" 2>/dev/null)"
RESULTS="$SCRATCH/xpc.xcresult"
TEST_RUNNER_HUB_XPC_FIXTURE="$FIX" xcodebuild test-without-building -scheme Hub -destination 'platform=macOS' -derivedDataPath "$DD" \
  -only-testing:HubTests/HelperXPCIntegrationTests -resultBundlePath "$RESULTS" > "$SCRATCH/test.log" 2>&1
code=$?
grep -E "✔ Test|✘ Test|Test run with|skipped" "$SCRATCH/test.log" | grep -vE "started" | sed 's/^/  /' | cut -c1-220
[ $code -eq 0 ] && ok "tests d'integration" || { ko "tests d'integration (code $code)"; }
# Swift Testing annonce « passed » meme quand toute la suite est ignoree : un seul test ignore suffit a faire echouer.
grep -qE '➜ (Test|Suite) .* skipped' "$SCRATCH/test.log" && ko "tests d'integration ignores (equipe de signature ou HUB_XPC_FIXTURE non vus par l'app hote)"
SUMMARY="$(xcrun xcresulttool get test-results summary --path "$RESULTS" 2>/dev/null)"
count_of() { plutil -extract "$1" raw -o - - 2>/dev/null <<<"$SUMMARY" || echo "illisible"; }
PASSED="$(count_of passedTests)"
FAILED="$(count_of failedTests)"
SKIPPED="$(count_of skippedTests)"
TOTAL="$(count_of totalTestCount)"
if [ "${EXPECTED:-0}" -ge 1 ] 2>/dev/null && [ "$PASSED" = "$EXPECTED" ] && [ "$TOTAL" = "$EXPECTED" ] && [ "$FAILED" = "0" ] && [ "$SKIPPED" = "0" ]; then
  ok "tests XPC reussis : $PASSED sur $EXPECTED @Test (0 echec, 0 ignore)"
else
  ko "tests XPC reussis : $PASSED, attendu ${EXPECTED:-?} (@Test de $XPC_TESTS) ; total $TOTAL, echecs $FAILED, ignores $SKIPPED"
fi

echo "== 5. Controles apres coup"
if [ -n "$PLANTED" ]; then
  for _ in $(seq 1 50); do kill -0 "$ORPHAN_PID" 2>/dev/null || break; sleep 0.1; done
  ORPHAN_AGE=$((SECONDS - PLANT_AT))
  if kill -0 "$ORPHAN_PID" 2>/dev/null; then
    ko "l'orphelin vit encore : le Reaper du vrai service n'a pas agi"
    kill -9 "$ORPHAN_PID" 2>/dev/null          # processus plante par ce test
  elif [ "$ORPHAN_AGE" -ge $((ORPHAN_LIFETIME - 30)) ]; then
    ko "l'orphelin a pu mourir seul (${ORPHAN_AGE} s depuis son lancement, duree de vie ${ORPHAN_LIFETIME} s) : controle du Reaper non concluant"
  else
    ok "orphelin tue par le Reaper du vrai service (${ORPHAN_AGE} s apres son lancement, avant ses ${ORPHAN_LIFETIME} s)"
  fi
  [ -e "$PARTIAL" ] && ko "dossier partiel toujours present : $PARTIAL" || ok "dossier partiel supprime par le vrai service"
  # `cloneReaped` pour l'identifiant du clonage plante par CE test (le journal garde ceux des executions precedentes).
  if cat "$SUPPORT"/journal.jsonl* 2>/dev/null | grep -F "\"cloneID\":\"$CLONE\"" | grep -F '"kind":"cloneReaped"' > /dev/null; then
    ok "journal : clonage $CLONE clos (cloneReaped)"
  else
    ko "journal sans cloneReaped pour le clonage $CLONE"
  fi
else
  ko "controles du Reaper non executes"
fi
[ -f "$FIX/parent/existant/important.txt" ] && ok "dossier existant intact" || ko "dossier existant modifie"
[ "$(stat -f %Lp "$SUPPORT/journal.jsonl")" = "600" ] && [ "$(stat -f %Lp "$SUPPORT")" = "700" ] && ok "journal 0600, dossier 0700" || ko "droits du journal"
! grep -rqE 'ghp_|github_pat_' "$SUPPORT" 2>/dev/null && ok "aucun jeton dans le dossier du helper" || ko "jeton trouve dans le dossier du helper"
IDLE_ASKPASS="$(find "$SUPPORT/run" -maxdepth 1 -name 'askpass-*' 2>/dev/null | wc -l | tr -d ' ')"
[ "$IDLE_ASKPASS" = "0" ] && ok "aucun askpass residuel" || ko "$IDLE_ASKPASS askpass residuels"

echo "== 6. Sonde : exigence de signature du VRAI service"
swiftc -O -o "$SCRATCH/probe" scripts/xpc-probe/main.swift 2> "$SCRATCH/probe.log" || { cat "$SCRATCH/probe.log"; ko "compilation de la sonde"; }
probe_sign() {     # $1 = nom ; $2 = identite de signature ("-" = ad hoc) ; $3 = identifiant de signature
  local bundle="$SCRATCH/$1.app"
  mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/XPCServices"
  cp "$SCRATCH/probe" "$bundle/Contents/MacOS/probe"
  cp -R "$HELPER" "$bundle/Contents/XPCServices/HubHelper.xpc"
  cat > "$bundle/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>$3</string><key>CFBundleExecutable</key><string>probe</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
  # Un echec de signature ne doit pas passer pour un refus du service.
  if sign_with "$2" -o runtime --identifier "$3" "$bundle" > "$SCRATCH/$1.sign.log" 2>&1; then : > "$SCRATCH/$1.signed"; fi
}
probe_run() {      # $1 = nom ; n'execute que ce qui a ete signe
  if [ -f "$SCRATCH/$1.signed" ]; then "$SCRATCH/$1.app/Contents/MacOS/probe"; else echo "SIGNATURE IMPOSSIBLE"; fi
}
# Les trois signatures d'abord, dans une seule fenetre de deverrouillage ; les sondes tournent ensuite, trousseau reverrouille.
if [ "$SIGNING" = "dedicated" ]; then
  hubsk_begin || ko "trousseau dedie indisponible pour signer les sondes"
fi
probe_sign adhoc - com.bricecourault.luinaharness
probe_sign wrongid "$IDENTITY" com.evil.app
probe_sign good "$IDENTITY" com.bricecourault.luinaharness
hubsk_end || ko "reverrouillage du trousseau dedie impossible"
R_ADHOC="$(probe_run adhoc)"
[[ "$R_ADHOC" == REFUSED* ]] && ok "appelant AD HOC avec le bon identifiant : $R_ADHOC" || ko "appelant ad hoc non refuse : $R_ADHOC"
R_WRONGID="$(probe_run wrongid)"
[[ "$R_WRONGID" == REFUSED* ]] && ok "bonne equipe, MAUVAIS identifiant : $R_WRONGID" || ko "mauvais identifiant non refuse : $R_WRONGID"
R_GOOD="$(probe_run good)"
[[ "$R_GOOD" == ACCEPTED* ]] && ok "appelant signe par la bonne equipe, bon identifiant : $R_GOOD" || ko "appelant legitime refuse : $R_GOOD"

echo "== 7. Service tue (kill -9) : un appel suivant sur la MEME connexion le relance a la demande"
RELAUNCH_BUNDLE="$SCRATCH/good.app"
"$RELAUNCH_BUNDLE/Contents/MacOS/probe" --relaunch > "$SCRATCH/relaunch.out" 2>&1 &
PROBE_PID=$!
for _ in $(seq 1 100); do grep -q '^FIRST' "$SCRATCH/relaunch.out" 2>/dev/null && break; sleep 0.1; done
# SEULE l'instance lancee depuis le bundle de la sonde est visee (chemin propre a ce test) : jamais le service d'une autre app.
HPID="$(pgrep -n -f "$(basename "$SCRATCH")/good\.app/Contents/XPCServices/HubHelper\.xpc/" || true)"
if [ -n "$HPID" ]; then
  kill -9 "$HPID"
  wait "$PROBE_PID" 2>/dev/null
  grep -q '^FIRST ACCEPTED' "$SCRATCH/relaunch.out" && grep -q '^SECOND ACCEPTED' "$SCRATCH/relaunch.out" \
    && ok "service tue (pid $HPID) puis relance sur la meme connexion : $(tr '\n' ' ' < "$SCRATCH/relaunch.out")" \
    || ko "pas de relance : $(tr '\n' ' ' < "$SCRATCH/relaunch.out")"
else
  kill "$PROBE_PID" 2>/dev/null
  ko "aucune instance du service a tuer : $(cat "$SCRATCH/relaunch.out")"
fi
echo
[ $fail -eq 0 ] && echo "OK : integration app <-> helper reel" || echo "ECHEC : voir ci-dessus"
DONE=1
exit $fail
