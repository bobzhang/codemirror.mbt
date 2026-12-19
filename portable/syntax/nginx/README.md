# NGINX

`nginx` is a `Mode[State]`. A configuration is a list of statements: a
directive name, its arguments, then `;` or a `{ ... }` block. The state is
where the next line starts: at a statement, among arguments, or inside a
quoted string, since both arguments and strings may span lines.

- The first word of every statement is a keyword, known directive or not.
  CodeMirror kept three lists of directive names and styled them three ways.
- `$name` and `${name}` are variables, in arguments and inside either kind
  of quotes, as NGINX expands them.
- Bare numbers with an optional unit (`80`, `10m`, `1.5s`) are numbers, and
  `on` and `off` are constants. Other bare arguments (paths, hosts, regexes)
  are plain text.
- Parentheses are punctuation only in an `if` condition, where comparison
  and file-test operators (`~`, `~*`, `!=`, `-f`, `!-f`) are operators.
  Elsewhere they are part of a regex.

## Comparison with the CodeMirror mode (46 of 134 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| string → keyword | 21 | Every directive name is a keyword; CodeMirror styled its "important" list as `string-2` |
| variable → keyword | 20 | Block directives (`http`, `server`, `location`, `if`) are keywords too |
| gap → punctuation | 15 | `{`, `}` and `;` are typed |
| comment → gap | 13 | `/* */` and `<!-- -->` are not NGINX comments; CodeMirror inherited them from its CSS mode |
| meta → gap | 6 | `@media` is CSS, not NGINX |
| gap → number | 5 | Numeric arguments are numbers |
| gap → operator | 2 | A comparison in an `if` condition |
| number → variable | 2 | `$x` is a variable; CodeMirror styled everything inside a rule as a number |
| number → punctuation | 2 | The parentheses of an `if` condition |
| tag → number | 1 | `1` in a statement; CodeMirror took it for a CSS selector |
| variable → gap | 1 | `x` after `@media`, which is not NGINX |
