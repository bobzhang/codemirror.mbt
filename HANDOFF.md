# Cross-platform editor handoff

**Resume from `main`. The plan changed on 2026-12-01: extract the browser editor's existing document model into the portable `bobzhang/codemirror/model` package, instead of growing the standalone `text.Document` until it can replace it.** The browser editor keeps running on the extracted code at every step, so upstream's browser suite keeps checking it and CodeMirror 5's semantics (including linked documents) are preserved. The first extraction PR creates `editor/model` with the bidi algorithm. The next decision is how to split `Line` (see below).

## What has landed

| Area | Current state | Where to start |
| --- | --- | --- |
| Language modes | The browser and standalone callers share MoonBit tokenizers. The language module exposes 121 modes by name on JS, Wasm-GC and Native. | [Language library](portable/README.md) · [Mode lookup](portable/highlight.mbt) |
| Positions and selections | Both document implementations use the cross-platform selection package. It exposes UTF-16 positions, directed ranges, replacement mapping, clipping and offset conversion. | [Selection guide](editor/selection/README.mbt.md) · [Public API](editor/selection/pkg.generated.mbti) |
| Document model | `bobzhang/codemirror/model` runs on JS, Wasm-GC and Native. It holds the bidi ordering algorithm, tested against upstream's `bidi.js`. `core` re-exports its types, so callers are unchanged. | [Model package](editor/model/bidi.mbt) · [Tests](editor/model/bidi_test.mbt) |
| Standalone document | `bobzhang/codemirror/text` owns the lines, one selection and a bounded text history on all three backends. Once the model can host a document, it should become a thin layer over it, keeping its API and tests. | [Public API](editor/text/pkg.generated.mbti) · [Document](editor/text/document.mbt) |
| Browser editor | `editor/core` (JS only, about 20,000 lines) holds the line tree, linked documents, history, marks, rendering, input and measurement. | [Browser document](editor/core/doc.mbt) · [Change application](editor/core/changes.mbt) |

## Extraction plan

Each step is one small PR, checked by the model tests on three backends, the JS unit tests, and the browser comparison with pinned upstream.

1. **Done.** Close draft #160 and harvest its tests (#168). Create `editor/model` with the bidi algorithm.
2. **Split `Line`** (open design, next). The line tree (`core/chunk.mbt`) cannot move alone: `Line` also carries browser data, such as `gutter_markers : Map[String, @js.Node]`, DOM line widgets, CSS class fields, an event emitter and highlight caches. Proposal: move `Line` into the model with its model fields (text, height, parent, marked spans, bidi order, highlight state, class names) and give view-only payloads an opaque handle type. On JS, that type aliases `@js.Node` through a `#cfg(target="js")` file, so `core` keeps direct access. Elsewhere it is abstract. Then move `chunk.mbt`, `line.mbt` and `line_utils.mbt`.
3. **Cut the document→editor link.** Replace `Doc`'s `mut cm : Editor?` (about 30 uses in the document-side files) with a host trait the editor implements: change notification, signalling and display invalidation. Split the event-argument enum, which mixes `Ed(Editor)` and `NodeArg(Node)` with model values.
4. **Move the document engine.** That covers changes, history, marks, line widgets as data, selection updates and `doc.mbt` (about 4,400 lines). Keep the JS `getHistory`/`setHistory` format round-tripping.
5. **Make the mode contract portable.** Move the stream, state trait, metadata and registry from the JS-only `editor/mode` into the language module, with predicate-based matching instead of JS `RegExp`. Then adapt the 120 mode adapters. `editor/mode` keeps JS-defined modes and helpers.
6. **Move highlight state** (per-line state frontier, line styles) with an injected scheduler.
7. **Rebase `text.Document` on the model.** If the shared-row range view below is still wanted, add it as a new feature next to `linkedDoc`.
8. **Prove it off the browser** with a headless host on Native or Wasm-GC.

Watch for methods that `core` defines on types it no longer owns. A package cannot add methods to another package's types, so they move with the type or become functions.

## Range views (deferred design)

The agreed shared-row semantics remain the design for a future range view: one document owns the text, and every view uses the same zero-based lines and UTF-16 columns. Start with `ab\ncdef` and a child showing the second line, then delete the newline in the parent. Upstream's `linkedDoc` gives the parent `abcdef` and the child `cdef`, both as line 0. The range view shows the joined row `abcdef` in both, with `c` at column 2. Build it on the model as a separate API so `linkedDoc` keeps CodeMirror 5's behaviour. [Decision and upstream cases](https://github.com/bobzhang/codemirror.mbt/pull/160)

## Legacy cases to carry forward

- **Harvested from #160 in #168.** Its 22 public-API tests that pass on `main` run as regression tests. The other 41 are `#skip`ped. They assert #160's behaviour, which has not been compared with upstream CodeMirror 5. Triage them against upstream before treating a failure as a bug. Its two browser cases match pinned upstream. [Tests](editor/core/linked_history_test.mbt) · [More tests](editor/core/set_value_origin_test.mbt)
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
