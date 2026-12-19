# Scheme

`mode()` is Scheme as a `Mode[State]`, with no configuration. The state is
`Code`, a string, a `#| |#` comment with its nesting depth, or a datum
commented out with `#;`, with its bracket depth and the quote of a string
or `|symbol|` open inside it.

Within a line:

- The symbol after `(` is a call: special forms and standard macros
  (`define`, `lambda`, `let`, `cond` and so on) are keywords, standard
  procedures `function+builtin`, and other names `function`. Elsewhere a
  standard procedure is `variable+builtin`.
- The name `define`, `define-syntax` and their kin bind is a declaration,
  `(define (f x) ...)` declaring the function `f` and its parameters.
  The parameters of `lambda` and the names a `let` binds are
  `variable+declaration`, and a named `let`'s name is a function.
- A quoted symbol, and every symbol in a quoted list, is `variable+readonly`;
  the quote itself is `meta`, as are `` ` ``, `,` and `,@`. The elements of
  a `#(...)` vector are data too.
- A number followed by symbol characters, as in `1+` or `2d-vec`, is a
  symbol.
- `#t` and `#f` are keywords and `#\c` is a character (`string`).

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-scheme.txt`. Every difference below is
intended.

### Scheme (85 of 158 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → variable+readonly | 20 | Quoted symbols are constants the program names, not built-ins |
| type+builtin → keyword | 15 | Special forms are keywords; CodeMirror's `builtin` maps to a type |
| gap → variable | 8 | `|sym bol|` is a symbol; CodeMirror's `symbol` class maps to nothing |
| type+builtin → function+builtin | 7 | `display` is a standard procedure |
| variable → function+declaration | 6 | `(define (square x) ...)` defines `square` |
| variable → variable+declaration | 5 | The parameter `x`, and the names `let` binds |
| variable+builtin+readonly → punctuation | 4 | The brackets of a quoted list are punctuation |
| string → escape | 2 | Escape sequences inside strings are typed |
| variable → function+builtin | 2 | `*` and `+` are standard procedures |
| variable+builtin+readonly → meta | 2 | The quote is a reader prefix |
| variable+builtin+readonly → keyword | 2 | `#t` is a keyword, as `true` is in MoonBit |
