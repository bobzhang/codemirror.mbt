# Julia

`mode()` is Julia as a `Mode[State]`, with no configuration. The state is
`Code`, a `#= =#` comment with its nesting depth, or an open string: its
kind says whether it is a `"` string or a `` ` `` command, triple-quoted,
and a string macro such as `raw"..."` or `r"..."` that takes no escapes or
interpolation.

Within a line:

- `$name` and `$(expr)` interpolate into strings and commands; the `$` and
  parentheses are `escape` and the expression is highlighted as code.
- The name after `function` or `macro` is `function+declaration`; the name
  after `struct`, `abstract type`, `primitive type` or `module` is
  `type+declaration`.
- A name before `(` or `.(` is a call (`function`), a name after `.` a
  `property`, and `Module.` before a name a qualifier (`meta`).
- Capitalized names are types, `type+builtin` for `Int64` and the other
  built-in types; `nothing`, `missing`, `NaN`, `Inf` and `pi` are
  `variable+readonly+builtin`; `true` and `false` are keywords; `in` and
  `isa` are operators, and so are arrows and the Mathematical Operators
  (`≤`, `√`, `∘`), except `∂` and `∇`, which start names.
- `@macro` is `meta`; `:symbol` is `variable+readonly`. After a value, `:`
  is the range operator and `'` the adjoint, as in CodeMirror.
- A string macro's prefix, such as `r` in `r"..."`, is `meta`, and `r"..."`
  is a `regexp`.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-julia.txt`. Every difference below is
intended.

### Julia (127 of 165 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 13 | Brackets, commas and semicolons are typed now |
| string → escape | 7 | `$` of an interpolation and `\u0041` are escapes |
| variable → type | 4 | Capitalized names are types: `T` and `Bar` |
| type+builtin → variable+readonly | 4 | `:sym` is a symbol; CodeMirror's `builtin` maps to a type |
| number → keyword | 3 | `end` inside an index is still the keyword `end` |
| variable+declaration → type+declaration | 3 | The name after `struct` is a type |
| type+builtin → operator | 2 | `::` is an operator; the type after it is a type of its own |
| string → variable | 1 | The name interpolated with `$x` |
| variable+declaration → function+declaration | 1 | The name after `function` is a function |
