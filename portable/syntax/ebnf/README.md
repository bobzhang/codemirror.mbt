# EBNF

`mode()` is EBNF in its common notations (ISO 14977, W3C, and the yacc-like
forms CodeMirror's mode accepted) as a `Mode[State]`; `tokenizer` is it
erased. The registry names it `ebnf`.

A name before `=`, `::=`, `:=` or `:` is a rule declaration and other names
are references (variables). Terminals are strings with their escapes, and
character classes (`[a-z]`) are regexps in punctuation brackets. yacc's
`%token` is a keyword, `%%` meta, and `$$`, `$1` and `<<name>>` built-in
variables. `;` and `.` end a rule (punctuation); `=`, `|`, `,` and the
repetition and exception signs are operators. The state is where a line
starts: in code, a `(* *)` or `/* */` comment, or a character class.

CodeMirror's mode could embed another language in `{ }` with its
`bracesMode` option. No caller used it and the golden sample has no braces,
so this mode treats braces as grouping punctuation.

## Comparison with CodeMirror (67 of 105 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| type+builtin → variable+builtin | 10 | `$$` and `<<rule>>` are built-in variables, not types |
| operator → keyword | 6 | `return` is a keyword |
| variable → comment, variable+builtin+readonly → comment | 6 | `//` starts a comment; CodeMirror read `/` first and never reached its own `//` rule |
| gap → operator | 3 | `=` defines a rule, like `:` |
| operator → regexp | 3 | The body of a character class |
| heading → meta | 2 | `%%` separates yacc sections |
| operator → punctuation | 2 | `;` ends a rule |
| type → variable+builtin | 2 | `$1` |
| punctuation → escape, variable+builtin+readonly → escape | 2 | `\]` in a class is one escape |
| variable+builtin+readonly → operator | 1 | `+` is an operator, not an atom |
| variable+builtin+readonly → punctuation | 1 | `.` ends a rule |
