# R

`mode()` is R as a `Mode[State]`, with no configuration. The state is
`Code`, a string with its quote, or a raw string such as `r"(...)"` with its
closing bracket, dash count and quote.

Within a line:

- A name assigned with `<-`, `<<-` or `=` outside parentheses is a
  declaration: `function+declaration` when `function` or `\` follows,
  `variable+declaration` otherwise. The parameters of `function(...)` are
  `variable+declaration`.
- `name =` inside other parentheses is a named argument (`attribute`), even
  when its value is a function.
- A name before `(` is a call, `function+builtin` for `c`, `list`, `print`
  and other base functions; `x$name` and `x@name` are `property`; `pkg::`
  is a qualifier (`meta`).
- `TRUE`, `FALSE`, `NULL`, `NA`, `Inf` and `NaN` are keywords; `%op%`,
  `|>` and the assignment arrows are operators; a backquoted name is a
  `variable`; `#'` is a roxygen doc comment (`comment+doc`).

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-r.txt`. Every difference below is
intended.

### R (78 of 143 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 21 | Brackets, commas and semicolons are typed now |
| string → escape | 10 | Escape sequences inside strings are typed |
| type → variable | 9 | A backquoted name is a variable; CodeMirror's `variable-3` maps to a type |
| variable → function+builtin | 6 | `c` and `print` are base functions |
| variable+builtin+readonly → keyword | 6 | `TRUE` and `NA` are reserved words |
| type+builtin → function+builtin | 4 | `list` is a base function; CodeMirror's `builtin` maps to a type |
| variable → variable+declaration | 4 | Top-level assignments and parameters define names |
| variable → number | 2 | `2.5e3` is one number; CodeMirror stopped at `e` |
| variable → attribute | 2 | `a = TRUE` inside a call is a named argument |
| variable → function+declaration | 1 | `f <- function(...)` defines `f` |
