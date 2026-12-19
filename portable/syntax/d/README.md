# D

`d` is D as a `Mode[State]`. The state between lines is the construct left
open at a line end: a `/* */` comment, a nesting `/+ +/` comment with its
depth, a string (D strings may span lines), a delimited `q"(...)"` or token
`q{...}` string with its nesting depth, or a `q"EOS` heredoc with its
identifier.

Within a line, `/**`, `/++` and `///` comments are doc comments, escapes in
strings and character literals are escapes, and `@safe`-style attributes are
meta. A name after `.` is a property, a name before `(` or `!` (a template
instantiation) is a call, capitalized names are types, and the name after a
type (`ulong n`, `T x`, `void main(`, `string[] args`) or after `class`,
`struct`, `interface`, `union`, `enum`, `template`, `mixin` and `alias` is a
declaration. `exit`, `success` and `failure` are keywords only in
`scope(...)`. `true`, `false` and `null` are keywords; `this` and `super`
are built-in variables.

## Comparison with the CodeMirror mode

### D (258 of 460 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 66 | Brackets, `.`, `,`, `;` and `:` are typed |
| comment → comment+doc | 31 | `/++` and `/**` comments are doc comments |
| variable → function | 17 | A name before `(` or `!(` is a call |
| variable → string | 13 | `r"raw"` and `q{token string}` are strings; CodeMirror styled the prefix as a name and the token string as code |
| variable → type+builtin | 12 | `string` is a built-in type alias; CodeMirror's list lacked it |
| variable → function+declaration | 12 | The name after a return type, before `(`, is a function |
| variable → type+declaration | 11 | The name after `struct` and `class` is a type |
| variable → variable+declaration | 10 | The name after a type or `auto`/`immutable` is a declaration |
| variable → comment+doc | 7 | `/+ +/` comments nest: CodeMirror closed the comment at the inner `+/` |
| variable → property | 5 | A name after `.` is a field or UFCS member |
| string → escape | 4 | `\n` and `\'` are escapes |
| variable+builtin+readonly → keyword | 4 | `exit` in `scope(exit)` is a keyword, and only there |
| variable → type | 3 | Capitalized names (`T`) are types |
| variable → operator | 3 | `~` is the concatenation operator |
| gap → string | 2 | The braces of `q{...}` belong to the string |
| operator → comment+doc | 2 | The closing `+/` of the outer nested comment |

## Not covered

- `#line` is meta, but other special token sequences are not recognized.
- The names after the first in `T x, y;` are not marked as declarations.
- Token strings `q{...}` are strings, not highlighted as code.
