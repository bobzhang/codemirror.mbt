# Syntax highlighting engine

One highlighting engine for codemirror.mbt and openseek's code viewer. A
language is a pure line function over its own immutable state, and its output
is typed tokens with gaps between them. It has the core, 120 native language
packages ported from CodeMirror's modes (167 languages under 308 names), a
comparison with CodeMirror's output, a re-tokenizing check and a benchmark.
The 121 CodeMirror modes in `../modes` are unchanged.

| Package | What it holds |
| --- | --- |
| `syntax` | The contract: `Mode[S]`, `Tokenizer`, `TokenizerState`, `TokenSink`, `Tag`, `Language`, `Registry`, and the CodeMirror style table |
| `syntax/moonbit` | MoonBit as a `Mode[State]`; a `// language = <name>` comment highlights the next `#\|` block in that language |
| `syntax/markdown` | Markdown and GFM as a `Mode[State]`, with fenced languages and one line of lookahead |
| `syntax/<language>` | One package per language: its `mode(...)`, and `languages()` describing it for a `Registry` |
| `syntax/template` | What the template languages share: the HTML base they embed, and the engine of the `{{ }}`/`{% %}` family; see its README |
| `syntax/languages` | `all()`, every native language, and `tokenizer(name)` and `names()` over them |
| `syntax/benchmark` | `moon bench -p bobzhang/codemirror-lang/syntax/benchmark --release` |

## The contract

```moonbit nocheck
pub struct Mode[S] {
  name : String
  initial : S
  lookahead : Int
  tokenize_line : (StringView, S, TokenSink) -> S
}
```

- `tokenize_line` writes the tokens of one line to the sink and returns the
  state at the start of the next line. It never mutates its input state, and
  equal inputs give equal states: an equal state at the start of a line means
  the rest of the document tokenizes the same way.
- Configuration (a dialect, keyword sets, `gfm`, the fence resolver) is fixed
  when the `Mode` is built and never lives in `S`.
- `lookahead` is how many following lines `tokenize_line` may read, through
  `TokenSink::next_line(n)`. After an edit, callers re-tokenize from
  `lookahead` lines above the first changed line. An embedded mode reads no
  further than its host allows either: past that, `next_line` answers `None`,
  as if the document ended there, and `TokenSink::lookahead()` tells a mode
  how far it may read.
- `Mode::tokenizer()` erases `S` into a `Tokenizer`, the type
  `Registry::tokenizer` returns. It interns every state it sees, so a `TokenizerState` is a small
  integer, and two states of one tokenizer are equal exactly when the mode's
  states are. The table only grows and is freed with the tokenizer, so an
  editor gives each document its own: `Registry::tokenizer(name)` builds a
  new one, embedded languages included, on every call.
- `TokenSink::push(start, end, tag)` drops empty tokens and merges a token
  into the previous one when they touch and share a tag. Text not covered by a
  token is a gap and renders as plain text.
- A mode's mistakes (a token out of order, overlapping or outside its line,
  or a read past its own declared lookahead) are handled as the sink's
  `OnMistake` says, chosen when the sink is made. `Abort` is for tests, so
  they fail on the bug; `Tokenizer::tokenize` aborts. `Repair` is for
  editors: the sink trims or drops the bad token, answers the read with
  `None` and counts the mistake in `TokenSink::mistakes()`, so one mode's bug
  cannot take the editor down.
- A `Tag` is a `TokenType` plus `Modifier`s, packed in one `Int`.
  Types: keyword, variable, function, type, property, string, number, comment,
  operator, punctuation, tag, attribute, regexp, escape, meta, heading, link,
  emphasis, strong, quote, inserted, deleted, invalid. Modifiers: declaration,
  builtin, doc, readonly.
- A long list of words goes in a `WordSet`, or a `WordMap` when the words
  fall into groups, built once as a package-level `let`. Looking a
  `StringView` up allocates nothing and costs about what a `match` does,
  but a string `match` on a `StringView` compiles to a decision tree over
  every character: hundreds of kilobytes of JavaScript for a long list.
  Short matches stay `match`es.
- Tab-aware columns are a helper, `leading_whitespace`, not part of the line.
- Indentation is not part of a mode. It will be a separate set of rules per
  language.

An embedded language is an ordinary state field. Markdown's state holds the
fence's language as a small index into the languages it has resolved, plus
that language's own `TokenizerState`. It runs the language with
`TokenSink::embed`, which shifts the tokens to the fence's indentation.

MoonBit embeds the same way. A `// language = markdown` comment (or
`language: markdown`) marks the next `#|` block, before the block or before
the `let` that holds it:

```moonbit nocheck
let doc =
  // language = markdown
  #|# Title
  #|Some *emphasis* and `code`.
```

Each `#|` stays a string marker and the text after it is highlighted as
Markdown, with Markdown's state carried from one `#|` line to the next. A
blank line cancels a waiting comment, the block ends at its first line
without `#|`, and a name with no native mode leaves the block a plain string.
`embed`'s `following` argument lets the embedded language read ahead through
the next `#|` lines with the prefix removed, so a Markdown underline inside the
block still makes a heading.


## Languages and registries

Each language package describes its languages with `languages()`: a
`Language` is a name, its aliases, and a `build` function that makes a new
tokenizer. A host builds a `Registry` from the languages it wants:

```moonbit nocheck
let registry = @syntax.Registry::new([
  ..@moonbit.languages(),
  ..@markdown.languages(),
  ..@python.languages(),
]) catch {
  clash => abort("\{clash}") // two languages claim one name
}
let tokenizer = registry.tokenizer("mbt") // a new tokenizer, or None
```

`build` gets the registry's own lookup, so Markdown fences, MoonBit's
`// language` blocks and the other embedding modes find their languages in
the same registry. A block that names a language the host left out stays
plain, and the packages the host does not import stay out of its bundle.
Names match ASCII case-insensitively, and `Registry::new` raises a
`NameClash` when two languages claim one name. A registry never changes
once made. `@languages.all()` lists every native language, for a host that
wants them all.

## Indentation (engine only)

The indentation engine is in place; no language uses it yet. The design and its rollout are in [the plan](../../docs/native-indentation-plan.md).

**The model:**
- A language indents with an `Indenter[S, I]` over its own immutable state `I`, beside its lexical state `S`. `I` holds no line numbers, so equal states at a line start give equal answers afterwards.
- `advance` reads each finished line as `LineFacts`: its tokens, its indentation and its tab size. Any part of a token that an embedded language wrote is clipped out, using the ranges `TokenSink::embedded` records.
- `suggest` answers with an `Indent`:
  - `Column(n)`;
  - `Default`, the previous line's indentation;
  - `Keep`, leave the line as it is;
  - `Pass`, CodeMirror's `Pass`.

**Building blocks:**
- **`Frames[K]`:** an immutable stack of open constructs, each with a language-defined `kind`, the opening line's indentation, the opener's column, and whether code followed the opener.
  - `push` allocates one cell; `pop` and `pop_to` allocate nothing.
  - Equality and hashing walk the stack without recursion, so deep stacks are safe.
- **`BracketRules`:** indentation by brackets alone, for simple languages. It handles:
  - aligned openers;
  - several closers at the start of a line;
  - unmatched closers;
  - outdent words;
  - a continuation predicate.
- **`Electric`:** CodeMirror's two triggers:
  - `chars`, typed anywhere in the line;
  - `words` and `patterns`, tested on the text before the cursor.

  `matches` and `regexp_source` come from one table, and a JavaScript test checks that they agree.

`indent_test.mbt` builds a small language and runs indenters over it. Its cases are the ones each ported indenter will need:
- C's continuation;
- `foo(  x,` alignment;
- Go's and C's `case`;
- JavaScript's `vardef`;
- `Pass` inside a comment;
- Lua's depth.

## Comparison with the CodeMirror modes

`../golden/compare_test.mbt` runs each new mode on the golden sample of its
language. It maps CodeMirror's output through `tag_of_codemirror_style`, and
lists every difference by old and new tag in
`../golden/__snapshot__/compare-<language>.txt`. Spaces and tabs are not
compared. `codemirror-classes.txt` lists every class the 121 modes emit on
their samples and what the table makes of it. When a style has several
classes, the type earliest in `type_precedence` wins, and modifiers add up.

Every difference below is intended:

### MoonBit (1471 of 4485 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| comment → comment+doc | 1344 | `///` is a doc comment |
| gap → punctuation | 443 | Brackets, `:`, `,`, `.` and `;` are typed now |
| variable → property | 328 | A name after `.` is a field |
| variable → function | 260 | A name before `(`, `!(` or `?(` is a call (from openseek) |
| type+builtin → variable+builtin | 248 | `self` is a variable; CodeMirror styled it `builtin`, which maps to a type |
| type → type+builtin | 165 | `Int32`, `UInt64` and the other sized types are built in; CodeMirror's list lacked them |
| variable+declaration → function+declaration | 109 | The name after `fn` is a function |
| variable+builtin+readonly → type+builtin | 59 | CodeMirror's MoonBit mode used `atom` for built-in types |
| type → punctuation | 22 | The `::` of a `Type::` qualifier is punctuation; the qualifier stays a type |
| variable+declaration → type+declaration | 11 | The name after `struct`, `enum`, `type` and the like is a type |
| type+builtin → keyword | 9 | `true` and `false` are keywords, not types |
| attribute → type+builtin | 10 | `Int32?` is an option type; CodeMirror took it for a `y?` label |
| gap → operator | 3 | The `?` of `T?` |
| attribute → operator | 2 | The `?` of `Int32?`, as above |
| number → punctuation | 1 | The `.` of a tuple index `.1` |

### Markdown and GFM (3161 of 8250 units agree; the sample has no GFM-only syntax)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → gap | 2850 | List item text is prose; only the marker is typed |
| comment → string | 1977 | Code spans and unknown fenced code are strings, not comments |
| comment → (MoonBit tags) | 107 | ```` ```moonbit ```` fences are highlighted as MoonBit |
| comment → meta | 64 | Fence lines are meta (and `@pkg` inside MoonBit fences) |
| string → link | 79 | A link whose text is an image: the whole `[![alt](src)]` label is link |
| variable → punctuation | 12 | List markers are punctuation |

Markdown also differs where the sample has no example:

- A setext heading styles the paragraph's last line and its underline, as
  CodeMirror does; CommonMark would also include the earlier lines of the
  paragraph.
- Blockquote text is quote, but quote style does not continue on lazy
  continuation lines.
- Emphasis open at the end of a line continues on the next line of the same
  paragraph, as in CodeMirror; code spans do not.
- HTML blocks are not recognized; inline tags are `tag`.

## Re-tokenizing

`languages/retokenize_test.mbt` edits documents in the middle, re-tokenizes
from `lookahead` lines above the edit, and stops at the first unchanged line
whose state equals its old state. The result must equal tokenizing the edited
document from scratch, tokens and states alike. The Markdown edits cover an
underline that changes the line above it, a fence opened, edited and left
unclosed, and emphasis left open; the MoonBit edits cover a `// language`
block that is underlined, broken, closed early and stripped of its comment.

## Performance

Mean times with `--release`, from `syntax/benchmark` (124,600 lines of this
repository's MoonBit, 40 copies of 3,114 lines), on an Apple-silicon Mac:

| Benchmark | Native | Wasm-GC | JS |
| --- | ---: | ---: | ---: |
| CodeMirror's MoonBit mode (`modes/moonbit`) | 61.0 ms | 86.7 ms | 83.8 ms |
| Native MoonBit, erased `Tokenizer` | 25.2 ms | 35.5 ms | 47.1 ms |
| Native MoonBit, raw `Mode[State]` | 25.0 ms | 35.5 ms | 48.3 ms |
| Markdown with MoonBit fences, erased | 29.8 ms | 40.0 ms | 64.7 ms |
| Markdown with MoonBit fences, raw | 30.2 ms | 39.8 ms | 57.2 ms |

"Raw" threads the mode's own state through the same loop; "erased" goes
through the interning `Tokenizer`. The difference is the cost of erasure and
interning, and it is within noise. A state that changes on every line would
cost one hash lookup per line, which these inputs do not exercise.

A one-off run on the first 125,000 lines of openseek's `editor/` source gave
51.0 ms native and 74.5 ms JS for CodeMirror's mode, and 27.4 ms native and
53.6 ms JS for the new mode. Earlier reference numbers on 125k lines of
openseek source were 22.8 ms native and 39.8 ms JS for openseek's own lexer,
whose lexing the new mode reuses, and 54.8 ms for CodeMirror's mode. The new
mode adds declaration, label and field coloring to that lexer.
