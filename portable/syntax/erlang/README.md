# Erlang

`mode()` is Erlang as a `Mode[State]`, with no configuration. The state is
`Code`, a `"` string or a `'` quoted atom; both can span lines. CodeMirror's
mode kept a token stack for indentation, which is not part of a mode here.

Within a line:

- `-module`, `-export` and other attributes at column 0 are `meta`; the name
  a `-type`, `-opaque` or `-record` declares is `type+declaration`, and a
  `-define` macro name `meta+declaration`.
- A name followed by `(` at column 0 is a clause head
  (`function+declaration`); elsewhere a name before `(` or `/arity` is
  `function`, `function+builtin` for the `erlang` module's BIFs.
- `mod:` before a function is a module qualifier (`meta`).
- `?MACRO` is `meta`; `#rec` is a record type (`type`) and `R#rec.field` a
  `property`.
- Atoms, quoted or not, are `variable+readonly`; `true` and `false` are
  keywords; `$c` is a number, as Erlang reads it.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-erlang.txt`. Every difference below is
intended.

### Erlang (177 of 479 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 83 | Brackets, commas and semicolons are typed now |
| variable+builtin+readonly → variable+readonly | 58 | An atom is a constant the program names, not a built-in |
| attribute → meta | 21 | Attributes such as `-module` are meta, as MoonBit's `#attribute` is |
| gap → operator | 20 | `->` and `::` are operators |
| type+builtin → function+builtin | 18 | `spawn`, `put` and `is_integer` are built-in functions; CodeMirror's `builtin` maps to a type |
| tag → function | 16 | Calls are functions; CodeMirror styled them `tag` |
| meta → function | 15 | `start/0` and `fun lists:map/2` name functions |
| variable → meta | 12 | `?MODULE` is a macro |
| tag → meta | 10 | The module before `:` is a qualifier |
| property → function | 7 | `integer()` in a type is a call-shaped type name |
| punctuation → type | 6 | The record name in `#rec`; the `#` stays punctuation |
| type+builtin → meta | 6 | `erlang:` is a module qualifier |
| tag → function+declaration | 5 | A clause head at column 0 defines the function |
| variable+declaration → meta | 5 | `-type` is an attribute like the others |
| meta → number | 4 | The arity in `start/0` |
| meta → operator | 4 | The `/` in `start/0` |
| variable+builtin+readonly → keyword | 4 | `true` is a keyword, as in MoonBit |
| variable+builtin+readonly → type+declaration | 3 | `-record(rec, ...)` declares the record type `rec` |
| invalid → number | 2 | `$\q` is a valid character: Erlang reads an unknown escape as the character itself |
| tag → type+declaration | 1 | `-type t()` declares the type `t` |
| variable+builtin+readonly → number | 1 | The `q` of `$\q` |
| variable+builtin+readonly → property | 1 | `.a` after `R#rec` is a record field |
