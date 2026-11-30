#!/bin/sh
# Assemble the GitHub Pages demo in _site/. Needs upstream CodeMirror 5 in
# .repos/codemirror5 for the addon stylesheets.
set -e
out=_site
rm -rf "$out"
mkdir -p "$out/css/theme"
package=bundle
if [ -f editor/moon.mod ]; then package=editor/bundle; fi
artifacts=$(moon build "$package" --target js --release --output-json)
bundle=$(printf '%s\n' "$artifacts" | jq -er 'select(.["$message_type"] == "artifact" and .package == "bobzhang/codemirror/bundle") | .path')
cp site/index.html site/unicode-data-LICENSE.txt "$out/"
cp "$bundle" "$out/codemirror.js"
cp css/codemirror.css "$out/css/"
cp css/theme/*.css "$out/css/theme/"
for f in fold/foldgutter.css hint/show-hint.css dialog/dialog.css \
         search/matchesonscrollbar.css scroll/simplescrollbars.css; do
  mkdir -p "$out/addon/$(dirname "$f")"
  cp ".repos/codemirror5/addon/$f" "$out/addon/$f"
done
touch "$out/.nojekyll"
echo "built $out"
