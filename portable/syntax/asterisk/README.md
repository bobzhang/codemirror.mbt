# Asterisk

`asterisk` highlights dialplans (`extensions.conf`) as a `Mode[State]`. A
line is a `[context]` header, a `#include` or `#exec` directive, or a
`name => value` statement. Only a `;-- ... --;` block comment survives a
line end, so the state is whether one is open.

- `exten`, `same`, `include`, `ignorepat` and `switch` are keywords, and
  `=>` or `=` after them is an operator. Any other `name =` (a global or a
  setting) names a property.
- `exten => 100,1,Dial(...)` splits into the extension, which the line
  declares, a priority and an application call. `same =>` has no
  extension. A priority is a number or one of the constants `n`, `s` and
  `hint`, with an optional `(label)` declaration.
- An application is a function, built in when Asterisk ships it (the list
  is CodeMirror's).
- In values, `${...}` is a variable (nested braces included), `$[...]` is
  an expression whose operators are typed, quoted text is a string, `\x`
  is an escape, and a whole numeric argument is a number.

## Comparison with the CodeMirror mode (40 of 126 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → keyword | 21 | `exten`, `same` and `include` start statements; CodeMirror styled them `atom` |
| strong → string | 10 | The file a `#include` names is a string; CodeMirror made the whole line `strong` |
| strong+declaration → function+builtin | 10 | An application call is a function, built in for the shipped ones; CodeMirror's `def strong` declared nothing |
| strong → meta | 8 | `#include` is a directive |
| type → variable | 8 | `${EXTEN}` is a variable reference; CodeMirror's `variable-3` maps to a type |
| strong → operator | 7 | `=>` and `=` are operators, not emphasis |
| gap → punctuation | 7 | Commas and parentheses of an application call are typed |
| tag → variable+declaration | 6 | The extension of `exten` is what the line defines; `tag` is for markup |
| tag → variable | 5 | The context `include` names is a reference |
| gap → number | 2 | A numeric argument such as Dial's timeout |
| number → punctuation | 1 | CodeMirror's priority token began at the comma before it |
| tag → variable+builtin+readonly | 1 | `n` after `same` is the next-priority constant, not an extension |
