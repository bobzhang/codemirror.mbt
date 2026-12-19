# Oz

Oz (Mozart) as a `Mode[State]`, registered as `oz`.

## State

`State` is `Code`, `Comment` for an open `/* ... */`, `Str` for an open
`"` string or `Atom` for an open `'` quoted atom. CodeMirror's mode also
carried the name expected after `proc`, `fun`, `class` and `meth` across a
line end, and a depth for indentation; here the expected name is per line.

## Tags

| Construct | Tag |
| --- | --- |
| The name after `proc {` and `fun {`, and after `meth` | function+declaration |
| The name after `class` | type+declaration |
| The first name inside `{ }`: the procedure applied | function |
| Capitalized names | variable |
| Lowercase names and quoted atoms | variable+readonly (atoms) |
| A feature before `:` (`x: 1`) or after `.` (`A.x`) | property |
| `true`, `false`, `nil`, `unit`, `skip` | keyword |
| `[]` (choice) | keyword |
| `$` in `fun {$ X}` | operator |
| Brackets and `,` | punctuation |

Atoms are `variable+readonly`, as in the Erlang mode.

## Comparison with CodeMirror (73 of 99 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → function+declaration | 7 | `Foo` in `proc {Foo A}` and `init` in `meth init` declare procedures |
| variable → function | 6 | `{Browse A}` applies `Browse` |
| string → variable+readonly | 6 | `'atom'` is an atom, not a string |
| variable → keyword | 4 | `skip` is a keyword; CodeMirror's list lacked it |
| type → type+declaration | 3 | `class Bar` declares `Bar` |
