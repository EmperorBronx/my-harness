#!/bin/bash
# Lance les builds / tests de Luina Harness sur le Mac de build distant, en SSH.
#
# Usage : scripts/remote-mac.sh <commande> [options]
#
# Commandes :
#   sync          Synchronise app/ et design/charte vers le Mac distant (rsync ; aucun secret, voir les exclusions).
#   generate      sync + `xcodegen generate` (regenere Hub.xcodeproj depuis project.yml).
#   build         sync + xcodebuild build (Debug).
#   test          sync + xcodebuild test (schema Hub : HubTests ; les tests d'integration XPC y sont ignores).
#   core-test     sync + `swift test` du paquet HubCore.
#   package-test  sync + `swift test` des paquets HubShared, HubHelperKit et HubDesign.
#   integration   sync + scripts/xpc-integration-test.sh sur le Mac distant (app <-> service XPC reel, signe ; DerivedData
#                 dedie : DerivedData-integration). Echoue si un prerequis manque ; aucun processus deja en cours n'est tue.
#   release       sync + build Release.
#   check         sync + scripts/check-release-binary.sh (build Release + controles).
#   all           sync + generate + core-test + package-test + test + integration + check (arret au premier echec).
#   fetch         Recupere Luina Harness.app (Release) du Mac distant dans ./build-remote/.
#   shell         Ouvre un shell interactif dans le dossier du projet distant.
#   run "cmd"     Execute une commande arbitraire dans le dossier du projet distant. Ne deverrouille rien : pour un build signe,
#                 run "/bin/bash scripts/signing-keychain.sh xcodebuild ...". Sans pseudo-terminal : une interruption locale n'arrete pas
#                 la commande distante (le trousseau est alors reverrouille quand elle se termine).
#   signing-check sync + controle du trousseau de signature dedie du Mac distant (prerequis + signature d'essai).
#   unlock        SUPPRIMEE : les scripts ne deverrouillent plus le trousseau login (message d'explication, aucune connexion).
#   clean         Supprime les dossiers de build distants (DerivedData, DerivedData-integration, .build des paquets).
#
# Options (variables d'environnement) :
#   HUB_REMOTE       Hote SSH            (OBLIGATOIRE : variable d'environnement, ou premiere ligne du fichier ignore par git
#                                         Config/Remote.local ; plus aucun hote n'est code en dur, F-38)
#   HUB_REMOTE_DIR   Dossier distant     (defaut : ~/hub-build). Seule forme admise : [~/]hub-<lettres, chiffres, « _ » ou « - »>.
#   HUB_SSH_OPTS     Options ssh en plus (ex. "-i ~/.ssh/id_ed25519")
#   HUB_NO_SYNC=1    N'effectue pas le rsync avant la commande.
#
# Signature : si Config/Local.xcconfig du Mac distant configure une equipe, `build`, `test`, `release`, `check` et `integration`
# deverrouillent le SEUL trousseau dedie (mot de passe enregistre sur ce Mac-la), signent avec son identite et le reverrouillent,
# dans la meme session. Sans ce fichier : build ad hoc, aucun trousseau. Mise en place, par l'utilisateur, une fois, sur le Mac
# distant : scripts/setup-signing-keychain.sh.
#
# Prerequis distant : Xcode (+ xcode-select) ; xcodegen (brew install xcodegen) pour `generate` et `all`.
# Pour `integration` et `all` : `Config/Local.xcconfig` (identite de signature, equipe ; JAMAIS synchronise : le creer une fois
# sur le Mac distant, F-38), le trousseau de signature dedie, et aucun Luina Harness ni HubHelper en cours.
# Limite : deux tests « Keychain reel » de HubCore exigent le trousseau login deverrouille, ce qu'aucun script ne fait : `core-test`
# (donc `all`) echoue sur le Mac distant tant qu'il est verrouille (ARCHITECTURE.md §10).
set -euo pipefail

# Aide sans argument : tout le bloc de commentaires d'en-tete, avant toute exigence d'hote.
if [ $# -eq 0 ]; then awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; exit 1; fi

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERREUR : %s\033[0m\n' "$*" >&2; exit 1; }

# Refusee avant toute preparation : ni hote ni connexion.
[ "$1" != unlock ] || die "commande « unlock » supprimee (decision du 2026-12-02) : les scripts ne deverrouillent plus le trousseau login. Signature : trousseau dedie, mis en place par l'utilisateur sur le Mac distant (scripts/setup-signing-keychain.sh)."

LOCAL_APP="$(cd "$(dirname "$0")/.." && pwd)"   # .../app
LOCAL_CHARTE="$(dirname "$LOCAL_APP")/design/charte"   # hors de app/, lue par les tests de HubDesign
# Hote : variable d'environnement, sinon fichier LOCAL non versionne (Config/Remote.local, une ligne `utilisateur@hote`).
REMOTE="${HUB_REMOTE:-}"
if [ -z "$REMOTE" ] && [ -f "$LOCAL_APP/Config/Remote.local" ]; then REMOTE="$(head -1 "$LOCAL_APP/Config/Remote.local" | tr -d '[:space:]')"; fi
[ -n "$REMOTE" ] || { printf 'ERREUR : hote SSH inconnu. Definir HUB_REMOTE=utilisateur@hote ou ecrire cette valeur dans Config/Remote.local (ignore par git).\n' >&2; exit 1; }
REMOTE_DIR="${HUB_REMOTE_DIR:-~/hub-build}"
# Ce chemin est insere tel quel dans des commandes distantes (`rsync --delete`, `rm -rf`) : LISTE D'AUTORISATION, verifiee avant
# toute connexion. Un seul dossier « hub-... » directement sous le dossier personnel distant : ni « . », ni « / », ni « .. ».
remote_dir_re='^(~/)?hub-[A-Za-z0-9_-]+$'
( LC_ALL=C; [[ "$REMOTE_DIR" =~ $remote_dir_re ]] ) \
  || die "HUB_REMOTE_DIR invalide : « $REMOTE_DIR » (forme admise : hub-nom ou '~/hub-nom', lettres, chiffres, « _ » et « - » ; entre apostrophes si « ~ »)"
REMOTE_DIR="~/${REMOTE_DIR#"~/"}"   # toujours depuis le dossier personnel, y compris apres un `cd` distant (derivedDataPath)
SSH_OPTS="${HUB_SSH_OPTS:-}"
DD_REMOTE="$REMOTE_DIR/DerivedData"
DD_INTEGRATION="$REMOTE_DIR/DerivedData-integration"   # dedie au test d'integration (build signe)

# Connexion SSH partagee : un seul handshake pour toutes les commandes du script.
CTL_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hub-ssh.XXXXXX")"
CTL="$CTL_DIR/ctl"
# shellcheck disable=SC2206
SSH_BASE=(ssh -o ControlMaster=auto -o ControlPath="$CTL" -o ControlPersist=60 -o ConnectTimeout=10 -o BatchMode="${HUB_SSH_BATCHMODE:-yes}" $SSH_OPTS)
DONE=0
cleanup() {
  local rc=$?
  ssh -o ControlPath="$CTL" -O exit "$REMOTE" >/dev/null 2>&1 || true
  rm -rf "$CTL_DIR"
  # /bin/bash 3.2 : une variable non definie (`set -u`) arrive ici avec $? = 0. Sans fin normale, jamais de code de succes.
  if [ "$DONE" != 1 ] && [ "$rc" -eq 0 ]; then rc=1; fi
  exit "$rc"
}
trap cleanup EXIT

# Execute une commande sur le Mac distant dans le dossier du projet,
# avec un PATH qui contient Homebrew (les sessions SSH non interactives ne le chargent pas).
# Le code de sortie est celui de la commande distante ; si le dossier manque, rien n'est execute.
remote() {
  "${SSH_BASE[@]}" "$REMOTE" "export PATH=/opt/homebrew/bin:/usr/local/bin:\$PATH; cd $REMOTE_DIR/app || exit 1; $*"
}

# Commande qui SIGNE (ou peut signer) : pseudo-terminal force, pour qu'une interruption locale (Ctrl-C, fin du client) envoie HUP au
# script distant, qui s'arrete et reverrouille aussitot ; sans lui, il continuerait jusqu'au bout. `exec` : le script est le meneur de
# la session distante. HUB_SIGNING=dedicated : trousseau dedie obligatoire. LogLevel=ERROR : tait « Connection to ... closed ».
# Le mot de passe du trousseau reste sur le Mac distant : rien n'est transmis d'ici.
remote_signed() {   # $* = script (chemin relatif a app/) et arguments
  "${SSH_BASE[@]}" -o LogLevel=ERROR -tt "$REMOTE" \
    "export PATH=/opt/homebrew/bin:/usr/local/bin:\$PATH; cd $REMOTE_DIR/app || exit 1; HUB_SIGNING=dedicated exec /bin/bash $*" < /dev/null
}

check_connection() {
  log "Connexion a $REMOTE"
  "${SSH_BASE[@]}" "$REMOTE" "echo \"OK : \$(hostname) - macOS \$(sw_vers -productVersion)\"; xcodebuild -version | head -1" \
    || die "connexion SSH impossible vers $REMOTE (Mac allume ? meme reseau ? cle SSH autorisee ?)"
}

# Jamais synchronises : secrets, certificats, cles, trousseaux et configuration locale (un .p12 exporte pour le trousseau dedie ne
# doit pas quitter la machine ou il est). Seul le modele Local.xcconfig.example passe.
RSYNC_PRIVATE=(
  --include 'Local.xcconfig.example'
  --exclude '*[Ll]ocal*.xcconfig*' --exclude '*.xcconfig.local' --exclude 'Remote.local*'
  --exclude '.env*' --exclude '*.env'
  --exclude '*.[pP]12' --exclude '*.[pP]8' --exclude '*.[pP][eE][mM]' --exclude '*.[pP][fF][xX]'
  --exclude '*.key' --exclude '*.keychain' --exclude '*.keychain-db'
)

sync_sources() {
  [ "${HUB_NO_SYNC:-0}" = "1" ] && { log "Synchronisation ignoree (HUB_NO_SYNC=1)"; return; }
  log "Synchronisation de app/ vers $REMOTE:$REMOTE_DIR/app"
  "${SSH_BASE[@]}" "$REMOTE" "mkdir -p $REMOTE_DIR/app"
  rsync -az --delete \
    -e "${SSH_BASE[*]}" \
    --exclude '.build/' --exclude 'DerivedData/' --exclude 'build-remote/' \
    --exclude '.DS_Store' --exclude 'xcuserdata/' --exclude '.swiftpm/' \
    --exclude 'build-local/' "${RSYNC_PRIVATE[@]}" \
    "$LOCAL_APP/" "$REMOTE:$REMOTE_DIR/app/"
  sync_charte
}

# Les tests de HubDesign lisent ../../design/charte (tokens.css, styles.css, fonts) depuis le paquet. `--delete` est borne a
# ce SEUL sous-dossier distant ; une source absente arrete tout avant le rsync.
sync_charte() {
  [ -f "$LOCAL_CHARTE/tokens.css" ] || die "charte introuvable : $LOCAL_CHARTE/tokens.css (necessaire aux tests de HubDesign)"
  log "Synchronisation de design/charte vers $REMOTE:$REMOTE_DIR/design/charte"
  "${SSH_BASE[@]}" "$REMOTE" "mkdir -p $REMOTE_DIR/design/charte"
  rsync -az --delete -e "${SSH_BASE[*]}" --exclude '.DS_Store' "${RSYNC_PRIVATE[@]}" \
    "$LOCAL_CHARTE/" "$REMOTE:$REMOTE_DIR/design/charte/"
}

do_generate()  {
  log "xcodegen generate"
  remote "command -v xcodegen >/dev/null 2>&1 || { echo 'ERREUR : xcodegen absent du Mac distant. Action : y installer xcodegen (brew install xcodegen), puis relancer.' >&2; exit 127; }; xcodegen generate"
}
# Build signe si Config/Local.xcconfig du distant configure une equipe, ad hoc sinon (scripts/signing-keychain.sh en decide).
signed_xcodebuild() { remote_signed "scripts/signing-keychain.sh xcodebuild -scheme Hub -destination 'platform=macOS' -derivedDataPath $DD_REMOTE $*"; }
do_build()     { log "Build Debug"; signed_xcodebuild "-configuration Debug build"; }
do_test()      { log "Tests Luina Harness (HubTests)"; signed_xcodebuild "test"; }
do_core_test() { log "Tests HubCore (swift test)"; remote "cd HubCore && swift test"; }
do_package_test() {
  local package
  for package in HubShared HubHelperKit HubDesign; do
    log "Tests $package (swift test)"
    remote "cd $package && swift test"
  done
}
do_integration() {
  log "Test d'integration app <-> service XPC reel (Mac distant)"
  # Chemin absolu calcule sur le distant. Le code de sortie du script devient celui de cette commande.
  remote_signed "scripts/xpc-integration-test.sh \"\$(cd .. && pwd)/DerivedData-integration\""
}
do_release()   { log "Build Release"; signed_xcodebuild "-configuration Release build"; }
do_check()     { log "Controle du binaire Release"; remote_signed "scripts/check-release-binary.sh"; }
do_signing_check() { log "Controle du trousseau de signature dedie"; remote_signed "scripts/setup-signing-keychain.sh check"; }

do_fetch() {
  log "Recuperation de Luina Harness.app (Release)"
  mkdir -p "$LOCAL_APP/build-remote"
  rsync -az --delete -e "${SSH_BASE[*]}" \
    "$REMOTE:$DD_REMOTE/Build/Products/Release/Luina\ Harness.app" "$LOCAL_APP/build-remote/" \
    || die "Luina Harness.app (Release) introuvable : lancer d'abord « release »"
  echo "Copie dans $LOCAL_APP/build-remote/Luina Harness.app"
}

CMD="${1:-}"
[ -n "$CMD" ] || exit 1
shift || true

case "$CMD" in
  sync)         check_connection; sync_sources ;;
  generate)     check_connection; sync_sources; do_generate ;;
  build)        check_connection; sync_sources; do_build ;;
  test)         check_connection; sync_sources; do_test ;;
  core-test)    check_connection; sync_sources; do_core_test ;;
  package-test) check_connection; sync_sources; do_package_test ;;
  integration)  check_connection; sync_sources; do_integration ;;
  release)      check_connection; sync_sources; do_release ;;
  check)        check_connection; sync_sources; do_check ;;
  all)          check_connection; sync_sources
                do_generate; do_core_test; do_package_test; do_test; do_integration; do_check
                log "Tout est OK" ;;
  fetch)        check_connection; do_fetch ;;
  shell)        exec "${SSH_BASE[@]}" -t "$REMOTE" "export PATH=/opt/homebrew/bin:/usr/local/bin:\$PATH; cd $REMOTE_DIR/app && exec \$SHELL -l" ;;
  run)          [ $# -gt 0 ] || die "usage : run \"commande\""; check_connection; sync_sources; remote "$*" ;;
  signing-check) check_connection; sync_sources; do_signing_check ;;
  clean)        check_connection; log "Nettoyage distant"
                "${SSH_BASE[@]}" "$REMOTE" "rm -rf $DD_REMOTE $DD_INTEGRATION $REMOTE_DIR/app/HubCore/.build $REMOTE_DIR/app/HubShared/.build $REMOTE_DIR/app/HubHelperKit/.build $REMOTE_DIR/app/HubDesign/.build" ;;
  *)            die "commande inconnue : $CMD (voir l'aide : lancer sans argument)" ;;
esac
DONE=1
