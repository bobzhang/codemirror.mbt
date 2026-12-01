# Cross-platform editor handoff

**Resume from `main`. The next PR is a live, read-only range view over one MoonBit text document.** As of 2026-12-01, the implementation baseline is `8d1b92d`. Standalone document editing and undo/redo have landed. The range-view design is agreed and implementation is open. [Baseline commit](https://github.com/bobzhang/codemirror.mbt/commit/8d1b92d44f6272c7e74b23c4f94ce9a260478ac9)

## What has landed

| Area | Current state | Where to start |
| --- | --- | --- |
| Language modes | The browser and standalone callers share MoonBit tokenizers. The language module exposes 121 modes by name on JS, Wasm-GC and Native. | [Language library](portable/README.md) · [Mode lookup](portable/highlight.mbt) |
| Positions and selections | Both document implementations use the cross-platform selection package. It exposes UTF-16 positions, directed ranges, replacement mapping, clipping and offset conversion. | [Selection guide](editor/selection/README.mbt.md) · [Public API](editor/selection/pkg.generated.mbti) |
| Standalone document | `bobzhang/codemirror/text` owns the lines, one selection and a bounded text history. It supports reading, editing, undo and redo on all three backends. It lives in the editor workspace module. | [Public API](editor/text/pkg.generated.mbti) · [Document](editor/text/document.mbt) · [History](editor/text/history.mbt) · [PR #165](https://github.com/bobzhang/codemirror.mbt/pull/165) |
| Browser editor | The JS-targeted editor still uses its own line tree, linked documents and history. Rendering, DOM input and measurement live on this side. The browser already shares lower-level editing operations with the standalone document. | [Browser document](editor/core/doc.mbt) · [Change application](editor/core/changes.mbt) · [Shared replacement work](https://github.com/bobzhang/codemirror.mbt/pull/162) |

## Design decision

One document owns the text. Each view identifies a range in that document and can own its selection. All views use the same zero-based line numbers and UTF-16 columns. Assume well-formed UTF-16 editor text. Preserve the standalone document’s rule that an offset inside a surrogate pair snaps to the start of that character.

The deliberate difference from CodeMirror 5 shows up when joining lines. Start with `ab\ncdef` and a child showing the second line. Delete the newline in the parent. Upstream can expose `abcdef` in the parent and `cdef` in the child, both as line 0. In the portable model the child shows the whole joined row, so both read `abcdef` and find `c` at column 2. This gives edits, undo and future read-only ranges one coordinate system. [Decision and upstream cases](https://github.com/bobzhang/codemirror.mbt/pull/160)

## Next PR and acceptance tests

1. Add the smallest public way to open and read a live, whole-line range over `@text.Document`. Start with the half-open line interval `[from, to)`. Read through the owning document so later edits are visible. Keep text storage and undo history on the document.
2. Add a public-API test for the join above. Open the view before editing, keep the same view through the join, and assert the row text and absolute position of `c`. Repeat with `a😀\ncdef`, where the joined `c` is at UTF-16 column 3.
3. Open `[1, 2)` on the row `B` in `A\nB\nC`. Insert `X\n` at `(0, 0)` in the parent. The same view should still show `B`, now at absolute line 2. Undo moves it back to line 1 and redo returns it to line 2. Also edit within the visible row and check that both readers see the change.
4. Specify in tests which rows the view includes after insertion exactly at either boundary and after deleting its entire range. Boundary ownership and empty-range behavior are open design details for this PR. [Existing document tests](editor/text/document_test.mbt) · [History tests](editor/text/history_test.mbt)

Suggested follow-ups are independent view selections and editing through a view, then connecting a browser caller to the shared model. Keep each step small enough to review and test separately. Leave DOM input and rendering in the browser.

## Legacy cases to carry forward

- **Fixed in #166.** After a slice detached from shared history, text undo could restore a parent cursor on a missing row and abort. Text replay now clips missing rows when the receiving document has no remaining link marked as sharing history. Regression tests cover undo/redo, UTF-16 line ends and backward primary selections. [Fix](https://github.com/bobzhang/codemirror.mbt/pull/166) · [Tests](editor/core/position_history_test.mbt)
- **Still open in browser code.** On `aa\nbb\ncc`, open a shared-history child for `[1, 2)`. Move its cursor to `(1, 1)`, then `(1, 0)`. Move the parent cursor to `(0, 1)` and call `undo_selection()` on the child. It can abort trying to visit line 0. Draft #160 also records fold and read-only marker cases. Use it as a regression reference. Start portable work on `main`; the draft implements the older linked-document semantics. [Draft #160](https://github.com/bobzhang/codemirror.mbt/pull/160)

## Verify and merge

From the workspace root, iterate on the text package with the same tests on both backends.

```sh
moon test --target js editor/text
moon test --target wasm-gc editor/text
```

Before submitting a code change, run `moon fmt`, `moon check --target js`, and `moon info --target js`. Inspect any generated interface changes. Use a fresh Codex CLI review at `xhigh` against the PR base. Merge into `main` after findings are resolved and GitHub CI passes. CI also exercises Native, packaged modules and browser comparisons. [CI workflow](.github/workflows/ci.yml)

At the baseline commit, 1,047 JS tests and 853 Wasm-GC tests passed. Each browser suite ran 1,485 cases. Local Chrome had four failures per suite and CI had five. In each environment the two port runs matched pinned upstream, and all 184 add-on cases matched. Compare against upstream in the same browser when investigating a new failure. CI smoke-tested the locally built demo. The separate Pages deployment succeeded. [Baseline CI job](https://github.com/bobzhang/codemirror.mbt/actions/runs/46552648135/job/142319693296) · [Pages deployment](https://github.com/bobzhang/codemirror.mbt/actions/runs/46552648193)
