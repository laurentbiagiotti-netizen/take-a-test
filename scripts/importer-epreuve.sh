#!/usr/bin/env bash
# Crée une épreuve sur exam.cybersup.ai à partir d'un fichier d'épreuve, par l'API.
# La clé d'API et son secret de signature sont demandés une fois (saisie masquée) et rangés
# dans ~/.cybersup-exam-api (droits 600), hors du projet : ils ne sont jamais affichés ni déployés.
#
# Usage : ./scripts/importer-epreuve.sh supabase/seed/admission-2026/b2.cybersup-exam.json
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[ $# -ge 1 ] && [ -f "$1" ] || { echo "Usage : $0 fichier.cybersup-exam.json"; exit 1; }
CONF="$HOME/.cybersup-exam-api"
if [ ! -f "$CONF" ]; then
  echo "Il faut une clé d'API avec le droit « tests:write », créée par un administrateur :"
  echo "  https://exam.cybersup.ai/admin/api  (la clé et le secret ne s'affichent qu'une fois)"
  printf "Clé d'API (commence par cxk_) : "; read -rs KEY; echo
  printf "Secret de signature : "; read -rs SEC; echo
  KEY="$(printf '%s' "$KEY" | tr -d '[:space:]')"; SEC="$(printf '%s' "$SEC" | tr -d '[:space:]')"
  case "$KEY" in cxk_*) ;; *) echo "Ce n'est pas une clé d'API Cybersup Exam. Rien n'a été enregistré."; exit 1 ;; esac
  [ "${#SEC}" -ge 16 ] || { echo "Secret trop court. Rien n'a été enregistré."; exit 1; }
  umask 077
  printf 'CX_API_KEY=%s\nCX_SIGNING_SECRET=%s\n' "$KEY" "$SEC" > "$CONF"
  unset KEY SEC
  echo "Clé rangée dans $CONF."
fi
set -a; . "$CONF"; set +a
export CX_API_URL="${CX_API_URL:-https://exam.cybersup.ai}"
if ! node scripts/importer-epreuve.mjs "$@"; then
  echo "Si la clé est refusée (401 ou 403), supprimez $CONF et relancez pour en saisir une autre."
  exit 1
fi
