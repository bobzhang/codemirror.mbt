# MoonBit

`mode(resolve?)` is MoonBit as a `Mode[State]`. `languages` knows it as
`moonbit` and `mbt`. No MoonBit token survives a line end, so without
`resolve` the state never changes; with it, a `// language = <name>`
comment highlights the next `#|` block in that language (see `mode`'s
documentation).

## Indentation

The mode indents MoonBit (`indent.mbt`). Upstream CodeMirror 5 has no
MoonBit mode, so the reference is this project's CodeMirror 5-style
MoonBit mode (`modes/moonbit`), whose answers on the golden sample are
recorded in `golden/indent_cm5_data_test.mbt` with `source: Port`. Like
that mode, it keeps a stack of brackets:

- every `(`, `[` or `{` outside strings, comments and `\{ ... }`
  interpolations pushes, and every `)`, `]` or `}` pops, whatever bracket
  opened it;
- a line goes one unit past the line of the latest open bracket;
- a line that starts with closers goes back, once for each closer as long
  as they touch (`})` twice, `} )` once).

Only `}`, `]` or `)` alone on its line re-indents it as it is typed, as in
the port.

The answers agree with the port's on every line of the golden sample
(`golden/__snapshot__/indent-compare-moonbit.txt`). Harder samples, with
the port's answers recorded from its own `State::indent`, are in
`indent_test.mbt`. There native differs on purpose, following the layout
`moon fmt` gives code, which the port does not know:

| Case | Port | Native |
| --- | --- | --- |
| A line after one that ends with `=`, `=>` or a compound assignment such as `+=` (`let x =`, `0 =>`) | At the bracket level | One unit past that line, as a value or an arm's body on its own line; comment lines and blank lines in between keep it |
| A `#\|` or `$\|` line after another | At the bracket level; after a `$\|` line it passes | Lines up with the line before, so a multiline string re-indents as a whole and its text, after the markers, is never touched. An empty line after one lines up too, since Enter in a block most often continues it, and a blank line ends the block |
| A `#\|` line after a string that starts after code, `let s = #\|a` | At the bracket level | One unit past that line |
| A closer whose bracket was opened on a line indented differently from the stack, as after `let x =` then `foo(` | At the column the stack keeps below it | At the line that opened the bracket, as CodeMirror 5's brace languages do |
| A lone `}` closing the `{` of `foo({` | One unit in, at the `{`'s own column | At `foo({`'s line |
| A condition that spans lines, `if a &&` then `b {` | The body one unit past `b {`, the `}` back by the stack | The `{` belongs to the `if` line: the body one unit past it and the `}` under it, also after a call that spans lines (`) {`) |
| A line after a trailing binary operator such as `&&`, `+` or `\|\|` | At the bracket level | One unit past the expression's first line when that line starts with a keyword such as `if`, `let` or `return`, or has an assignment; under it for a bare expression; and after `while`, lined up with the condition |
| The line after an unclosed `"` string | Passes, as if the string went on | Indents as code: MoonBit strings end at the line end |
| An unclosed `\{` interpolation | Carries it into the next lines | Ends it at the line end |

These rules reproduce how `moon fmt` lays out this repository's MoonBit
code on all but about 0.6% of its lines: re-indenting eleven of its
largest files, some 14,800 lines, moves 90. The rest are layouts it does
not model:

- a pattern with alternatives on lines of their own, each starting with
  `|`;
- a line that continues with a leading `is`, `.` method or `|>`, which
  stays at the bracket level, as in the port;
- `let x = if f(` with its arguments hanging two units in.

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
