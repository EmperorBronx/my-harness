#!/bin/bash
# Trousseau de signature DEDIE du Mac de build (decision du 2026-12-02) : il ne contient que l'identite « Apple Development ».
# Le trousseau login n'est jamais deverrouille ni modifie par les scripts.
# Mise en place, par l'utilisateur : scripts/setup-signing-keychain.sh (voir son en-tete).
#
# Execute : scripts/signing-keychain.sh xcodebuild <arguments...>
#   - pas d'equipe dans Config/Local.xcconfig : build ad hoc, aucun trousseau touche ;
#   - session SSH, ou trousseau dedie present : deverrouille CE trousseau, signe avec SON identite, le reverrouille ;
#   - sinon (poste de developpement en session graphique, sans trousseau dedie) : xcodebuild tel quel.
# Charge (`. scripts/signing-keychain.sh`) par xpc-integration-test.sh, check-release-binary.sh, test-check-release-binary.sh et
# setup-signing-keychain.sh.
#
# Mot de passe : lu dans ~/.hub-dev-signing/keychain-password (0600, dossier 0700) et transmis a `security -i` par son entree
# standard. Jamais dans les arguments d'un processus, une variable exportee, la sortie ou un autre fichier (`printf` est interne au
# shell ; ni « here-string » ni « here-document » avec lui : bash les ecrit dans un fichier temporaire).
# Session : le deverrouillage ne vaut que pour la session qui le fait (observe sur macOS 27.2) : on signe donc dans la meme.
# Reverrouillage : fin normale, echec, HUP, INT, TERM, PIPE. Un SIGKILL ou une coupure de courant ne se rattrapent pas.
#
# Ce que cela ne protege PAS : quiconque peut lire le fichier du mot de passe (ce compte, y compris le code teste) peut ouvrir ce
# trousseau, signer avec l'identite et en extraire la cle privee.
#
# HUB_SIGNING_NAME (essais) : autre nom « hub-... » -> ~/Library/Keychains/<nom>.keychain-db et ~/.<nom>/.

# Aucune trace d'execution ni exportation automatique (`bash -x` ou `set -a` herites afficheraient ou exporteraient le secret).
set +x
set +a

HUBSK_SECURITY=/usr/bin/security   # chemin FIXE : c'est le programme qui recoit le mot de passe (jamais pris dans PATH)
HUBSK_KEYCHAIN=""
HUBSK_DIR=""
HUBSK_SECRET=""
HUBSK_IDENTITY=""
HUBSK_UNLOCKED=0
HUBSK_CHILD=""
HUBSK_SETUP_ACTION="sur le Mac de build, l'utilisateur lance dans un terminal : /bin/bash scripts/setup-signing-keychain.sh install <identite.p12>"

# $1 = constat ; $2 = action a faire. Rend toujours 1.
hubsk_fail() {
  printf 'ECHEC (signature) : %s\n' "$1" >&2
  [ -z "${2:-}" ] || printf '  Action : %s\n' "$2" >&2
  return 1
}

# Chemins, derives d'un nom borne : un nom « hub-... » ne peut designer ni le trousseau login ni un trousseau systeme.
hubsk_paths() {
  local name="${HUB_SIGNING_NAME:-hub-dev-signing}" re='^hub-[A-Za-z0-9-]{1,60}$'
  local LC_ALL=C
  [[ "$name" =~ $re ]] || { hubsk_fail "HUB_SIGNING_NAME invalide : « $name »" "ne pas definir cette variable (reservee aux essais)"; return 1; }
  # Le chemin du trousseau est passe tel quel a OTHER_CODE_SIGN_FLAGS : pas d'espace ni de guillemet.
  case "${HOME:-}" in
    ''|*[[:space:]\"\'\\]*) hubsk_fail "dossier personnel vide ou contenant un espace ou un guillemet : non pris en charge" "utiliser un compte de build au nom court simple"; return 1 ;;
  esac
  HUBSK_KEYCHAIN="$HOME/Library/Keychains/$name.keychain-db"
  HUBSK_DIR="$HOME/.$name"
  HUBSK_SECRET="$HUBSK_DIR/keychain-password"
}

# « dedicated » : le trousseau dedie est obligatoire ; « session » : poste de developpement (aucune operation de trousseau).
hubsk_mode() {
  if [ -n "${SSH_CONNECTION:-}" ] || [ "${HUB_SIGNING:-}" = "dedicated" ] || [ -e "$HUBSK_KEYCHAIN" ] || [ -e "$HUBSK_SECRET" ]; then
    echo dedicated
  else
    echo session
  fi
}

# Succes si le xcconfig demande une signature avec equipe ou identite (sinon : build ad hoc de Config/Base.xcconfig).
hubsk_signing_requested() {   # $1 = xcconfig
  [ -f "$1" ] || return 1
  awk '{ sub(/\/\/.*/, "") }
       /^[ \t]*(HUB_TEAM_ID|DEVELOPMENT_TEAM|CODE_SIGN_IDENTITY)(\[[^]]*\])?[ \t]*=/ {
         v = $0; sub(/^[^=[]*(\[[^]]*\])?[ \t]*=/, "", v); gsub(/^[ \t]+|[ \t\r]+$/, "", v)
         if (v != "" && v != "-") found = 1
       }
       END { exit found ? 0 : 1 }' "$1"
}

hubsk_team() {   # $1 = xcconfig ; valeur de HUB_TEAM_ID (vide si absente)
  sed -n 's/^HUB_TEAM_ID *= *//p' "$1" 2>/dev/null | sed 's#//.*##' | tr -d '[:space:]'
}

# Fichier ou dossier prive : bon type, pas un lien, a nous, droits exacts, aucune ACL (qui ouvrirait l'acces malgre les droits).
hubsk_private() {   # $1 = chemin ; $2 = d|f ; $3 = droits exiges
  local path="$1" kind="$2" want="$3" owner mode
  [ -e "$path" ] || [ -L "$path" ] || { hubsk_fail "absent : $path" "$HUBSK_SETUP_ACTION"; return 1; }
  [ ! -L "$path" ] || { hubsk_fail "$path est un lien symbolique" "le supprimer, puis $HUBSK_SETUP_ACTION"; return 1; }
  case "$kind" in
    d) [ -d "$path" ] || { hubsk_fail "$path n'est pas un dossier" "le supprimer, puis $HUBSK_SETUP_ACTION"; return 1; } ;;
    f) [ -f "$path" ] || { hubsk_fail "$path n'est pas un fichier ordinaire" "le supprimer, puis $HUBSK_SETUP_ACTION"; return 1; } ;;
  esac
  owner="$(/usr/bin/stat -f %u "$path")" || { hubsk_fail "droits illisibles : $path"; return 1; }
  [ "$owner" = "$(/usr/bin/id -u)" ] || { hubsk_fail "$path n'appartient pas a ce compte" "le supprimer, puis $HUBSK_SETUP_ACTION"; return 1; }
  mode="$(/usr/bin/stat -f %Lp "$path")" || { hubsk_fail "droits illisibles : $path"; return 1; }
  [ "$mode" = "$want" ] || { hubsk_fail "droits trop ouverts ou inattendus sur $path : $mode au lieu de $want" "chmod $want \"$path\" (s'il a pu etre lu par un autre compte : uninstall puis install avec un nouveau mot de passe)"; return 1; }
  [ "$(/bin/ls -lde "$path" | wc -l | tr -d ' ')" = "1" ] || { hubsk_fail "liste de controle d'acces (ACL) sur $path" "chmod -N \"$path\""; return 1; }
}

# Liste de recherche des trousseaux de l'utilisateur, un chemin par ligne. LECTURE seule.
hubsk_search_list() {
  "$HUBSK_SECURITY" list-keychains -d user </dev/null | sed -n 's/^[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p'
}

hubsk_in_search_list() {
  local list
  list="$(hubsk_search_list)" || return 1
  printf '%s\n' "$list" | grep -qxF -e "$HUBSK_KEYCHAIN" -e "${HUBSK_KEYCHAIN%-db}"
}

# Identites du SEUL trousseau dedie : « <empreinte SHA-1> <nom> », sans doublon.
hubsk_identities() {
  local out
  out="$("$HUBSK_SECURITY" find-identity "$HUBSK_KEYCHAIN" </dev/null 2>/dev/null)" || return 1
  printf '%s\n' "$out" | sed -n 's/^ *[0-9][0-9]*) \([0-9A-F]\{40\}\) "\(.*\)".*/\1 \2/p' | sort -u
}

hubsk_identity_count() {
  local found
  found="$(hubsk_identities)" || return 1
  printf '%s' "$found" | grep -c . || true
}

# Le trousseau dedie ne contient QUE l'identite de developpement : une identite, une cle privee, aucun mot de passe. Fixe HUBSK_IDENTITY.
hubsk_inspect() {
  local found count name dump keys passwords
  local reset="/bin/bash scripts/setup-signing-keychain.sh uninstall, puis install avec un .p12 ne contenant QUE l'identite « Apple Development »"
  HUBSK_IDENTITY=""
  found="$(hubsk_identities)" || { hubsk_fail "trousseau dedie illisible" "$reset"; return 1; }
  count="$(printf '%s' "$found" | grep -c . || true)"
  case "$count" in
    0) hubsk_fail "aucune identite dans le trousseau dedie" "$HUBSK_SETUP_ACTION"; return 1 ;;
    1) ;;
    *) hubsk_fail "$count identites dans le trousseau dedie : il ne doit contenir que l'identite de developpement" "$reset"; return 1 ;;
  esac
  name="${found#* }"
  case "$name" in
    "Apple Development: "*) ;;
    *) hubsk_fail "l'identite du trousseau dedie n'est pas une identite « Apple Development »" "$reset"; return 1 ;;
  esac
  dump="$("$HUBSK_SECURITY" dump-keychain "$HUBSK_KEYCHAIN" </dev/null 2>/dev/null)" || { hubsk_fail "contenu du trousseau dedie illisible" "$reset"; return 1; }
  keys="$(printf '%s\n' "$dump" | grep -c '^class: 0x00000010' || true)"
  passwords="$(printf '%s\n' "$dump" | grep -cE '^class: "(genp|inet|ashr)"' || true)"
  [ "$keys" = "1" ] || { hubsk_fail "le trousseau dedie contient $keys cles privees au lieu d'une" "$reset"; return 1; }
  [ "$passwords" = "0" ] || { hubsk_fail "le trousseau dedie contient des mots de passe : il ne doit contenir que l'identite de developpement" "$reset"; return 1; }
  HUBSK_IDENTITY="${found%% *}"
}

# Prerequis complets, sans rien deverrouiller : trousseau, fichier du mot de passe et droits, identite, liste de recherche.
hubsk_check() {
  [ -f "$HUBSK_KEYCHAIN" ] || { hubsk_fail "trousseau dedie absent : $HUBSK_KEYCHAIN" "$HUBSK_SETUP_ACTION"; return 1; }
  hubsk_private "$HUBSK_DIR" d 700 || return 1
  hubsk_private "$HUBSK_SECRET" f 600 || return 1
  [ -s "$HUBSK_SECRET" ] || { hubsk_fail "fichier du mot de passe vide : $HUBSK_SECRET" "$HUBSK_SETUP_ACTION"; return 1; }
  hubsk_inspect || return 1
  hubsk_in_search_list || { hubsk_fail "le trousseau dedie n'est pas dans la liste de recherche (Xcode ne le verrait pas)" "$HUBSK_SETUP_ACTION"; return 1; }
}

# Guillemets pour une ligne de `security -i` (verifie sur macOS 27.2 avec guillemets, barres obliques inverses et espaces).
hubsk_quote() {
  local s=${1//\\/\\\\}
  s=${s//\"/\\\"}
  printf '"%s"' "$s"
}

# UNE commande par appel : le code de `security -i` est celui de la derniere commande lue. Sortie jetee (jamais d'echo du secret).
hubsk_security_i() {
  printf '%s\n' "$1" | "$HUBSK_SECURITY" -i >/dev/null 2>&1
}

hubsk_unlock() {
  local secret="" rc=0
  export -n secret
  IFS= read -r secret < "$HUBSK_SECRET" || true
  [ -n "$secret" ] || { hubsk_fail "mot de passe illisible dans $HUBSK_SECRET" "$HUBSK_SETUP_ACTION"; return 1; }
  hubsk_security_i "unlock-keychain -p $(hubsk_quote "$secret") $(hubsk_quote "$HUBSK_KEYCHAIN")" || rc=1
  secret=""
  # Preuve positive : les reglages ne sont lisibles que si le trousseau est deverrouille dans cette session.
  if [ "$rc" -eq 0 ]; then "$HUBSK_SECURITY" show-keychain-info "$HUBSK_KEYCHAIN" </dev/null >/dev/null 2>&1 || rc=1; fi
  [ "$rc" -eq 0 ] || { hubsk_fail "deverrouillage refuse : le mot de passe enregistre n'ouvre pas le trousseau dedie" "/bin/bash scripts/setup-signing-keychain.sh uninstall, puis install"; return 1; }
}

hubsk_begin() {
  hubsk_check || return 1
  HUBSK_UNLOCKED=1          # AVANT le deverrouillage : un signal recu entre les deux reverrouille quand meme
  hubsk_unlock || { hubsk_end; return 1; }
}

# Reverrouille. Sans effet si rien n'a ete deverrouille ; code non nul si le reverrouillage echoue.
hubsk_end() {
  [ "$HUBSK_UNLOCKED" = "1" ] || return 0
  if "$HUBSK_SECURITY" lock-keychain "$HUBSK_KEYCHAIN" </dev/null >/dev/null 2>&1; then
    HUBSK_UNLOCKED=0
    return 0
  fi
  hubsk_fail "REVERROUILLAGE IMPOSSIBLE du trousseau dedie" "le verrouiller a la main : security lock-keychain \"$HUBSK_KEYCHAIN\""
}

# Signature d'essai avec l'identite du trousseau dedie (deverrouille). $1 = equipe attendue (facultative).
hubsk_trial_sign() {
  local team="${1:-}" re='^[A-Z0-9]{10}$' tmp rc=0 detail
  if [ -n "$team" ]; then
    [[ "$team" =~ $re ]] || { hubsk_fail "HUB_TEAM_ID mal forme dans Config/Local.xcconfig" "voir Config/Local.xcconfig.example"; return 1; }
  fi
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/hub-sign.XXXXXX")" || return 1
  cp /usr/bin/true "$tmp/essai" || { rm -rf "$tmp"; return 1; }
  if ! codesign -f -s "$HUBSK_IDENTITY" --keychain "$HUBSK_KEYCHAIN" "$tmp/essai" > "$tmp/log" 2>&1 < /dev/null; then
    detail="$(tail -1 "$tmp/log" | sed 's/.*: //')"
    hubsk_fail "signature d'essai impossible avec l'identite du trousseau dedie (codesign : $detail)" \
      "/bin/bash scripts/setup-signing-keychain.sh check ; au besoin uninstall puis install (certificat intermediaire Apple WWDR present ?)" || rc=1
  elif ! codesign --verify "$tmp/essai" > /dev/null 2>&1; then
    hubsk_fail "la signature d'essai ne se verifie pas" "/bin/bash scripts/setup-signing-keychain.sh check" || rc=1
  elif [ -n "$team" ] && ! codesign --verify -R="certificate leaf[subject.OU] = \"$team\"" "$tmp/essai" > /dev/null 2>&1; then
    hubsk_fail "l'identite du trousseau dedie n'est pas de l'equipe HUB_TEAM_ID" "corriger HUB_TEAM_ID dans Config/Local.xcconfig, ou reimporter l'identite de cette equipe" || rc=1
  fi
  rm -rf "$tmp"
  return "$rc"
}

# Lance "$@" en arriere-plan et l'attend : un signal est traite SANS attendre la fin de la commande.
hubsk_run() {
  local rc=0
  "$@" &
  HUBSK_CHILD=$!
  wait "$HUBSK_CHILD" || rc=$?
  HUBSK_CHILD=""
  return "$rc"
}

# A appeler EN PREMIER dans le trap EXIT : arrete la commande en cours et reverrouille avant toute autre action ou sortie.
hubsk_cleanup() {
  set +e
  trap '' HUP INT TERM PIPE
  if [ -n "$HUBSK_CHILD" ]; then kill -TERM "$HUBSK_CHILD" 2>/dev/null; HUBSK_CHILD=""; fi
  hubsk_end
}

hubsk_traps() {
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 141' PIPE
}

# xcodebuild avec la signature adaptee. A lancer depuis le dossier app/. L'appelant a pose les traps (hubsk_traps + hubsk_cleanup).
# Souvent appele dans une liste `||`, ou `set -e` est inactif : chaque echec est donc controle explicitement.
hubsk_xcodebuild() {
  local team rc=0
  hubsk_paths || return 1
  if ! hubsk_signing_requested Config/Local.xcconfig; then
    echo "Signature : ad hoc (pas d'equipe dans Config/Local.xcconfig) ; aucun trousseau n'est touche."
    hubsk_run xcodebuild "$@" || rc=$?
    return "$rc"
  fi
  if [ "$(hubsk_mode)" = "session" ]; then
    echo "Signature : trousseaux de la session en cours (ni session SSH ni trousseau dedie sur cette machine)."
    hubsk_run xcodebuild "$@" || rc=$?
    return "$rc"
  fi
  team="$(hubsk_team Config/Local.xcconfig)"
  hubsk_begin || return 1
  if hubsk_trial_sign "$team"; then
    echo "Signature : identite du trousseau dedie (deverrouille pour cette commande seulement)."
    hubsk_run xcodebuild "$@" "CODE_SIGN_IDENTITY=$HUBSK_IDENTITY" "OTHER_CODE_SIGN_FLAGS=--keychain $HUBSK_KEYCHAIN" || rc=$?
  else
    rc=1
  fi
  hubsk_end || rc=1
  return "$rc"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  set -euo pipefail
  cd "$(dirname "$0")/.."
  HUBSK_DONE=0
  hubsk_main_exit() {
    local rc=$?
    hubsk_cleanup || rc=1
    # /bin/bash 3.2 : une variable non definie (`set -u`) arrive ici avec $? = 0. Sans fin normale, jamais de code de succes.
    if [ "$HUBSK_DONE" != 1 ] && [ "$rc" -eq 0 ]; then rc=1; fi
    exit "$rc"
  }
  trap hubsk_main_exit EXIT
  hubsk_traps
  case "${1:-}" in
    xcodebuild)
      shift
      rc=0
      hubsk_xcodebuild "$@" || rc=$?
      HUBSK_DONE=1
      exit "$rc" ;;
    *) echo "usage : scripts/signing-keychain.sh xcodebuild <arguments xcodebuild...>" >&2; exit 2 ;;
  esac
fi
