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
# iOS Safari caches home-screen icons by URL: publish them under content-hashed names so a
# changed icon is always fetched fresh ("Add to Home Screen" otherwise keeps the old picture).
H=$(md5 -q build/web/index.apple-touch-icon.png 2>/dev/null || md5sum build/web/index.apple-touch-icon.png | cut -c1-32)
H=$(echo "$H" | cut -c1-8)
cp build/web/index.apple-touch-icon.png "build/web/apple-touch-icon-$H.png"
cp build/web/index.icon.png "build/web/icon-$H.png"
sed -i.bak -e "s|href=\"index.apple-touch-icon.png\"|sizes=\"180x180\" href=\"apple-touch-icon-$H.png\"|" \
  -e "s|href=\"index.icon.png\"|href=\"icon-$H.png\"|" build/web/index.html
rm -f build/web/index.html.bak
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
