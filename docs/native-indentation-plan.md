# Native indentation: plan

Status: revision 3, after Codex's reviews of revisions 1 and 2. Phase 1 is cleared to start; phases 2–4 follow the contracts below. Smart indentation moves off the CodeMirror 5 modes onto the native engine (`portable/syntax`), so those modes can be retired.

## Where we are

- **The editor's smart indent** (`editor/model/indent.mbt:82–123`):
  - It takes the mode state before line `n` from `state_before(doc, highlight, n)`. This is not `precise`: after 100 lines (1,000 for nested modes) with no saved state, it restarts from a guessed line (`highlight.mbt:600–635`).
  - It calls `ModeState::indent(text_after, line) -> Int32?`.
  - `None` leaves the line alone, unless the indent is `aggressive`, and an answer over 150 columns is ignored.
  - `Prev` is used when `has_indent` is false.
  - The JS API maps a third-party mode's `CodeMirror.Pass` to and from `None` (`editor/jsapi/js_mode.mbt:122–135,376–390`).
- **Electric input** (`editor/model/electric.mbt:52–60`): nonempty `electric_chars` preempt `electric_input`.
  - JavaScript and Python combine characters and words into a single `electric_input`.
  - On JS, `ElectricInput::of` uses the regexp source and ignores the predicate (`editor/mode/handles_js.mbt:32–43`).
- **Long lines are handled three different ways:**
  - `highlight.mbt:227–238` restores the previous state;
  - the worker (`highlight_worker.mbt:37–51,74–92`) restores or skips the line and advances the frontier;
  - replay (`highlight.mbt:272–318`) processes the whole line.
  Saved states carry no record of whether they are exact (`line_styles.mbt:19–24`).
- **The CodeMirror 5 side:**
  - 58 editor adapters set `has_indent=true`, and 55 implement `ModeState::indent`.
  - GFM inherits Markdown's through an overlay.
  - Dockerfile declares indentation but answers `None`.
  - There is no uniform portable API: JavaScript has `indentation`, C-like `indent_hint`, Go `indent`, XML `indent(after, full_line)`, and Cypher's adapter is JS-only.
- **Native modes** (`editor/native_mode`):
  - There is no `indent`, so every native language falls back to `Prev`.
  - The adapter ignores base indentation and editor settings, and blank lines never reach `read`.
- **The native engine:**
  - `Language` is a stateless recipe. Only `Mode::tokenizer` holds the table from interned `TokenizerState` ids to the typed `S` (`mode.mbt:61–92`).
  - `TokenSink` merges adjacent tokens with equal tags, and gaps are untagged.
  - PHP leaves HTML as gaps, and MoonBit pushes an embedded language's tokens straight into its own sink.
  - `leading_whitespace` knows spaces and tabs only.
  - Every `String` is well-formed UTF-16.

## Decisions

- **Monaco style, token-aware:** a language declares its indentation, and shared code applies it, ignoring brackets in strings, comments, regexes and embedded content.
- **Separate state:** indentation has its own immutable state, saved beside the lexical state at line ends, never inside `TokenizerState`.
- **Shared building blocks:** a library of frame operations (push, pop, align, base, continuation) serves both a declarative rule set and custom indenters. Languages whose CodeMirror 5 indentation depends on context are custom indenters built from those blocks; this applies to C-like languages, JavaScript, Ruby and MoonBit. Rules cover only what they can reproduce exactly.
- **Three answers:** `Column(n)`, `Default` (the editor uses `Prev`), and `Keep` (leave the line alone).
- **Exact state:** indentation only ever uses state replayed from a trusted checkpoint.
- **Measured against CodeMirror 5:** every language is compared with frozen CodeMirror 5 fixtures before its CodeMirror 5 mode can go.

## Design

### Engine types (`portable/syntax`)

```moonbit
pub(all) enum Indent { Column(Int) ; Default ; Keep }

pub struct IndentConfig {
  unit : Int          // columns per level
  tab_size : Int      // the stream's current tab width
  base : Int          // the document's base indentation (inner modes)
}

/// One line, computed once from its tokens.
pub struct LineFacts {
  text : StringView
  tokens : ArrayView[Token]
  embedded : ArrayView[(Int, Int)]  // ranges filled by `TokenSink::embed`
  indent : Int                      // the line's own indentation, in columns
  blank : Bool
}

/// A custom indenter over the language's lexical state `S`.
pub struct Indentation[S, I] {
  initial : (IndentConfig) -> I
  advance : (I, S, LineFacts, S, IndentConfig) -> I   // state before, lexical before and after
  suggest : (I, S, Target, IndentConfig) -> Indent
  electric : Electric
}

pub struct Target { text : StringView ; after : StringView }

/// What re-indents a line as it is typed: one matcher, as CodeMirror 5's
/// JavaScript and Python use. `source` is the equivalent JS regexp source
/// for the JS backend; `matches` is the portable predicate. Both must agree.
pub struct Electric {
  chars : String                       // only for languages with no word triggers
  source : String?
  matches : ((StringView) -> Bool)?
}
```

- **Where it's attached:** not as an optional generic argument of `Mode::new`, which would leave `I` uninferred at every existing call. A generic `Mode::with_indentation(self, make : (lookup) -> Indentation[S, I])` captures `I` in a factory that receives the lexical lookup.
- **Start concrete:** phase 2 first ships one concrete immutable `IndentState` (frames plus continuation data). The generic, erased form comes only after equality of independently built equal states is proven on all three backends.
- **Erasure:** `Mode::tokenizer()` erases it beside the tokenizer, sharing the lookup from interned ids to `S`, and exposes it as `Tokenizer::indenter : Indenter?`.
- **Erased state:** an `IndentState` that derives `Eq` and `Hash`. Equality uses physical sharing first and falls back to structural equality.
- **No interning:** indentation states are never interned.
- **Where the rule set fits:** the declarative rules (`IndentRules`: bracket and keyword pairs, per-pair alignment, outdent words, continuation predicate, case-folding) are one way to build an `Indentation`, via `rules(...) -> Indentation[S, Frames]`, not a second interface.
- **Frames:** `Frames` is an immutable list of `{ closer, base, align : Int?, word : Bool }` with a `root` base and a `last_closed` indentation. It holds no line numbers.
- **What counts as structure:** counting happens only in tokens the language tags `Punctuation` (or keywords for word pairs), never in gaps and never inside `embedded` ranges.
  - `TokenSink` records the ranges it hands to `embed`, allocating only on lines that embed.
  - Languages whose brackets sit in gaps must tag them first.

### Editor integration

1. **A richer answer, without breaking anything:**
   - `ModeState::indent -> Int32?` stays as it is.
   - Add `ModeState::indent_decision(text_after, line) -> IndentDecision?`, defaulting to `None`, meaning "use the legacy path".
   - A mode capability, false by default and forwarded through wrappers, says the mode needs exact state; `indent_line_in_op` reads it *before* asking for the state (`indent.mbt:92–97`).
   - In `indent_line_in_op`:
     - `Keep` returns false immediately, even when `aggressive`, and before whitespace-only lines are cleared (`:110–114`);
     - `Default` selects `Prev`;
     - `Column` follows the existing limits;
     - an absent decision follows today's code unchanged.
   - Native states also implement the legacy `indent` projection for JS callers: `Column(n)` → `Some(n)`, anything else → `None`.
   - Wrappers (overlay, multiplex) forward `indent_decision`.
2. **Checkpoint provenance:**
   - A saved line state records whether it is exact. A state inherits exactness only if it was exact *and* nothing it depends on was edited since; approximate reads can reuse saved states past the retreated frontier (`highlight.mbt:619–623,637–655`), so an exact bit alone would carry stale state.
   - Exact replay for indentation is a separate entry point; the public `precise` query (`editor/core/methods.mbt:300–307`) keeps its behaviour.
   - Tests include an edit, then approximate cache warming, then exact indentation.
   - Approximate restarts, worker skips and long-line restores mark everything after them inexact until a replay from an exact checkpoint.
   - The three long-line paths are made consistent: a skipped line yields an inexact state.
   - `state_before(precise=true)` replays from the nearest *exact* checkpoint. Smart indent for a mode with `indent_decision` asks for it.
   - Tests cover visible and offscreen long lines, distant openers, lookahead edits and different cache-warming orders.
3. **The adapter:**
   - `LineReader` carries `indent : IndentState` and the `IndentConfig` from `ModeConfig`: unit, the stream's tab size, and base.
   - It advances once per line when it has the whole line's tokens, *and in `blank_line`* with blank facts.
   - When `tabSize` changes, CodeMirror resets states but does not rebuild the mode (`editor/core/options.mbt:486–492`, `core/highlight_worker.mbt:57–69`), so the native config is refreshed on that change, and columns use the stream's actual tab width.
   - Blank lines advance exactly once: overlay and multiplex already forward `blank_line`, and a `None` result makes the highlighter call the inner mode again (`highlight.mbt:322–336`, `overlay.mbt:87–98`, `multiplex_js.mbt:232–265`).
   - `indent_decision` calls the erased `suggest`. `has_indent` is true when the tokenizer has an indenter. Electric settings come from `Electric`.
4. **Embedded languages:**
   - In the first phases the host indents by its own structure, and embedded ranges are excluded.
   - Delegation comes later. It needs the child tokenizer, its indenter and indent state, the base, and the slice boundaries (Markdown fences, htmlmixed `<script>`), plus host routing of closing delimiters as in `editor/modes/htmlmixed/editor.mbt:94–104`.
   - `inner()` is not on the plan until that design is reviewed.

## Phase 2 in detail: the engine

Phase 2 adds the indentation core to `portable/syntax`, with unit tests over a
small test language. No language and no editor uses it yet.

```moonbit
/// What a line's indentation should be.
pub(all) enum Indent {
  Column(Int)   // this visual column
  Default       // no opinion: the editor uses the previous line's indentation
  Keep          // leave the line's whitespace as it is
}

/// What the indentation of a document depends on.
pub(all) struct IndentConfig { unit : Int; tab_size : Int; base : Int }

/// Where a line starts, lexically: in code, or inside a multi-line comment
/// or literal (string, heredoc, block scalar) begun on an earlier line.
pub(all) enum LineContext { Code; Comment; Literal }

/// A bracket-like delimiter: a character matched in structural tokens, or a
/// keyword matched as a whole `Keyword` token.
pub(all) enum Delimiter { Char(Char); Word(String) }

pub struct IndentRules {
  pairs : ReadOnlyArray[(Delimiter, Delimiter)]  // opener, closer
  align : ReadOnlyArray[Delimiter]   // openers whose contents align after them, as `(x,`
  outdent : WordSet                  // a line starting with one drops a level: `else`, `case`
  continues : (LineFacts) -> Bool    // a line ending this way indents the next once
  structural : ReadOnlyArray[TokenType]  // token types brackets count in; default [Punctuation]
}

/// One line, as `advance` reads it.
pub struct LineFacts {
  text : StringView
  tokens : ArrayView[Token]
  embedded : ArrayView[(Int, Int)]   // ranges `TokenSink::embed` filled: not this language
  indent : Int                       // the line's own indentation, in columns
  blank : Bool
}
pub fn LineFacts::new(text, tokens, embedded~, tab_size~) -> LineFacts

/// The indentation state at a line start: immutable, no line numbers.
#derive(Eq, Hash, Debug)
pub struct IndentState { priv frames : @list.List[Frame]; priv continued : Bool }
priv struct Frame { closer : Delimiter; base : Int; align : Int? }   // derives Eq, Hash
pub let IndentState::start : IndentState

pub fn IndentRules::advance(self, IndentState, LineFacts) -> IndentState
pub fn IndentRules::suggest(self, IndentState, LineContext, after : StringView, IndentConfig) -> Indent
pub fn IndentRules::electric(self, before_cursor : StringView) -> Bool
pub fn IndentRules::electric_source(self) -> String   // the same test as a JS RegExp source
```

- **`advance`:**
  - It walks tokens in order, skipping any inside an `embedded` range.
  - In a token whose type is `structural`, every code unit that is a `Char` delimiter counts; a `Word` delimiter counts only as a whole `Keyword` token.
  - An opener pushes `Frame { closer, base: facts.indent, align }`. `align` is the column of the first non-space text after the opener on the same line, when the opener is in `align` and such text exists.
  - A closer pops the nearest frame it closes, dropping any unclosed frames above it. A closer that closes nothing is ignored.
  - `continued` is `continues(facts)` when the line ends with frames still open or none; a blank line keeps the state.
  - The state is returned physically unchanged when nothing changed, and memory is allocated only when a frame is pushed or the state changes.
- **`suggest`:**
  - `Comment` gives `Default`, and `Literal` gives `Keep`.
  - With no frame: `Column(base)`, plus one unit when continued.
  - With a frame on top:
    - text that starts with its closer gives `Column(frame.base)`;
    - otherwise `Column(align)` when aligned;
    - otherwise `Column(frame.base + unit)`.
  - A leading `outdent` word removes one unit, but never below the frame's base. `continued` adds one unit, except before a closer.
- **Embedded ranges:** `TokenSink` records each `embed` call's range in host line offsets, in a lazily allocated array. `take` and `clear` reset it, and `embedded()` returns it.
- **Lexical context:** `Mode::new` gains `context? : (S) -> LineContext`, defaulting to `Code`, and `Tokenizer::context(TokenizerState) -> LineContext` exposes it. This is additive; languages fill it in when they adopt indentation in phases 5–7.
- **Electric input:** `electric` and `electric_source` both come from the same closers and outdent words. Each tests whether the text before the cursor is whitespace, then one closer or outdent word. One table feeds both, so they cannot disagree.
- **Not in phase 2:**
  - attaching rules to a `Mode` or `Tokenizer`, which is phase 4;
  - custom indenters and the generic erased form;
  - delegating to embedded languages.

## Verification

1. **Frozen CodeMirror 5 fixtures** (phase 1):
   - **The reference** is upstream CodeMirror 5, pinned in `.repos/codemirror5`, not the MoonBit ports: recording the ports would freeze their own differences. MoonBit, which upstream lacks, is the one language recorded from this project's mode, and its fixture says so.
   - **Packages and files:**
     - `portable/golden/corpus`: the 168 golden samples as an ordinary library (they were private test declarations);
     - `editor/tools/golden_corpus`: a JS executable that prints them as JSON;
     - `editor/test/gen_indent_fixtures.mjs`: the one-command recorder, run like `gen_headless_parity.mjs` (Playwright, the pinned upstream on `test/baseline.html`, the editor bundle on `test/native.html` for MoonBit);
     - `portable/golden/indent_cm5_data_test.mbt`: the generated answers, formatted by the generator, and `indent_cm5_test.mbt`, which defines and checks them. They are test files, so nothing is added to the published API.
   - **Mode specs:** each golden name maps to an explicit spec and the mode name it must resolve to; `mode/meta.js` misses 40 names and gets some wrong (PHP).
   - **The protocol**, as CodeMirror's highlighter runs a mode (`src/line/highlight.js`): blank lines go to `blankLine`, or the inner mode's; a token must advance within 10 tries; `lookAhead` reads the sample.
     - For each line, `indent(state, "", "")` (Enter on an empty line) and, unless the line is blank, `indent(state, after, line)` (re-indent).
     - Copies are not safe to probe: upstream Go writes into its context when asked about `case`, and the default `copyState` shares it. So each question gets a fresh mode and state, replayed from the first line.
   - **Rows** are `empty/actual`: a column, `P` for Pass, `N` for any other non-number, `-` when not asked.
2. **Comparison:** `indent-compare-<lang>.txt` lists every line where native and CodeMirror 5 differ. A language lands only when each difference is fixed or explained in its README.
3. **Editing tests:**
   - Enter between brackets.
   - Electric `}`, `else` and `case …:`.
   - `indentAuto`.
   - Tabs versus spaces.
   - Blank lines.
   - Incomplete programs.
4. **Incremental tests:**
   - After random edits, cached answers equal a fresh pass.
   - Convergence is checked on *both* the lexical and the indentation state, including a Go brace edit, since Go's lexical state holds no braces.
5. **Idempotence:** re-indenting a whole sample twice changes nothing the second time.
6. **Cost:**
   - `advance` adds less than 10% to tokenizing on the stress corpus, and allocates only on a push.
   - Re-indenting a 100k-line file is measured.

## Rollout (one PR each)

1. **Fixtures:** recorder and frozen CodeMirror 5 indentation data. No behaviour change.
2. **Engine:** `Indent`, `IndentConfig`, `LineFacts`, `Indentation`, `Electric`, the frame library, `rules(...)`, embedded ranges in `TokenSink`, and erasure in `Mode::tokenizer`. Unit tests only.
3. **Checkpoint provenance:** exact versus inexact saved states, consistent long-line handling, and `precise` replay from exact checkpoints. Behaviour is unchanged for CodeMirror 5 modes, and tests prove it.
4. **Editor wiring:** `indent_decision`, the adapter's state, config and blank lines, electric mapping, and wrapper forwarding. Native languages without an indenter behave as today.
5. **First languages, chosen by fixture fit:** CSS, SCSS and Less; Go; Rust; then the C-like family as a custom indenter from frames; then JavaScript, TypeScript and JSX (custom); MoonBit (custom).
6. **Keyword-block languages:** Ruby (custom), Lua, Julia, Crystal, VB, Verilog, VHDL.
7. **Other custom indenters:** Python, YAML, the Lisps (Clojure, Scheme, Common Lisp), XML and HTML, CoffeeScript and LiveScript.
8. **Embedded delegation:** after its own design review.
9. **The rest of the 58**, each with its fixture comparison.

Not in this plan: old mode names and MIME specs, comment and fold props, hint helpers. Those are the other retirement steps.

## Open questions

- Should a language's whitespace match the editor's ECMAScript whitespace (`portable/tokenizer/space.mbt`) rather than spaces and tabs? Proposed: yes for indentation counting, as CodeMirror's `countColumn` does.
- Do we keep CodeMirror 5's 150-column cap and its whitespace-only-line rule? Yes, unchanged.
