# Native indentation: plan

Status: revision 4. Phases 1–5 are merged with per-line indenters (CSS, SCSS and Less; Go; Rust; the C-like family; MoonBit; JavaScript, TypeScript and JSON). Revision 4 moves indentation to rules worked out on demand, Monaco style: JavaScript, TypeScript and JSON, CSS, SCSS and Less, Go, Rust, the C-like family and MoonBit have all moved, Go laid out as gofmt does, Rust as rustfmt does and MoonBit as `moon fmt` does, and the per-line engine is deleted; see the next section. Revisions 1–3 follow it as history and for the parts that still hold (fixtures, exact states, the editor's answer).

## Revision 4: rules, on demand

Indentation is a guess, and matching CodeMirror 5 exactly costs too much: JavaScript needed a port of upstream's whole parser (2,465 lines), and every highlighted line paid for advancing it, about 0.46 µs on top of 0.27 µs of tokenizing. Like Monaco (VS Code), a language now declares rules, and a line's answer is worked out when the editor asks for it, from the lines above it. Highlighting does no indentation work.

- **Rules** (`portable/syntax/rules.mbt`, `IndentRules`, attached with `Mode::with_indent_rules`): brackets, and per-language predicates over a line's tokens, `indent_after`, `indent_next`, `continues`, `continued` and `inside`, the flag `statement_blocks` (a `{` left open on a continued statement's last line opens the statement's block), plus `continuing`, `literal` and `stars` over the lexical state at a line's start (`continuing`: the line carries on the statement above, as inside a CSS value or at-rule prelude). `Tokenizer::indent(target, before, above, config)` answers, reading `above` (the lines above, nearest first) only as far as it needs, usually a few lines; finding a closer's opener scans up to it. The doc comment of `IndentRules` gives the algorithm.
- **Token-aware, unlike Monaco:** brackets and keywords in strings, comments and embedded languages never count. A closer goes back to its opener's line (Monaco's electric brackets), and the line after one that closes brackets opened above goes back there too, so `foo(a,` / `b);` / `next()` comes out right.
- **The editor** (`editor/native_mode`): the mode's state keeps a persistent list of the lines it read (text, start offset, lexical state before), one small allocation per line, and `indent_decision` hands the list to `Tokenizer::indent`. States stay exact (`exact_indent`), so the list is the document's. Nesting needs nothing more: a mode nested in a multiplexing mode keeps the parts it read, which are the lines of its language. The JS facade's `mode.indent(state, textAfter, line)` works from a state alone, as before.
- **Measured against CodeMirror 5, not held to it:** the golden comparison reports how far the rules agree (`golden/__snapshot__/indent-rules-<name>.txt`), and each language's README explains the differences. Re-indenting twice must change nothing.
- **Rollout:** JavaScript, TypeScript and JSON first (the parser port is deleted), then CSS, SCSS and Less (the per-line context columns are deleted), then Go (gofmt's layout, not CodeMirror 5's), then Rust (rustfmt's), the C-like family and MoonBit (`moon fmt`'s), each compared with its former answers: every language has moved, and `Indenter`, `IndentState`, `BracketRules`, the frame library and the editor's per-line advancing are deleted. Phases 6–9 are written as rules from the start, with keyword brackets (`do` … `end`) for the keyword-block languages.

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

- **Where it's attached:** not as an optional generic argument of `Mode::new`, which would leave `I` uninferred at every existing call. As built in phase 4, the generic `Mode::with_indenter(self, Indenter[S, I])` captures `I` in a closure that receives the lexical lookup.
- **Erasure:** `Mode::tokenizer()` erases it beside the tokenizer, sharing the lookup from interned ids to `S`, and exposes it as `Tokenizer::indentation() -> Indentation?`.
- **Erased state:** an opaque, immutable `IndentState` object over the typed `I`, with no equality, since nothing compares erased states (see "Phase 4 in detail"). The typed `I` stays `Eq + Hash`.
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
   - An exact query, `exact_state_before`, answers what a replay from the first line gives. It keeps its own checkpoints and validity, invalidated where text changes, so the approximate and precise paths (`editor/core/methods.mbt:300–307`) and their caches keep CodeMirror's behaviour.
   - Smart indent for a mode with `indent_decision` asks for it (phase 4).
   - See "Phase 3 in detail" below.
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

Codex's review of the first draft (replaying 829 frozen rows of clike, javascript, css, go, rust, ruby and lua) showed that no single declarative rule set reproduces the brace languages:
- C-like has statement frames, and an unbraced `if` indents its body but not a following `{`.
- JavaScript has `vardef`: `const x =` continues at 6, `let x =` at 4.
- `switch` has separate label and body levels, while Go puts both at the same column.
- CSS resumes the parent context after `}`.
- Lua counts depth.

So the core is a per-language indenter over its own immutable state, ported from each CodeMirror 5 `indent` function as the tokenizers were. Declarative rules are one helper for simple languages, not the contract.

### Types (all opaque, built through constructors with defaulted labelled arguments)

```moonbit
pub(all) enum Indent {
  Column(Int)  // this visual column
  Default      // the editor's fallback: the previous line's indentation
  Keep         // leave the line's whitespace as it is, even when re-indenting
  Pass         // CodeMirror's Pass: keep an ordinary line, clear a blank line, and use
               // the previous line's indentation when re-indenting on purpose
}

pub struct IndentConfig { unit : Int; tab_size : Int; base : Int }
pub fn IndentConfig::new(unit? = 2, tab_size? = 4, base? = 0) -> IndentConfig

/// The line being indented: its full text and the text after its whitespace.
pub struct Target { text : StringView; after : StringView }

/// One finished line, as an indenter's `advance` reads it.
pub struct LineFacts { text; tokens; indent : Int; tab_size : Int; blank : Bool }
pub fn LineFacts::new(text, tokens, tab_size~, embedded? = []) -> LineFacts
// `tokens` is already clipped: every token part inside an `embedded` range is removed
// (partial overlaps split; nested embeds count once), so an indenter never sees a
// foreign language's punctuation.
pub fn LineFacts::column(self, offset : Int) -> Int   // the visual column of an offset, tab-aware

/// A language's indentation, over its own immutable state `I`.
pub struct Indenter[S, I] {
  initial : (IndentConfig) -> I                                  // C-like, JS and Go start from base - unit
  advance : (I, S, LineFacts, S, IndentConfig) -> I               // lexical states before and after the line
  suggest : (I, S, Target, IndentConfig) -> Indent                // S: the lexical state at the line start
  electric : Electric
}
pub fn[S, I] Indenter::new(initial~, advance~, suggest~, electric? = Electric::none()) -> Indenter[S, I]
```

- `I` must be `Eq + Hash`, immutable, and hold no line numbers. Equal `I` and equal lexical state at a line start mean every later answer is equal.
- The indenter reads the typed lexical state, so CodeMirror's "inside a comment or string" checks (C comments give `P`, Lua's long strings give a column) are each language's own decision. No shared `LineContext` enum is needed.
- `Indent` has four cases, so the 22 frozen `P` rows have an exact answer. A fifth answer would be a breaking change, made deliberately, together with the editor mapping.
- A change of `IndentConfig` invalidates every saved indentation state, because `initial` and `advance` read it: the editor re-indents from the top, as it does for a tab-size change today.

### The frame library (for indenters in any package)

```moonbit
pub struct Frames[K]                     // an immutable stack: Eq + Hash when K is
pub fn Frames::empty() -> Frames[K]
pub fn Frames::push(self, Frame[K]) -> Frames[K]
pub fn Frames::pop(self) -> Frames[K]
pub fn Frames::top(self) -> Frame[K]?
pub fn Frames::pop_to(self, (K) -> Bool) -> Frames[K]   // pop through the nearest match; unchanged if none
pub fn Frames::depth(self) -> Int

pub struct Frame[K] { kind : K; base : Int; column : Int; aligned : Bool }
pub fn Frame::new(kind, base~, column~, aligned~) -> Frame[K]
```

- `kind` is the language's own enum: brace, paren, statement, case body, vardef and so on.
- `base` is the indentation of the line that opened the frame. `column` is the opener's visual column. `aligned` says whether significant code followed the opener on its line; comments alone don't count.
- CodeMirror's `foo(  x,` (continuation 4, closing `)` at 3) needs exactly `column` and `aligned`.
- Frames share their tails. `push` allocates one cell. `pop` and `pop_to` allocate nothing. An unchanged line returns the same `I` physically.
- A language state that changes without a push, such as Ruby's `continuedLine` or Go's case context, may allocate a new `I`. The benchmark measures those transitions separately; zero allocation is promised only for unchanged lines and pops.

### Helpers, not contracts

As built, the API differs from the sketches above in these ways:
- `structural` and `in_comment` are methods of `LineFacts`.
- `Frames::iter` lists the frames from the top down.
- `BracketRules::new(pairs~ = "()[]{}", align~, outdent~, continues?, structural~)` takes its brackets as alternating opener and closer characters.
- `Electric::triggered_by(inserted)` tests the `chars` trigger.

- **`structural(facts, types~ = [Punctuation])`:** iterates the clipped tokens of the given token types, yielding each code unit with its offset. Brackets are counted only in these tokens.
- **`BracketRules`:** pairs, aligning openers, outdent words and a continuation predicate, built with `BracketRules::new(...)`. `.indenter()` turns them into an `Indenter[S, BracketState]`. Phase 5 tries it on the languages whose CodeMirror 5 indenters are essentially brackets plus `indentUnit` (Go, Rust's simple mode, simple-mode languages), and keeps it only where it matches the fixtures. C-like, JavaScript, CSS, Ruby and Lua get ported indenters.
- **`Electric`:** `Electric::new(chars? : String, words? : Array[String], patterns? : Array[(String, (StringView) -> Bool)])`. It has two triggers, as CodeMirror 5 does:
  - **`chars`:** CodeMirror's `electricChars`, such as Go's `"{}):"` and CSS's `"}"`. Typing any of these characters anywhere re-indents the line. `chars()` returns them for the editor's `electric_chars`. Tests cover multi-character insertions and triggers typed after existing text.
  - **`words` and `patterns`:** CodeMirror's `electricInput`, tested against the text before the cursor. `matches(before_cursor)` and `regexp_source()` both come from the same words and patterns.
  - It keeps its source characters and words, so `matches(before_cursor)` and `regexp_source()` come from one table.
  - `patterns` pairs a JS regexp source with its portable predicate, for CodeMirror's custom `electricInput`, such as C-like's `case …:` and Go's `"{}):"`. Each pair is tested against the other in unit tests over sample inputs.

### TokenSink

- `embed` records its range in host line offsets, in a lazily allocated array; nested embeds record the outermost range only.
- `embedded()` returns the ranges; `take` and `clear` reset them. Read them before `take`.
- `TokenSink::push` merges equal adjacent tags, so clipping works on ranges, not on token boundaries.

### Not in phase 2

- **Attaching an indenter to a `Mode`, and erasing `I`:** phase 4 wires the editor. It attaches through `Mode::with_indenter` and erases the state into the `Tokenizer`; the erased state needs no equality.
- **Embedded delegation.**
- **Any language.**

### Tests

- **A toy brace language:** `if`, `case` and parens, with an indenter built from frames.
- **`BracketRules`:**
  - aligned and unaligned openers;
  - leading and multiple closers;
  - unmatched closers;
  - trailing comments after an opener.
- **Codex's counterexamples:**
  - C's unterminated declaration (`2/-`);
  - `foo(  x,` (continuation 4, `)` at 3);
  - Go's case rows (`6/6`);
  - JS's `const`/`let` continuation;
  - SCSS's comment row (`2/2`);
  - Lua's depth rows.

  Each becomes a toy-language test of the frame operations that the ported indenter will need.
- **Frames:** independently rebuilt equal states compare equal, hash equally, and find each other in a `Map`, on js, native, wasm-gc and wasm, including 10,000-deep stacks. Hash values are never compared across backends.
- **Allocation:** an unchanged line returns its state physically equal, and pops allocate nothing. Custom state changes are benchmarked, not promised free.
- **`Pass`:** the editor-side mapping (ordinary line kept, blank line cleared, re-indent uses the previous line) is tested in phase 4 against the 22 frozen `P` rows.
- **Clipping:** partial, nested and merged-token overlaps with embedded ranges.
- **Electric:** for every table in the tests, `matches` agrees with `regexp_source` compiled in JS.

## Phase 3 in detail: checkpoint provenance

### Where a saved state can be wrong today

A line's `state_after` is the mode state after that line. Four ways it can differ from a replay from the document's start:

1. **A guessed start.** With no saved state in the 100 lines before `n` (1,000 for nested modes), the approximate read restarts from the start state at the least-indented line (`find_start_line`), and saves what it computes.
2. **A stale state.** An edit at line `e` retreats `mode_frontier` to `e`, but saved states after `e` stay. An approximate read takes the nearest saved state, stale or not, and saves what it computes from it.
3. **A skipped long line.** A line longer than `max_highlight_length` is handled three ways:
   - `get_line_styles` and the worker's visible path restore the state from before the line;
   - the worker's offscreen path skips it;
   - replay (`get_context_before`) processes it.
   The first two save a state that ignores the line.
4. **Lookahead.** A state that looked `k` lines ahead depends on those lines too.

`precise` (CodeMirror's `getStateAfter(line, true)`) answers 2 and 4: it takes only a saved state at `search - 1` with `search + look_ahead <= mode_frontier`. It does not answer 1 and 3: a state computed from a guess, or across a skipped line, below the frontier passes.

The first design review (Codex) also showed that any rule built on the shared `mode_frontier` can let a stale state pass:
- **Lookahead resurrection:** a precise replay or the worker raises the frontier past an edit without recomputing a lower state that looked ahead to it.
- **Lookahead past the end:** only lookups that found a line are recorded.
- **Renumbering:** a hosted linked document renumbered by an edit above it keeps absolute frontiers.

Exact replay that rewrote the shared caches would also change later approximate answers. So the exact query keeps a cache of its own.

### The exact cache

- **Checkpoints and the cache:**
  - `Line::exact_after : ExactCheckpoint?` holds a state and `ahead`: the furthest line past its own that the mode asked for, found or not. The replay context counts that in `Context::tried_ahead`, beside CodeMirror's `max_look_ahead`, which stays as it was.
  - `Doc::exact : ExactCache` holds:
    - `lines`: how many lines from `doc.first` are unchanged since the exact checkpoints among them were computed;
    - the mode and tab size they were computed with;
    - a generation that every edit, renumbering, emptying and change of key moves on;
    - a count of the `update_doc` calls in progress, nested ones included.
- **Validity:** a checkpoint after line `first + k` is valid when `ahead < lines - k`.
  - Positions relative to `first` make renumbering harmless.
  - The subtraction keeps a lookahead past the last representable line from overflowing.
  - For the same reason, the query counts lines from `first` (in `Int64` against the requested line), and `is_line` compares in `Int64`: the line after the last can lie past the largest `Int32`, and so can the distance from a negative first line.
- **Invalidation** happens in `update_doc`, the one place text changes, whatever hosts the document:
  - an edit at line `e` lowers `lines` to `e - first`;
  - a checkpoint below `e` that looked ahead to `e` is then invalid too.
  
  It cannot become valid again without being recomputed. A replay carries the lookahead on (`tried_ahead` counts down line by line, also from the checkpoint it starts at), so every checkpoint between a line and the line it looked ahead to reads that line too. A replay past the edit therefore starts below all of them and rewrites them.
- **Other resets:**
  - `update_line` clears the changed line's checkpoint;
  - `reset_highlighting` clears them all and empties the cache;
  - so does a change of mode (checked by identity, so a bare `set_mode` counts) or of tab size.
  - A host that changes what a mode does without a new `Mode` (registering an inner mode, say) calls `reset_highlighting`, as the highlighter needs too.
- **Independent copies:** a checkpoint is only safe if `ModeState::copy` shares nothing mutable. CodeMirror's modes may copy shallowly (Go shares its contexts), so `Mode::independent_copies` (default false) says it holds. For other modes the exact query replays from `doc.first` every time and caches nothing: still exact, never stale. Phase 4's native adapter sets it, since engine states are values.
- **Reentrancy:**
  - A replay takes the generation before calling into the mode (`copy`, the start state, tokenizing).
  - It reads on while the lines it is counting exist, by their current numbers (and looks ahead from there, even after a renumbering mid-line), so a callback that deletes lines cannot crash it, and a reset or nested query under another key does not cut its answer short.
  - It publishes its checkpoints only at the end, only if the generation is unchanged, and only if no `update_doc` is in progress: a height callback, possibly after a nested edit of its own, sees lines half changed.
  - A bare `set_mode` to another mode moves the generation too: the document's mode decides how blank lines reach inner states, so checkpoints from a replay that straddled a switch must not be published under the old mode.
- **`exact_state_before(doc, cfg, n)`:**
  - searches back from `min(n, first + lines)` for a valid checkpoint, or else starts at `doc.first` with the start state;
  - replays every line in full, saving a checkpoint every fifth line and before `n`, and clearing the rest;
  - raises `lines` to `n - first`.
- **What it leaves alone:** the approximate and precise paths, `state_after`, both frontiers and the worker. They behave exactly as before, and a test runs the same random steps on two documents, one also taking exact queries, and compares every line's saved state, styles and both frontiers.
- **Cost:**
  - the first exact query in a document replays from its first line, as `precise` does;
  - after an edit, a query replays from the nearest checkpoint below the edit that did not look ahead to it;
  - the backward search starts at the trusted prefix, so it does not walk the untrusted lines.

### Tests

The tests are white-box, in `model`, over toy modes.
- **The mode:**
  - its state is a checksum of every line it read and of each line's indentation column, which depends on the tab size;
  - a line starting with `>` also folds in the line two below it;
  - a counter counts tokenizer calls.
- **The oracle:**
  - every checkpoint the exact query would trust holds the state a replay from `doc.first` gives;
  - the exact answer at a random line matches that replay.
- **The scenarios:**
  - **Unchanged behaviour:**
    - cold reads still guess;
    - precise still trusts a guessed state under a raised frontier, while exact does not;
    - with and without exact queries, the shared caches and frontiers come out identical over random steps.
  - **Edits:**
    - an edit, then approximate warming over the stale states after it, then exact;
    - undo, redo and `reset_highlighting`.
  - **Long lines:** skipped offscreen and restored on screen, then exact across them.
  - **Lookahead:**
    - an edit inside a checkpoint's lookahead, then a replay past it;
    - a replay that starts from a checkpoint inherits its lookahead;
    - a lookahead past the end, then a line appended.
  - **Renumbering:** a linked document renumbered down and up by its parent, then edited.
  - **Keys:** a new mode without `reset_highlighting`, and a new tab size.
  - **Copies:** a mode whose copies share state is replayed from the first line and caches nothing.
  - **Reentrancy:**
    - a query from `update_doc`'s height callback, also after a nested edit;
    - a tokenizer that, mid-replay:
      - edits an earlier line;
      - deletes lines ahead;
      - asks under another tab size (the outer answer is still whole);
      - resets highlighting;
      - switches to a mode that sends blank lines to inner states, then back;
      - renumbers a linked document by editing its parent.
  - **Extremes:**
    - a shared-copy mode in a document starting below zero;
    - a lookahead past the last representable line, also with the last line at the largest `Int32`.
  - **Cost:** after an edit at line 4,000 of 5,000, the query before line 4,001 tokenizes at most 6 lines.
  - **Random orders:** 40 seeds of 40 random steps over edits, approximate and precise reads, styling, worker slices, token queries and exact queries.
- **Mutation checks:** removing any one guard fails a test:
  - invalidation in `update_doc`;
  - counting lookups that found nothing;
  - inheriting a checkpoint's lookahead;
  - the mode key;
  - the tab-size key;
  - the copy capability;
  - the generation:
    - emptying the cache;
    - renumbering;
    - switching modes;
  - reading on to the end rather than stopping;
  - the nesting count;
  - the uncached search's start;
  - the overflow-free validity test;
  - counting from `first`.
- The existing editor and model suites pass unchanged on every backend.

## Phase 4 in detail: editor wiring

Native languages can now carry an indenter, and the editor asks it. No language gets one in this phase: every registered language behaves as today, and tests use a toy brace language.

### Attaching and erasing (`portable/syntax`)

- `Mode::with_indenter(self, indenter : Indenter[S, I]) -> Mode[S]` stores the indenter in a private field, as a closure that captures `I`.
- `Mode::tokenizer` erases it beside the tokenizer, with the same lookup from interned ids to `S`. `Tokenizer::indentation() -> Indentation?` returns it.
- **`Indentation`** (opaque):
  - `initial(config) -> IndentState`;
  - `electric() -> Electric`.
- **`IndentState`** (opaque, immutable) is an object over one typed `I`:
  - `advance(before : TokenizerState, facts, after : TokenizerState, config) -> IndentState`;
  - `suggest(lexical : TokenizerState, target, config) -> Indent`.
  - `advance` returns the same object when the typed state comes back physically equal, so an unchanged line allocates nothing.
  - A changed state costs one object and its two closures.
- **No equality on `IndentState`:** the plan deferred erasure until erased states could be compared. Nothing compares them:
  - CodeMirror saves states and never compares them, and neither does the exact query;
  - tests compare suggestions.
  
  So erasure needs no `Eq`, and none is offered. The typed `I` still has to be `Eq + Hash` for the engine's own tests and for a later convergence check.
- **Ids from another tokenizer:** `TokenizerState` ids only mean something to the tokenizer that made them. Passing one tokenizer's ids to another's `IndentState` is a caller error, as it already is for `tokenize_line`.

### The editor's answer (`editor/mode`, `editor/model`)

- **The decision type:** `pub(all) enum IndentDecision { Column(Int32); Default; Keep; Pass }` in `editor/mode`. It mirrors `@syntax.Indent`; the mode package does not depend on the engine.
- **`ModeState::indent_decision(text_after, line, tab_size) -> IndentDecision?`:**
  - It defaults to `None`, meaning "ask the legacy `indent`".
  - It is asked once, before whitespace is cleared, and only `Keep` counts on a whitespace-only line that is not being indented aggressively.
  - It takes the tab size because a mode state has no stream: `suggest` needs it to measure the target line.
- **`Mode.exact_indent : Bool`** (`Mode::new(exact_indent~ = false)`): smart indent reads the state from `exact_state_before` instead of `state_before`.
- **In `indent_line_in_op`:**
  - The state is asked once, even for a whitespace-only line, so that `Keep` can return false before the line is cleared.
  - CodeMirror never asked the mode about such a line when the indent is not aggressive. The answer is ignored there except for `Keep`, so whitespace-only lines are still cleared.

  | Answer | Ordinary line | Whitespace-only, not aggressive | Aggressive (Enter) |
  | --- | --- | --- | --- |
  | `Column(n)`, `n ≤ 150` | `n` | cleared | `n` |
  | `Column(n)`, `n > 150` | kept (return false) | cleared | `Prev` |
  | `Default` | `Prev` | cleared | `Prev` |
  | `Keep` | kept | kept | kept |
  | `Pass` | kept | cleared | `Prev` |
  | `None` | legacy `indent`, unchanged | cleared | legacy |

  - `Pass` and an oversized `Column` follow CodeMirror's `Pass` exactly.
  - A negative column becomes 0, as today.
- **Wrappers:**
  - `overlay_mode` forwards `indent_decision` to the base and copies `exact_indent`.
  - `multiplexing_mode` (JS only) routes `indent_decision` as it routes `indent`. It asks the active inner mode, answering `Pass` if that mode does not indent, and otherwise the outer mode, also with `Pass` if it does not indent. Its `exact_indent` is true when the outer mode or any inner mode has it.
- **Blank lines, once (fixing an older bug):**
  - **The bug:** the highlighter called a wrapper's `blank_line` and then, when it gave no style, the inner mode's too. Upstream's `callBlankLine` calls the inner mode only when the outer mode has no `blankLine`. So an overlay over a mode with a blank-line handler ran that handler twice.
  - **The fix:** `ModeState::blank_line_in(stream) -> BlankLine` (`Unhandled`, or `Handled(style)`) defaults to `Unhandled`. `@mode.call_blank_line` falls back to the old rule only for `Unhandled`.
  - **Who implements it:** overlay, multiplex, JS modes (when the object has `blankLine`) and the native mode implement it. The highlighter and `runMode` call it with the line's stream, which gives a native blank line its tab size and lookahead.
  - **The ports:** the CodeMirror 5 ports that wrap modes and have a blank-line handler (htmlembedded, markdown, yaml-frontmatter, slim) implement the hook too, as upstream calls their handler alone. Markdown's handler resets its own state and does not call a fenced block's mode, as upstream's does not.
- **Edits made while indenting:**
  - `exact_state_stamped` returns the state with an `ExactStamp` taken before any mode callback. `ExactStamp::current(doc)` is false once anything has edited, renumbered, re-keyed or begun updating the document since.
  - Smart indent checks it after the state is read, after the decision (and the legacy `indent`), and after each read of the options. If anything changed, it leaves the line alone and returns false. Exact modes use the stamp from `exact_state_stamped`; other modes take one before `state_before`, since their decision is now asked about whitespace-only lines too. A stamp taken during `update_doc` (from one of its callbacks) is never current, so indentation asked for there leaves the line alone.
  - **Not covered:** a tokenizer that deletes lines during `state_before`'s replay still crashes the older highlighter's iteration before any check runs. It does the same when rendering today, for any mode, and the exact path reads on safely.
  - `indent_selection` clips the range start it restores, and `reindent_electric` skips a cursor whose line is gone. Either can follow a refused line in the same loop.
- **The JS API:**
  - A MoonBit mode's facade marks its own `indent` with a hidden `__mbindent`.
  - When a JS factory returns the facade and it is wrapped afresh, the wrapper keeps `exact_indent`, read from a hidden `__mbnative` that wrapping never overwrites. It also forwards `indent_decision` to the MoonBit state, as long as JS has not replaced `indent`.
  - The facade's own `blankLine` (marked `__mbblank`) forwards `blank_line_in` with the stream, so the MoonBit state decides whether it handled the line. A JS mode's own `blankLine` handles its blank lines, as upstream.
  - Neither wrapper claims `independent_copies`, so their exact queries replay from the first line every time. That is correct but slow, and caching them waits for an audit of their copies.

### The adapter (`editor/native_mode`)

- **What `LineReader` gains:**
  - the tokenizer's `Indentation`, `None` without an indenter;
  - the current `IndentState`, `None` until the first line is read. That line starts it with its own stream's tab size, so a `tabSize` change, which resets states without rebuilding the mode, never leaves a stale `initial`. A question asked before any line starts a fresh state with the question's tab size;
  - `unit`, the mode config's `indent_unit`; `indentUnit` rebuilds the mode, so it is never stale;
  - `base`, the start state's argument;
  - `tab_size`: the last stream's, used only by the stream-less `blank_line` and the plain `indent`.
- **`mode(tokenizer, name~, like?, indent_unit~ = 2, tab_size~ = 4)`;** `define_mode` passes the editor's config.
- **Advancing:**
  - **Once per line:**
    - in `read`, from the lexical states before and after the line and the line's facts;
    - in `blank_line_in` (or, from a wrapper without a stream, `blank_line`), with blank facts, after tokenizing the blank line with the stream's lookahead.
  - **Facts:**
    - Facts are measured over the stream's whole string. When a host hands over the rest of a line, the tokens and embedded ranges shift by the offset, and the host's part counts as embedded. Columns are then true columns and the indentation is the whole line's, as CodeMirror's `stream.column()` and `stream.indentation()` see them.
    - The tab size is the stream's.
- **Columns** are measured over the stream's whole string, so tab stops fall where CodeMirror's do.
  - A host that hides a prefix (`hide_first_chars`) makes CodeMirror subtract that prefix's width from every column. These columns keep it, a constant shift that affects only native modes nested in such hosts (Soy, Pug). No host nests one today.
- **Hand-overs:** a multiplexing host can hand the native mode several pieces of one line, and each advances the state as a line of its own, as the lexical state already does. Indenting inside a host waits for delegation (phase 8).
- **Answering:** `indent_decision` calls `suggest` with the state's lexical state, the target line, and the editor's tab size.
  - The target is `line` when it ends with `text_after`. Otherwise it is `text_after`, because callers of the JS API may pass only that.
  - The legacy `indent` projects `Column(n)` to `Some(n)` and anything else to `None`, with the remembered tab size.
- **Capabilities:**
  - `has_indent` and `exact_indent` are true exactly when the tokenizer has an indentation.
  - `independent_copies` is always true: a `LineReader` copy shares only immutable values and append-only intern tables.
- **Electric:**
  - nonempty `chars()` → `electric_chars`;
  - a `regexp_source()` → `electric_input = ElectricInput::of(source, matches)`.

  CodeMirror ignores electric input when there are electric characters, so `Electric::new` now refuses both. `BracketRules` uses its closers as characters, or, when it has outdent words, as words beside them.
- **Config:** `IndentConfig` now accepts a unit of 0, as `indentUnit` may be. A tab size of 0 counts as 8, and a negative base as 0.

### Not in phase 4

- Any language's indenter (phase 5).
- Delegating to an embedded language's indenter (phase 8).
- Caching exact states for overlay and multiplex.

### Tests

- **Engine:**
  - the erased answers equal the typed indenter's over a toy brace language, for four indenters and two configs;
  - `Electric` refuses characters with words, and `BracketRules` picks one kind;
  - an unchanged line returns the same `IndentState`;
  - a tokenizer without an indenter has no `Indentation`.
- **The decision table:** a test mode answering each decision, on ordinary, whitespace-only and aggressive lines, including `Keep` on a whitespace-only line, `Column(150)` and `Column(151)`, a negative column, and `None` falling back to `indent`. The exact and approximate reads give the same results.
- **Edits made while indenting:** an edit during the replay (the target line deleted), during the decision (a deletion, an insertion above, a mode change), or during either read of the options, and a linked document renumbered during the replay. Each leaves the line alone. With the checks removed, all four tests fail.
  - The same for a mode without exact states, and for `indent_selection` and `reindent_electric` (with an electric pattern), whose loops then skip what is gone. Each test fails without its guard.
- **Exact state:** after a long run of lines, approximate state guesses wrong and exact state answers right. A mode without `exact_indent` still uses `state_before`.
- **Native adapter with the toy indenter:**
  - Enter between braces;
  - electric `}`;
  - re-indenting a block;
  - blank lines advance exactly once, alone and under an overlay (without the hook, the overlay case advances 8 times over 5 lines);
  - base indentation from the start state;
  - tab size from the stream;
  - a host handing over the rest of a line, which gives true columns (JS, with `multiplexing_mode`).
- **Electric mapping:**
  - characters;
  - a pattern, through `ElectricInput` on every backend.
- **Wrappers:** overlay forwards decisions and the exact flag; multiplex routes them, with `Pass` outside an indenting mode (JS).
- **The JS API:** a facade wrapped afresh keeps decisions and exactness until JS replaces `indent`, and regains exactness when `indent` is restored. The facade's own `blankLine` lets the MoonBit state decide, with the stream; a JS `blankLine` handles the line.
- **Ports:** a blank line reaches yaml-frontmatter's base mode once.
- **Unchanged:** the full suites, including every CodeMirror 5 indentation test and native mode tests, pass untouched.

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
2. **Comparison:** `golden/__snapshot__/indent-compare-<lang>.txt` lists every line where native and CodeMirror 5 differ (`golden/indent_compare_test.mbt`, which also checks that every language with an indenter has one). A language lands only when each difference is fixed or explained in its README.
   - Golden samples are small, so each language also records upstream's answers on harder samples of its own, in its package's tests, with every difference listed and explained. Upstream modes run in node with `src/util/StringStream.js` and a stub `CodeMirror` object, replaying from the first line for each question as the fixture recorder does.
   - **Idempotence** is checked for every language with an indenter in the same harness (item 5).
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
2. **Engine:** `Indent`, `IndentConfig`, `Target`, `LineFacts`, `Indenter`, `Electric`, the frame library, `BracketRules`, and embedded ranges in `TokenSink`. Unit tests only; attaching to modes and erasure wait for phase 4.
3. **Checkpoint provenance:** an exact query with its own checkpoints, invalidated where text changes. Behaviour is unchanged for CodeMirror 5 modes, and tests prove it.
4. **Editor wiring:** `indent_decision`, the adapter's state, config and blank lines, electric mapping, and wrapper forwarding. This includes the blank-line fix for wrappers, the stale-edit checks and the JS facade. Native languages without an indenter behave as today.
5. **First languages, chosen by fixture fit:** CSS, SCSS and Less; Go; Rust; then the C-like family as a custom indenter from frames; then JavaScript, TypeScript and JSX (custom); MoonBit (custom).
6. **Keyword-block languages:** Ruby (custom), Lua, Julia, Crystal, VB, Verilog, VHDL.
7. **Other custom indenters:** Python, YAML, the Lisps (Clojure, Scheme, Common Lisp), XML and HTML, CoffeeScript and LiveScript.
8. **Embedded delegation:** after its own design review.
9. **The rest of the 58**, each with its fixture comparison.

Not in this plan: old mode names and MIME specs, comment and fold props, hint helpers. Those are the other retirement steps.

## Open questions

- Should a language's whitespace match the editor's ECMAScript whitespace (`portable/tokenizer/space.mbt`) rather than spaces and tabs? Proposed: yes for indentation counting, as CodeMirror's `countColumn` does.
- Do we keep CodeMirror 5's 150-column cap and its whitespace-only-line rule? Yes, unchanged.
