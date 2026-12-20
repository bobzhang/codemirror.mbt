# codemirror-native (spike)

CodeMirror's engine, ported to MoonBit, in a native macOS window drawn by
[gpui.mbt](https://github.com/gpui-mbt/gpui.mbt). Phase D6's first step: a
spike that proves the pieces fit before the view is built properly.

`view/` is the editor's view on gpui.mbt, portable (js, native, wasm-gc) and
tested without a window. An `EditorView` shows a `@headless.Editor`
(document, commands, key maps, undo, monospace layout) in a scrolled
viewport:

- **Painting** into a scene: a gutter with line numbers, the selections, each
  visible line as text items colored by token (color runs from the
  highlighter's spans), and the cursors. Tabs are drawn as spaces to the
  layout's stops; wide characters (CJK, fullwidth forms, emoji), which the
  layout gives two cells and fonts draw at their own widths, are items of
  their own at their cells; text past the view's right edge is not drawn.
- **Keys** by CodeMirror's names (the `macDefault` map), and committed text.
- **Input methods** as upstream's textarea input: the text being composed is
  document text (origin `*compose`, so one undo removes a composition),
  underlined, and replaced as the input method changes it, until it commits
  or cancels.
- **Mouse** selection as upstream's `leftButtonSelect`: click, Shift-click to
  extend, Cmd-click to add a range (or remove a cursor), double and triple
  clicks for words and lines, Alt for a rectangle, and dragging by the same
  unit. Dragging selected text to move it is not supported. As upstream, a
  drag after a Cmd-click that removed a cursor replaces the range at the
  removed cursor's index.
- **Scrolling** by the wheel (both axes), by overlay scroll bars (drag a
  thumb, or press the track to page), and while a drag holds the pointer
  above or below the view (20 every 50 ms, as upstream; the host calls
  `tick` with its clock). The viewport (the text area less the bars shown)
  lives in the headless editor and the offsets in the document, so page
  motion scrolls with the cursor, and what an operation asks to show (the
  cursor, as upstream's `ensureCursorVisible`, a changed range on undo, the
  top after `setValue`) is scrolled into view when it ends, as upstream's
  `calculateScrollPos` does on both axes. The widest line is tracked as
  upstream's `display.maxLine`.

- **Folding.** Each row is a visual line: the text before a collapsed
  range, its replacement (`replaced_text`, "↔" for folds) on a light box,
  and the text after it, laid out by the headless editor so the cursor,
  clicks, motion and scrolling step over folds. The fold finders are
  portable (`portable/syntax/fold/cm5`: brace, import, include, indent, comment,
  markdown; the mode's `fold` property picks them), with upstream's fold
  commands (`toggleFold`, `foldAll`, ...). An optional fold gutter shows ▾
  where a fold can start and ▸ where one does; a click toggles it, and a
  click in the gutter never moves the cursor, as upstream.

`spike/` is the shell: it puts the view in a gpui.mbt window, passes it the
window's events and size, presents what it paints, and takes typed text
through AppKit's text input (`NSTextInputClient`, which also carries input
methods).

This directory is its own MoonBit workspace (`moon.work` names `../editor`,
`../portable` and `../vendor/gpui.mbt`), so the repository's main workspace
and CI `build` job do not build gpui.mbt (a separate `native-view` CI job
tests `view/` on JS, Native, and Wasm-GC and type-checks `spike/`).
`native/script/macos_text_prebuild.mbtx` mirrors
`vendor/gpui.mbt/script/macos_text_prebuild.mbtx` because MoonBit resolves
gpui's prebuild script path relative to the workspace root (`native/`).

## Build and run (macOS 13+, Xcode command-line tools)

```sh
git submodule update --init vendor/gpui.mbt
cd native
../vendor/gpui.mbt/script/build_macos_app.sh --root . --name CodeMirrorSpike \
  --bundle-id dev.codemirror.spike --package spike --run
```

`--smoke` instead runs a scripted session through gpui.mbt's test hooks
(keys, clicks and compositions posted to the window: four lines down, End,
typing, Enter, Cmd-Z, three Shift-Lefts, a click, composing "你好", a double
and a triple click, two PageDowns, End on a long line, a fold by Ctrl-Q and
one from the fold gutter) and saves a frame after each stage in
`build/smoke/`. The test hooks post plain clicks only; modifiers, drags,
scroll bars and the wheel are covered by the view's tests.

## What the spike showed

- The engine drives a native window unchanged: motion, Home/End, Shift
  selection, typing through AppKit's text input, newline-and-indent and undo
  all behave as in the browser, and the monospace layout lines up with
  CoreText's Menlo glyphs.
- **gpui.mbt fork.** The submodule follows the `codemirror` branch of a fork,
  [bobzhang/gpui.mbt](https://github.com/bobzhang/gpui.mbt), which carries
  what the editor needs on top of upstream's gpui.mbt (remote `upstream` in
  the submodule).
- **Font (gpui.mbt change).** gpui.mbt drew scene text only in the system
  sans face. The fork adds an optional `font_family` to scene text items
  (and color runs, for highlighting) and draws them on macOS; the spike
  draws in Menlo, colored by token.
- **Startup order.** Measuring text with CoreText before the AppKit host has
  started corrupted the system font state, and creating the window then
  crashed. Measure after `Host::start`.
- **Typed text** arrives only with text composition enabled for the window
  (`set_text_composition`); otherwise a window gets raw key presses only.
- gpui.mbt rasterizes every text item each frame (no glyph cache); its text
  items are single-line, at most 32 points and 4096 UTF-8 bytes, in grayscale.
- **Control shortcuts (gpui.mbt change).** With text input on, gpui.mbt
  offered every key to AppKit's text system, which drops Control chords it
  does not bind (such as ⌃Q): the branch passes those on as key presses.
- **Toolchain.** moon 0.1.20261207 wants packages that configure `link` to
  declare `pkgtype`; the gpui.mbt branch declares its four as libraries.
- gpui.mbt reports AppKit's `scrollingDeltaY` as is: pixels from a trackpad,
  but lines from a wheel that has no precise deltas, which then scrolls a
  pixel per line.

## D6 plan

1. gpui.mbt changes (the font family and color runs on scene text items,
   Control chords, the toolchain's `pkgtype`): kept on the fork's
   `codemirror` branch; the fork can be published as a module of its own.
2. A native view package (`view/`): painting with token colors, scrolling
   (both axes, scroll bars, autoscroll), mouse selection, input-method
   composition and code folding are done.
3. Real text measurement for proportional fonts, wide characters and bidi,
   behind the `CommandHost` contract, replacing the monospace grid where
   needed.
4. A glyph or line raster cache if frame times demand it.
