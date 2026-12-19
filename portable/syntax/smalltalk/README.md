# Smalltalk

Smalltalk as a `Mode[State]`, registered as `smalltalk` and `st`.

## State

`State` has three fields. `open` is `Code`, `Comment` for an open `"..."`,
`Str` for an open `'...'` or `QuotedSymbol` for an open `#'...'`; all of
them may span lines. `receiver` says whether a name at the start of the next
line is a receiver or a message sent to the value before it, since a
statement may continue on the next line. A line holding a method pattern
leaves `receiver` set, so the body starts with a receiver.
`temporaries` says whether a `| a b |` list is still open, so a list of
temporaries may continue on the next line.

## Tags

| Construct | Tag |
| --- | --- |
| A keyword selector part `at:` (the `:` is punctuation) | function |
| A name after a value: a unary message | function |
| A method pattern at column 0: `at: index put: value`, or a lone unary selector | function+declaration for the selector, variable+declaration for its arguments |
| Temporaries `\| a b \|` and block arguments `:x` | variable+declaration |
| Capitalized receivers (`Object`) | type |
| `self`, `super`, `thisContext` | variable+builtin |
| `true`, `false`, `nil` | keyword |
| Symbols `#foo`, `#at:put:`, `#+`, `#'...'` and characters `$a` | string |
| `#` of a literal array `#(` | meta |
| `.`, `;` and brackets | punctuation |
| `^`, `:=` and binary selectors | operator |

## Comparison with CodeMirror (53 of 115 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → function | 42 | Message selectors are typed: `subclass`, `instanceVariableNames`, `value` and `yourself` |
| operator → punctuation | 7 | The `:` of a keyword selector, `.` and `;` |
| variable → type | 6 | `Object` is a class |
| variable → function+declaration | 3 | `foo:` at column 0 declares a method |
| variable → variable+declaration | 3 | The method argument `x`, the temporary `t` and the block argument `y` |
| gap → variable+declaration | 1 | The temporary `u`, which CodeMirror left plain |

CodeMirror tested `true`, `nil` and the other pseudo-variables against any
part of a name, so `nilly` was a keyword; here only the whole names are.
