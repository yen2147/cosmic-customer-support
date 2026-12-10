#!/bin/sh
# Exports the Web build and publishes it to the gh-pages branch of origin.
# Usage: sh tools/deploy_web.sh        (needs: godot 4.7 + web export templates, git remote "origin")
set -e
cd "$(dirname "$0")/.."
sh tools/run_tests.sh > /dev/null
mkdir -p build/web && touch build/.gdignore
godot --headless --path . --export-release "Web" build/web/index.html
rm -f build/web/*.import
touch build/web/.nojekyll
# Extra static web games kept in extras/ (ignored by Godot) are published next to the Godot build
for d in extras/*/; do
  [ -d "$d" ] || continue
  rm -rf "build/web/$(basename "$d")"
  cp -R "$d" "build/web/$(basename "$d")"
done
REMOTE=$(git remote get-url origin)
TMP=$(mktemp -d)
cp -R build/web/. "$TMP/"
cd "$TMP"
git init -q -b gh-pages
git add -A
git -c user.name="$(git -C "$OLDPWD" config user.name)" -c user.email="$(git -C "$OLDPWD" config user.email)" \
  commit -q -m "Deploy web build $(date -u +%Y-%m-%dT%H:%MZ)"
git push -q -f "$REMOTE" gh-pages
cd - > /dev/null
rm -rf "$TMP"
echo "Deployed to gh-pages."
