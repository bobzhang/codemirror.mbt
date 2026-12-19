# Brainfuck

`mode()` is Brainfuck as a `Mode[Unit]`; `tokenizer` is the same mode
erased. `languages` knows it as `brainfuck` and `bf`.

## State

None: the eight commands are the language and every other character is a
comment.

## Within a line

- `+` and `-` change the cell: operators.
- `<` and `>` move the pointer: keywords.
- `.` and `,` write and read a byte: built-in functions.
- `[` and `]` are punctuation.
- Any other character is a comment.

## Comparison with the CodeMirror mode (30 of 46 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → operator | 7 | `+` and `-` are arithmetic |
| variable+builtin+readonly → keyword | 5 | `<` and `>` move the pointer; CodeMirror's `atom` read as a constant |
| variable+declaration → function+builtin | 3 | `.` and `,` do I/O; CodeMirror's `def` read as a declaration |
| comment → punctuation | 1 | CodeMirror turned the rest of a line into comment after the first non-command character, so a `]` after text lost its meaning; Brainfuck itself ignores only the non-command characters |
