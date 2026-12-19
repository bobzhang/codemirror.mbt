# Ruby

Ruby as a `Mode[State]`, registered as `ruby` and `rb`.

## State

`State` has two parts:

- `heredocs`: the heredocs whose bodies come next, in order, each with its
  terminator, whether it may be indented (`<<~`, `<<-`), and whether the
  body interpolates (any but a single-quoted terminator).
- `stack`: what is open, innermost first. A `Literal` is a string, symbol
  or regular expression with its closing delimiter; a bracket delimiter
  also keeps its opening bracket and nesting depth, so `%q(a (b) c)` closes
  at the right parenthesis. `Interpolation` is an open `#{` with its brace
  depth. `BlockComment` is `=begin`, and `Data` everything after
  `__END__`.
- `body`: literals and interpolations left open inside the current
  heredoc's body, as in a `#{` that spans lines; empty when none is. The
  terminator only counts when this is empty.

## Tags

| Construct | Tag |
| --- | --- |
| `def name`, `def self.name`, `def ==` | function+declaration |
| `class Name`, `module Name` | type+declaration |
| Block parameters between bars | variable+declaration |
| Constants in `CamelCase` | type |
| Constants in `ALL_CAPS` | variable+readonly |
| Symbols `:name`, `:"..."`, and hash keys `key:` | variable+readonly |
| A name before `(` | function |
| A name after `.` or `::` | property, or function before `(` |
| `puts`, `require`, `attr_reader`, `raise` and other Kernel and Module methods | function+builtin |
| `self` | variable+builtin |
| `@ivar`, `@@cvar`, `$global` | variable |
| `$0`, `$~`, `$!` and the other special globals | variable+builtin |
| `/.../`, `%r{...}` with flags | regexp |
| Strings, `%w[...]`, `?c`, heredocs with their openers and terminators | string |
| `#{` and `}` of an interpolation, escapes | escape |
| `=begin` blocks, `__END__` and after | comment |
| Brackets, `,`, `;`, `.`, `&.`, `::` | punctuation |

A `/` or `%` starts a literal where an operand may start: at the start of
a line, after an operator, an opening bracket, a comma or a keyword, or
after a name and a space when no space follows (`puts /x/`).

## Comparison with CodeMirror (274 of 486 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → variable+readonly | 41 | Symbols are read-only names, not built in |
| gap → punctuation | 29 | Brackets, `,` and `|` are typed now |
| property → function | 24 | A method name before `(` is a call |
| variable → function+builtin | 19 | `attr_reader` and `puts` are Kernel methods |
| string → escape | 18 | `#{`, `}` and `\n` |
| variable+declaration → function+declaration | 18 | The name after `def` is a method |
| operator → punctuation | 9 | `.` is punctuation |
| tag → type+declaration | 9 | The name after `class` and `module`; CodeMirror styled constants `tag` |
| variable+builtin+readonly → type | 9 | `Demo::Point`: CodeMirror took `Demo:` for a symbol |
| keyword → function+builtin | 7 | `require` is a method |
| tag → type | 6 | `Struct` is a class |
| string → regexp | 6 | `/ab+c/` is a regular expression |
| gap → operator | 6 | `&`, `&&` and `!` |
| tag → variable+readonly | 5 | `CONST` is a constant |
| variable+builtin+readonly → punctuation | 2 | The `::` of `Demo::Point` |
| variable → regexp | 1 | The `i` flag after `/ab+c/` |
| string → variable, punctuation, property | 3 | `#{p.x}` interpolates inside a `<<~` heredoc; CodeMirror left it a string |

Not in the sample:

- `x <<y` appends; `<<~`, `<<-`, a quoted or capitalized terminator, or an
  operand position make a heredoc.
- `a ? b : c` is a conditional; `?a` alone is a character.
- `n%i+1` divides: right after a value, `%` is an operator even when a
  literal letter follows.
