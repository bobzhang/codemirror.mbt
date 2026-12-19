# Pascal

`pascal` is Object Pascal (Delphi and Free Pascal) as a `Mode[State]`. The
state between lines is the comment left open, `{ }` or `(* *)` (either one a
compiler directive when it starts with `$`), and the declaration section the
line is in. Inside `var`, `const` and `type` sections the name at the start
of a declaration (and each name before a comma) is being declared: a
variable, a read-only constant, a type (`TPoint =`) or a record field. A
section ends at `begin`, a routine heading, `implementation` and the other
keywords that start a new part of a unit.

Keywords are case-insensitive. `{$...}` and `(*$...*)` directives are meta.
`$FF`, `&17` and `%101` are numbers and `#13` is a character literal; `''`
in a string is an escape. The name after `program`, `unit` and `library` is
a declaration, the name after `procedure`, `function`, `constructor` and
`destructor` is a function declaration (a `TFoo.` qualifier is a type), and
the names in a routine heading's parameter list are declarations. Built-in
types (`Integer`, `Boolean`, ...), routines (`WriteLn`, `Ord`, ...) and
constants (`True`, `MaxInt`) are built-ins; `Self` and `Result` are built-in
variables. `and`, `or`, `not`, `div`, `mod`, `shl`, `shr`, `in`, `is` and
`as` are operators.

## Comparison with the CodeMirror mode

### Pascal (82 of 123 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 10 | `;`, `:`, `(`, `)`, `,` and `.` are typed |
| variable → type+builtin | 7 | `Integer` is a built-in type |
| variable → function+builtin | 7 | `WriteLn` is a built-in routine |
| variable → variable+declaration | 6 | The program name and the name declared in a `var` section |
| variable+builtin+readonly → variable | 4 | `null` is not Pascal; CodeMirror listed it as an atom |
| variable → number | 3 | `$FF` is a hexadecimal number |
| string → escape | 2 | `''` is an escaped quote |
| gap → operator | 1 | The `:` of `:=` belongs to the operator |
| variable → punctuation | 1 | A `#` not followed by a character code is punctuation, not part of a name |

## Not covered

- `asm` blocks are not tokenized as assembly.
- Double-quoted strings are accepted as strings, as CodeMirror and GNU
  Pascal do.
- Field and method declarations inside a class are only recognized up to the
  first routine heading in a `type` section, which ends the section.
