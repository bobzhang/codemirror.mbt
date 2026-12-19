# q

`q` (kdb+) is a `Mode[State]`. The state is what the next line continues:
code, a block comment, the commented tail of the file, or a string.

- `/` starts a comment at the start of a line or after a blank; elsewhere
  it is the `over` adverb. A line holding only `/` opens a block comment
  that a line holding only `\` closes. A lone `\` outside a block comment
  ends the script, and the rest of the file is a comment.
- Any other `\` at the start of a line is a system command (`\l`, `\d`,
  `\t`): the backslash and the command are meta, its argument plain text.
- Symbols (`` `x ``, `` `x`y`z ``, `` `:host:5000 ``) are read-only
  variables: constant data, not strings to read.
- Dates, months, times, timestamps and timespans are numbers, as are
  booleans (`101b`), hex (`0x1F`), nulls and infinities (`0N`, `0Wj`) and
  literals with a type suffix (`12i`, `99e`).
- `select`, `exec`, `update`, `delete`, `from`, `where`, `by`, `if`, `do`
  and `while` are keywords; the `.q` built-ins (`count`, `til`, `wavg`,
  `each`, ...) are built-in functions. Names in the single-letter system
  namespaces (`.z.p`, `.Q.en`) are built-in variables.
- At the start of a line, `name:` defines a global: a function declaration
  when a `{` lambda follows, a variable declaration otherwise.
- Operators and adverbs (`+`, `:`, `,`, `'`, `/:`, `\:`) are operators;
  brackets and `;` are punctuation. String escapes are escapes.

## Comparison with the CodeMirror mode (79 of 134 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → number | 18 | Dates and times are numbers; CodeMirror's `temporal` style maps to nothing |
| gap → punctuation | 10 | Brackets and `;` are typed |
| gap → operator | 8 | Operators are typed; CodeMirror left them unstyled |
| variable → gap | 6 | The argument of a system command is plain text |
| gap → variable+readonly | 6 | Symbols are constants; CodeMirror's `symbol` style maps to nothing |
| string → escape | 2 | `\"` in a string is an escape |
| variable → variable+declaration | 2 | `t:` and `x:` at the start of a line define globals |
| variable → meta | 1 | The command letter of `\l` |
| type+builtin → meta | 1 | The backslash of `\l`, a system command |
| variable → function+declaration | 1 | `f:{...}` defines a function |
