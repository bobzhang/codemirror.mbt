# Pig

`pig` is a `Mode[State]`. The state is whether a `/* */` comment is open
at the end of the line. Strings end at the line end, as in Pig.

- Keywords, types and built-in functions are case-insensitive, matched by
  their upper-case spelling. `TRUE`, `FALSE` and `NULL` are constants.
- Types (`int`, `chararray`, `map`) are built-in types. A built-in function
  (`COUNT`, `PigStorage`) before `(` or after `USING` is a built-in
  function; any other name before `(` or after `USING` is a function call.
- A name before `=` defines a relation (a variable declaration); the name
  after `DEFINE` declares a function or macro, and the name after
  `%declare` or `%default` a parameter. `%declare` and `%default` are meta.
- `$0` and `$name` (positional fields and parameters) are variables, also
  inside strings, where Pig substitutes parameters. Backslash sequences in
  strings are escapes.
- Other names are variables, as in CodeMirror. Brackets, `,`, `;` and `.`
  are punctuation.

## Comparison with the CodeMirror mode (102 of 168 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 16 | Brackets, `,` and `;` are typed |
| variable → function+builtin | 15 | `PigStorage` and `COUNT` are built-in functions; CodeMirror's `variable-2` maps to a plain variable |
| invalid → string | 14 | Strings are strings; CodeMirror styled every string `error` |
| type → type+builtin | 12 | `int` and `chararray` are built-in types |
| variable → keyword | 5 | `group` in `flatten(group)` is the keyword, as elsewhere on the line; CodeMirror glued the `)` to it and lost the keyword |
| variable → variable+declaration | 3 | `A = ...` defines the relation `A` |
| variable → punctuation | 1 | That `)` |
