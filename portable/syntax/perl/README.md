# Perl

Perl 5 as a `Mode[State]`, registered as `perl`, `pl` and `pm`.

## State

`State` has two parts:

- `heredocs`: the heredocs whose bodies come next, in order, each with its
  terminator, whether it may be indented (`<<~`), and whether the body
  interpolates (any but a single-quoted terminator).
- `stack`: what is open, innermost first. A `Quote` is a string or a
  quote-like operator with its closing delimiter, the opening bracket and
  nesting depth of a bracket delimiter, and how many delimited parts
  follow (`s/a/b/` has two). `Between` sits between the parts of
  `s{a} {b}`, where the second part opens with its own delimiter, possibly
  on a later line. `Pod` lasts until `=cut`; `Data` is everything after
  `__END__` or `__DATA__`.

## Tags

| Construct | Tag |
| --- | --- |
| `my`, `our`, `local`, `state` | keyword |
| The variables they declare | variable+declaration |
| `$x`, `@x`, `%x`, `$#x`, and the sigil of a dereference | variable |
| `$_`, `@_`, `$0`, `$1`, `$@`, `$^W`, `%ENV`, `STDERR` and the like | variable+builtin |
| `sub name` | function+declaration |
| `&name`, `->name`, a bareword call | function |
| `print`, `defined`, `push`, `bless` and the other built-in functions | function+builtin |
| Package names after `package`, `use`, `no`, `require`, and `A::B` | type |
| A bareword before `=>` or alone in `{...}` | property |
| `m//`, `qr//`, `s///`, `tr///`, `y///`, `/.../` with flags | regexp |
| The replacement of `s///` | string, interpolating |
| `'...'`, `"..."`, `q`, `qq`, `qw`, `qx`, backquotes, heredocs | string |
| Escapes in interpolating strings | escape |
| POD | comment+doc |
| `__END__` and after | comment |
| `#!` on the first column | meta |
| Brackets, `,`, `;`, `::` | punctuation |

A `/` starts a pattern, and `%` and `&` a variable, where an operand may
start: after an operator, an opening bracket, a comma, a keyword or the
start of the line.

## Comparison with CodeMirror (224 of 554 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| string → regexp | 52 | `qr`, `m`, `s` and `tr` are patterns; CodeMirror styled them `string-2` |
| gap → punctuation | 45 | Brackets, `,` and `;` are typed now |
| variable → variable+declaration | 39 | The variables `my` declares |
| meta → type | 28 | `strict`, `Package::Name`: package names |
| variable → variable+builtin | 28 | `STDERR`, `$1`, `$_`, `$0`, `$@` are predefined |
| variable+declaration → keyword | 27 | `my` is a keyword; CodeMirror styled it `def` |
| string → comment+doc | 17 | POD is documentation, not a string |
| keyword → function+builtin | 17 | `print` and `defined` are built-in functions |
| comment → meta | 15 | The `#!` line |
| meta → property | 13 | `key =>` and `{ other }` are hash keys |
| variable → string | 10 | A backquote command is a string |
| punctuation → string | 7 | `qw(a b c)` is a list of strings |
| string → variable | 4 | `$x` interpolates in `"str $x"` and `qq[...]` |
| variable → function | 4 | `&foo` calls `foo` |
| meta → function | 3 | `bar` in `foo::bar(1)` |
| string → property | 3 | `$h{key}` |
| keyword → function | 3 | `new` in `->new` is a method |
| meta → function+declaration | 3 | `sub foo` declares `foo` |
| operator → type | 2 | The `::` inside `Package::Name` |
| string → escape | 2 | `\n` |
| operator → string | 2 | The `<<` of `<<'END'` opens the heredoc |
| string → punctuation | 2 | The `;` after a heredoc opener; CodeMirror took it into the string |
| operator → punctuation | 2 | The `::` of `foo::bar` |
| variable → punctuation | 2 | The braces of `@{$ref}` |

Not in the sample:

- A quote-like word followed by `=>`, `,`, `;` or `)` is a bareword, as in
  `(s => 1)`; after `->` it is a method.
- Multiple heredocs on one line are read in order.
- `sub s`, `sub q` and the like name functions; `x` is always the
  repetition keyword, never part of an operator.
