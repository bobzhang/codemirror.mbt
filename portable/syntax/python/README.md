# Python

Python 3 as a `Mode[State]`, registered as `python`, `py`, `python3` and
`py3`.

## State

Only strings outlive a line: a triple-quoted string, a one-quote string
whose line ends in a backslash, and the replacement fields of an f-string
inside either. `State` is the stack of those open strings (`Str`), fields
(`Field`, with its bracket depth) and format specs (`Spec`), innermost
first. Plain code has an empty stack, so most lines share one state.

At a line end a one-quote string ends, and the fields inside it with it,
unless the line ended inside it with a backslash.

## Tags

| Construct | Tag |
| --- | --- |
| `def name` | function+declaration |
| `class Name` | type+declaration |
| `@decorator` at the start of a line | meta |
| A name before `(` | function |
| A name after `.` | property, or function before `(` |
| `CapWords` names | type |
| `ALL_CAPS` names | variable+readonly |
| `int`, `str`, `list`, the exception classes and other built-in types | type+builtin |
| `print`, `len`, `sorted` and the other built-in functions | function+builtin |
| `self`, `cls`, `__name__`, `__file__` and the like | variable+builtin |
| `match`, `case`, `type` at the start of a statement | keyword |
| Escapes outside raw strings, `{{` and `}}` in f-strings | escape |
| The `{`, `}` and top-level `:` of an f-string field | escape |
| A field's format spec, as `>10` in `{x:>10}` or `=#10x` in `{x:=#10x}` | string |
| `#!` on the first column | meta |
| Brackets, `,`, `:`, `;`, `.` | punctuation |

## Comparison with CodeMirror (1950 of 2511 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 214 | Brackets, `,`, `:` and `.` are typed now |
| property → function | 164 | A method name before `(` is a call |
| type+builtin → function+builtin | 48 | `print`, `sorted`, `open` are built-in functions; CodeMirror styled every builtin `builtin`, which maps to a type |
| variable → type+builtin | 31 | `TimeoutError`, `OSError`, `RuntimeError` are built-in classes |
| string → escape | 26 | `\n` and `\"` are escapes |
| comment → meta | 21 | The `#!` line |
| variable → variable+builtin | 20 | `self` and `__file__` are provided by the language |
| variable+declaration → function+declaration | 12 | The name after `def` is a function |
| gap → escape | 7 | The braces and spec colon of f-string fields |
| variable → type | 5 | `Point(...)`: a `CapWords` name is a class |
| variable → function | 5 | `field(...)` is a call |
| variable+declaration → type+declaration | 5 | The name after `class` is a type |
| number → string, operator → string | 3 | `>10` in `{nums[0]:>10}` is a format spec, not code |

Not in the sample:

- `match` and `case` are keywords only first on a line and not followed by
  `=`, `.`, `:`, `,`, a closing bracket or an augmented assignment; `type`
  only when a name follows. `_` in a pattern stays a variable.
- `!r` in an f-string field is an operator and a name, as in CodeMirror.
- Parameters are not declarations: a parameter list may span lines, and
  the state does not track brackets in code.
