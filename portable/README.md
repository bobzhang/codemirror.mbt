# CodeMirror language modes for MoonBit

This module highlights source on JavaScript, Native and Wasm-GC, in two ways:

- **The native engine** (`syntax`, new in 0.2.0): 168 languages under 310
  names, each a pure line function over an immutable state, producing typed
  tokens. Built for editors: states compare in O(1), so re-highlighting after
  an edit stops as soon as a line ends in the same state, and languages embed
  each other (Markdown fences, HTML `<script>`, MoonBit `#|` blocks).
  New in 0.3.0: **code folding** for a whole document in one pass (below),
  and **indentation** by rules, worked out from the tokens
  ([syntax/README.md](syntax/README.md#indentation)).
- **The CodeMirror 5 modes** (`modes`, and the root package below): the 121
  original modes, ported line for line, producing CodeMirror style strings.
  Modes for Rocq (`modes/rocq`) and Jasmin (`modes/jasmin`) produce the same
  style strings.

## The native engine

List the languages you need, so that only those are linked in, and build a
registry once:

```moonbit nocheck
import {
  "bobzhang/codemirror-lang/syntax",
  "bobzhang/codemirror-lang/syntax/markdown",
  "bobzhang/codemirror-lang/syntax/go",
}
```

```moonbit nocheck
let registry = @syntax.Registry::new([..@markdown.languages(), ..@go.languages()])
let go = registry.tokenizer("go").unwrap()
let lines = go.tokenize("package main\n")
// lines[0]: `package` (0..7) is a keyword and `main` (8..12) meta;
// lines[1], after the line break, is empty
```

For an editor, keep the state at the end of each line and call
`tokenize_line(line, state, sink)` from the first changed line until a line
ends in the state it had before. `syntax/languages` has every language at
once. [syntax/README.md](syntax/README.md) describes the contract, the
token types and how each language compares with its CodeMirror 5 mode.

## Code folding

`syntax/fold` finds every range a document can fold in one pass of its
tokenizer. A language describes what it folds as data on its mode
(`Mode::with_folding`), and the tokenizer built from the mode carries it
(`Tokenizer::folding`):

- `Brackets("{}[]")`: bracket pairs.
- `BlockComments("/*", "*/", nested=false)`: block comments.
- `LineComments("//", docs=Some("///"))`: runs of two or more lines holding
  only a line comment; doc comments never join a run.
- `Regions(prefix="//", start="#region", end="#endregion")`: regions
  between marker comments. Where a region crosses another range, the
  region wins.
- `Indentation`: a line folds the deeper lines after it, as CodeMirror
  5's indent fold does (Python, YAML, CoffeeScript, Ruby); blank lines and
  lines that start with a comment do not count.
- `Headings(marker='#', underlined=true)`: sections, as CodeMirror 5's
  Markdown fold finds them. Typst's (`marker='='`) stay inside the brackets
  around them.
- `Outline(outline)`: the language's own pass over a block's lines, for
  folds the rules can't describe. Its folds replace each other range that
  reaches into their headers, unless the range lies inside one or holds
  one whole, header and all.

MoonBit's outline (`syntax/moonbit/outline.mbt`) is openseek's editor's: the
body of a top-level `fn`, `struct`, `enum`, `extenum`, `trait` or
`suberror` folds from its opening brace (a `Declaration` range) and its
header stays visible, however many lines it spans and whatever prefixes,
attributes or comments it has. A body whose closing line goes on with the
next declaration (`}; let x = 1`) folds only to the line before it. Runs of
plain `//` comments fold at the top level as openseek finds them, and inside
bodies too. Its scan agrees with openseek's on every `.mbt` file in this
repository, the core library and openseek, except that it also folds a trait
object's methods (`fn &Logger::log`), which openseek misses. It leaves out
openseek's `/* */` handling, since MoonBit has no block comments. A
multi-line `#|` or `$|` string folds as a `String` range, at the top level
or in a body: its lines fold after the line before them (the `let x =`
that holds them, or the `let x = #|…` line where the string starts), which
stays visible. Ranges in code embedded in the string fold inside it.

openseek collapses a MoonBit file's top-level ranges when it opens the
file, so what is at the top level matters: `golden/fold_moonbit_autofold_test.mbt`
pins it. On every `.mbt` file above, the top-level declarations and comment
runs are openseek's outline folds (but for trait objects' methods). The
other top-level ranges are multi-line strings, with the line before each
visible as openseek's indentation fold leaves it, and the brackets of long
top-level constructs: tests, tables, calls and bodyless signatures. openseek's indentation folds
collapse much the same, though not always the same lines: a test with its
parameters on several lines folds them and its body apart, and a closing
`])` folds with the call it ends.

Each language's markers follow its editors' convention: `// #region` in
JavaScript, `#region` in C# and PowerShell, `#pragma region` in C and C++,
`// region` (or `// #region`) in Java, Kotlin, Scala, Dart and Groovy,
`# region` in Python, YAML, CoffeeScript and Ruby, `// region:` in Rust,
`/* #region */` in CSS, `-- #region` in SQL and `<!-- #region -->` in
Markdown. Only brackets the tokenizer
marks as punctuation count: not those in comments, strings, quoted names,
interpolation delimiters or embedded languages.

```moonbit
let tokenizer = @languages.tokenizer("go").unwrap()
let folds = @fold.collect(tokenizer, text) // at most 5000 ranges
for range in folds.ranges {
  // range.kind: Brackets, BlockComment, …; range.from, range.to: @fold.Pos
}
let source = @syntax.lines(text)
let lines = folds.lines(n => source[n]) // for a line-folding gutter
```

`ranges` are sorted by start and nested: two ranges are disjoint, or one
holds the other. A range lies between its delimiters and spans lines. Past
`limit` ranges, the shallowest are kept (`total` counts them all), so a
kept range's enclosing ranges are kept too. `Folds::lines` gives the ranges
in whole lines, one per start line, with a closing bracket that starts its
line left visible, and a line such as `}).filter(x => {` too, where the
next fold starts.

Embedded languages fold by their own rules: script and style in HTML,
fenced code in Markdown, and MoonBit's `#|` blocks in another language.
Their ranges are in the document's own offsets, past whatever the host
strips before tokenizing them (a `#|` prefix, a fence's indentation). The
sink tells the pass where each piece of embedded text lies
(`TokenSink::embeddings`). A block that runs to the end of its line goes on
in the next line's first piece in the same language (across a blank line a
host skips, too); every other piece starts a block, and blocks fold apart.

A host that tokenizes line by line already can feed a `Builder` instead:
`builder.push(line, sink)` after each line, before the sink is cleared, then
`builder.finish()`. For folds in embedded languages, make the sink with
`TokenSink::new(.., embeddings=true)`.

`golden/__snapshot__/fold-compare.txt` compares the ranges with CodeMirror
5's fold gutter on the golden samples. The differences are deliberate:

- CodeMirror 5 also folds within a line (a one-line `/* */` comment, a
  single `#include` or `import`). The pass only gives ranges that span lines.
- Parentheses fold in the Lisps (Clojure's CodeMirror 5 mode folds only `{}`
  and `[]`), in SQL (CodeMirror 5 folds only its comments), in Go, for
  `import (`, `const (`, `var (` and `type (` groups, and in MoonBit, so a
  long top-level call (`let policy = Policy(`) folds as one range.
- Runs of line comments and regions fold; CodeMirror 5 has neither, so
  the comparison leaves them out.
- LiveScript, which shares CoffeeScript's mode, folds by indentation;
  CodeMirror 5 does not fold it.
- Code in a Markdown fence folds by its language's rules; CodeMirror 5's
  Markdown fold only folds sections.
- Block comments fold where the language has them, though CodeMirror 5's
  mode names none (Scheme's `#| |#`; Ruby's `=begin` and `=end`;
  CoffeeScript's `###` and LiveScript's `/* */`; `/* */` in ASN.1 and TTCN
  configuration files; FCL's `(* *)` alongside `/* */`). They nest where the language nests
  them (Rust, Swift, Kotlin, Scala, Dart, D's `/+ +/`, the Lisps, SQL).
  MoonBit has only line comments.

`syntax/fold/cm5` is CodeMirror 5's fold addon without the editor: its range
finders (`brace_finder`, `brace_paren_finder`, `import_finder`,
`include_finder`, `comment_finder`, `indent_finder`, `markdown_finder`,
`auto_finder`) and how `foldCode` picks a range (`find_fold`). An editor
gives its lines, token styles and mode through the `Source` trait and its
folds through `Folds`; marking the fold is the editor's. Positions
(`syntax/fold`'s `Pos`) are 0-based lines and UTF-16 offsets.

## The CodeMirror 5 modes

To select a mode by name, import the root package in `moon.pkg`.

```moonbit
import {
  "bobzhang/codemirror-lang" @highlight,
}
```

```moonbit
let lines = @highlight.tokenize("Go", "package main\r\n").unwrap()
let first = lines[0][0] // offsets 0..7, style Some("keyword")
```

Use any directory name under `modes/` or one of the language aliases in
the [lookup table](highlight.mbt). For example, `ts` selects TypeScript,
`erb` selects HTML with Ruby, and `rpm-changes` selects the RPM changelog
format. Names are ASCII case-insensitive. An unknown name returns `None`.
Each line has an array of spans with a style and half-open UTF-16 offsets.
A trailing line break produces a final empty array.

For a specific mode, import its package directly. For example, import
`bobzhang/codemirror-lang/modes/diff` for unified diffs.

```moonbit
let lines = @diff.tokenize("+hello\r\n")
let first = lines[0][0] // offsets 0..6, style Some("positive")
```

The [Go mode](modes/go/README.mbt.md) provides incremental highlighting and
indentation through `bobzhang/codemirror-lang/modes/go`. Its `tokenize_spans`
function returns the same span type as the diff mode.

## Enum constructors in existing editor packages

A re-exported enum keeps its type identity. When using an existing editor
package, include the enum name in expressions and patterns. For example,
change `@javascript.TypeScript` to `@javascript.Dialect::TypeScript`.
Values can be passed directly to the corresponding language-library API.
The same rule applies to `@css.KeywordGroup`.
