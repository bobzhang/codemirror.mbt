# CMake

`cmake` is a `Mode[State]`. A CMake file is a list of command invocations,
`name(arguments)`. The state is how many parentheses are open, whether the
open arguments are a condition, whether the next argument names a function
being defined, how many `$<...>` generator expressions are open, and
whether the line ends inside a quoted argument, a bracket argument
`[=[ ... ]=]` or a bracket comment `#[=[ ... ]=]`, all of which may span
lines.

- A command name is a function. The commands that make control flow or
  definitions (`if`, `elseif`, `else`, `endif`, `foreach`, `while`,
  `function`, `macro`, `return`, `break`, `continue`, `block` and their
  closers) are keywords, in any case, as CMake reads them.
- The name after `function(` or `macro(` is a function declaration.
- `${VAR}`, `$ENV{VAR}` and `$CACHE{VAR}` are variables, nested references
  included, in unquoted and quoted arguments. A word glued to a reference,
  as in `lib${NAME}.so`, stays plain.
- `$<...>` generator expressions: the `$<NAME` opener and the closing `>`
  are meta.
- In the arguments of `if`, `elseif`, `while` and their closers, the
  condition operators (`AND`, `NOT`, `STREQUAL`, `DEFINED`,
  `VERSION_LESS`, ...) are keywords. Other upper-case arguments (`VERSION`,
  `PUBLIC`, `REQUIRED`) mean something only to their command and are often
  variable names, so they stay plain, as in CodeMirror.
- Numeric arguments (`42`, `-1`, `3.10`) are numbers, and `ON`, `OFF`,
  `TRUE`, `FALSE`, `YES`, `NO` are constants.
- `#` ends an unquoted argument and starts a comment, as in `foo#note`.
- Bracket arguments are strings, and escapes (`\$`, `\t`, `\` at the end of
  a line) are escapes.

## Comparison with the CodeMirror mode (65 of 131 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → function | 39 | A command invocation is a call, not a definition; CodeMirror styled every name before `(` as `def` |
| gap → keyword | 8 | `STREQUAL` is an operator of the `if` condition |
| variable+declaration → keyword | 7 | `if` and `endif` are control flow |
| gap → variable | 6 | The `{HOME}` of `$ENV{HOME}` belongs to the reference; CodeMirror stopped after `$ENV` |
| string → gap | 3 | CMake has no single-quoted strings: `'q'` is an unquoted argument |
| string → escape | 2 | `\$` in a quoted argument is an escape |
| gap → number | 1 | `3.10` is one number, not `3`, `.` and `10` |
