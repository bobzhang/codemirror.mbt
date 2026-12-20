# Retiring the CodeMirror 5 mode ports: plan

Status: revision 5, approved to proceed 2026-12-20.

**History**
- Decided 2026-12-19: the native engine (`portable/syntax`) is the one side to keep.
- Revision 1 was reviewed by Codex (gpt-6.3-astra, xhigh).
- Revision 3 dropped backward compatibility: openseek, the one user, uses only `codemirror-lang/syntax`'s tokenization registry and token types.
- Revision 3 was reviewed by Codex (high) and agy (Gemini Neon, high). Revision 4 took in their findings.
- Revision 5 drops step 4, the editor-wide language-at-cursor query (decision 4).

## Goal

Our editor and its demo run on the native engine alone. Then the MoonBit ports of the 121 CodeMirror 5 modes, and everything that exists only for them, are deleted. That is about 94,000 lines, and 0.68 of the demo's 1.47 MB gzipped.

- **No compatibility layer:** CodeMirror 5 mode names, MIME types and options get no mapping. Third-party JavaScript modes get no bridge. Our own callers and tests move to native names.
- **What survives:** the editor's own features keep working. `window.CodeMirror` stays as the interface the demo and the upstream core tests drive.
- **The gate for deletion:** a working native editor and demo. Whitespace is safe in every language, and the features we keep are tested.

## Decisions (2026-12-20)

1. **Drop JavaScript local-variable completion, Tern's argument hints, and the Tern addon itself.** No demo loads Tern. Completion keeps globals, properties and keywords. No scope analysis gets built.
2. **The languages indentation must cover before deletion:**

   | Before deletion | Languages |
   |---|---|
   | Keep the existing rules, with their tests | MoonBit, JS/TS/JSON, the CSS family, Go, Rust, the C family |
   | Add real indentation | Python, XML, HTML |
   | Delegate to the embedded language | scripts and styles in HTML, Markdown fences, JSX/TSX, Vue |
   | Keep existing whitespace | everything else: YAML, Haskell, OCaml, Pug, Slim, Shell, TOML, SQL, Ruby, Lua and the long tail |

3. **The consolidation of the indentation engine leaves the critical path.** Both reviews found that the `flow`/`owner`/`offset`/`exclude` redesign would expose or duplicate the walk's internals to move MoonBit's `joined` out. It would make none of the next languages easier: Python, YAML and XML need their own mechanisms. The engine is refactored once, when the first keyword-block language needs structural marks.
4. **No editor-wide language-at-cursor query.** Its only real use is editing commands inside embedded code in mixed-language files (HTML, Vue, Markdown fences, MoonBit `#|`), and the demo is its only user. Accepted limitation: inside embedded code, comment toggling, completion helpers and electric characters follow the document's language, so Ctrl-/ inside `<script>` inserts `<!-- -->`. Highlighting, indentation delegation and tag features are unaffected; they work inside the syntax engine. Revisit if someone asks.

## Steps

Each step is one or more PRs that leave `main` green.
- **Independent:** steps 1, 2, 3 and 8.
- **Design first:** step 5 gets a written design ([design-tag-context.md](design-tag-context.md)) and a Codex review before code.
- **Dependent:** steps 6 and 7 need step 5.
- **Dropped:** step 4 (decision 4).
- **Last:** steps 9–11, in order.

### 1. Safe whitespace for languages without rules

Today a native language without rules says it does not indent, and the editor's smart indentation then copies the previous line's indentation. Re-indenting a selection of Markdown or YAML flattens it.

The fix: a rule-less native mode answers `Pass`.
- **Re-indent** leaves a line as it is.
- **Enter** keeps the previous line's indentation.
- **Indent more/less** still works.

The Pages demo asks the mode whether it has rules, instead of inferring it, and disables Flatten and Re-indent where indentation cannot be rebuilt.

### 2. Split the browser suites, while both sides exist

`editor/test/ci.mjs` compares whole transcripts against upstream CodeMirror 5:
- upstream mode tests;
- `portable_modes`;
- addon and command cases, some of them asserting port-specific tokens, `like` and electric regexps.

The fix:
- **Separate the cases:** split them into upstream comparisons of behavior that is really shared (core, commands, mode-free addons) and native expectations for language-dependent behavior.
- **Use native languages:** move the language-dependent cases to native languages now, so the switch does not land a wall of failures at once.
- **Delete the mixed-mode page and the Slim bridge test**, since third-party mode interoperability is out of scope.
- **Keep synthetic JS modes** that upstream core tests define themselves.

### 3. Language data and helper routing in the editor

`native_mode` stops borrowing from a CodeMirror 5 mode through `like`, and takes:
- comment syntax;
- `closeBrackets`;
- `wordChars`;
- `hintWords`;
- a `helper_type` for helper and lint selection: typescript → javascript, htmlmixed → html, the SQL dialects → sql, gfm → markdown.

Editor-only data stays out of `codemirror-lang`:
- **CSS completion:** the dictionaries (properties, values, colours, media types and features) move to `editor/addon/hint`.
- **SQL completion:** takes keywords and identifier quotes from `@sql.Dialect`.

A registration helper is unit-tested, but the bundle does not call it until step 9, because `define_mode` overwrites.

### 4. Dropped: the language at the cursor

Dropped by decision 4. `mode_at` and `inner_mode` answer with the document's native mode everywhere. The addons that read an inner mode's state get their own queries instead: tags from step 5, and CSS completion and `continuelist` in step 7. `addModeClass` names the document's language.

### 5. XML context query (design first)

Auto-close (`xmlCurrentTag`, `xmlCurrentContext`, HTML vs XML), tag completion and XML/HTML indentation all need:
- the tag at the cursor, including incomplete `<` and `</`;
- the open-element stack.

Native XML keeps no stack by default (`match_tags=false`), for good incremental-highlighting reasons. So the query scans the lines above on demand, like the indentation rules, rather than turning `match_tags` on.

Matching and folding (`matchtags`, `xml_fold`) need `<` and `>` classified as tag delimiters. They get that from an editor-side classification or from the same scanner.

### 6. Indentation

- **Python:** an optional per-language query hook, with lazy access to the lines above and the target's original whitespace. `reindent` stops stripping that whitespace first.
- **XML and HTML:** from step 5's query.
- **Delegation:** inside the syntax engine, from the sink's embedding records, which gain the child's starting state. HTML scripts and styles, Markdown fences, JSX/TSX and Vue indent embedded lines by their own language's rules. Each specifies its block boundaries, base column and host-owned prefixes: Markdown strips fence indentation, and MoonBit injects text after `#|`.
- **Gates:**
  - comparison with the recorded CodeMirror 5 fixtures, with differences explained;
  - a well-indented document comes back unchanged.

### 7. Addons on native modes

- **Tags:** closetag, matchtags and tag hints, on step 5.
- **CSS completion:**
  - the native names `scss` and `less`;
  - the `type` class, where it checked `variable-3`;
  - media queries.
- **SQL completion:** qualified names, where native tokenizes `.` and the name separately.
- **`continuelist`:** native Markdown records blockquote state at a line's end.
- **JavaScript completion:** without `localVars` and `contextVars`.

### 8. Folding through the native engine

One hook on `@mode.Mode` serves the fold addon and the headless editor.
- **Range finder:** backed by `@fold.collect`.
- **Caching:** cached by document revision, language and tab size, and indexed by start line.
- **Nested ranges:** when several start on one line, the cursor still chooses between them.
- **Comments:** single-line `/* */` comments stay unfolded, as `collect` intends. The global comment helper does not add them back.
- **Fallbacks:** the surviving finders are named. XML stays browser-only until step 5. C's `include` and Java's `import` groups are mapped to native fold rules or dropped.

### 9. Switch

- **Bundle and demo:** `editor/bundle` and `editor/demo` register native languages under their native names. The `"native"` wrapper mode and `like` go.
- **Registry:** a choice between the complete registry and a demo-sized one, with the bundle size measured either way.
- **Pages:** the site and its tests move to native names, and its "CodeMirror 5" switch goes.
- **Headless:** its tests move to native Go and Haskell.
- **`native/`:** `native/spike` and `native/view` move to native languages, adding `codemirror-lang` to `native/moon.mod`.

### 10. Delete

- **Ports:** `portable/modes/*`, `editor/modes/*` and `editor/modes_portable`. Its token-progress and electric tests move to native modes first.
- **Root package:** the root package, `@highlight.tokenize`, and `portable/moon.pkg`. `portable/tokenizer` stays, because the model and commands use it.
- **`portable/golden`:**
  - delete `compare*.mbt`, `golden_test`, `cases_test` and their 151 comparison and 169 ordinary snapshots, plus `codemirror-classes.txt`;
  - move `snapshot_name` and the native-only robustness tests first;
  - keep the indentation and fold fixtures, frozen: their generators would otherwise record the replacement against itself.
- **Lexers and forwarding packages:**
  - `portable/lexer`;
  - `editor/internal/{lexer,basic,rdf,ttcn}`;
  - `editor/tokenizer`;
  - the reverse CodeMirror 5 style translator in `syntax/codemirror_style.mbt`.
- **Tests and tools:**
  - the borrowing tests;
  - the legacy MoonBit benchmark (the native benchmarks stay);
  - `editor/addon/tern` and `coffeescript_hint`;
  - `gen_dialects.py`, since `sql/dialects.mbt` becomes the source;
  - `extract_simple_modes.js`, `gen_native.py`, `gen_headless_parity.mjs` and `update_readme_modes.py`.
- **CI:** the check for `modes/diff/diff.mbt`.
- **Gate:** every backend, the browser suites and the Pages tests pass.

### 11. Release

Release order and versions:
1. Publish `codemirror-lang` 0.4.0. 0.3.0 is the additive folding and indentation release.
2. Move the editor's dependency to it.
3. Verify the packaged editor outside the workspace; CI only lists the editor archive's files.
4. Publish the editor at its next unpublished version.

Each publish needs the user's OK.

## Risks

- **The tag query in step 5** is the hard design work. Its design decides the size of steps 6 and 7.
- **Size:** about 14–18 PRs.
