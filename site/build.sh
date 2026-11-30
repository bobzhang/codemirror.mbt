#!/bin/sh
# Assemble the GitHub Pages demo in _site/. Needs upstream CodeMirror 5 in
# .repos/codemirror5 for the addon stylesheets.
set -e
out=_site
rm -rf "$out"
mkdir -p "$out/css/theme"
moon build --target js --release
cp site/index.html site/unicode-data-LICENSE.txt "$out/"
cp _build/js/release/build/bobzhang/codemirror/bundle/bundle.js "$out/codemirror.js"
cp css/codemirror.css "$out/css/"
cp css/theme/*.css "$out/css/theme/"
for f in fold/foldgutter.css hint/show-hint.css dialog/dialog.css \
         search/matchesonscrollbar.css scroll/simplescrollbars.css; do
  mkdir -p "$out/addon/$(dirname "$f")"
  cp ".repos/codemirror5/addon/$f" "$out/addon/$f"
done
touch "$out/.nojekyll"
echo "built $out"
