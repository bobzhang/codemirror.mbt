# CodeMirror 5 in MoonBit

A port of [CodeMirror 5](https://codemirror.net/5/) (v5.65.21) to
[MoonBit](https://www.moonbitlang.com/), compiled with MoonBit's JavaScript
backend. The editor core is a faithful, file-by-file translation of
`src/` from the upstream repository, and runs in the browser.

## Status

- **Editor core: complete.** Document model (B-tree of lines, marked text,
  bookmarks, line widgets, linked documents, undo history), highlighting
  engine, display (viewport rendering, measurement, bidi text, line
  wrapping, gutters, scrollbars), both input styles (hidden textarea and
  contenteditable), keymaps, commands, mouse/touch/drag-and-drop handling.
- **JavaScript-compatible API** (`jsapi` + `bundle`): a drop-in replacement
  for upstream's `lib/codemirror.js` (`window.CodeMirror`). Upstream modes,
  addons and keymaps written in JavaScript run unmodified on top of the
  MoonBit core.
- **Native MoonBit modes:** `xml` (XML/HTML), `css` (CSS, SCSS, Less, GSS),
  `javascript` (JavaScript, JSON, JSON-LD, TypeScript), `htmlmixed`,
  `python` (Python, Cython), `markdown`, `clike` (C, C++, Java, C#, Scala,
  Kotlin, GLSL, nesC, Objective-C/C++, Squirrel, Ceylon; extensible from
  JavaScript with hooks, as upstream's PHP and Dart modes do), `shell`,
  `ruby`, `swift`, and, generated from upstream's simple-mode definitions by
  `tools/extract_simple_modes.js`, `rust`, `wast`, `dockerfile`, `factor`,
  `nsis`, `handlebars`; `gfm`
  (Markdown plus a GitHub overlay), `d`, `stex` (LaTeX), `clojure`, `cypher`, `php` (HTML+PHP, with the PHP language as a clike dialect), `sql` (all 14 dialects).
- **Overlays and multiplexing:** `@mode.overlay_mode` and
  `@mode.multiplexing_mode` are native ports of `addon/mode/overlay.js` and
  `addon/mode/multiplex.js`.
- **Simple modes:** `mode/simple` is a native port of `addon/mode/simple.js`
  (state machines of regexp rules, nested modes, indentation).
  Other upstream modes are usable through the JavaScript API.
- **Themes:** all 65 upstream themes (`css/theme/`).

### Verification

The upstream test suite (`test/index.html`, 1485 tests covering the core,
documents, multiple selections, contenteditable, scrolling, comments,
search, keymaps, addons and ~40 modes) runs against this port:

| Page | What runs | Result |
| --- | --- | --- |
| `test/index.html` | MoonBit core + upstream JS modes/addons | 1481 / 1485 |
| `test/native.html` | MoonBit core + native MoonBit modes | 1481 / 1485 |
| `test/baseline.html` | upstream CodeMirror itself (from `src/`) | 1481 / 1485 |

The four failures (`core_move_bidi_*` ×2, `core_issue_4878`,
`scroll_movedown_resize`) are identical for upstream CodeMirror in the same
browser, i.e. they are environment-dependent, not port regressions.

## Layout

| Package | Contents |
| --- | --- |
| `js/` | JavaScript FFI: values, regular expressions, DOM bindings |
| `mode/` | Mode API: `StringStream`, `ModeState` trait, `Mode`, registry |
| `core/` | The editor (model, display, input, edit) |
| `modes/<name>/` | Native language modes |
| `jsapi/` | JS-compatible `CodeMirror` API (`api.js` glue, generated into `api_js.mbt` by `gen.py`) |
| `bundle/` | Entry point producing a `codemirror.js` replacement |
| `demo/` | Demo page using the MoonBit API directly |
| `css/` | `codemirror.css` and themes |
| `test/` | Pages running the upstream test suite |

## Building

```bash
moon build --target js
```

This produces `_build/js/debug/build/bundle/bundle.js` (the
`window.CodeMirror` replacement) and `_build/js/debug/build/demo/demo.js`.
Serve the repository root (e.g. `python3 -m http.server`) and open
`demo/index.html` or `test/index.html`. The test pages load upstream
sources from `.repos/codemirror5` (a checkout of the upstream repository).

## Using it from MoonBit

```moonbit
let cm = @core.Editor::create(
  parent_node,
  config={ "value": "let x = 1", "mode": "javascript", "lineNumbers": true },
)
cm.on("change", _ => println(cm.get_value()))
cm.replace_range("// hi\n", @core.Pos::new(0, 0))
```

Options are given as JSON, using CodeMirror's option names. Function-valued
options have typed setters (`set_extra_keys`, `set_line_number_formatter`,
…). Events are delivered as arrays of `EvArg`.

## Porting notes

- Modes: a mode's tokenizer, indenter and other state-dependent operations
  are methods on its state type (`ModeState` trait). Tokenizer/parser
  functions that upstream compares by identity are represented as enums.
- `CodeMirror.Pass` is the `Pass` error (raised by commands) or `None`
  (from `indent`).
- Old-IE and Presto-specific workarounds were dropped.
