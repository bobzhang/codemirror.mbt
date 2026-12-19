# Haskell

`mode()` is Haskell as a `Mode[State]`, with no configuration. The state is
`Code`, a block comment or pragma with its nesting depth, or a string gap
(a string broken with `\` at the end of a line and resumed with `\` on the
next). Nothing else survives a line end.

Within a line:

- A lowercase name that starts a line at column 0, or follows `let` or
  `where`, is a declaration (`variable+declaration`).
- The name after `data`, `newtype`, `type` or `class` is `type+declaration`.
- `M.` before a name or operator is a module qualifier (`meta`).
- Prelude types and constructors are `type+builtin`, Prelude functions
  `function+builtin`, and `otherwise`, `pi` and the bounds
  `variable+builtin`.
- Every symbolic operator, reserved ones such as `=`, `::` and `->`
  included, is `operator`, and so is a backquoted function such as `` `elem` ``.
- `-- |` and `-- ^` line comments and `{-| -}` block comments are Haddock
  (`comment+doc`); `{-# #-}` pragmas are `meta`.
- `qualified`, `as` and `hiding` are keywords on an `import` line, and
  `family` and `instance` after `type` or `data`.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-haskell.txt`. Every difference below is
intended.

### Haskell (108 of 189 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 13 | Brackets, commas and semicolons are typed now |
| type+builtin → function+builtin | 11 | Prelude functions are functions; CodeMirror's `builtin` maps to a type |
| variable → variable+declaration | 10 | A name at column 0, or after `let`, is being defined |
| variable → type | 8 | Capitalized names are types and constructors (CodeMirror's `variable-2`) |
| type+builtin → operator | 7 | `++`, `*` and other Prelude operators are operators, and so is `` `elem` `` |
| keyword → operator | 6 | Reserved operators `::`, `=` and `..` are operators |
| variable → string | 5 | The string gap: line 10 resumes the string after `\`; CodeMirror reported an error at the leading spaces and lost the string |
| invalid → function+builtin | 5 | The rest of line 10 is code again once the string closes |
| gap → number | 4 | Hexadecimal literals are numbers; CodeMirror's `integer` class maps to nothing |
| invalid → string | 4 | The closing quote of the resumed string, and `'c'` after it |
| string → escape | 3 | Escape sequences inside strings are typed |
| gap → operator | 2 | The backquotes of `` `elem` `` |
| invalid → operator | 2 | `>>` after the resumed string |
| keyword → escape | 1 | The `\` that resumes a string gap is part of the string, not the lambda keyword |

Haskell also differs where the sample has no example:

- `-->` and other operators that start with dashes but contain another
  symbol are operators, as the Haskell report says; `--` followed only by
  dashes starts a comment.
- An unclosed string ends with its line, without an error.
