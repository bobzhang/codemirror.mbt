# MoonBit

`mode(resolve?)` is MoonBit as a `Mode[State]`. `languages` knows it as
`moonbit` and `mbt`. No MoonBit token survives a line end, so without
`resolve` the state never changes; with it, a `// language = <name>`
comment highlights the next `#|` block in that language (see `mode`'s
documentation).

## Indentation

MoonBit indents by rules (`rules.mbt`, `@syntax.IndentRules`), laid out as
`moon fmt` lays code out: a line's indentation is worked out when it is
asked for, from the lines above it, and highlighting does no indentation
work. The rules read tokens, so brackets in strings, comments and an
embedded language's `#|` block never count.

- **Brackets:** a line after one that leaves `(`, `[` or `{` open goes one
  unit in from it. A line starting with `}`, `)` or `]` goes back to the
  line holding the outermost one's opener, and so does the line after one
  that closes brackets opened above it.
- **Continued statements:** a line after one ending with a binary operator,
  `=`, `=>`, `->` or `match`, and a line starting with `|>`, `.`, a
  cascade's `..name(` (not a spread, `..xs,`) or `is`, continue the
  statement. As `moon fmt` does, they
  hang one unit in from its first line when that line has a keyword such as
  `let`, `if`, `return` or an arm's guard `if`, or an assignment (`x =`,
  `+=`, an arm's `=>`), outside brackets; a bare expression's lines stay
  under it (`a &&` / `b`, `xs` / `.iter()`), and a `while` condition's line
  up after `while`. A value on the line after `=` or `=>` goes one unit in,
  and hangs its own lines from its first line.
- **Blocks after conditions:** a `{` (and no other bracket) left open by a
  line after one that ends with `&&`, `||`, a comparison or `match` (`if a
  &&` / `b {`, `) > 0 {` after a call spanning lines), or by a chain or
  `is` line (`.any(f) {`, `is Some(x) else {`), belongs to the statement's
  first line, so the block and its `}` sit by the `if`, as do a following
  `} else {`. A chain line's `|> x => {` keeps its body on its own line.
- **Multi-line strings:** a `#|` or `$|` line right after another lines up
  with it, so a string moves as a whole and its text after the markers is
  never touched; an empty line after one lines up too, since Enter there
  most often continues the string. MoonBit has no block
  comments and its strings end at the line end, so no line is left alone
  (`Pass`).
- **Electric input:** typing `}`, `)`, `]`, `|>`, `.`, `#|` or `$|` alone on
  a line re-indents it.

Upstream CodeMirror 5 has no MoonBit mode, so the golden reference is this
project's CodeMirror 5-style MoonBit mode (`modes/moonbit`), whose answers
are recorded in `golden/indent_cm5_data_test.mbt` with `source: Port`. The
rules agree with it on every answer of the golden sample: 388 on its 201
lines, plus 14 blank lines with nothing to indent, reported as 402 of 402
(`golden/__snapshot__/indent-rules-moonbit.txt`). Harder samples, with the
port's answers, are in `indent_test.mbt`; there the rules differ where the
sample is indented oddly, since they build on the lines above as written,
and on purpose where `moon fmt` lays code out differently:

| Case | Port | Rules |
| --- | --- | --- |
| A line after one that ends with `=`, `=>` or a compound assignment such as `+=` (`let x =`, `0 =>`) | At the bracket level | One unit past that line, as a value or an arm's body on its own line; comment lines in between keep it |
| A `#\|` or `$\|` line after another | At the bracket level; after a `$\|` line it passes | Lines up with the line before. An empty line after one lines up too |
| A closer whose bracket was opened on a line indented differently from the stack | At the column the stack keeps below it | At the line that opened the bracket |
| A condition that spans lines, `if a &&` then `b {` | The body one unit past `b {`, the `}` back by the stack | The `{` belongs to the `if` line: the body one unit past it and the `}` under it, also after a call that spans lines (`) {`) |
| A line after a trailing binary operator such as `&&`, `+` or `\|\|` | At the bracket level | One unit past the statement's first line when it has a keyword or an assignment; under it for a bare expression; after `while`, lined up with the condition |
| A line starting with `\|>`, `.`, `..name(` or `is` | At the bracket level | Continues the statement, as above |
| The line after an unclosed `"` string | Passes, as if the string went on | Indents as code: MoonBit strings end at the line end |

Re-indenting fourteen of this repository's largest MoonBit files, all as
`moon fmt` leaves them (16,708 lines), moves 226 lines (1.4%). 179 of them
are five long or-pattern lists, `word` / `is ("and"` / `| "as"`, which
`moon fmt` keeps at the `is` line's level where the rules indent inside the
`(`. Most of the other 47 are brackets that `moon fmt` indents two units in
because the expression goes on around them (`let top = f(` … `).top`, `if
f(` … `) {`), which the rules cannot see when the bracket opens. A `for`
header spread over lines, lined up after `for`, is not followed either.

## openseek's lexer cases

`openseek_cases_test.mbt` holds every case of openseek's MoonBit lexer
tests (`editor/syntax/lang_moonbit/lexer_test.mbt`): 18 tests, 80 sources
(69 one-line sources, 11 whole documents), each rendered as one
`start-end tag text` line per token in document offsets.

openseek's tags map to ours as follows: `Keyword` → `keyword`;
`Identifier`, `Variable` → `variable`; `String` → `string`; `Number` →
`number`; `Comment` → `comment`; `CommentDoc` → `comment+doc`;
`Punctuation`, `Delimiter` → `punctuation`; `Operator` → `operator`;
`Type` → `type`; `Function` → `function`; `Constant` →
`variable+builtin+readonly` or `number`; `StringEscape` → `escape`;
`Regexp` → `regexp`; `Invalid` → `invalid`; `Plain` → no token. Our
modifiers are finer and not counted as differences: declared names add
`declaration` (`fn parse`, `let x`, `suberror FixtureError`), built-in
types and `self` add `builtin`.

The cases found two bugs here, both checked against `moonc`:

- `1e3` is the number `1` and the identifier `e3`: a decimal exponent needs
  a `.` (`1.0e3`). The integer pattern no longer takes an exponent.
- `typealias`, `traitalias` and `fnalias` are no longer keywords (`let
  typealias = 1` compiles); they are ordinary identifiers.

Every remaining difference is intended:

| Source | openseek | Here | Why |
| --- | --- | --- | --- |
| `@pkg`, `@core`, `@my-org/core-utils` | `Type` | `meta` | A package qualifier is not a type; CodeMirror's MoonBit mode styles it as meta |
| `#doc.ui`, `#external` | `Attribute` | `meta` | Attributes are meta, as in CodeMirror's MoonBit mode; `attribute` is kept for labels |
| `value~` | `Identifier` `value`, `Operator` `~` | `attribute` `value~` | A labelled argument; the compiler lexes `label~` as one token |
| `value~~` | `Identifier` `value`, `Operator` `~~` | `attribute` `value~`, `operator` `~` | As above; MoonBit has no `~~` operator |
| `obj.let` | `Identifier` `let` | `property` `let` | A name after `.` is a field or method |
| `true` | `Constant` | `keyword` | `true` and `false` are keywords in the compiler (`let true = 1` does not parse), as `if` and `match` are |
| `let s = "open` then a next line | state test with a foreign incoming state | the states between lines are all the initial state | This API has no foreign state to pass in; without `resolve` the state never changes |
