#!/bin/sh
# Publish a fresh, single-threaded Godot release without source or stale files.
set -eu
cd "$(dirname "$0")"
repo=${1:?Usage: ./deploy-pages.sh owner/repo or ./deploy-pages.sh --check}
godot=${GODOT:-.tools/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
site="$work/site"
mkdir "$site"
if [ "$repo" != --check ]; then
    git init -q -b gh-pages "$site"
    git -C "$site" remote add origin "git@github.com:$repo.git"
    if git -C "$site" ls-remote --heads origin refs/heads/gh-pages > "$work/heads"; then
        if [ -s "$work/heads" ]; then
            git -C "$site" fetch --depth=1 origin gh-pages
            git -C "$site" checkout -q -B gh-pages FETCH_HEAD
            if [ ! -f "$site/.nojekyll" ] || [ ! -f "$site/index.pck" ]; then
                echo "Existing gh-pages branch does not look like a Relay export." >&2
                exit 1
            fi
            git -C "$site" rm -q -- .nojekyll 'index.*'
        fi
    else
        exit 1
    fi
fi
if [ -z "${GODOT:-}" ]; then
    python3 templates.py
fi
"$godot" --headless --export-release Web "$site/index.html"
for file in index.html index.js index.pck index.wasm; do
    test -s "$site/$file"
done
touch "$site/.nojekyll"
if [ "$repo" = --check ]; then
    du -sh "$site"
    exit 0
fi
git -C "$site" add .nojekyll index.*
if ! git -C "$site" diff --cached --quiet; then
    git -C "$site" -c user.name="Relay deployment" -c user.email="noreply@users.noreply.github.com" commit -qm "Publish Relay web release"
    git -C "$site" push origin HEAD:gh-pages
fi
