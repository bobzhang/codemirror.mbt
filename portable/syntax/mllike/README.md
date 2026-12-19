# OCaml, F# and Standard ML

`mode(dialect~)` is the ML family as a `Mode[State]`; `dialect` is `OCaml`
(the default), `FSharp` or `SML` and lives in the `Mode`, not the state.
The registry maps `ocaml`, `mllike` and `ml` to OCaml, `fsharp` and `f#` to
F#, and `sml` to Standard ML. The state is `Code`, a nested `(* *)` comment
with its depth (and whether it is a `(** *)` doc comment), a `"` string,
OCaml's `{id| |id}` quoted string with its `id`, or F#'s `"""` and `@""`
strings.

Within a line:

- The name after `let`, `and`, `val` (and F#'s `member`, `use` and the
  like, SML's `fun`) is a declaration: `function+declaration` when
  parameters follow it, `variable+declaration` otherwise. F#'s
  `member this.Name` declares `Name`.
- The name after `type`, `exception`, `module` and the like is
  `type+declaration`.
- `Module.` before a name is a qualifier (`meta`); other capitalized names
  are constructors (`type`), and `'a` is a type variable (`type`).
- OCaml's `~label` and `?label` are `attribute`, and `` `Tag `` is `type`.
- Built-in types such as `int` are `type+builtin`, functions such as `raise`
  `function+builtin`, `true` and `false` keywords, and word operators such
  as `mod` and SML's `div` operators.
- F# `//` and `///` comments, `#if` lines (`meta`), `let!` and the other
  `!` keywords; SML `#"c"` characters.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden samples, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-{mllike,fsharp,sml,ml}.txt`. The `mllike`,
`sml` and `ml` cases run the OCaml sample. Every difference below is
intended.

### OCaml (126 of 178 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → attribute | 10 | `~label` and `?opt` are labelled arguments, as in MoonBit |
| variable → type | 9 | `Not_found` is a constructor |
| type → type+builtin | 8 | `int` and `float` are built-in types |
| gap → punctuation | 5 | Brackets, commas and semicolons are typed now |
| type+builtin → function+builtin | 5 | `raise` is a function |
| quote → type | 4 | A polymorphic variant is a constructor, not a quote |
| variable → function+declaration | 4 | The name `let rec` binds, with parameters after it, is a function |
| string → escape | 2 | Escape sequences inside strings are typed |
| operator → punctuation | 2 | The `:` of a type annotation is punctuation |
| variable → variable+declaration | 2 | The names `let` and `and` bind are being defined |
| variable → type+declaration | 1 | The name after `type` is being defined |

### F# (60 of 77 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 8 | Brackets, commas and semicolons are typed now |
| type+builtin → meta | 4 | `List.` is a module qualifier |
| operator → meta | 1 | The dot of the qualifier |
| operator → keyword | 1 | `return!` is one keyword |
| operator → punctuation | 1 | The `.` of `this.F` is punctuation |
| variable → function+declaration | 1 | `member this.F()` declares `F` |
| variable → variable+declaration | 1 | The name `let` binds |

### Standard ML on the OCaml sample (133 of 178 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → type | 9 | `Not_found` is a constructor |
| string → type+builtin | 6 | SML has no `{|` strings, so line 5's `string` is the built-in type |
| gap → punctuation | 5 | Brackets, commas and semicolons are typed now |
| string → variable | 4 | `long` is a name: `{|` is not SML syntax |
| variable → function+declaration | 4 | The name `let rec` binds |
| quote → type | 3 | `Tag` after a backquote is a constructor |
| string → escape | 2 | Escape sequences inside strings are typed |
| string → operator | 2 | The `|` of `{|`, outside a string in SML |
| variable → operator | 2 | `~` and `?` are operators in SML, not label sigils |
| string → punctuation | 2 | The braces of `{|` and `|}` |
| operator → punctuation | 2 | The `:` of a type annotation is punctuation |
| variable → variable+declaration | 2 | The names `let` and `and` bind |
| quote → punctuation | 1 | The backquote, which SML does not use |
| variable → type+declaration | 1 | The name after `type` |

### Generic ML (`ml`, now OCaml) (111 of 178 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → keyword | 15 | `ml` names OCaml now, whose `mutable`, `and` and `match` are keywords; CodeMirror's generic ML had only the shared words |
| variable → attribute | 10 | `~label` and `?opt` are labelled arguments, as in MoonBit |
| variable → type | 9 | `Not_found` is a constructor |
| variable → type+builtin | 8 | `int` and `float` are OCaml built-in types |
| gap → punctuation | 5 | Brackets, commas and semicolons are typed now |
| variable → function+builtin | 5 | `raise` is an OCaml built-in function |
| quote → type | 4 | A polymorphic variant is a constructor, not a quote |
| variable → function+declaration | 4 | The name `let rec` binds, with parameters after it, is a function |
| string → escape | 2 | Escape sequences inside strings are typed |
| operator → punctuation | 2 | The `:` of a type annotation is punctuation |
| variable → variable+declaration | 2 | The names `let` and `and` bind are being defined |
| variable → type+declaration | 1 | The name after `type` is being defined |

The ML modes also differ where the samples have no example:

- SML has no `//` comments; CodeMirror's SML configuration enabled them.
- F#'s `"""` strings take no escapes, and `@""` strings escape a quote by
  doubling it.
