# ECL

ECL (HPCC Systems) as a `Mode[State]`, registered as `ecl`. ECL is
case-insensitive.

## State

`State` is `Code`, `Comment` for an open `/* ... */`, or `Str(quote)` for a
string whose line ends in a backslash.

## Tags

| Construct | Tag |
| --- | --- |
| A name before `:=` | variable+declaration |
| A name after a data type (`STRING20 name`) | variable+declaration |
| Data types, also with a size (`STRING20`, `UNSIGNED4`) | type+builtin |
| Built-in functions and actions before `(` (`DATASET`, `SORT`, `IF`, `OUTPUT`) | function+builtin |
| The same words elsewhere, reserved words (`RECORD`, `END`, `NAMED`, `THOR`, `TRUE`) and workflow services (`PERSIST`) | keyword |
| Other names before `(` | function |
| Other names | variable |
| `#option` and other template words | meta |
| String escapes | escape |
| Brackets, `,`, `;`, `:` and `.` | punctuation |

The word lists are CodeMirror's. Where a word is in two lists, a data type
wins over the others, and `record` is a reserved word rather than a type.

## Comparison with CodeMirror (40 of 158 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → keyword | 22 | `RECORD`, `END`, `THOR`, `NAMED` and `TRUE` are reserved words; CodeMirror's `variable-2` maps to a variable |
| gap → punctuation | 21 | Brackets, `,` and `;` are typed now |
| type → type+builtin | 17 | `STRING20` and `UNSIGNED4` are built-in types |
| gap → variable+declaration | 15 | `Person :=` and `ds :=` define names; `STRING20 name` and `UNSIGNED4 age` declare fields |
| keyword → function+builtin | 13 | `DATASET(`, `SORT(` and `IF(` call built-in functions |
| gap → variable | 11 | References to `Person`, `ds` and `age` |
| variable → function+builtin | 6 | `OUTPUT(` calls a built-in action |
| meta → keyword, meta → punctuation, meta → string | 11 | Only `#option` is meta; CodeMirror styled the rest of the line as meta too |
| gap → operator | 2 | The `:` of `:=`, which CodeMirror split off |
