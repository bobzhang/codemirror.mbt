# Elm

`mode()` is Elm as a `Mode[State]`, with no configuration. The state is
`Code`, a block comment with its nesting depth (and whether it is a `{-| -}`
doc comment), a `"""` string, or a `[glsl| |]` shader.

Within a line:

- A lowercase name at column 0 or right after `let` is
  `variable+declaration`; the name after `type` or `type alias` is
  `type+declaration`.
- `M.` before a name is a module qualifier (`meta`).
- `Int`, `Maybe`, `Just` and the other core types and constructors are
  `type+builtin`; other capitalized names are `type`.
- Operators, including `=`, `:`, `->` and `..`, are `operator`; brackets and
  commas are `punctuation`.
- `{-| -}` is `comment+doc`, and escapes in strings are `escape`.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-elm.txt`. Every difference below is
intended.

### Elm (153 of 188 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → operator | 9 | `=`, `:`, `>` and `..` are operators |
| variable → type | 8 | Module and type names are types (CodeMirror's `variable-2`) |
| type+builtin → punctuation | 6 | Brackets are punctuation; CodeMirror styled them `builtin` |
| variable → type+declaration | 5 | The name after `type alias` is being defined |
| string → escape | 4 | Escape sequences inside strings are typed |
| variable → type+builtin | 3 | `Int` is a core type |

Elm also differs where the sample has no example: a doc comment is
`comment+doc`, `List.map` has a `meta` qualifier, and an unclosed `'` or
`"` string ends with its line without an error.
