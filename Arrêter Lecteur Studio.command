#!/bin/bash
"$(dirname "$0")/scripts/lecteur.sh" stop
echo "Lecteur Studio arrêté."
osascript -e 'tell application "Terminal" to close front window' >/dev/null 2>&1 &
exit 0
