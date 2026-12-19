# Yacas

Yacas as a `Mode[State]`, registered as `yacas` and `ys`.

## State

`State` is `Code`, `Comment` for an open `/* ... */`, or `Str` for an open
string. CodeMirror's mode also kept a stack of brackets for indentation,
which is not part of a mode here.

## Tags

| Construct | Tag |
| --- | --- |
| A capitalized name before `(` (`Sin`, `While`, `Integrate`) | function+builtin |
| Other names before `(` | function |
| Other names | variable |
| The variable of a pattern: `n` in `_n` and `n_IsInteger` | variable+declaration, with `_` an operator and the predicate a function |
| `10 #` before a rule | meta |
| String escapes | escape |
| Brackets, `,` and `;` | punctuation |

Yacas capitalizes its own functions, so capitalization stands in for a list
of built-ins.

## Comparison with CodeMirror (67 of 95 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → function+builtin | 17 | `Integrate`, `Sin` and `While` are built-in calls |
| operator → punctuation | 5 | `;` ends a statement |
| string → escape | 2 | `\"` |
| variable → function | 2 | `f(` and `g(` are calls |
| type → operator | 1 | The `_` of `_n` |
| type → variable+declaration | 1 | The `n` of `_n` is bound by the pattern |
