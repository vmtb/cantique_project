#!/bin/sh
# Rafraîchit la copie des cantiques livrée avec l'app (assets/data/cantiques.json).
# À lancer avant chaque publication sur les stores : ./tool/snapshot_cantiques.sh
set -eu
cd "$(dirname "$0")/.."
OUT=assets/data/cantiques.json
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
curl -fsS -X POST \
  -H "auth: gxey9ui8konpsB0QZFKy3KYk1Ct1LF" \
  -d active=1 \
  https://cantiquejjc.vvfinances.com/api/cantique/where -o "$TMP"
COUNT=$(python3 -I -c "import json,sys;d=json.load(open(sys.argv[1]));assert isinstance(d,list) and d;print(len(d))" "$TMP") || {
  echo "Réponse invalide du serveur : $OUT n'a pas été modifié." >&2
  exit 1
}
mv "$TMP" "$OUT"
trap - EXIT
echo "$COUNT cantiques enregistrés dans $OUT"
