# MUMPS

`mode()` is MUMPS (M) as a `Mode[Unit]`; `tokenizer` is the same mode
erased. `languages` knows it as `mumps` and `m`.

## State

None: every construct ends with its line.

## Within a line

Spaces are syntax in M, and the mode follows them.

- A name in the first column is a label: a declared function, with its
  formal parameters `(a,b)` declared variables.
- After the label, leading spaces and the dots of a block level
  (`. . w x`); the dots are punctuation.
- A name where a command goes is the command (`set`, `s`, `w`, `q`): a
  keyword. A `:` right after it starts a postcondition; one space starts
  the arguments, and the next space ends them. So `w i  q` has two
  commands, and `set` in an argument is a variable.
- `$piece(` and the other intrinsic functions are built-in functions,
  `$io` and the other special variables built-in variables, and `$$name`
  an extrinsic function. A name after `@` (indirection) is a variable.
- Strings use `""` for a quote, an escape. Operators include `'=`, `]]`,
  `**`, `_`, `#`, `\`, `^` and `@`; `,`, `:`, `.` and parentheses are
  punctuation. `;` starts a comment.

## Comparison with the CodeMirror mode (51 of 93 units agree)

CodeMirror also styled every space as an error; spaces are not compared.
Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → keyword | 9 | Commands are keywords; CodeMirror's `variable-2` maps to a variable |
| tag → function+declaration | 8 | Labels are routine entry points |
| variable → string | 7 | CodeMirror styled only the quote characters as string and lexed the text between them as code |
| (gap) → punctuation | 6 | `,`, `:` and the block-level dot |
| variable → function | 4 | `$$func` is an extrinsic function |
| type+builtin → function | 2 | Its `$$` belongs to the call |
| type+builtin → operator | 2 | `^` marks a global or a routine |
| type+builtin → function+builtin | 2 | `$P(` is an intrinsic function |
| (gap) → string | 1 | The `,` inside `","` |
| string → operator | 1 | `@` is indirection |
