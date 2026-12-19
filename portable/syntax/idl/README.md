# IDL

`mode()` is IDL, the Interactive Data Language, as a `Mode[Unit]`;
`tokenizer` is it erased. The registry names it `idl`. No IDL token
continues past a line end (a final `$` continues the statement, not a token).

IDL is case-insensitive, so keywords, word operators (`eq`, `and`, `mod`)
and the built-in routines CodeMirror listed are matched in lowercase.
Built-in routines are built-in functions. The name after `pro` or
`function` is a function declaration (`pro Class::method` has a type
first), a procedure called at the start of a line (`name, args`) is a
function, a method after `->` is a function, and a field after `.` is a
property. `!pi` is a built-in variable, and keyword arguments (`/nodata`,
`title=`) are attributes. Strings double their quote to escape it, and
`"17` is an octal number.

## Comparison with CodeMirror (73 of 100 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| type+builtin → function+builtin | 12 | Built-in routines are functions; CodeMirror's `builtin` maps to a type |
| gap → punctuation | 6 | `,`, `(` and `)` |
| variable → function+declaration | 5 | The procedure `pro hello` declares |
| string → escape | 4 | `''` inside a string is an escaped quote |
