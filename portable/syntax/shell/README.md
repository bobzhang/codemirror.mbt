# Shell

POSIX shell and Bash as a `Mode[State]`, registered as `shell`, `sh`,
`bash` and `zsh`.

## State

`State` has three parts:

- `heredocs`: the here-documents whose bodies come next, in order, each
  with its terminator, whether `<<-` strips tabs, and whether the body
  expands `$` (an unquoted terminator).
- `stack`: quotes, `$(...)`, `$((...))`, backquotes and `${...}` still open,
  innermost first. Each substitution remembers whether it sits in a
  string, which decides whether its delimiters are escapes or punctuation.
- `start`: whether the line starts a command, continues one after a
  trailing backslash, or starts a `case` pattern (after `in` or `;;`).
- `body`: substitutions and quotes left open inside the current
  here-document's body; empty when none is.

A heredoc's terminator lives in the state as a `String`. Its body starts on
the line after the logical line that opened it, so a backslash-continued
line keeps the heredocs pending.

## Tags

| Construct | Tag |
| --- | --- |
| The first word of a command | function |
| The shell's own commands: `echo`, `cd`, `set`, `export`, `[`, `test`... | function+builtin |
| `name()` and `function name` | function+declaration |
| `NAME=` before a command or after `export`, `local`, `declare` | variable+declaration |
| The variable of `for` and `select` | variable+declaration |
| `$name`, `${name}`, `$1`, `$@` | variable |
| Options: `-e`, `--target` (up to `=`) | attribute |
| Other arguments, `case` patterns | gap |
| Reserved words: `if`, `then`, `for`, `in`, `case`, `[[`... | keyword |
| `'...'`, `"..."`, `$'...'`, heredoc bodies and their openers | string |
| `\$`, `\"` in strings, `\t` in `$'...'` | escape |
| `$(` and `)`, backquotes, inside a string | escape |
| `$(` and `)`, backquotes, `$((` and `))` outside strings | punctuation |
| `|`, `&&`, `||`, `>`, `2>&` | operator |
| `;`, `;;`, brackets, a trailing `\` | punctuation |
| A word of digits | number |
| `#!` on the first column | meta |

## Comparison with CodeMirror (1248 of 1610 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → variable | 142 | `$out` reads a variable; CodeMirror styled every `$name` `def` |
| quote → attribute | 66 | Options inside `$(...)`; CodeMirror styled the whole substitution `quote` |
| type+builtin → function | 54 | `rm`, `cp`, `mkdir` are commands, not built-in types |
| quote → function | 26 | Commands inside `$(...)` |
| quote → gap | 14 | Arguments inside `$(...)` |
| quote → punctuation | 12 | The `$(` and `)` of a substitution outside strings |
| quote → function+builtin | 12 | `printf` inside `$(...)` is a built-in command |
| gap → punctuation | 10 | `;`, `];` and a trailing `\` |
| type+builtin → function+builtin | 8 | `echo` is a shell built-in command |
| quote → escape | 6 | The `$(` and `)` of a substitution inside a string |
| keyword → function+builtin | 6 | `set` is a built-in command, not a reserved word |
| quote → operator | 2 | A pipe inside `$(...)` |
| gap → function+builtin | 2 | `[` is the `test` command |
| gap → variable+declaration | 2 | The variable of `for f in` |

Not in the sample:

- Arithmetic `$((...))` and `((...))` highlight names as variables,
  numbers (with `base#digits`) and operators.
- `${name:-word}`: the name is a variable, the operator an operator, the
  word plain; `}` closes it as a variable. In `${#name}` and `${!name}`
  the `#` and `!` are operators.
- `NAME=$(cmd)` and `NAME=(a b)`: the substitution has its own command,
  the array's elements are arguments, and the value resumes after them.
- A here-document's body starts after the line that opened it ends: a
  backslash or a quote still open postpones it. A substitution opened in
  the body may span lines; the state keeps it in `body`.
- `for ((...))` is arithmetic.
- A `#` inside a word, as in `a#b`, is not a comment.
