# MoonBit

`mode(resolve?)` is MoonBit as a `Mode[State]`. `languages` knows it as
`moonbit` and `mbt`. No MoonBit token survives a line end, so without
`resolve` the state never changes; with it, a `// language = <name>`
comment highlights the next `#|` block in that language (see `mode`'s
documentation).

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
