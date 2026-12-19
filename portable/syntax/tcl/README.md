# Tcl

`tcl` is a `Mode[State]`. A script is a list of commands separated by
newlines and `;`, and the first word of a command is its name. The state is
what the next line continues: a new command, a comment or a command
continued by a trailing backslash, or a `"..."` string left open.

- Where a command may start (line start, after `;` or `[`), a core command
  (`set`, `proc`, `if`, `puts`, ...) is a keyword and any other name is a
  function call. A core command is also a keyword right after `{`, where a
  script body usually starts. Elsewhere only `then`, `else`, `elseif` and
  `finally` are keywords; other words are arguments, plain text.
- `#` starts a comment only where a command may start, or after `{` and a
  blank. A comment ending in a backslash continues on the next line.
- The name after `proc` is a function declaration; the first argument of
  `set`, `incr`, `append`, `lappend`, `unset`, `global`, `variable`,
  `foreach`, `lmap` and `gets` is a variable.
- `$name`, `${name}` and `$ns::name` are variables, also inside `"..."`.
  `[...]` is command substitution, also inside strings, where its contents
  are lexed as code. Backslash sequences are escapes.
- Braced words are lexed as code, since they are mostly bodies and
  expressions: numbers, operators (`+`, `<=`, `&&`, `eq`) and strings in
  them are typed. Brackets, braces, parentheses and `;` are punctuation.
- A command substitution inside a string that is still open at the end of
  a line is not carried over: the next line continues the string.

## Comparison with the CodeMirror mode (49 of 113 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| meta → comment | 14 | `#[[ ... ]] #` is an ordinary comment; Tcl has no "unparsed" blocks |
| gap → punctuation | 14 | Brackets, braces and parentheses are typed |
| type+builtin → variable | 12 | `$x` is a variable; CodeMirror styled it `builtin` |
| comment → function | 7 | Tcl has no `#* *#` block comments: `#*` comments its own line, and `comment` on the next line is a command name |
| gap → string | 6 | String contents are strings; CodeMirror styled only the quotes, and as comments |
| comment → string | 3 | The quotes themselves: CodeMirror styled `"` as `comment` |
| gap → function+declaration | 3 | The name after `proc` |
| comment → gap | 2 | `*#` is an argument of that command |
| comment → operator | 2 | CodeMirror styled `+` and `>` as `comment` |
| gap → variable | 1 | The variable named by `set x` |
