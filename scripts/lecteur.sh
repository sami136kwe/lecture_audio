#!/bin/bash
# Lecteur Studio : démarre / arrête tous les services en arrière-plan.
# Usage : scripts/lecteur.sh [start|stop|status|toggle] [xtts]
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
# Node installé via nvm ?
if ! command -v node >/dev/null 2>&1 && [ -s "$HOME/.nvm/nvm.sh" ]; then . "$HOME/.nvm/nvm.sh" >/dev/null 2>&1; fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
XTTS_DIR="${XTTS_DIR:-$HOME/Documents/human reader/lecteur-studio-xtts/xtts}"
URL="http://127.0.0.1:8787"
mkdir -p logs
ouvrir(){
  if [ -d "/Applications/Google Chrome.app" ]; then open -na "Google Chrome" --args --app="$URL"; else open "$URL"; fi
}

notifier(){ osascript -e "display notification \"$1\" with title \"Lecteur Studio\"" >/dev/null 2>&1; }
alerte(){ osascript -e "display alert \"Lecteur Studio\" message \"$1\"" >/dev/null 2>&1; }
pids_port(){ lsof -ti tcp:"$1" -sTCP:LISTEN 2>/dev/null; }
en_marche(){ curl -s -m 2 "$URL/api/health" >/dev/null 2>&1; }
attendre(){ for _ in $(seq 1 "$2"); do curl -s -m 2 "http://127.0.0.1:$1/$3" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }

arreter(){
  for port in 8787 8788 8789; do
    p=$(pids_port $port); [ -n "$p" ] && kill $p 2>/dev/null
  done
  sleep 1
  for port in 8787 8788 8789; do
    p=$(pids_port $port); [ -n "$p" ] && kill -9 $p 2>/dev/null
  done
  notifier "Services arrêtés."
}

demarrer(){
  [ -x kokoro/venv/bin/python ] || { alerte "kokoro/venv introuvable. Voir SCRIPT.MD (Installation)."; exit 1; }
  command -v node >/dev/null || { alerte "Node.js introuvable (brew install node)."; exit 1; }
  for port in 8787 8788; do p=$(pids_port $port); [ -n "$p" ] && kill $p 2>/dev/null; done
  sleep 1
  notifier "Démarrage… (Kokoro peut prendre quelques secondes)"
  ( cd kokoro && nohup ./venv/bin/python kokoro_server.py > ../logs/kokoro.log 2>&1 & )
  if [ "$1" = "xtts" ] && [ -d "$XTTS_DIR" ]; then
    p=$(pids_port 8789); [ -n "$p" ] && kill $p 2>/dev/null
    ( cd "$XTTS_DIR" && XTTS_PORT=8789 nohup ./venv/bin/python xtts_server.py > "$ROOT/logs/xtts.log" 2>&1 & )
  fi
  if ! attendre 8788 180 health; then
    alerte "Kokoro ne répond pas. Voir logs/kokoro.log"; arreter; exit 1
  fi
  ( nohup node server.mjs > logs/app.log 2>&1 & )
  if ! attendre 8787 30 api/health; then
    alerte "L'app ne démarre pas. Voir logs/app.log"; exit 1
  fi
  ouvrir
}

case "${1:-toggle}" in
  start)  en_marche && ouvrir || demarrer "$2" ;;
  stop)   arreter ;;
  status) en_marche && echo "en marche" || echo "arrêté" ;;
  toggle)
    if en_marche; then
      rep=$(osascript -e 'button returned of (display dialog "Lecteur Studio est déjà en marche." buttons {"Tout arrêter", "Ouvrir"} default button "Ouvrir" with title "Lecteur Studio")' 2>/dev/null)
      case "$rep" in
        "Tout arrêter") arreter ;;
        "Ouvrir") ouvrir ;;
      esac
    else
      demarrer "$2"
    fi ;;
esac
