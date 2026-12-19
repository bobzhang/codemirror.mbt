# Octave

GNU Octave and the MATLAB language as a `Mode[State]`, registered as `octave`
and `matlab`.

## State

`State` holds the depth of open block comments. A line holding only `%{` or
`#{` opens one, and a line holding only `%}` or `#}` closes it; block
comments nest, as in Octave. Everything else ends at a line end.

## Tags

| Construct | Tag |
| --- | --- |
| `function`, `end`, `endfunction` and the other reserved words | keyword |
| The name `function` defines (`function [y, z] = f(x)`, `function f`) | function+declaration |
| `disp`, `sprintf`, `zeros` and other common built-ins | function+builtin |
| `pi`, `eps`, `true`, `false` | variable+builtin+readonly |
| `NaN`, `Inf`, `NA` | number |
| `'` after a value (a name, number, `)`, `]`, `}`, `end` or `'`) | operator (transpose) |
| `''` in a single-quoted string; `""` and `\n` in a double-quoted one | escape |
| A string still open at the line end | invalid |
| `...` and the rest of its line | comment |
| Brackets, `,` and `;` | punctuation |

## Comparison with CodeMirror (94 of 144 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 15 | Brackets, `,` and `;` are typed now |
| keyword → function+builtin | 11 | `disp` and `sprintf` are functions; CodeMirror listed them as keywords |
| type+builtin → keyword | 8 | `function` is a keyword; CodeMirror listed it as a built-in |
| gap → operator | 6 | `=` is an operator, and so is the `=` of `>=`, which CodeMirror left plain |
| variable → function+builtin | 5 | `isnan` is a built-in function |
| string → escape | 4 | `""` and `''` stand for a quote |
| variable → function+declaration | 1 | `f` in `function y = f(x)` |

CodeMirror also closed a block comment at a `%}` anywhere in a line; the
sample has no example.
