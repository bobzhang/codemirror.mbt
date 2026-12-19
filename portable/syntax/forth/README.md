# Forth

`mode()` is Forth as a `Mode[Unit]`; `tokenizer` is the same mode erased.
`languages` knows it as `forth`, `4th` and `fth`.

## State

None. `\` comments, `( ... )` comments, `.( ... )` and `S" ..."` strings
end with their line, as in CodeMirror, and a defining word's name is on its
line. CodeMirror also kept a dictionary of every word the document had
defined, and the interpreter's compile flag; neither fits a small hashable
state, and the flag only chose a private class name.

## Within a line

Words are separated by spaces and compare case-insensitively.

- `:` defines a word: the next word is a declared function. `VARIABLE`,
  `CREATE`, `DEFER` and the like declare a variable; `CONSTANT` and `VALUE`
  a read-only one.
- `'`, `[']`, `POSTPONE`, `IS` and `TO` quote the next word: a function
  (built in when it is a core word).
- Control and compiler words (`IF ELSE THEN BEGIN DO LOOP ; [ ] DOES>`)
  are keywords; the other core words (`DUP * ! .`) are built-in functions.
- Numbers: decimal, doubles ending in `.`, `$hex`, `#decimal`, `%binary`,
  `0x` hex, floats and `'c'` characters. Any other word is a variable.

## Comparison with the CodeMirror mode (56 of 89 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → keyword | 9 | `:` and `VARIABLE` are keywords; CodeMirror styled the defining word and the name as one `def` token |
| type+builtin → function | 6 | The word after `'` is a function reference; CodeMirror styled `' square` as one `builtin` token |
| variable+declaration → function+declaration | 6 | `: square` defines a word, a function |
| type+builtin → function+builtin | 5 | Core words are functions; CodeMirror's `builtin` maps to a type |
| type+builtin → keyword | 4 | `;`, `[`, `]` and `'` control compilation |
| variable+builtin+readonly → variable | 3 | An unknown word; CodeMirror's `atom` read as a constant |

## Not covered

Words defined earlier in the document are ordinary variables, not
remembered definitions.
