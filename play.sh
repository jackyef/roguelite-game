#!/bin/sh
set -eu
cd "$(dirname "$0")"
godot=.tools/Godot.app/Contents/MacOS/Godot
case "${1:-web}" in
  native) exec "$godot" ;;
  test) exec "$godot" --headless --fixed-fps 60 --script smoke.gd ;;
esac
mkdir -p web
touch web/.gdignore
python3 templates.py
"$godot" --headless --export-release Web web/index.html
echo "Open http://127.0.0.1:8060"
exec python3 -m http.server 8060 --bind 127.0.0.1 --directory web
