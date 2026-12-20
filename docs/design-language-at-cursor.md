# Design: the language at a cursor position

Status: revision 3, for step 4 of [retire-cm5-plan.md](retire-cm5-plan.md). Revisions 1 and 2 were reviewed by Codex (gpt-6.3-astra, xhigh then high), and this one takes in their findings.

## Problem

A native mode embeds its languages itself (HTML's scripts and styles, Markdown fences, MoonBit `#|` blocks, Vue templates). The editor still asks CodeMirror 5's question, "which mode is here?". Today the native mode answers with itself everywhere, so inside `<script>` the editor gets the wrong answers:
- comment syntax;
- electric input;
- `closeBrackets`;
- helpers;
- the `addModeClass` class.

The callers ask in three ways:

| Way | Callers | What they need |
|---|---|---|
| `@model.mode_at(doc, cfg, pos)` | `getModeAt`, electric input, `get_helpers` (wordChars, hint, hintWords, hardwrap, fold), comment, continuecomment, closebrackets, sql_hint, fold info | the inner **Mode**: its name, comment syntax, electric input, `helper_type` and props |
| `@mode.inner_mode(cm.get_mode(), tok.state)` called directly | css_hint, xml_hint, script_hints, closetag, continuelist | the inner Mode, and a **state** each reads in its own way |
| `read_token`, when `add_mode_class` is on | highlighting | each token's language **name** |

## Decisions

- **No exact cursor state.** Tokenizers return the state at the start of the next line. Tokenizing `line[:ch]` changes decisions about text before the cursor: a JavaScript string becomes unterminated, CSS's `a:hover {` reads as a property, and column 0 is a blank line to Markdown. So the query answers which language owns the position and which slice of the line it has. The few features that need more get their own queries:
  - XML's tag context, in [design-tag-context.md](design-tag-context.md);
  - CSS completion's context (step 7);
  - continuelist reads Markdown's state at the line's end, which already exists.

  JavaScript's scope-reading completion is being deleted.
- **Two paths.** A cursor query for editing, and a per-token language for highlighting. Neither changes native token output.
- **Stable modes, real states.** Editor metadata (the `Mode`) is cached per language name. A tokenizer state is never handed to another tokenizer instance, even one with the same name: state ids belong to each instance's own table.

## Design

### 1. Recording who owns what (`portable/syntax/sink.mbt`)

`Embedding` gains:
- `before : TokenizerState?`: the child's state at `start`. `embed` sets it; a language-only mark has none.
- `kind : Embed | Mark | Insertion`:
  - **`Embed`:** a real `embed` call.
  - **`Mark`:** a language-only range, from a host that runs a child lexer itself with typed state and no erased state to give (JSX expressions, Pug's JavaScript).
  - **`Insertion`:** an empty slice where the child language would start, recorded without running the child on a fictitious blank line. Examples are `<script>|` at the end of a line, `<script>|</script>`, and `|</script>` on a line inside a script.

New sink calls: `TokenSink::mark(start, end, tokenizer)`, `TokenSink::insertion(at, tokenizer, state)`, and `TokenSink::adopt(start, end, tokenizer, state, records)`.

`adopt` is for a host that tokenized a child into a private sink. Vue's interpolated template lines do this: Vue holds the HTML's erased starting state, so it records an `Embed` with `before` and forwards the private sink's nested records, shifted, so that `<script>` inside a template is still seen. Records are kept only by sinks made with `embeddings=true`, so highlighting with the default sink pays nothing. The fold collector reads `Embed` records only, so marks cannot clip brace folds.

`Tokenizer` gains `may_embed : Bool`, set by `Mode::new(.., embeds=true)` in the host languages: XML with content, Markdown, MoonBit, Vue, Pug, JSX, the templates and so on. A language that never embeds keeps every fast path.

### 2. Language spans of a line (`editor/native_mode`)

From a line's records, the reader computes **disjoint, sorted spans**: `[start, end) → (tokenizer, depth)`. The deepest record wins, and gaps belong to the host.

- **Splitting tokens:** the reader splits handed-out tokens at span boundaries, so `x()</script>`'s merged `()</` becomes `()` (JavaScript) and `</` (HTML). Splitting tokens of equal tags leaves the frozen comparison unchanged, since it compares one tag per code unit.
- **Highlighting:** the reader records the language of the token it just handed out. A new `ModeState` method, `token_mode(self) -> Mode?`, called by `read_token` **after** `token` when `add_mode_class` is on, returns it. Older modes keep the existing `inner_mode` call made before each token. `token_mode` reads a field set before `finish` clears the line, so the last token of a line is answered too.

### 3. The cursor query (`editor/mode`, `editor/model`)

```moonbit
trait ModeState {
  ...
  /// The language owning column `ch` of `line`, when `self` is the state at
  /// the start of `line`: its mode and the slice of the line it has.
  /// `None`: this mode cannot say, so ask `take_token` and `inner_mode`.
  locate(Self, line : String, ch : Int, next_line : (Int) -> String?) -> Array[Located]? = _
}

/// One language on the chain at the cursor, outermost first.
pub(all) struct Located {
  mode : Mode?        // None: the outer mode itself
  from : Int          // the language's slice of this line
  to : Int
  depth : Int         // 0 for the outer mode
  /// The language's state at `from`, from its own tokenizer instance, as
  /// a mode state that can answer that language's queries (such as the
  /// tag context). None for a `Mark`, which has none.
  before : &ModeState?
}

pub fn inner_at(doc, cfg, pos) -> Inner   // in @model
pub(all) struct Inner {
  mode : Mode                // the innermost language's
  state : &ModeState?        // the fallback path's state; None for native modes
  chain : Array[Located]     // outermost first; the innermost is last
}
```

A query for one language, such as the tag context, walks `chain` to the nearest entry whose mode answers it, and asks that entry's `before`. Each `before` comes from the tokenizer instance that recorded it, so no state crosses instances.

`inner_at`:
1. **Clip and set up:** clip `pos` and apply the tab-size fallback, as `take_token` does.
2. **Fast path:** if the document mode is not positional (`has_inner_mode` is false, and so is the native mode's `may_embed`), return the document mode at once, with no state, covering the whole line.
3. **Ask the mode:** otherwise take the **exact** state before the line, ask it to `locate`, and pass lookahead from the document (Markdown fences and MoonBit `#|` lines read ahead). That is one full-line pass with recording on.
4. **Fall back:** on `None`, run `take_token` plus `@mode.inner_mode`, as today. The result is their mode and state, with a chain of one entry covering the whole line.

`mode_at` becomes `inner_at(...).mode`. The second-row callers move to `inner_at`. For native modes they get `state = None` and use the dedicated queries above (step 7).

**Ownership at the cursor.** The innermost record with `start <= ch <= end` owns the cursor, so an insertion point and both edges of a script count as the script's. Among touching siblings, the one starting at `ch` wins: the cursor is about to type into it. Character ownership for highlighting stays half-open (section 2).

### 4. Stable child modes

The host native mode keeps a cache from language name to `@mode.Mode`, made once per host mode, so `physical_equal` across cursors holds (continuecomment). A child mode carries metadata only:
- comment syntax;
- electric input;
- `helper_type`;
- props, from step 3's language data, until then from the mode registered under the child's name.

A child mode is never given another tokenizer's state.

### 5. What editing commands do with the slice

`Inner.from` and `Inner.to` let commands treat a partial line deliberately. Commenting `x()` inside `<script>x()</script>` must not put `//` at column 0, before the HTML. Step 7 decides per command:
- **Line comments:** in a slice that does not start the line, use the language's block comment, or refuse.
- **Electric input:** matches against the slice's text.

Lint keeps asking at `(0, 0)` with the whole document. Embedded linting is not a goal.

## Costs

- **Never-embedding languages:** `mode_at` stays constant-time, and `find_start_line` keeps its 100-line lookback.
- **Embedding languages:** one exact-state lookup plus one line pass per query. That covers electric input, which calls `mode_at` on each keystroke, and the per-line fold helpers of fold-all.
  - **Lookup cost:** exact states come from checkpoints every 5 lines, so a query deep in an unvisited document replays once from its start. Edits invalidate checkpoints after the change only.
  - **Interning:** the line pass tokenizes whole lines from real line-start states, so it interns no new states.
- **Highlighting:** splitting by spans is a merge walk over a few spans per line, done only on lines with records.

## Tests

- **Ownership:**
  - `htmlmixed`: `<script>x</script>` at each edge, `<script>|`, `<script>|</script>`, `|</script>` on its own line, and an empty line inside a script;
  - `<style>`;
  - a Markdown fence;
  - MoonBit `#|` holding a fenced block (depth 2);
  - Vue's template on lines with and without `{{ }}`;
  - JSX expressions, once JSX marks them.
- **Highlighting:** the token split (`()</`) and `addModeClass` names, including a line's last token.
- **Editor behavior:** comment commands inside a script slice, electric input inside `<style>`, continuecomment with two cursors, stable child identity.
- **Fallback:** CodeMirror 5 modes answer through the old path, and the browser suite stays green.

## Not in scope

- Indentation inside embedded languages (step 6). It uses the records with `before`.
- CSS completion's own context query (step 7).
- PHP's HTML, which native PHP leaves as gaps.
