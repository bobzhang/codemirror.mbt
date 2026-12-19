# Mathematica

The Wolfram Language as a `Mode[State]`, registered as `mathematica`, `nb`,
`wl` and `wls`.

## State

`State` is `Code`, `Comment(depth)` for an open `(* ... *)` comment (they
nest), or `Str` for an open string. Both survive a line end.

## Tags

| Construct | Tag |
| --- | --- |
| A symbol before `[` (not `[[`) | function; function+builtin when capitalized or `$` |
| Other capitalized and `$` symbols (`Pi`, `$Version`) | variable+builtin |
| The name of a pattern: `x` in `x_`, `x__Real`, `n : _Integer` | variable+declaration |
| Blanks `_`, `__`, `___` | operator |
| The head of a blank: `Integer` in `_Integer` | type |
| `f::usage` | meta |
| Message names `f::tag` | string |
| Named characters `\[Gamma]` and string escapes | escape |
| Slots `#`, `#1`, `##` | variable |
| Brackets and `,` | punctuation |

The language reserves capitalized names for its own symbols, so
capitalization stands in for a list of built-ins. A context path such as
`` System`Plus `` is judged by its last part.

## Comparison with CodeMirror (80 of 137 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → variable+builtin | 9 | `` $Version` `` is a system symbol; CodeMirror styled every symbol `keyword` |
| type → escape | 8 | `\[Gamma]` is a named character |
| variable → type | 7 | `Integer` in `a_Integer` is the head the pattern requires |
| keyword → function+builtin | 6 | `Module[` calls a built-in |
| variable+builtin+readonly → function+builtin | 5 | `In[1]` and `Out[2]` are calls of `In` and `Out`; CodeMirror styled the whole `In[1]` as an atom |
| keyword → variable | 4 | Lowercase symbols are variables, not keywords |
| variable → operator | 4 | The blanks `_` and `__` of a pattern |
| variable+builtin+readonly → punctuation | 4 | The brackets of `In[1]` and `Out[2]` |
| operator → punctuation | 3 | `,` |
| variable → variable+declaration | 3 | `x_`, `a_` and `b__` bind `x`, `a` and `b` |
| keyword → function | 2 | `f[` and `g[` are calls of user symbols |
| variable+builtin+readonly → number | 2 | The `1` of `In[1]` and the `2` of `Out[2]` |

CodeMirror's named pattern `n : _Integer` styled the rest of the line as the
pattern; here only `n` is the declaration and the rest is tokenized as
usual.
