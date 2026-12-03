#!/bin/bash
# Trousseau de signature DEDIE du Mac de build : mise en place, controle, suppression.
# `install` et `uninstall` : A LANCER PAR L'UTILISATEUR, dans un terminal, sur le Mac de build. Aucun agent ne saisit le mot de passe.
#
# Usage : scripts/setup-signing-keychain.sh install [identite.p12]   cree ou complete la mise en place (relancable sans degat)
#         scripts/setup-signing-keychain.sh check                    prerequis + signature d'essai (non interactif)
#         scripts/setup-signing-keychain.sh uninstall                supprime le trousseau dedie et le fichier du mot de passe
#
# Exporter d'abord l'identite en .p12 (dans la session graphique du Mac de build) : app « Trousseaux d'acces », trousseau
# « session », categorie « Mes certificats », la ligne « Apple Development: ... » de votre equipe (s'il y en a deux, ouvrir la fiche :
# « Unite d'organisation » = HUB_TEAM_ID de Config/Local.xcconfig) ; la deplier (la cle privee doit apparaitre) ; clic droit sur
# cette SEULE ligne, « Exporter... », format .p12, dans le dossier personnel (ni Bureau, ni Documents, ni iCloud Drive, ni le
# projet), avec un mot de passe d'export.
#
# Resultat : ~/Library/Keychains/hub-dev-signing.keychain-db (l'identite seule) et ~/.hub-dev-signing/keychain-password
# (dossier 0700, fichier 0600). Le trousseau login n'est ni deverrouille ni modifie ; la liste de recherche garde ses entrees.
#
# Le mot de passe est enregistre pour que les agents lancent les builds seuls : quiconque accede a ce compte (y compris le code
# teste) peut ouvrir ce trousseau, signer avec l'identite et en extraire la cle privee. Risque accepte jusqu'a la premiere
# distribution de l'app (SECURITE-REVUE-PROJETS.md, section « Outillage distant »).
set -euo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=signing-keychain.sh
. "$SCRIPT_DIR/signing-keychain.sh"

DONE=0
P12=""
STAGING=""
on_exit() {
  local rc=$?
  hubsk_cleanup || rc=1                       # reverrouille AVANT toute autre chose
  [ -t 0 ] && stty echo 2>/dev/null           # une saisie masquee interrompue ne doit pas laisser le terminal muet
  [ -n "$STAGING" ] && rm -f "$STAGING"
  if [ "$DONE" != 1 ] && [ "$rc" -eq 0 ]; then rc=1; fi   # bash 3.2 : variable non definie -> $? = 0 dans le trap
  if [ "$rc" -ne 0 ] && [ -n "$P12" ] && [ -f "$P12" ]; then
    printf 'ATTENTION : le fichier .p12 existe toujours : %s (le supprimer une fois la mise en place reussie).\n' "$P12" >&2
  fi
  exit "$rc"
}
trap on_exit EXIT
hubsk_traps

die() { printf 'ECHEC : %s\n' "$1" >&2; [ -z "${2:-}" ] || printf '  Action : %s\n' "$2" >&2; exit 1; }
note() { printf '%s\n' "$*"; }
need_terminal() { [ -t 0 ] || die "cette commande est interactive : elle se lance dans un terminal, par l'utilisateur" "ouvrir un terminal sur le Mac de build (ou « ssh -t »)"; }

team_of_project() { hubsk_team "$SCRIPT_DIR/../Config/Local.xcconfig"; }

# Saisie masquee dans la variable nommee $1 (jamais exportee, jamais affichee).
ask_secret() {   # $1 = variable ; $2 = invite
  local value=""
  export -n value
  stty -echo 2>/dev/null || true       # AVANT l'invite : une saisie collee aussitot n'est pas affichee non plus
  IFS= read -r -s -p "$2" value || die "saisie interrompue"      # `on_exit` retablit l'echo
  stty echo 2>/dev/null || true
  printf '\n' >&2
  printf -v "$1" '%s' "$value"
}

# Mot de passe du trousseau : ASCII imprimable, 12 a 128 caracteres (une ligne, transmise telle quelle a `security -i`).
check_new_password() {
  local LC_ALL=C
  case "$1" in *[![:print:]]*) return 1 ;; esac
  [ "${#1}" -ge 12 ] && [ "${#1}" -le 128 ]
}

write_secret() {   # $1 = mot de passe
  STAGING="$HUBSK_DIR/.saisie.$$"
  rm -f "$STAGING"
  printf '%s\n' "$1" > "$STAGING"      # `printf` interne : rien dans les arguments d'un processus
  chmod 600 "$STAGING"
  mv -f "$STAGING" "$HUBSK_SECRET"
  STAGING=""
}

prepare_secret_dir() {
  [ ! -L "$HUBSK_DIR" ] || die "$HUBSK_DIR est un lien symbolique" "le supprimer puis relancer"
  mkdir -p -m 700 "$HUBSK_DIR"
  chmod 700 "$HUBSK_DIR"
  if tmutil addexclusion "$HUBSK_DIR" >/dev/null 2>&1; then
    note "Time Machine : $HUBSK_DIR exclu des sauvegardes."
  else
    note "ATTENTION : $HUBSK_DIR n'a pas pu etre exclu de Time Machine (le faire dans Reglages > Time Machine > Options)."
  fi
}

# Ajoute le trousseau dedie A LA FIN de la liste de recherche, en conservant exactement les entrees existantes.
add_to_search_list() {
  local raw before="" after="" line count=0
  local -a entries
  entries=()
  hubsk_in_search_list && { note "Liste de recherche : le trousseau dedie y figure deja (inchangee)."; return 0; }
  raw="$("$HUBSK_SECURITY" list-keychains -d user </dev/null)" || die "liste de recherche illisible : rien n'a ete modifie"
  before="$(hubsk_search_list)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    entries[$count]="$line"
    count=$((count + 1))
  done < <(printf '%s\n' "$before")
  # Jamais de reecriture a partir d'une liste vide ou lue en partie : le trousseau login en serait retire.
  [ "$count" -gt 0 ] && [ "$count" = "$(printf '%s\n' "$raw" | grep -c . || true)" ] \
    || die "liste de recherche vide ou non comprise : rien n'a ete modifie" "l'afficher avec : security list-keychains -d user"
  "$HUBSK_SECURITY" list-keychains -d user -s "${entries[@]}" "$HUBSK_KEYCHAIN" </dev/null >/dev/null \
    || die "ajout a la liste de recherche refuse"
  after="$(hubsk_search_list)"
  # Attendu : les entrees d'origine, dans le meme ordre, puis le trousseau dedie (avec ou sans le suffixe -db).
  if [ "$after" != "$before"$'\n'"$HUBSK_KEYCHAIN" ] && [ "$after" != "$before"$'\n'"${HUBSK_KEYCHAIN%-db}" ]; then
    "$HUBSK_SECURITY" list-keychains -d user -s "${entries[@]}" </dev/null >/dev/null 2>&1 || true
    die "liste de recherche inattendue apres l'ajout : entrees d'origine retablies" "verifier : security list-keychains -d user"
  fi
  note "Liste de recherche : trousseau dedie ajoute a la fin. Avant :"
  printf '%s\n' "$before" | sed 's/^/    /'
  note "  Apres :"
  printf '%s\n' "$after" | sed 's/^/    /'
}

offer_p12_removal() {
  local answer=""
  [ -n "$P12" ] && [ -f "$P12" ] || return 0
  read -r -p "Supprimer maintenant le fichier .p12 ($P12) ? [o/N] " answer || answer=""
  case "$answer" in
    o|O|oui|Oui|OUI) rm -f -- "$P12"; note "Fichier .p12 supprime." ;;
    *) note "RAPPEL : supprimer le fichier .p12 des que possible : rm \"$P12\"" ;;
  esac
}

do_install() {
  local created=0 first="" second="" p12_password="" count attempt imported=0 team secret=""
  export -n first second p12_password secret
  need_terminal
  [ "$(/usr/bin/id -u)" -ne 0 ] || die "ne pas lancer avec sudo"
  hubsk_paths || exit 1
  if [ -n "${1:-}" ]; then
    [ -f "$1" ] || die "fichier .p12 introuvable : $1"
    P12="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
    case "$P12" in
      "$HOME/Desktop/"*|"$HOME/Documents/"*|"$HOME/Library/Mobile Documents/"*|"$HOME/Library/CloudStorage/"*|"$HOME/hub-"*/*)
        note "ATTENTION : $P12 est dans un dossier synchronise ou dans le projet. Le supprimer des la fin de cette mise en place." ;;
    esac
  fi
  note "Trousseau dedie      : $HUBSK_KEYCHAIN"
  note "Fichier mot de passe : $HUBSK_SECRET"

  if [ -f "$HUBSK_KEYCHAIN" ] && [ -f "$HUBSK_SECRET" ]; then
    note "Mise en place existante : elle est completee et verifiee, rien n'est recree."
    [ ! -L "$HUBSK_DIR" ] && [ ! -L "$HUBSK_SECRET" ] || die "lien symbolique a la place du dossier ou du fichier du mot de passe" "le supprimer puis relancer"
    chmod 700 "$HUBSK_DIR" && chmod 600 "$HUBSK_SECRET"
    HUBSK_UNLOCKED=1
    hubsk_unlock || exit 1
  elif [ -f "$HUBSK_KEYCHAIN" ]; then
    note "Le trousseau dedie existe mais pas le fichier de son mot de passe."
    ask_secret first "Mot de passe de CE trousseau dedie (pas celui de votre session) : "
    HUBSK_UNLOCKED=1
    hubsk_security_i "unlock-keychain -p $(hubsk_quote "$first") $(hubsk_quote "$HUBSK_KEYCHAIN")" \
      || die "mot de passe refuse" "reessayer, ou /bin/bash scripts/setup-signing-keychain.sh uninstall puis install"
    prepare_secret_dir
    write_secret "$first"
    first=""
  else
    [ -n "$P12" ] || die "premiere mise en place : indiquer le fichier .p12 exporte" "voir l'en-tete de ce script, puis : /bin/bash scripts/setup-signing-keychain.sh install ~/identite.p12"
    note ""
    note "Choisissez un mot de passe NOUVEAU pour ce trousseau (12 a 128 caracteres sans accent)."
    note "JAMAIS celui de votre session ni un mot de passe utilise ailleurs : il sera enregistre dans un fichier de ce compte."
    ask_secret first "Nouveau mot de passe du trousseau dedie : "
    check_new_password "$first" || die "mot de passe refuse : 12 a 128 caracteres imprimables, sans accent"
    ask_secret second "Le meme, une seconde fois : "
    [ "$first" = "$second" ] || die "les deux saisies different : rien n'a ete cree"
    second=""
    hubsk_security_i "create-keychain -p $(hubsk_quote "$first") $(hubsk_quote "$HUBSK_KEYCHAIN")" || die "creation du trousseau refusee"
    [ -f "$HUBSK_KEYCHAIN" ] || die "le trousseau n'a pas ete cree"
    created=1
    HUBSK_UNLOCKED=1
    hubsk_security_i "unlock-keychain -p $(hubsk_quote "$first") $(hubsk_quote "$HUBSK_KEYCHAIN")" || die "deverrouillage du trousseau neuf refuse"
    prepare_secret_dir
    write_secret "$first"
    first=""
  fi

  # Verrouillage automatique : a la mise en veille et apres 30 minutes (filet si un reverrouillage n'a pas pu avoir lieu).
  "$HUBSK_SECURITY" set-keychain-settings -l -u -t 1800 "$HUBSK_KEYCHAIN" </dev/null || die "reglage du verrouillage automatique refuse"

  count="$(hubsk_identity_count)" || die "trousseau dedie illisible"
  if [ "$count" = "0" ]; then
    [ -n "$P12" ] || die "le trousseau dedie ne contient aucune identite : indiquer le fichier .p12" "/bin/bash scripts/setup-signing-keychain.sh install ~/identite.p12"
    for attempt in 1 2 3; do
      ask_secret p12_password "Mot de passe d'export du fichier .p12 : "
      # `-T /usr/bin/codesign` : seul codesign utilise la cle sans demande de confirmation.
      if hubsk_security_i "import $(hubsk_quote "$P12") -k $(hubsk_quote "$HUBSK_KEYCHAIN") -f pkcs12 -P $(hubsk_quote "$p12_password") -T /usr/bin/codesign"; then
        imported=1
        break
      fi
      note "Import refuse (mot de passe d'export incorrect, ou fichier .p12 illisible) - essai $attempt sur 3."
    done
    p12_password=""
    [ "$imported" = 1 ] || die "import impossible" "verifier le fichier et son mot de passe d'export, puis relancer la meme commande"
  elif [ -n "$P12" ]; then
    note "Le trousseau dedie contient deja une identite : le .p12 n'est pas reimporte (pour la remplacer : uninstall puis install)."
  fi

  if ! hubsk_inspect; then
    if [ "$created" = 1 ]; then
      # Le trousseau vient d'etre cree par cette execution : le retirer plutot que d'y garder autre chose que l'identite.
      "$HUBSK_SECURITY" delete-keychain "$HUBSK_KEYCHAIN" </dev/null >/dev/null 2>&1 || true
      rm -f "$HUBSK_SECRET"; rmdir "$HUBSK_DIR" 2>/dev/null || true
      HUBSK_UNLOCKED=0
      die "contenu du .p12 refuse : le trousseau cree a ete supprime" "reexporter la SEULE identite « Apple Development », puis relancer"
    fi
    exit 1
  fi

  # Liste de partition : autorise les outils Apple (codesign) a utiliser la cle sans boite de dialogue.
  IFS= read -r secret < "$HUBSK_SECRET" || true
  hubsk_security_i "set-key-partition-list -S apple-tool:,apple:,codesign: -s -k $(hubsk_quote "$secret") $(hubsk_quote "$HUBSK_KEYCHAIN")" \
    || die "pose de la liste de partition refusee"
  secret=""

  add_to_search_list

  # Verification finale par le meme chemin que les builds : verrouiller, rouvrir avec le mot de passe ENREGISTRE, signer.
  hubsk_end || exit 1
  hubsk_begin || exit 1
  team="$(team_of_project)"
  hubsk_trial_sign "$team" || exit 1
  hubsk_end || exit 1
  note ""
  note "OK : signature d'essai reussie avec l'identite du trousseau dedie, trousseau reverrouille."
  if [ -n "$team" ]; then note "     Equipe conforme a HUB_TEAM_ID de Config/Local.xcconfig."
  else note "ATTENTION : equipe non verifiee (pas de HUB_TEAM_ID dans Config/Local.xcconfig a cote de ce script)."; fi
  offer_p12_removal
}

do_check() {
  local team rc=0
  hubsk_paths || exit 1
  hubsk_begin || exit 1
  team="$(team_of_project)"
  hubsk_trial_sign "$team" || rc=1
  hubsk_end || rc=1
  [ "$rc" -eq 0 ] || exit 1
  note "OK : trousseau dedie en place (une identite « Apple Development », droits 0700/0600, liste de recherche) ; signature d'essai reussie ; reverrouille."
  [ -n "$team" ] || note "ATTENTION : equipe non verifiee (pas de HUB_TEAM_ID dans Config/Local.xcconfig)."
}

do_uninstall() {
  local answer="" before expected after line count=0
  local -a rest
  rest=()
  need_terminal
  hubsk_paths || exit 1
  note "Seront supprimes : $HUBSK_KEYCHAIN et $HUBSK_SECRET"
  note "Les autres trousseaux, dont le trousseau login et ses identites, ne sont pas touches."
  read -r -p "Tapez SUPPRIMER pour confirmer : " answer || answer=""
  [ "$answer" = "SUPPRIMER" ] || die "annule : rien n'a ete supprime"
  before="$(hubsk_search_list)" || die "liste de recherche illisible : rien n'a ete supprime"
  expected="$(printf '%s\n' "$before" | grep -vxF -e "$HUBSK_KEYCHAIN" -e "${HUBSK_KEYCHAIN%-db}" || true)"
  if [ -f "$HUBSK_KEYCHAIN" ]; then
    "$HUBSK_SECURITY" delete-keychain "$HUBSK_KEYCHAIN" </dev/null || die "suppression du trousseau refusee : rien d'autre n'a ete supprime"
  fi
  after="$(hubsk_search_list)"
  if [ "$after" != "$expected" ]; then
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      rest[$count]="$line"
      count=$((count + 1))
    done < <(printf '%s\n' "$expected")
    [ "$count" -gt 0 ] || die "liste de recherche inattendue" "verifier : security list-keychains -d user"
    "$HUBSK_SECURITY" list-keychains -d user -s "${rest[@]}" </dev/null >/dev/null || die "liste de recherche non retablie" "verifier : security list-keychains -d user"
    after="$(hubsk_search_list)"
    [ "$after" = "$expected" ] || die "liste de recherche inattendue" "verifier : security list-keychains -d user"
  fi
  rm -f "$HUBSK_SECRET" "$HUBSK_DIR"/.saisie.*
  if [ -d "$HUBSK_DIR" ]; then rmdir "$HUBSK_DIR" 2>/dev/null || note "ATTENTION : $HUBSK_DIR n'est pas vide, laisse en place."; fi
  note "OK : trousseau dedie et fichier du mot de passe supprimes. Liste de recherche :"
  printf '%s\n' "$after" | sed 's/^/    /'
  note "Pensez a supprimer tout fichier .p12 restant. Si le compte a pu etre compromis : revoquer le certificat (developer.apple.com)."
}

case "${1:-}" in
  install)   do_install "${2:-}" ;;
  check)     do_check ;;
  uninstall) do_uninstall ;;
  *)         awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; exit 2 ;;
esac
DONE=1
