# codemirror-native (spike)

CodeMirror's engine, ported to MoonBit, in a native macOS window drawn by
[gpui.mbt](https://github.com/gpui-mbt/gpui.mbt). Phase D6's first step: a
spike that proves the pieces fit before the view is built properly.

`spike/` wraps a `@headless.Editor` (document, commands, key maps, undo,
monospace layout) in a gpui.mbt `WindowView`. It draws each visible line as
one scene text item and the selections and cursors as quads, maps gpui key
events to CodeMirror key names (the `macDefault` map), and takes typed text
through AppKit's text input (`NSTextInputClient`, which also carries input
methods).

This directory is its own MoonBit workspace (`moon.work` names `../editor`,
`../portable` and `../vendor/gpui.mbt`), so the repository's main workspace
and CI do not build gpui.mbt.

## Build and run (macOS 13+, Xcode command-line tools)

```sh
git submodule update --init vendor/gpui.mbt
cd native
../vendor/gpui.mbt/script/build_macos_app.sh --root . --name CodeMirrorSpike \
  --bundle-id dev.codemirror.spike --package spike --run
```

`--smoke` instead runs a scripted session through gpui.mbt's test hooks
(keys posted to the window: four lines down, End, typing, Enter, Cmd-Z, three
Shift-Lefts) and saves a frame after each stage in `build/smoke/`.

## What the spike showed

- The engine drives a native window unchanged: motion, Home/End, Shift
  selection, typing through AppKit's text input, newline-and-indent and undo
  all behave as in the browser, and the monospace layout lines up with
  CoreText's Menlo glyphs.
- **Font (gpui.mbt change).** gpui.mbt drew scene text only in the system
  sans face. The submodule points at a local gpui.mbt branch,
  `codemirror/text-font-family`, that adds an optional `font_family` to scene
  text items (and color runs, for highlighting) and draws them on macOS; the
  spike draws in Menlo, colored by token. The branch is
  not upstream yet, so a fresh clone cannot fetch that commit until it is
  proposed and merged there.
- **Startup order.** Measuring text with CoreText before the AppKit host has
  started corrupted the system font state, and creating the window then
  crashed. Measure after `Host::start`.
- **Typed text** arrives only with text composition enabled for the window
  (`set_text_composition`); otherwise a window gets raw key presses only.
- gpui.mbt rasterizes every text item each frame (no glyph cache); its text
  items are single-line, at most 32 points and 4096 UTF-8 bytes, in grayscale.

## D6 plan

1. Upstream to gpui.mbt: the font family and color runs on scene text items
   (both done on the local branch `codemirror/text-font-family`, drawn on
   macOS; the spike uses them for Menlo and Go highlighting).
2. A native view package: line rendering from `Session::line_spans` with
   token colors, scrolling (viewport, scroll bars), mouse (click, drag
   selection, double/triple click), and preedit display for input methods.
3. Real text measurement for proportional fonts, wide characters and bidi,
   behind the `CommandHost` contract, replacing the monospace grid where
   needed.
4. A glyph or line raster cache if frame times demand it.
