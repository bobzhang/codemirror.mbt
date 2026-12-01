# Cross-platform editor handoff

**Resume from `main`. The plan changed on 2026-12-01: extract the browser editor's existing document model into the portable `bobzhang/codemirror/model` package, instead of growing the standalone `text.Document` until it can replace it.** The browser editor keeps running on the extracted code at every step, so upstream's browser suite keeps checking it and CodeMirror 5's semantics (including linked documents) are preserved. Work in two phases: first reshape `editor/core` in place with semantics-preserving refactors, then move whole files. `editor/model` exists and holds the bidi algorithm (#169). Phase A is done (steps 1–7). `editor/mode` builds on all three targets (10a–10c below). Next: Phase B. The plan for steps 5–9 was revised with a Codex `xhigh` review of the code on 2026-12-01.

## What has landed

| Area | Current state | Where to start |
| --- | --- | --- |
| Language modes | The browser and standalone callers share MoonBit tokenizers. The language module exposes 121 modes by name on JS, Wasm-GC and Native. | [Language library](portable/README.md) · [Mode lookup](portable/highlight.mbt) |
| Positions and selections | Both document implementations use the cross-platform selection package. It exposes UTF-16 positions, directed ranges, replacement mapping, clipping and offset conversion. | [Selection guide](editor/selection/README.mbt.md) · [Public API](editor/selection/pkg.generated.mbti) |
| Document model | `bobzhang/codemirror/model` runs on JS, Wasm-GC and Native. It holds the bidi ordering algorithm, tested against upstream's `bidi.js`. `core` uses it as `@model.…`. On JS the RTL check stays a regexp, which V8 runs without scanning one-byte strings. | [Model package](editor/model/bidi.mbt) · [Tests](editor/model/bidi_test.mbt) |
| Standalone document | `bobzhang/codemirror/text` owns the lines, one selection and a bounded text history on all three backends. Once the model can host a document, it should become a thin layer over it, keeping its API and tests. | [Public API](editor/text/pkg.generated.mbti) · [Document](editor/text/document.mbt) |
| Browser editor | `editor/core` (JS only, about 20,000 lines) holds the line tree, linked documents, history, marks, rendering, input and measurement. | [Browser document](editor/core/doc.mbt) · [Change application](editor/core/changes.mbt) |

## Extraction plan

Each step is one small PR, checked by the JS unit tests, the model tests on three backends, and the browser comparison with pinned upstream. Two rules apply throughout:

- **No re-exports or compatibility shims.** When code moves, update every caller to use the origin package (`@model.BidiOrder`) in the same PR. There are no external users yet. Bump the module version once per release instead: the latest published editor release is 0.3.0, and `main` is 0.4.0, so further breaking changes before the next release stay in 0.4.0. Constructors need no qualification where the type is known.
- **Check behaviour against upstream.** For expected values, run upstream's own source in Node. `src/util/bidi.js` runs as is; `src/model/Doc.js` runs with a tiny `navigator`/`document` shim.

**Phase A: semantics-preserving refactors inside `editor/core`** (nothing changes package):

1. **Done: name the DOM payloads.** Document data stores DOM nodes in four fields: `Line.gutter_markers`, `LineWidget.node`, and `MarkOptions.replaced_with` and `widget_node`. These fields and the document functions that pass their values now use the private alias `ViewNode` (`core/view_node.mbt`), so the public interface still shows `@js.Node`. When the code moves, `ViewNode` becomes `@js.Node` on JS (a `#cfg(target="js")` file) and an opaque handle elsewhere. Still JS-bound on the document side: `mark_text.mbt` clones replacement widgets with `cloneNode` when copying shared marks; handle it in step 4.
2. **Add a host interface for the document**, split into three PRs. The private trait `DocHost` (`core/doc_host.mbt`) is what the document asks of the editor; `Editor` implements it and document-side code reaches it through `doc.host()`.
   - **2a, done:** operations and events. Running inside an editor operation, the operation id and flags, `beforeChange`/`beforeSelectionChange` on the editor, and hidden/unhidden marker bookkeeping. Document-side `doc.cm` uses went from 47 to 29.
   - **2b, done:** options, scrolling and display. `selectionsMayTouch` (document code calls `doc.normalize_selection`), `historyEventDelay`, `wholeLineUpdateBefore`, the Shift state and `nocursor`; scrolling a range or the cursor into view; line and range invalidation, shifted lines, direction changes, the longest-line bookkeeping, and the `markerAdded`/`markerCleared`/`markerChanged` events. `TextMarker::changed` is now entirely a host call. Document-side `doc.cm` uses went from 29 to 9.
   - **2c, done:** applying a change to the view (`apply_change` runs `make_change_single_doc_in_editor`), measuring mark and line widgets, line-widget scroll adjustment and events. `attach_doc` moved to `doc_host.mbt`, since it is editor code. Document-side code now reaches the editor only through `doc.host()`. The one remaining `doc.cm` read is `Doc::get_editor`; when `Doc` moves to the model, that becomes a `core` function, because the model cannot name `Editor`. The editor-side code that `DocHost` calls still lives in mixed files such as `changes.mbt` (`make_change_single_doc_in_editor`); step 5 separates it.
3. **Done: split the event arguments.** `Emitter` is generic (`Emitter[A]`). Documents, lines, markers and line widgets use `Emitter[DocEvArg]`, whose variants carry only model values (`DocArg`, `Change`, `BeforeChangeArg`, `BeforeSel`, `LineArg`, `PosArg`); their `on`/`off` take a `DocHandler`. The editor keeps `Emitter[EvArg]`, which can also carry `Ed`, `Ev`, `NodeArg` and `Any`. `ev_arg_of_doc` forwards a document event to the editor (the fold addon's `unfold`). The JS bridge listens through two paths with `ev_arg_to` and `doc_ev_arg_to`.
4. **Done: replace JS helpers in document-side files.** Document code calls `js_slice`, `js_split` and `split_lines_auto` (`core/text_ops.mbt`). `js_slice` is portable. `js_split` and `split_lines_auto` stay native JavaScript calls while `core` is JS-only, because V8 is much faster (up to 70 times on long lines); their portable twins `split_portable` and `split_lines_portable` sit next to them. When the code moves, the JS build keeps the native calls and other backends use the twins, through per-backend files. White-box tests compare the portable versions with the real JS functions on edge cases (negative and out-of-range offsets, split surrogate pairs, every line ending). History timestamps use `@env.now()`. Copying a shared mark's widget uses `clone_view_node` next to `ViewNode`. Document-side files no longer mention `@js` directly. Still JS-bound, through `core` helpers: removing a line class (`class_test` builds a regexp from the class name, unescaped as upstream does, so an exact port needs a regexp engine), and `misc.mbt`'s view helpers. `line_widget.mbt` still holds the view function `event_in_widget` (step 5).
5. **Separate document code from view code inside mixed files**, in parts:
   - **5a, done:** the editor-side functions that lived in document files moved to `core/editor_document.mbt`: `make_change_single_doc_in_editor`, `set_direction_class`, `direction_changed`, `adjust_scroll_when_above_visible`, `event_in_widget`, `find_max_line`, `select_all` and `normalize_selection(cm, …)`.
   - **5a2, done:** split three more files by receiver. `doc_events.mbt` takes the generic `Emitter` and the `on`/`off` of documents, lines, markers and widgets from `events.mbt`. `doc_introspect.mbt` takes the accessors on document types from `introspect.mbt`. `doc_host_editor.mbt` takes every `impl DocHost for Editor` and `attach_doc` from `doc_host.mbt`. `line_number_for` (reads editor options) moves to `editor_document.mbt`. `Doc::get_editor` and `DocEvArg::to_ev_arg` become the functions `doc_editor` and `ev_arg_of_doc`, because a package cannot add methods to another package's types.
   - **5b, done:** the document types (`Line` through `Doc`, `DocEvArg`, `DocHandler`, `Emitter`, and the `MarkOptions`/`ChangeObj` constructors) moved from `types.mbt` to `doc_types.mbt`. `types.mbt` keeps the editor's types. See the type table below for what can move to the model as is.
   - **5c, done:** the five `misc.mbt` helpers that document code uses (`lst`, `index_of_phys`, `imin`, `imax`, `dmax`) moved to `doc_util.mbt`. Timers, word-character regexps and the JS math helpers stay in `misc.mbt`.
   - **5d, done: behavioural dependencies**, checked by a Codex `xhigh` design review and the browser suite:
     - **Widget wrapper:** `mark_text` builds a replacement widget's `CodeMirror-widget` wrapper through `make_widget_wrapper` in `view_node.mbt`, a backend helper that works without a host.
     - **Line classes:** `add_line_class`/`remove_line_class` call `line_class_has`/`line_class_remove` in `doc_backend.mbt`, which keep upstream's unescaped regexp. `line_class_remove` returns `None` when the class is absent, so a miss still skips redrawing. Their portable twins treat the class name literally and are tested against the regexp versions on ordinary names; they differ for names containing regexp syntax (such as `a.b`).
     - **Deferred events:** `signal_later` and its orphan queue live in `doc_events.mbt`. Events go to `deferred_batch`, the delivery queue of the editor operation group in progress, which the editor sets and clears at exactly the two points where it sets and clears `operation_group`. Outside operations, events still go to the orphan queue flushed by a zero-delay timer (`defer_soon` in `doc_backend.mbt`). Delivery order is unchanged.
     - **`update_doc`:** no change. When it moves, make it public at its current call position in `make_change_single_doc_in_editor`, along with `is_whole_line_update`, which the same function calls.
6. **Done: remove the `@selection` re-exports from `core`.** `core` imports `Pos`, `Range`, `Sticky` and the position helpers privately; `jsapi`, the addons, `core`'s black-box tests and the README use `@selection.…` directly.
7. **Done: architecture check.** `editor/test/check_doc_boundary.mjs` runs in CI. It classifies every production file in `editor/core` as document code, a backend adapter or editor code, and fails on an unclassified or missing file. In document files it counts whole-word uses of editor and browser identifiers (`Editor`, `EditorState`, `Display`, `DisplayUpdate`, `Options`, `Operation`, `OpGroup`, `LineView`, `EvArg`, `Handler`, `.cm`, the JS and mode packages, `extern "js"`); in backend adapters, the editor ones. It ignores comments and string text but checks `\{…}` interpolations (including `$|` lines), `extern "js"` tags, full package paths such as `@bobzhang/codemirror/js`, and the aliases declared in `core/moon.pkg`. A built-in self-test of samples runs first, so the checker cannot silently stop matching. It remains a text scan, a guard rather than a proof: the real guarantee comes when the files compile in `editor/model`, which cannot import `core` or the JS package. The known uses are allowed with exact counts: `@mode` in `doc.mbt`, `line.mbt` and `doc_types.mbt` (the mode dependency), and the `Doc.cm` field (its declaration in `doc_types.mbt`, its `cm: None` initializer in `doc.mbt`, and `Doc::host` reading it). The scan also catches foreign imports written `= "module" "name"` and record patterns such as `{ cm: Some(_), .. }`. A new use fails, and so does removing one without lowering its allowance. Inferred types are invisible to a text scan, so before Phase B also compile the document files in a temporary package with only the intended imports.

**Moving the types.** From the Codex review of `types.mbt`:

| Disposition | Types |
| --- | --- |
| Portable now | `Selection`, `ChangeObj`, `Emitter[A]`, `LineStyles`, `StyleClasses` |
| Move together with their dependencies | `Chunk`, `MarkedSpan`, `TextMarker`, `DocLink`, `BeforeChange`, `BeforeSelectionChange`, `HistChange` (holds live `MarkedSpan`s), `ChangeEvent`, `HistEvent`, `History`, `DocEvArg`, `DocHandler` |
| Need the backend node handle | `MarkOptions.replaced_with` and `widget_node`, `LineWidget.node`, `Line.gutter_markers`, and `LineInfo.gutter_markers` in `doc.mbt` |
| Need ownership changes | `Doc.cm : Editor?` becomes a stored host plus a `core`-side editor lookup kept up to date on attach and swap. `Doc.mode_option : @mode.ModeSpec`, `Doc.mode : @mode.Mode` and `Line.state_after` (a `SavedContext` holding `&@mode.ModeState`) depend on the JS-only mode package. |
| Stay in `core` | `EvArg`, `Handler`, and the display, measurement, input, operation, command, option and editor types |

**Done: `editor/mode` is portable (10a–10c).** `Doc` and `Line` hold `@mode` values (`Mode`, `ModeSpec`, `&ModeState`) and call `null_mode`, so they cannot move while `editor/mode` is JS-only. Instead of handing the mode state to `core`, `editor/mode` itself becomes a three-target package, in place and in three PRs, each keeping the JS bundle's behaviour:

- **10a. Split the JS-only code into JS-only files** of the same package (`foreign_js`, `helpers_js`, `multiplex_js`, `stream_regexp_js` with `eat_re`, `eat_while_re`, `match_re`, `matches`), and pin the stream, column and registry behaviour with tests whose expected values come from the JS backend.
- **10b. Give the two JS values in shared types a portable type.** `ModeState::get_foreign`/`set_foreign` and `Mode.electric_input` use opaque `#external` types with identity conversions to `@js.JsVal` and `@js.RegExp` in a JS-only file, so hook functions keep their identity.
- **10c. Add portable twins and enable `js+native+wasm-gc`.** The JS build keeps `charAt`, `indexOf`, `slice`, `toLowerCase` and its regexps; native and Wasm-GC use code-unit twins, `@tokenizer.whitespace_end` and Unicode lowercasing. The 10a tests run on all three targets.

`Doc` and `Line` can now keep their `@mode` fields when they move: `editor/model` may import `editor/mode`. On native and Wasm-GC, modes cannot yet set `electric_input` or foreign values (both are built from JavaScript values), and the regexp stream methods, the foreign bridge, named helpers and multiplexing remain JavaScript-only. The Unicode lowercasing tables (18.0) are newer than Node 25's (17.0); the 20 code points where they differ are unassigned in Node's version, which the test checks with `/\p{Cn}/u`. Moving the contract into the language module and adapting the mode adapters (the rest of step 10) stays in Phase C.

Two MoonBit details also apply to the moves. `DocHost` must become `pub(open)` so `Editor` can implement it from another package. `pub struct` fields are read-only outside their package, so writes from `core` such as `line.styles = …` (`highlight_worker.mbt`) need model operations or `core`-owned storage.

**Phase B: moves** (whole files, callers updated to the new package):

8. Move the independent types first. `Line`, the line tree and the document form cycles (`Line → Chunk → Doc.root → Chunk`, and `Line.marked_spans → TextMarker.doc`), so the mutually dependent types and their methods move together unless a link is deliberately broken.
9. Move the document engine (changes, history, marks, line widgets as data, selection updates, `doc.mbt`; about 4,400 lines). Keep the JS `getHistory`/`setHistory` format round-tripping.

**Phase C: beyond the document:**

10. Make the mode contract portable. Move the stream, state trait, metadata and registry from the JS-only `editor/mode` into the language module, with predicate-based matching instead of JS `RegExp`. Then adapt the 120 mode adapters. `editor/mode` keeps JS-defined modes and helpers.
11. Move highlight state (per-line state frontier, line styles) with an injected scheduler.
12. Rebase `text.Document` on the model. If the shared-row range view below is still wanted, add it as a new feature next to `linkedDoc`.
13. Prove it off the browser with a headless host on Native or Wasm-GC.

A package cannot add methods to another package's types, so methods that `core` defines on moved types move with them or become functions.

## Range views (deferred design)

The agreed shared-row semantics remain the design for a future range view: one document owns the text, and every view uses the same zero-based lines and UTF-16 columns. Start with `ab\ncdef` and a child showing the second line, then delete the newline in the parent. Upstream's `linkedDoc` gives the parent `abcdef` and the child `cdef`, both as line 0. The range view shows the joined row `abcdef` in both, with `c` at column 2. Build it on the model as a separate API so `linkedDoc` keeps CodeMirror 5's behaviour. [Decision and upstream cases](https://github.com/bobzhang/codemirror.mbt/pull/160)

## Legacy cases to carry forward

- **Harvested from #160 in #168.** 26 of #160's public-API tests run as regression tests; their expected values were checked against upstream wherever a review found them weak. One skipped test records a real divergence from upstream: after `child.unlink_doc(doc)` and one `doc.undo()`, upstream reports `doc` dirty and the port reports it clean. Likely cause, not yet confirmed: upstream's history copy drops each entry's generation. Another 38 are skipped because they assert #160's behaviour, which has not been compared with upstream; triage them with the Node harness. One more skipped case is already checked: `set_value` on a document whose first line is not 0, where upstream itself throws inside `setValue`. Upstream also throws when undoing from a slice while the parent's cursor is outside it. The port's `getAllMarks` also finds marks in slices that start after line 0, where upstream's skips them because of an indexing bug in `Doc.iter`. [PR #168](https://github.com/bobzhang/codemirror.mbt/pull/168)
- **Fixed in #166.** After a slice detached from shared history, text undo could restore a parent cursor on a missing row and abort. [Fix](https://github.com/bobzhang/codemirror.mbt/pull/166)
- **Still open in browser code.** On `aa\nbb\ncc`, open a shared-history child for `[1, 2)`. Move its cursor to `(1, 1)`, then `(1, 0)`. Move the parent cursor to `(0, 1)` and call `undo_selection()` on the child. It can abort trying to visit line 0.

## Verify and merge

From the workspace root, run the model tests on all three backends.

```sh
moon test --target js -p bobzhang/codemirror/model
moon test --target wasm-gc -p bobzhang/codemirror/model
moon test --target native -p bobzhang/codemirror/model
```

Before submitting a code change, run `moon fmt`, `moon check --target js`, and `moon info --target js`. Inspect any generated interface changes. Run the browser comparison with `PW_CHANNEL=chrome node test/ci.mjs` (or Playwright's Chromium). For behaviour taken from upstream, compute expected values by running upstream's own source in Node, as the bidi tests do. Use a fresh Codex CLI review at `xhigh` against the PR base. Merge into `main` after findings are resolved and GitHub CI passes. CI also exercises Native, packaged modules and browser comparisons. [CI workflow](.github/workflows/ci.yml)

On the model branch, 1,050 JS unit tests passed, and the model's 3 tests passed on each backend. Each browser suite ran 1,485 cases. Local Chrome had four failures per suite and CI has five. In each environment the port runs match pinned upstream, and all add-on cases match.
