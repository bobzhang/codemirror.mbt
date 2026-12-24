# CodeMirror 5 in MoonBit

[![CI](https://github.com/bobzhang/codemirror.mbt/actions/workflows/ci.yml/badge.svg)](https://github.com/bobzhang/codemirror.mbt/actions/workflows/ci.yml)

A port of [CodeMirror 5](https://codemirror.net/5/) (v5.65.21) to
[MoonBit](https://www.moonbitlang.com/), compiled with MoonBit's JavaScript
backend. The editor core is a faithful, file-by-file translation of
`src/` from the upstream repository, and runs in the browser.

Try the editor in your browser with 24 editable examples, all themes and
the main addons. The examples include MoonBit, Pug, Vue and Markdown with
YAML front matter. [Live demo](https://bobzhang.github.io/codemirror.mbt/)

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
- **Native MoonBit modes** (120 of upstream's 121, in `editor/modes/`):
  `apl`, `asciiarmor`, `asn1`, `asterisk`, `brainfuck`, `clike`, `clojure`, `cmake`, `cobol`, `coffeescript`, `commonlisp`, `crystal`, `css`, `cypher`, `d`, `diff`, `django`, `dockerfile`, `dtd`, `dylan`, `ebnf`, `ecl`, `eiffel`, `elm`, `erlang`, `factor`, `fcl`, `forth`, `fortran`, `gas`, `gfm`, `gherkin`, `go`, `groovy`, `haml`, `handlebars`, `haskell`, `haskell-literate`, `haxe`, `htmlembedded`, `htmlmixed`, `http`, `idl`, `javascript`, `jinja2`, `jsx`, `julia`, `livescript`, `lua`, `markdown`, `mathematica`, `mbox`, `mirc`, `mllike`, `modelica`, `mscgen`, `mumps`, `nginx`, `nsis`, `ntriples`, `octave`, `oz`, `pascal`, `pegjs`, `perl`, `php`, `pig`, `powershell`, `properties`, `protobuf`, `pug`, `puppet`, `python`, `q`, `r`, `rpm`, `rst`, `ruby`, `rust`, `sas`, `sass`, `scheme`, `shell`, `sieve`, `slim`, `smalltalk`, `smarty`, `solr`, `soy`, `sparql`, `spreadsheet`, `sql`, `stex`, `stylus`, `swift`, `tcl`, `textile`, `tiddlywiki`, `tiki`, `toml`, `tornado`, `troff`, `ttcn`, `ttcn-cfg`, `turtle`, `twig`, `vb`, `vbscript`, `velocity`, `verilog`, `vhdl`, `vue`, `wast`, `webidl`, `xml`, `xquery`, `yacas`, `yaml`, `yaml-frontmatter`, `z80`.
  Notes: `clike` covers C, C++, Java, C#, Scala, Kotlin, GLSL, nesC,
  Objective-C/C++, Squirrel, Ceylon, PHP and Dart, and accepts JavaScript hooks
  (as upstream's Dart mode uses them). `sql` covers all 14 dialects. The
  bundled editor and standalone callers share the MoonBit tokenizers. The
  browser demo loads these bundled modes. The pinned upstream JavaScript
  modes serve as a regression reference.
- **A MoonBit mode** (`editor/modes/moonbit`, MIME `text/x-moonbit`), which isn't
  part of upstream. Its editor and standalone tokenizers share the MoonBit
  implementation on JS, Native, and Wasm GC. It recognizes keywords, types,
  definitions, labelled arguments (`x~`, `y?`), `@pkg` qualifiers,
  attributes, numbers, `//` and `///|` comments, strings with nested `\{...}`
  interpolation, and `#|` / `$|` multiline strings. Indentation follows
  brackets, with folding, comment toggling and bracket closing configured.
- **Modes for Rocq and Jasmin**, also not part of upstream, and sharing their
  tokenizers in the same way. `editor/modes/rocq` (MIME `text/x-rocq` and
  `text/x-coq`) reads a script by sentences, as the Rocq prover does: words
  are commands, tactics or names depending on where they are. It knows nested
  comments, qualified and Unicode names, bullets, attributes, notations, Ltac
  and ssreflect, and indents proofs by their bullets. `editor/modes/jasmin`
  (MIME `text/x-jasmin`) follows the lexer of the Jasmin compiler: nested
  comments, annotations, storage classes, intrinsics, size casts and signed
  operators.
- **A small editor for web pages** (`editor/embed`): an ES module with the
  editor core, the Rocq and Jasmin modes and a handful of functions that use
  text offsets (`create`, `get_value`, `on_change`, `mark`, …). Minified and
  gzipped it takes 106 kB. It leaves out the CodeMirror 5 JavaScript API and
  the addons.
- **The portable highlighting engine** (`portable/syntax`), which runs on
  JS, Native and Wasm GC, from inside the editor: the mode `native`
  (`editor/native_mode`) highlights a language from a `@syntax.Registry`,
  as in `{ name: "native", language: "moonbit" }`, borrowing comment syntax
  and folding from the CodeMirror mode named by its `like` option. The
  browser demo uses it by default, with a switch back to CodeMirror 5.
  It also highlights Typst, which has no CodeMirror 5 mode.
- **Native MoonBit addons** (all of upstream's `addon/` scripts, in
  `addon/<group>/`): `comment` (comment, continuecomment), `dialog`,
  `display` (autorefresh, fullscreen, panel, placeholder, rulers), `edit`
  (closebrackets, closetag, continuelist, matchbrackets, matchtags,
  trailingspace), `fold` (foldcode, foldgutter, brace/comment/indent/markdown/xml
  folding), `hint` (show-hint, anyword, css, html, javascript, sql, xml),
  `lint` (lint plus the javascript, css, html, json, yaml and coffeescript
  linter wrappers), `merge`, `mode` (overlay, multiplex, simple, loadmode),
  `runmode` (runmode, colorize), `scroll` (annotatescrollbar, scrollpastend,
  simplescrollbars), `search` (search, searchcursor, jump-to-line,
  match-highlighter, matchesonscrollbar), `selection` (active-line,
  mark-selection, selection-pointer), `tern` and `wrap` (hardwrap). Each one
  registers the same options, commands, helpers and `CodeMirror.*` functions
  as its upstream script, so JavaScript code using them is unchanged.
  External libraries stay external: lint wraps JSHint, CSSLint and so on,
  merge uses `diff_match_patch`, and tern uses the Tern server.
  `addon/tern/worker.js` stays a plain script: it runs Tern in a Web Worker
  and never touches CodeMirror.
- **Overlays and multiplexing:** `@mode.overlay_mode` and
  `@mode.multiplexing_mode` are native ports of `addon/mode/overlay.js` and
  `addon/mode/multiplex.js`.
- **Simple modes:** `mode/simple` is a native port of `addon/mode/simple.js`
  (state machines of regexp rules, nested modes, indentation).
- **Themes:** all 65 upstream themes (`css/theme/`).

### Verification

The upstream test suite (`test/index.html`, 1485 tests covering the core,
documents, multiple selections, contenteditable, scrolling, comments,
search, keymaps, addons and ~40 modes) runs against this port:

| Page | What runs | Result |
| --- | --- | --- |
| `test/index.html` | MoonBit core + upstream JS modes/addons | 1481 / 1485 |
| `test/native.html` | MoonBit core + native MoonBit modes and addons | 1481 / 1485 |
| `test/baseline.html` | upstream CodeMirror itself (from `src/`) | 1481 / 1485 |

The four failures (`core_move_bidi_*` ×2, `core_issue_4878`,
`scroll_movedown_resize`) are identical for upstream CodeMirror in the same
browser, i.e. they are environment-dependent, not port regressions.

Beyond the upstream suite, `test/addon_cases.js` drives every native addon
through scripted scenarios (typing, commands, dialogs, hints, folding,
merge views, a fake Tern server, ...) and records the results. Running it on
`test/native.html` and on `test/baseline.html` (which loads upstream's addon
scripts) and comparing the two transcripts with `diffTranscript` gives
identical output.

`test/ci.mjs` runs all of this headless with Playwright (CI does so on
every push): the port's pages may only fail tests that upstream also fails,
and the addon transcripts must match.

### Markdown tokenization

The editor resolves fenced languages synchronously from the registered modes
when it reads an opening fence. Standalone Markdown includes JavaScript,
TypeScript, JSON, JSON-LD, CSS dialects and HTML. Pass `resolve_fence` to
`@markdown.State::new` to supply a stateful tokenizer for another language.
An unknown language receives Markdown’s code style. Emphasis uses the
punctuation ranges from the pinned CodeMirror 5.65.21 Markdown mode, which
examines a single UTF-16 code unit on either side of the delimiter.

### Known differences

- **Unicode line separators in TOML strings.** The tokenizer consumes U+2028
  and U+2029 inside a quoted string. The upstream scanner can stall when it
  starts a string chunk on either character.

- **Markdown closing fences.** A closing fence starts at the logical line
  indentation, up to three columns beyond the current list indentation. Each
  indentation space counts as one column and each tab counts as four,
  regardless of the tab’s position.
  Inside a `~~~javascript` block, `x;~~~` stays JavaScript, so the following
  `*after*` is still JavaScript. CodeMirror 5 can close the block after the
  semicolon and highlight `after` as Markdown emphasis.

- **Incomplete troff color escapes.** While typing `\m[red`, the tokenizer
  highlights the unfinished escape through the end of the line. CodeMirror 5
  stops after the first character of the unclosed color name.

- **IDL names and operators.** The IDL tokenizer looks up whole identifiers.
  `ENDé` is one variable and `QUERY_IMAGE` is a builtin. A completion hint
  such as `query_*` is kept literally in the hint list. Word operators such
  as `AND`, `MOD` and `EQ` receive operator highlighting.

- **Tabs in Slim embedded blocks.** CodeMirror 5 uses the block’s indentation
  in display columns as a UTF-16 string offset. When a tab supplies several
  columns, that can skip source text or pass a negative position to a nested
  mode. Slim and Pug in this port resolve block indentation on each line using
  the configured tab size. For example, a tab-indented `var` in a four-column
  Markdown Go fence highlights as one Go keyword.

- **CMake commands and numbers.** The mode recognizes a command from its
  identifier before an opening parenthesis. This keeps a line such as
  `#name(a)` entirely within a comment and recognizes one-letter names.
  A run of decimal digits gets one `number` span. CodeMirror
  5 emits a callback per digit and repeats its command lookahead at each digit.
  Grouping the digits keeps the same highlighting and scans long numbers in
  linear time.

- **RPM changelog email candidates.** When a run of ASCII email-local
  characters has no valid domain, the standalone line tokenizer emits the
  whole run with no style. Every suffix reaches the same delimiter. The
  editor preserves single-unit callbacks so embedded modes can recognize
  their own anchored delimiters at every position.

- **Position identity.** Upstream's `clipPos` returns an in-range position
  object unchanged, so `getCursor()`, `listSelections()` and similar calls
  can hand back the very `{line, ch}` object passed to `setSelection` and
  friends. This port always returns fresh `CodeMirror.Pos` objects (with
  `sticky: null`). The difference only shows when comparing a result with
  `===` against the object you passed in, or when serializing it and
  expecting no `sticky` key. Fresh objects also keep later changes to your
  own object from silently affecting the editor's selection.

- **Documents with a nonzero first line.** `posFromIndex(0)` returns the
  start of the document's first line. CodeMirror 5's `posFromIndex` passes
  the absolute first line number to a tree walk that expects a relative
  index, which can skip the initial lines. The MoonBit editor counts from
  the start of the document for both offset conversions.

## Layout

The workspace has two sibling modules. `portable/` contains the cross-platform
language library. The packages below are relative to `editor/`. The top-level
`css`, `demo`, `site` and `test` links preserve the browser URLs used in a checkout.

| Package | Contents |
| --- | --- |
| `js/` | JavaScript FFI: values, regular expressions, DOM bindings |
| `mode/` | Mode API: `StringStream`, `ModeState` trait, `Mode`, registry |
| `core/` | The editor (model, display, input, edit) |
| `modes/<name>/` | Native language modes |
| `addon/<group>/` | Native addons |
| `jsapi/` | JS-compatible `CodeMirror` API (`api.js` glue, generated into `api_js.mbt` by `gen.py`) |
| `native_mode/` | The mode `native`: highlights with a tokenizer from the portable engine (`portable/syntax`) |
| `bundle/` | Entry point producing a `codemirror.js` replacement, with the mode `native` for the demo's languages (`bundle/languages`) |
| `embed/` | A small editor for web pages, as an ES module |
| `demo/` | Demo page using the MoonBit API directly |
| `css/` | `codemirror.css` and themes |
| `test/` | Pages running the upstream test suite |

## Installing

```bash
moon add bobzhang/codemirror
```

The editor targets JavaScript (`--target js`). Portable tokenizers support
JavaScript, Native, and Wasm GC. The repository's `moon.work` connects
the editor to the standalone [language module](portable/README.md).
All 123 language modes share their tokenizers across the three backends.
Standalone clients can import `"bobzhang/codemirror-lang" @highlight` and
call `@highlight.tokenize(language, source)`. Existing editor mode packages
re-export the corresponding portable types and functions.

With the editor installed, import `bobzhang/codemirror/modes/go` in your
`moon.pkg` to tokenize Go source. For a standalone client, run
`moon add bobzhang/codemirror-lang` and import `bobzhang/codemirror-lang/modes/go`.

```moonbit
let lines = @go.tokenize("package main\r\n变量😀x++")
let token = lines[1][0] // text "变量😀x", style Some("variable"), offsets 0..5
```

Token offsets are UTF-16 code units relative to each line. For incremental
input, keep a `@go.State::new()` across lines. Call `state.indent(line)`
before `state.tokenize_line(line)` to compute indentation from the preceding lines.

Import `bobzhang/codemirror/modes/diff` or `bobzhang/codemirror/modes/properties`
for `@diff.tokenize(text)` or `@properties.tokenize(text)`. Both return one array
of spans per line. For incremental input, call `@diff.tokenize_line(line)` or
reuse a `@properties.State::new()` across calls to `state.tokenize_line(line)`.

Import `bobzhang/codemirror/modes/pascal` for `@pascal.tokenize(text)`.
For incremental Pascal highlighting, reuse a `@pascal.State::new()` across
calls to `state.tokenize_line(line)` so block comments and continued strings
carry over to the next line.

Fortran (`bobzhang/codemirror/modes/fortran`), CMake (`bobzhang/codemirror/modes/cmake`),
Brainfuck (`bobzhang/codemirror/modes/brainfuck`), TOML (`bobzhang/codemirror/modes/toml`),
ASCII Armor (`bobzhang/codemirror/modes/asciiarmor`), HTTP (`bobzhang/codemirror/modes/http`),
and Mathematica (`bobzhang/codemirror/modes/mathematica`) provide the same `tokenize(text)`,
`State::new()` and `state.tokenize_line(line)` entry points.

IDL (`bobzhang/codemirror/modes/idl`), troff (`bobzhang/codemirror/modes/troff`),
Protocol Buffers (`bobzhang/codemirror/modes/protobuf`), N-Triples/N-Quads
(`bobzhang/codemirror/modes/ntriples`), and MUMPS (`bobzhang/codemirror/modes/mumps`)
tokenize each line independently.
Each provides `tokenize(text)` for a document and `tokenize_line(line)` for one line.

GNU assembler (`bobzhang/codemirror/modes/gas`) defaults to x86.
Pass `architecture="arm"` or `architecture="armv6"` to `State::new` or `tokenize`
to use the ARM registers, immediate operands, and comment syntax.

The editor and standalone tokenizers take well-formed UTF-16 source text.
Each standalone span has a style and half-open UTF-16 offsets into the original
line. Its endpoints are Unicode scalar boundaries. In `k=😀x`, Properties
returns one span from 2 to 4 for the emoji. The JS editor preserves CodeMirror
5’s two one-code-unit callbacks for that same input.

## Building

```bash
moon build --target js
```

The build prints the paths to `bundle.js` (the `window.CodeMirror` replacement)
and `demo.js`. The demo and test pages support both workspace and single-module builds.
Serve the repository root (e.g. `python3 -m http.server`) and open
`demo/index.html` or `test/index.html`. The test pages load upstream
sources from `.repos/codemirror5` (a checkout of the upstream repository).
For a checkout without symlinks, open `editor/demo/index.html?workspace` or
`editor/test/index.html?workspace` from the same server. Put the upstream test checkout
in `editor/.repos/codemirror5` when using the latter URL.

## Using it from MoonBit

```moonbit
let cm = @core.Editor::create(
  parent_node,
  config={ "value": "let x = 1", "mode": "javascript", "lineNumbers": true },
)
cm.on("change", _ => println(cm.get_value()))
cm.replace_range("// hi\n", @selection.Pos::new(0, 0))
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

### Enum constructors in existing mode imports

Existing mode packages re-export the language library’s enum types. Use the
fully qualified constructor name, such as `@javascript.Dialect::TypeScript`, in
expressions and patterns. This replaces `@javascript.TypeScript`. The old and
new package paths refer to the same `Dialect` type.

Document positions and ranges come from the cross-platform
[`bobzhang/codemirror/selection`](editor/selection/README.mbt.md) package, which
callers import directly (`@selection.Pos`, `@selection.Range`,
`@selection.Sticky::Before`, `@selection.cmp`). The editor does not re-export
them.
